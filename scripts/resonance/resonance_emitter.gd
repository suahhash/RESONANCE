class_name ResonanceEmitter
extends Node3D
## 공명을 발동하고, 퍼져 나가는 파동이 대상에 "도착하는 순간"을 계산한다.
## 도달 판정은 거리와 현재 반경의 비교뿐이라 셰이더나 소리에 의존하지 않는다.

## 파동이 시작될 때. 시각 효과와 안내 문구가 듣는다.
signal wave_started(wave_id: int)

@export_group("Wave")
## 파동이 닿는 최대 거리(m).
@export_range(1.0, 30.0, 0.5) var max_radius: float = 8.0
## 최대 거리까지 퍼지는 시간(초).
@export_range(0.1, 5.0, 0.1) var duration: float = 1.2
## 다음 공명까지 기다리는 시간(초). duration보다 짧게 잡으면 duration이 적용된다.
@export_range(0.1, 10.0, 0.1) var cooldown: float = 1.5

@export_group("Sound")
## 공명할 때 나는 소리.
@export var voice_stream: AudioStream

## 끄면 공명할 수 없다. 공명을 배우기 전의 장면에서 쓴다.
var is_enabled: bool = true

var _wave_id: int = 0
var _cooldown_left: float = 0.0
var _active: bool = false
var _elapsed: float = 0.0
var _origin: Vector3
var _reached: Dictionary[ResonanceTarget, bool] = {}

@onready var _voice: AudioStreamPlayer3D = $Voice


func _ready() -> void:
	_voice.stream = voice_stream
	_update_visual(0.0, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"resonance"):
		try_emit()


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if not _active:
		return

	_elapsed += delta
	var progress: float = minf(_elapsed / duration, 1.0)
	var radius: float = max_radius * progress
	_deliver(radius)
	# 멀어질수록 약해지다가 끝에서 완전히 사라진다.
	_update_visual(radius, 1.0 - progress * progress)
	if progress >= 1.0:
		_active = false


## 공명을 시도한다. 쿨다운 중이면 아무 일도 하지 않고 false를 돌려준다.
func try_emit() -> bool:
	if not is_enabled or _cooldown_left > 0.0 or _active:
		return false
	_wave_id += 1
	_cooldown_left = cooldown
	_active = true
	_elapsed = 0.0
	_origin = global_position
	_reached.clear()
	RenderingServer.global_shader_parameter_set(&"wave_origin", _origin)
	_voice.play()
	wave_started.emit(_wave_id)
	return true


func is_ready_to_emit() -> bool:
	return _cooldown_left <= 0.0 and not _active


func _deliver(radius: float) -> void:
	for node: Node in get_tree().get_nodes_in_group(ResonanceTarget.GROUP):
		var target: ResonanceTarget = node as ResonanceTarget
		if target == null or _reached.has(target):
			continue
		if _origin.distance_to(target.get_resonance_point()) <= radius:
			_reached[target] = true
			target.receive_wave(_wave_id, _origin)


func _update_visual(radius: float, strength: float) -> void:
	RenderingServer.global_shader_parameter_set(&"wave_radius", radius)
	RenderingServer.global_shader_parameter_set(&"wave_strength", strength)
