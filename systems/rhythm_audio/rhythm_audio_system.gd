class_name RhythmAudioSystem
extends Node
## コンベアーの拍進行に完全同期するシーケンサーBGM & 音階鳴き声プレイヤー
## 右長押しでコンベアーが加速すると、音程を保ったままBGMが自然に加速し、
## オス／メスの仕分け鳴き声がコード進行にハモるゴキゲンな演出を実現する。

const POOL_SIZE: int = 16
const STEPS_PER_BEAT: int = 4
const BAR_COUNT: int = 4
const TOTAL_STEPS: int = STEPS_PER_BEAT * 4 * BAR_COUNT # 64ステップ（4小節ループ）

# カワイイ王道ポップ進行: C -> G -> Am -> F (各1小節=16ステップ、半音オフセット)
const CHORD_ROOT_SEMITONES: Array[int] = [0, -5, -3, -7]
# コードごとのメロディ／アルペジオ音階（C5からの半音オフセット）
const CHORD_ARPEGGIO: Array[Array] = [
	[0, 4, 7, 12],  # C: C E G C6
	[-5, -1, 2, 7], # G: G B D G
	[-3, 0, 4, 9],  # Am: A C E A
	[-7, -3, 0, 5], # F: F A C F
]
# 鳴き声用の明るいペンタトニック音階（コードごとの半音オフセット）
const MALE_CHIRP_SCALE: Array[Array] = [
	[0, 2, 4, 7],   # C
	[-5, -1, 2, 4], # G
	[-3, 0, 4, 7],  # Am
	[-7, -3, 0, 2], # F
]
const FEMALE_CHIRP_SCALE: Array[Array] = [
	[0, 3, 5, 8],   # E5基準 -> E G A C
	[-2, 2, 3, 7],  # D F# G B
	[0, 3, 5, 8],   # E G A C
	[1, 5, 8, 10],  # F A C D
]

var _bank: SynthSoundBank
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _current_bar: int = 0
var _is_muted: bool = false
var _idle_tick_timer: float = 0.0


func _ready() -> void:
	_bank = SynthSoundBank.new()
	for i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "Voice_%d" % i
		add_child(p)
		_players.append(p)


func reset() -> void:
	_current_bar = 0
	_idle_tick_timer = 0.0


func set_muted(muted: bool) -> void:
	_is_muted = muted


func is_muted() -> bool:
	return _is_muted


func tick_idle(delta: float, is_playing_session: bool, belt_running: bool) -> void:
	## コンベアー停止中の無音を防ぎ、控えめなリズムガイド（環境音的カチッ）を鳴らす
	if not is_playing_session or belt_running or _is_muted:
		_idle_tick_timer = 0.0
		return
	_idle_tick_timer += delta
	if _idle_tick_timer >= 0.62:
		_idle_tick_timer -= 0.62
		_play_stream(_bank.idle_tick, -12.0, 1.0)


