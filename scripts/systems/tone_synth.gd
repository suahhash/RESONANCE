class_name ToneSynth
extends RefCounted
## 개발용 임시음을 수식으로 합성한다. 외부 음원을 쓰지 않아 권리 문제가 없다.
## 정식 음원이 생기면 각 노드의 voice_stream에 넣으면 이 소리를 대신한다.

const MIX_RATE: int = 22050


## 금속을 두드린 듯한 맑은 소리.
static func bell(hz: float, seconds: float) -> AudioStreamWAV:
	# [배음 비율, 크기, 감쇠 속도]
	return _render(hz, seconds, 0.004, [
		[1.0, 0.5, 1.6], [2.0, 0.22, 2.4], [2.76, 0.16, 3.6], [5.4, 0.07, 6.0]])


## 천천히 피어올랐다 사라지는 낮은 소리.
static func soft_tone(hz: float, seconds: float) -> AudioStreamWAV:
	return _render(hz, seconds, 0.18, [
		[1.0, 0.42, 2.0], [1.5, 0.16, 2.4], [2.0, 0.1, 3.0]])


static func _render(
		hz: float, seconds: float, attack: float, partials: Array[Array]) -> AudioStreamWAV:
	var count: int = int(seconds * MIX_RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / MIX_RATE
		var sample: float = 0.0
		for partial: Array in partials:
			sample += sin(TAU * hz * partial[0] * t) * partial[1] * exp(-t * partial[2])
		# 시작과 끝을 부드럽게 해서 "틱" 잡음을 막는다.
		sample *= minf(t / attack, 1.0) * minf((seconds - t) / 0.1, 1.0)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream
