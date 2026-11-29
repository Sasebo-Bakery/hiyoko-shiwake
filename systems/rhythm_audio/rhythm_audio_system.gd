class_name RhythmAudioSystem
extends Node
## コンベアーの拍進行に同期する BGM ＆ 音階鳴き声プレイヤー
## BGM は録音済みループを「ベルトBPM ÷ 原曲BPM」の速度で再生し、BGM バスのピッチシフトで音程を元に戻す
## （タイムストレッチ）。フィーバー中はドラム＋シンセのレイヤーを同期再生で重ねる。オス／メスの仕分け鳴き声は BGM と同じコード進行にハモる。

const POOL_SIZE: int = 16
const BEATS_PER_BAR: int = 4
const BGM_BUS: StringName = &"BGM"
const CHIRP_VOLUME_DB: float = -1.5
const WRONG_SORT_VOLUME_DB: float = -2.5
const DROP_MISS_VOLUME_DB: float = -3.5
const FEVER_START_VOLUME_DB: float = -2.0
const SILENT_DB: float = -80.0
const BGM_BASE_INDEX: int = 0
const BGM_FEVER_LAYER_INDEX: int = 1

# BGM（カノン進行）のコード。1 小節 1 コードで CHORD_PROGRESSION を 1 周すると BGM も 1 ループする
enum Chord { C, G, AM, EM, F }
const CHORD_PROGRESSION: Array[int] = [Chord.C, Chord.G, Chord.AM, Chord.EM, Chord.F, Chord.C, Chord.F, Chord.G]
# 以下のテーブルは Chord の並び順で 1 行ずつ
# オス鳴き声の音階（C5基準の半音オフセット）
const MALE_CHIRP_SCALE: Array[Array] = [
	[0, 2, 4, 7],   # C
	[-5, -1, 2, 4], # G
	[-3, 0, 4, 7],  # Am
	[-1, 2, 4, 7],  # Em: B D E G
	[-7, -3, 0, 2], # F
]
# メス鳴き声の音階（E5基準の半音オフセット）
const FEMALE_CHIRP_SCALE: Array[Array] = [
	[0, 3, 5, 8],   # C: E G A C
	[-2, 2, 3, 7],  # G: D F# G B
	[0, 3, 5, 8],   # Am: E G A C
	[0, 3, 7, 10],  # Em: E G B D
	[1, 5, 8, 10],  # F: F A C D
]

## BGM ループ音源（先頭が 1 小節目の頭、長さは CHORD_PROGRESSION 1 周ぶん。インポート設定で loop=true）
@export var bgm_stream: AudioStream = preload("res://assets/audio/hiyoko_shiwake_bgm.ogg")
## フィーバー中に重ねるドラム＋シンセのレイヤー（bgm_stream と同じテンポ・長さ・頭出し）
@export var bgm_fever_layer_stream: AudioStream = preload("res://assets/audio/hiyoko_shiwake_bgm_fever.ogg")
## BGM 音源の原曲テンポ
@export var bgm_source_bpm: float = 98.0
## BGM 全体の音量。ベース単体で約 -20 LUFS（モバイル／Web 向け全体ミックス -18 LUFS から効果音ぶんの余裕を引いた値）に合わせている
@export_range(-30.0, 6.0, 0.5) var bgm_volume_db: float = -8.5
## フィーバーレイヤーの音量（ベースに対する相対値）
@export_range(-30.0, 6.0, 0.5) var bgm_fever_layer_volume_db: float = -1.5
## この再生速度（原曲比）を下回ったら BGM を一時停止する（極端な引き伸ばしノイズ防止）
@export_range(0.1, 1.0, 0.05) var bgm_min_playback_rate: float = 0.5
## ベルトの拍と BGM 再生位置のズレがこれを超えたらシークして合わせ直す（秒）
@export_range(0.02, 0.3, 0.01) var bgm_resync_tolerance_sec: float = 0.08
## 自動の遅延補正（出力遅延＋ピッチシフト遅延）に足す手動補正（秒）。プラスで BGM が早く鳴る
@export_range(-0.15, 0.15, 0.005) var bgm_timing_offset_sec: float = 0.0

var _bank: SynthSoundBank
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _bgm_player: AudioStreamPlayer
var _bgm_sync_stream: AudioStreamSynchronized
var _bgm_pitch_shift: AudioEffectPitchShift
var _bgm_output_latency_sec: float = 0.0
var _bgm_pitch_shift_latency_sec: float = 0.0
var _was_pitch_shift_bypassed: bool = true
var _current_chord: int = Chord.C
var _is_muted: bool = false


func _ready() -> void:
	_bank = SynthSoundBank.new()
	for i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "Voice_%d" % i
		add_child(p)
		_players.append(p)
	_setup_bgm()


func set_muted(muted: bool) -> void:
	_is_muted = muted
	if muted:
		pause_bgm()


func is_muted() -> bool:
	return _is_muted


