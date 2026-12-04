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


## 플레이어 발소리(낮은 쿵 + 바닥 긁는 잡음).
static func footstep() -> AudioStreamWAV:
	return _stream(&"footstep")


## 착지할 때의 묵직한 발소리.
static func land() -> AudioStreamWAV:
	return _stream(&"land")


## 무기를 헛휘두를 때의 바람 소리.
static func whoosh() -> AudioStreamWAV:
	return _stream(&"whoosh")


## 숨이 찰 때의 들숨·날숨 한 번.
static func breath() -> AudioStreamWAV:
	return _stream(&"breath")


## 체력이 낮을 때의 심장 박동(쿵-쿵) 한 번.
static func heartbeat() -> AudioStreamWAV:
	return _stream(&"heartbeat")


static func _stream(key: StringName) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = _build(key)
	return _cache[key]


static func _build(key: StringName) -> AudioStreamWAV:
	match key:
		&"footstep":
			return _thump(0.13, 95.0, 45.0, 0.45, 900.0, 0.8, [0.0])
		&"land":
			return _thump(0.24, 80.0, 34.0, 0.5, 700.0, 1.0, [0.0])
		&"heartbeat":
			return _thump(0.5, 62.0, 40.0, 0.0, 400.0, 0.9, [0.0, 0.26])
		&"whoosh":
			return _air(0.3, 500.0, 2600.0, 0.6, [0.5], 0.22)
		&"breath":
			return _air(1.0, 900.0, 1500.0, 0.4, [0.24, 0.7], 0.16)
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
	return _wav(bytes)


## 사인파 쿵 소리에 저역 잡음을 섞는다. hits는 타격이 시작되는 시점(0~1)들이다.
static func _thump(
	duration: float, freq_from: float, freq_to: float, noise_mix: float, noise_cutoff: float,
	volume: float, hits: Array[float]
) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(duration + freq_from)
	var count: int = int(duration * MIX_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var alpha: float = 1.0 - exp(-TAU * noise_cutoff / MIX_RATE)
	# 타격 하나가 사그라드는 데 걸리는 시간(전체 길이 대비).
	var hit_length: float = 1.0 / hits.size()

	var phase: float = 0.0
	var low: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / count
		var envelope: float = 0.0
		var local: float = 0.0
		for start: float in hits:
			if t >= start:
				local = clampf((t - start) / hit_length, 0.0, 1.0)
				envelope = minf(local * 40.0, 1.0) * pow(1.0 - local, 3.0)
		phase += lerpf(freq_from, freq_to, local) / MIX_RATE
		low += alpha * (rng.randf_range(-1.0, 1.0) - low)
		var sample: float = lerpf(sin(phase * TAU), low * 2.5, noise_mix)
		bytes.encode_s16(i * 2, int(clampf(sample * envelope * volume, -1.0, 1.0) * 32767.0))
	return _wav(bytes)


## 대역을 거른 잡음으로 만드는 바람·숨소리. peaks는 소리가 부푸는 중심 시점(0~1)들이다.
static func _air(
	duration: float, cutoff_from: float, cutoff_to: float, volume: float, peaks: Array[float],
	peak_width: float
) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(duration + cutoff_from)
	var count: int = int(duration * MIX_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)

	var low: float = 0.0
	var rumble: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / count
		var envelope: float = 0.0
		for peak: float in peaks:
			var d: float = (t - peak) / peak_width
			envelope = maxf(envelope, exp(-d * d))
		# 소리가 클수록 밝아지도록 차단 주파수를 포락선에 맞춘다.
		var cutoff: float = lerpf(cutoff_from, cutoff_to, envelope)
		var white: float = rng.randf_range(-1.0, 1.0)
		low += (1.0 - exp(-TAU * cutoff / MIX_RATE)) * (white - low)
		rumble += 0.03 * (low - rumble)
		var sample: float = (low - rumble) * 3.0
		# 양 끝이 툭 끊기지 않게 살짝 눌러 준다.
		var edge: float = minf(minf(t, 1.0 - t) * 20.0, 1.0)
		bytes.encode_s16(i * 2, int(clampf(sample * envelope * edge * volume, -1.0, 1.0) * 32767.0))
	return _wav(bytes)


static func _wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
