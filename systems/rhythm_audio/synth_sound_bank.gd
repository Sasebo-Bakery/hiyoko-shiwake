class_name SynthSoundBank
extends RefCounted
## プロトタイプ用のkawaiiシンセ効果音（ミス音）WAVをプロシージャル生成するバンク
## 後から外部WAV/OGGへ差し替えやすいよう、AudioStreamWAV として提供する

const MIX_RATE: int = 22050

var miss_wrong: AudioStreamWAV
var miss_drop: AudioStreamWAV


func _init() -> void:
	miss_wrong = _build_miss_wrong()
	miss_drop = _build_miss_drop()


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