func sync_bgm(belt_beat_pos: float, current_bpm: float) -> void:
	## ベルトの拍位置と BPM に BGM の再生位置・速度と鳴き声用のコードを合わせる（毎フレーム呼ぶ）
	var bar: int = int(floor(belt_beat_pos / float(BEATS_PER_BAR)))
	_current_chord = CHORD_PROGRESSION[posmod(bar, CHORD_PROGRESSION.size())]
	if _bgm_player.stream == null:
		return
	var rate: float = current_bpm / bgm_source_bpm
	if _is_muted or rate < bgm_min_playback_rate:
		pause_bgm()
		return

	_bgm_player.pitch_scale = rate
	if _bgm_pitch_shift != null:
		_bgm_pitch_shift.pitch_scale = 1.0 / rate
	# Godot のピッチシフトは pitch_scale ≒ 1.0 で処理をバイパスし、その間は遅延も生じない
	var is_bypassed: bool = _bgm_pitch_shift == null or is_equal_approx(_bgm_pitch_shift.pitch_scale, 1.0)
	var latency_sec: float = _bgm_output_latency_sec + (0.0 if is_bypassed else _bgm_pitch_shift_latency_sec)
	var bypass_changed: bool = is_bypassed != _was_pitch_shift_bypassed
	_was_pitch_shift_bypassed = is_bypassed

	# 耳に届くまでの遅延ぶん先の位置を鳴らし、拍とひよこの到着を揃える
	var loop_sec: float = _bgm_loop_sec()
	var target_sec: float = fposmod(_beats_to_sec(belt_beat_pos) + latency_sec * rate, loop_sec)
	# 一時停止中もベルトは進むため再開時は必ず、遅延量が切り替わったときも位置を合わせ直す
	if not _bgm_player.playing or _bgm_player.stream_paused or bypass_changed:
		_bgm_player.stream_paused = false
		_bgm_player.play(target_sec)
		return
	var played_sec: float = _bgm_player.get_playback_position() + AudioServer.get_time_since_last_mix() * rate
	var drift: float = wrapf(target_sec - played_sec, -loop_sec * 0.5, loop_sec * 0.5)
	if absf(drift) > bgm_resync_tolerance_sec:
		_bgm_player.seek(target_sec)


func set_fever(fever: bool) -> void:
	## フィーバーレイヤーの音量を切り替える（ベースは鳴らしっぱなし）
	if _bgm_sync_stream != null:
		_bgm_sync_stream.set_sync_stream_volume(BGM_FEVER_LAYER_INDEX, bgm_fever_layer_volume_db if fever else SILENT_DB)


func pause_bgm() -> void:
	_bgm_player.stream_paused = true


func stop_bgm() -> void:
	_bgm_player.stop()
	_bgm_player.stream_paused = false


func play_sort_chirp(sex: ChickProfile.Sex, combo: int) -> void:
	## 正解時のひよこ鳴き声：現在のコード進行に合う音階で鳴り、連続コンボで音階を駆け上がる
	var is_male: bool = sex == ChickProfile.Sex.MALE
	var scale_notes: Array = (MALE_CHIRP_SCALE if is_male else FEMALE_CHIRP_SCALE)[_current_chord]
	var semi: int = int(scale_notes[(maxi(combo, 1) - 1) % scale_notes.size()])
	var chirp: AudioStreamWAV = _bank.male_chirp_c5 if is_male else _bank.female_chirp_e5
	_play_stream(chirp, CHIRP_VOLUME_DB, _semitone_to_pitch(semi))


func play_wrong_sort() -> void:
	_play_stream(_bank.miss_wrong, WRONG_SORT_VOLUME_DB)


func play_drop_miss() -> void:
	_play_stream(_bank.miss_drop, DROP_MISS_VOLUME_DB)


func play_fever_start() -> void:
	_play_stream(_bank.fever_fanfare, FEVER_START_VOLUME_DB)


func _setup_bgm() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	_bgm_player.volume_db = bgm_volume_db
	_bgm_player.stream = _build_bgm_stream()
	add_child(_bgm_player)
	_bgm_output_latency_sec = AudioServer.get_output_latency() + bgm_timing_offset_sec

	# BGM バスのピッチシフトで、再生速度変更による音程変化を打ち消す（バスが無い単体実行時は補正なし）
	var bus_idx: int = AudioServer.get_bus_index(BGM_BUS)
	if bus_idx < 0:
		return
	_bgm_player.bus = BGM_BUS
	for i: int in range(AudioServer.get_bus_effect_count(bus_idx)):
		var effect: AudioEffect = AudioServer.get_bus_effect(bus_idx, i)
		if effect is AudioEffectPitchShift:
			_bgm_pitch_shift = effect as AudioEffectPitchShift
			_bgm_pitch_shift_latency_sec = _pitch_shift_latency_sec(_bgm_pitch_shift)


func _build_bgm_stream() -> AudioStream:
	## ベースとフィーバーレイヤーをサンプル単位で同期再生する 1 本のストリームにまとめる（レイヤーは無音で開始）
	if bgm_stream == null or bgm_fever_layer_stream == null:
		return bgm_stream
	_bgm_sync_stream = AudioStreamSynchronized.new()
	_bgm_sync_stream.stream_count = 2
	_bgm_sync_stream.set_sync_stream(BGM_BASE_INDEX, bgm_stream)
	_bgm_sync_stream.set_sync_stream(BGM_FEVER_LAYER_INDEX, bgm_fever_layer_stream)
	_bgm_sync_stream.set_sync_stream_volume(BGM_FEVER_LAYER_INDEX, SILENT_DB)
	return _bgm_sync_stream


func _pitch_shift_latency_sec(effect: AudioEffectPitchShift) -> float:
	## ピッチシフト（STFT）の入力バッファ遅延 = FFT長 - ホップ長（FFT長 / oversampling）
	var fft_frames: float = float(256 << effect.fft_size)
	return fft_frames * (1.0 - 1.0 / float(effect.oversampling)) / AudioServer.get_mix_rate()


func _bgm_loop_sec() -> float:
	return _beats_to_sec(float(CHORD_PROGRESSION.size() * BEATS_PER_BAR))


func _beats_to_sec(beats: float) -> float:
	return beats * 60.0 / bgm_source_bpm


func _play_stream(stream: AudioStreamWAV, volume_db: float, pitch_scale: float = 1.0) -> void:
	if _is_muted or stream == null or _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()


func _semitone_to_pitch(semitones: int) -> float:
	return pow(2.0, float(semitones) / 12.0)
