class_name Rain
extends Node3D
## 카메라를 따라다니는 비. 퍼즐을 풀 때마다 잦아들다가 마지막에 그친다.

## 퍼즐을 푸는 순서대로 넣는다.
@export var restorers: Array[WorldRestorer] = []
## 처음, 첫 복원 뒤, 둘째 복원 뒤의 비의 세기(0~1).
@export var stages: Array[float] = [1.0, 0.35, 0.0]
## 비의 세기가 바뀌는 데 걸리는 시간(초).
@export_range(0.1, 30.0, 0.1) var change_time: float = 7.0
## 비에 젖는 재질. 물은 rain, 겉면은 wetness 값을 쓴다.
@export var water: Array[ShaderMaterial] = []
@export var surfaces: Array[ShaderMaterial] = []

@export_group("Sound")
@export_range(-60.0, 6.0, 0.5) var full_volume_db: float = -12.0

var intensity: float = 1.0

var _stage: int = 0
var _tween: Tween

@onready var _drops: GPUParticles3D = $Drops
@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	for restorer: WorldRestorer in restorers:
		if restorer != null:
			restorer.restoration_started.connect(_on_restoration_started)
	if _sound.stream is AudioStreamOggVorbis:
		var loop: AudioStreamOggVorbis = _sound.stream.duplicate() as AudioStreamOggVorbis
		loop.loop = true
		_sound.stream = loop
	_set_intensity(stages[0] if not stages.is_empty() else 1.0)
	_sound.play()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		# 바라보는 쪽에 더 많이 내리게 한다.
		var ahead: Vector3 = -camera.global_basis.z
		ahead.y = 0.0
		_drops.global_position = camera.global_position + ahead.normalized() * 5.0 + Vector3.UP * 7.0


func _on_restoration_started(_origin: Vector3, _speed: float) -> void:
	_stage = mini(_stage + 1, stages.size() - 1)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_intensity, intensity, stages[_stage], change_time)


func _set_intensity(value: float) -> void:
	intensity = value
	_drops.amount_ratio = value
	_drops.emitting = value > 0.01
	_sound.volume_db = full_volume_db + linear_to_db(maxf(value, 0.0001))
	for material: ShaderMaterial in water:
		material.set_shader_parameter(&"rain", value)
	for material: ShaderMaterial in surfaces:
		material.set_shader_parameter(&"wetness", lerpf(0.35, 1.0, value))
