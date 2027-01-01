class_name Floating
extends Node3D
## 물에 뜬 물건. 제자리에서 천천히 오르내리고 기운다.

@export var bob_height: float = 0.025
@export var sway_degrees: float = 1.6
@export var drift: float = 0.08
@export var speed: float = 0.7

var _time: float = 0.0

@onready var _home: Transform3D = transform


func _ready() -> void:
	_time = position.x * 1.7 + position.z * 0.9


func _process(delta: float) -> void:
	_time += delta * speed
	var tilt: float = deg_to_rad(sway_degrees)
	transform = Transform3D(_home.basis * Basis.from_euler(Vector3(
			sin(_time) * tilt, sin(_time * 0.31) * tilt * 2.0, cos(_time * 0.83) * tilt)),
			_home.origin + Vector3(sin(_time * 0.37) * drift, sin(_time * 1.1) * bob_height, cos(_time * 0.29) * drift))
