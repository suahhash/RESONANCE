class_name PlaySession
extends RefCounted
## 한 번의 플레이에 걸린 시간을 잰다. 일시정지한 시간은 빼고 센다.

static var _seconds: float = 0.0
static var _resumed_at: int = -1


static func start() -> void:
	_seconds = 0.0
	_resumed_at = Time.get_ticks_msec()


static func hold() -> void:
	_seconds = get_seconds()
	_resumed_at = -1


static func resume() -> void:
	if _resumed_at < 0:
		_resumed_at = Time.get_ticks_msec()


static func get_seconds() -> float:
	if _resumed_at < 0:
		return _seconds
	return _seconds + (Time.get_ticks_msec() - _resumed_at) / 1000.0


static func get_text() -> String:
	var total: int = int(get_seconds())
	return "%d분 %02d초" % [floori(total / 60.0), total % 60]
