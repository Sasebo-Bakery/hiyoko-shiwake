class_name SynthSoundBank
extends RefCounted
## プロトタイプ用のkawaiiシンセ音・ひよこ鳴き声WAVをプロシージャル生成するバンク
## 後から外部WAV/OGGへ差し替えやすいよう、AudioStreamWAV として提供する

const MIX_RATE: int = 22050

var kick: AudioStreamWAV
var snare: AudioStreamWAV
var hihat: AudioStreamWAV
var bass_c2: AudioStreamWAV
var bell_c5: AudioStreamWAV
var sparkle_c6: AudioStreamWAV
var male_chirp_c5: AudioStreamWAV
var female_chirp_e5: AudioStreamWAV
var miss_wrong: AudioStreamWAV
var miss_drop: AudioStreamWAV
var empty_tap: AudioStreamWAV
var fever_fanfare: AudioStreamWAV
var idle_tick: AudioStreamWAV


func _init() -> void:
	kick = _build_kick()
	snare = _build_snare()
	hihat = _build_hihat()
	bass_c2 = _build_bass_c2()
	bell_c5 = _build_bell_note(523.25, 0.16)
	sparkle_c6 = _build_bell_note(1046.50, 0.12)
	male_chirp_c5 = _build_male_chirp()
	female_chirp_e5 = _build_female_chirp()
	miss_wrong = _build_miss_wrong()
	miss_drop = _build_miss_drop()
	empty_tap = _build_empty_tap()
	fever_fanfare = _build_fever_fanfare()
	idle_tick = _build_idle_tick()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var byte_data := PackedByteArray()
	byte_data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var clamped: float = clampf(samples[i], -0.98, 0.98)
		var pcm: int = int(roundf(clamped * 32767.0))
		byte_data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = byte_data
	return wav


func _build_kick() -> AudioStreamWAV:
	var duration: float = 0.11
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var env: float = exp(-t * 28.0)
		var attack: float = minf(1.0, t / 0.002)
		var freq: float = 52.0 + 115.0 * exp(-t * 42.0)
		phase += TAU * freq / float(MIX_RATE)
		var click: float = sin(TAU * 900.0 * t) * exp(-t * 180.0) * 0.28
		samples[i] = (sin(phase) * 0.85 + click) * env * attack * 0.72
	return _make_wav(samples)


func _build_snare() -> AudioStreamWAV:
	var duration: float = 0.09
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201
	var prev_noise: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var attack: float = minf(1.0, t / 0.002)
		var env_noise: float = exp(-t * 36.0)
		var env_body: float = exp(-t * 48.0)
		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		# 簡易ハイパス寄りで軽快なポップスネアにする
		var bright_noise: float = raw_noise - prev_noise * 0.65
		prev_noise = raw_noise
		var body: float = sin(TAU * 230.0 * t) * env_body * 0.35
		samples[i] = (bright_noise * env_noise * 0.42 + body) * attack * 0.62
	return _make_wav(samples)


func _build_hihat() -> AudioStreamWAV:
	var duration: float = 0.038
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9182
	var prev: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var env: float = exp(-t * 95.0)
		var raw: float = rng.randf_range(-1.0, 1.0)
		var hp: float = raw - prev * 0.82
		prev = raw
		samples[i] = hp * env * 0.28
	return _make_wav(samples)


func _build_bass_c2() -> AudioStreamWAV:
	# C3 (130.81Hz) ベースで小型スピーカーでも聴こえやすい丸いポップベース
	var duration: float = 0.14
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var base_freq: float = 130.81
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var attack: float = minf(1.0, t / 0.004)
		var env: float = exp(-t * 16.0)
		var s1: float = sin(TAU * base_freq * t)
		var s2: float = sin(TAU * base_freq * 2.0 * t) * 0.35
		var s3: float = sin(TAU * base_freq * 3.0 * t) * 0.12
		samples[i] = (s1 + s2 + s3) * attack * env * 0.42
	return _make_wav(samples)


