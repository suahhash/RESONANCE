class_name ToneSynth
extends RefCounted
## 문이 열릴 때의 낮은 울림을 수식으로 합성한다. 외부 음원을 쓰지 않는다.

const MIX_RATE: int = 22050

# 같은 소리는 한 번만 만든다. 재시작할 때 멈칫하지 않게 한다.
static var _cache: Dictionary[String, AudioStreamWAV] = {}


## 천천히 피어올랐다 사라지는 낮은 소리.
static func soft_tone(hz: float, seconds: float) -> AudioStreamWAV:
	return _render(hz, seconds, 0.18, [
		[1.0, 0.42, 2.0], [1.5, 0.16, 2.4], [2.0, 0.1, 3.0]])


static func _render(
		hz: float, seconds: float, attack: float, partials: Array[Array]) -> AudioStreamWAV:
	var key: String = "%s/%s/%s" % [hz, seconds, attack]
	if _cache.has(key):
		return _cache[key]
	var count: int = int(seconds * MIX_RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / MIX_RATE
		var sample: float = 0.0
		for partial: Array in partials:
			sample += sin(TAU * hz * partial[0] * t) * partial[1] * exp(-t * partial[2])
		# 시작은 부드럽게, 끝은 길게 줄여 소리가 끊긴 느낌이 나지 않게 한다.
		sample *= minf(t / attack, 1.0) * minf((seconds - t) / (seconds * 0.4), 1.0)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	_cache[key] = stream
	return stream