func trigger_step(global_step: int, heat_ratio: float, is_fever: bool) -> void:
	## コンベアーが1/4拍（16分音符）進むごとに呼ばれるシーケンサー
	if _is_muted or _bank == null:
		return

	var step: int = posmod(global_step, TOTAL_STEPS)
	var bar: int = step / 16
	var step_in_bar: int = step % 16
	var beat_in_bar: int = step_in_bar / 4
	var sub: int = step_in_bar % 4
	_current_bar = bar

	# 1. キック（4つ打ちベース、加速するほど少し元気よく）
	if sub == 0:
		var kick_db: float = lerpf(-5.5, -2.5, heat_ratio)
		_play_stream(_bank.kick, kick_db, 1.0)

	# 2. スネア（2拍目・4拍目）
	if sub == 0 and (beat_in_bar == 1 or beat_in_bar == 3):
		_play_stream(_bank.snare, lerpf(-6.5, -3.5, heat_ratio), 1.0)

	# 3. ハイハット（裏拍＋加速・フィーバー時は16分刻みでゴキゲンに）
	if sub == 2:
		_play_stream(_bank.hihat, lerpf(-9.0, -5.0, heat_ratio), 1.05)
	elif (heat_ratio > 0.45 or is_fever) and (sub == 1 or sub == 3):
		_play_stream(_bank.hihat, -11.5, 1.18)

	# 4. バウンシーベース（オクターブ跳ね）
	var root_semi: int = CHORD_ROOT_SEMITONES[bar]
	if sub == 0:
		_play_stream(_bank.bass_c2, -6.5, _semitone_to_pitch(root_semi))
	elif sub == 2:
		_play_stream(_bank.bass_c2, -8.5, _semitone_to_pitch(root_semi + 12))

	# 5. かわいいベルアルペジオ（コンベアー加速に伴い音数が増えて盛り上がる）
	var arp_notes: Array = CHORD_ARPEGGIO[bar]
	if sub == 0:
		var semi: int = int(arp_notes[beat_in_bar % arp_notes.size()])
		_play_stream(_bank.bell_c5, -9.5, _semitone_to_pitch(semi))
	elif (heat_ratio > 0.25 or is_fever) and sub == 2:
		var semi: int = int(arp_notes[(beat_in_bar + 2) % arp_notes.size()])
		_play_stream(_bank.bell_c5, -11.0, _semitone_to_pitch(semi))

	# 6. フィーバー専用キラキラトップシンセ
	if is_fever and (sub == 1 or sub == 3):
		var sparkle_semi: int = int(arp_notes[(step_in_bar / 2) % arp_notes.size()])
		_play_stream(_bank.sparkle_c6, -11.5, _semitone_to_pitch(sparkle_semi))


func play_sort_chirp(sex: ChickProfile.Sex, combo: int, is_on_beat: bool) -> void:
	## 正解時のひよこ鳴き声：現在のコード進行に合う音階で鳴り、連続コンボでゴキゲンに跳ねる
	if _is_muted or _bank == null:
		return

	var scale_idx: int = (maxi(combo, 1) - 1) % 4
	if sex == ChickProfile.Sex.MALE:
		var scale_notes: Array = MALE_CHIRP_SCALE[_current_bar]
		var semi: int = int(scale_notes[scale_idx])
		_play_stream(_bank.male_chirp_c5, -1.5, _semitone_to_pitch(semi))
	else:
		var scale_notes: Array = FEMALE_CHIRP_SCALE[_current_bar]
		var semi: int = int(scale_notes[scale_idx])
		_play_stream(_bank.female_chirp_e5, -1.5, _semitone_to_pitch(semi))

	if is_on_beat:
		# ジャスト拍成功時はキラキラベルを薄く重ねて気持ちよさを強調
		var arp_notes: Array = CHORD_ARPEGGIO[_current_bar]
		var sparkle_semi: int = int(arp_notes[scale_idx % arp_notes.size()])
		_play_stream(_bank.sparkle_c6, -7.5, _semitone_to_pitch(sparkle_semi))


func play_wrong_sort() -> void:
	if _is_muted or _bank == null:
		return
	_play_stream(_bank.miss_wrong, -2.5, 1.0)


func play_drop_miss() -> void:
	if _is_muted or _bank == null:
		return
	_play_stream(_bank.miss_drop, -3.5, 1.0)


func play_empty_tap() -> void:
	if _is_muted or _bank == null:
		return
	_play_stream(_bank.empty_tap, -6.0, 1.0)


func play_fever_start() -> void:
	if _is_muted or _bank == null:
		return
	_play_stream(_bank.fever_fanfare, -2.0, 1.0)


func _play_stream(stream: AudioStreamWAV, volume_db: float, pitch_scale: float) -> void:
	if stream == null or _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.4, 2.8)
	player.play()


func _semitone_to_pitch(semitones: int) -> float:
	return pow(2.0, float(semitones) / 12.0)
