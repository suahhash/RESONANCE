class_name WaterRings
extends Node
## 물 위를 걸을 때마다 발밑에 둥근 물결을 남긴다.

const SLOTS: int = 8

@export var animator: CharacterAnimator
@export var water: Array[ShaderMaterial] = []
## 이 높이(m)보다 위에 서 있으면 물결이 생기지 않는다.
@export var surface_height: float = 0.3

var _clock: float = 0.0
var _steps: PackedVector4Array = []
var _next: int = 0
var _left: bool = false


func _ready() -> void:
	_steps.resize(SLOTS)
	_send()
	if animator != null:
		animator.foot_struck.connect(_on_foot_struck)


func _process(delta: float) -> void:
	_clock += delta
	for material: ShaderMaterial in water:
		material.set_shader_parameter(&"clock", _clock)


func _on_foot_struck(strength: float) -> void:
	var at: Vector3 = animator.global_position
	if at.y > surface_height:
		return
	_left = not _left
	at += animator.global_basis.x * (0.1 if _left else -0.1) - animator.global_basis.z * 0.2
	_steps[_next] = Vector4(at.x, at.z, _clock, 0.45 + 0.55 * strength)
	_next = (_next + 1) % SLOTS
	_send()


func _send() -> void:
	for material: ShaderMaterial in water:
		material.set_shader_parameter(&"steps", _steps)