func _build_bell_note(freq: float, duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var attack: float = minf(1.0, t / 0.003)
		var env: float = exp(-t * 18.0)
		var env_hi: float = exp(-t * 35.0)
		var fundamental: float = sin(TAU * freq * t)
		var harmonic2: float = sin(TAU * freq * 2.0 * t) * 0.32 * env_hi
		var harmonic3: float = sin(TAU * freq * 3.0 * t) * 0.12 * env_hi
		samples[i] = (fundamental + harmonic2 + harmonic3) * attack * env * 0.36
	return _make_wav(samples)


func _build_male_chirp() -> AudioStreamWAV:
	# オス：「ピッピ！」と元気よく跳ねる明るい2段鳴き声（アタック強め・残響短め）
	var duration: float = 0.125
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var base_freq: float = 523.25 # C5
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var norm: float = t / duration
		# キュッと上がってキレよく締まるピッチカーブ
		var pitch_mult: float = 1.0
		var env: float = 0.0
		if norm < 0.38:
			var sub: float = norm / 0.38
			pitch_mult = lerpf(0.92, 1.32, sub)
			env = minf(1.0, sub / 0.08) * (1.0 - sub * 0.45)
		elif norm < 0.46:
			pitch_mult = 1.1
			env = 0.12
		else:
			var sub: float = (norm - 0.46) / 0.54
			pitch_mult = lerpf(1.02, 1.48, pow(sub, 0.7))
			env = minf(1.0, sub / 0.06) * exp(-sub * 3.4)
		var freq: float = base_freq * pitch_mult * 1.5
		phase += TAU * freq / float(MIX_RATE)
		var wave: float = sin(phase) * 0.74 + sin(phase * 2.0) * 0.22 + sin(phase * 3.0) * 0.08
		samples[i] = wave * env * 0.62
	return _make_wav(samples)


func _build_female_chirp() -> AudioStreamWAV:
	# メス：「ピヨ♪」とかわいく甘く上がる澄んだ高音鳴き声（アタック強め・残響短め）
	var duration: float = 0.115
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var base_freq: float = 659.25 # E5
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var norm: float = t / duration
		var attack: float = minf(1.0, norm / 0.04)
		var env: float = attack * exp(-norm * 3.6)
		# かわいくクルッと上がるスラー
		var pitch_mult: float = 0.96 + 0.42 * sin(norm * PI * 0.85)
		var freq: float = base_freq * pitch_mult * 1.45
		phase += TAU * freq / float(MIX_RATE)
		var wave: float = sin(phase) * 0.82 + sin(phase * 2.0) * 0.16
		samples[i] = wave * env * 0.58
	return _make_wav(samples)


func _build_miss_wrong() -> AudioStreamWAV:
	# コミカルで不快すぎない「ぶっぶー／ぽよっ」音
	var duration: float = 0.17
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var norm: float = t / duration
		var env: float = minf(1.0, t / 0.005) * exp(-norm * 3.2)
		var freq: float = lerpf(240.0, 145.0, norm) + sin(t * 75.0) * 14.0
		phase += TAU * freq / float(MIX_RATE)
		var sq: float = clampf(sin(phase) * 1.8, -1.0, 1.0)
		samples[i] = (sq * 0.45 + sin(phase * 0.5) * 0.35) * env * 0.50
	return _make_wav(samples)


func _build_miss_drop() -> AudioStreamWAV:
	# 流し落とし時の「ぴゅ〜ん…」下降音
	var duration: float = 0.22
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var norm: float = t / duration
		var env: float = minf(1.0, t / 0.005) * (1.0 - norm)
		var freq: float = lerpf(620.0, 190.0, pow(norm, 0.8))
		phase += TAU * freq / float(MIX_RATE)
		samples[i] = sin(phase) * env * 0.46
	return _make_wav(samples)


func _build_empty_tap() -> AudioStreamWAV:
	# 判定枠が空のときに押した際の控えめな「ぽっ」音（ノーリアクション防止）
	var duration: float = 0.045
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var env: float = minf(1.0, t / 0.002) * exp(-t * 75.0)
		samples[i] = sin(TAU * 360.0 * t) * env * 0.25
	return _make_wav(samples)


func _build_fever_fanfare() -> AudioStreamWAV:
	# フィーバー突入時の短いキラキラ4音アルペジオ
	var duration: float = 0.28
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50]
	var note_len: float = duration / float(notes.size())
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var idx: int = mini(int(t / note_len), notes.size() - 1)
		var local_t: float = t - float(idx) * note_len
		var freq: float = notes[idx]
		var env: float = minf(1.0, local_t / 0.003) * exp(-local_t * 16.0)
		var wave: float = sin(TAU * freq * local_t) * 0.7 + sin(TAU * freq * 2.0 * local_t) * 0.3
		samples[i] = wave * env * 0.55
	return _make_wav(samples)


func _build_idle_tick() -> AudioStreamWAV:
	# コンベアー停止中の控えめな工場カチッ音
	var duration: float = 0.03
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var env: float = exp(-t * 120.0)
		samples[i] = sin(TAU * 780.0 * t) * env * 0.14
	return _make_wav(samples)
