class_name PlaceholderSounds
extends RefCounted
## 플레이스홀더 소리를 코드로 합성한다. M8에서 실제 음원으로 바꾼다.

const MIX_RATE: int = 22050

static var _cache: Dictionary[StringName, AudioStreamWAV] = {}


static func groan() -> AudioStreamWAV:
	return _stream(&"groan")


static func alert() -> AudioStreamWAV:
	return _stream(&"alert")


static func swipe() -> AudioStreamWAV:
	return _stream(&"swipe")


static func hit() -> AudioStreamWAV:
	return _stream(&"hit")


static func step() -> AudioStreamWAV:
	return _stream(&"step")


static func bang() -> AudioStreamWAV:
	return _stream(&"bang")


static func _stream(key: StringName) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = _build(key)
	return _cache[key]


static func _build(key: StringName) -> AudioStreamWAV:
	match key:
		&"groan":
			return _tone(1.2, 85.0, 70.0, 0.35, 0.5)
		&"alert":
			return _tone(0.8, 130.0, 260.0, 0.5, 0.7)
		&"swipe":
			return _tone(0.25, 200.0, 90.0, 0.8, 0.6)
		&"hit":
			return _tone(0.15, 110.0, 50.0, 0.9, 0.9)
		&"bang":
			return _tone(0.3, 160.0, 40.0, 0.95, 1.0)
		_:
			return _tone(0.08, 70.0, 50.0, 0.9, 0.4)


## 톱니파와 잡음을 섞은 짧은 소리. 주파수는 시작값에서 끝값으로 미끄러진다.
static func _tone(
	duration: float, freq_from: float, freq_to: float, noise_mix: float, volume: float
) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(duration + freq_from)
	var count: int = int(duration * MIX_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)

	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / count
		phase += lerpf(freq_from, freq_to, t) / MIX_RATE
		var saw: float = fposmod(phase, 1.0) * 2.0 - 1.0
		var sample: float = lerpf(saw, rng.randf_range(-1.0, 1.0), noise_mix)
		var envelope: float = sin(t * PI)
		bytes.encode_s16(i * 2, int(clampf(sample * envelope * volume, -1.0, 1.0) * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
