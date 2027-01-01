class_name PlayerController
extends CharacterBody3D
## 카메라 방향을 기준으로 움직이는 3인칭 캐릭터.
## 수치는 모두 인스펙터에서 조정할 수 있다.

## 추락 후 마지막 안전 지점으로 돌아왔을 때 발생한다.
signal respawned

const MOVE_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right"]

@export var camera_rig: CameraRig
## 끄면 이 장면에서는 공명할 수 없다.
@export var can_resonate: bool = true

@export_group("Movement")
## 최고 이동 속도(m/s). 공명 파동(약 6.7m/s)보다 느려야 파동을 앞지르지 않는다.
@export_range(0.5, 10.0, 0.1) var walk_speed: float = 4.0
## 가속도(m/s²).
@export_range(1.0, 60.0, 0.5) var acceleration: float = 14.0
## 입력을 놓았을 때의 감속도(m/s²).
@export_range(1.0, 60.0, 0.5) var deceleration: float = 18.0
## 이동 방향으로 몸을 돌리는 빠르기.
@export_range(1.0, 30.0, 0.5) var turn_speed: float = 10.0

@export_group("Dash")
## 대시 중 속도 배율. 1.2면 평소보다 20% 빠르다.
@export_range(1.0, 3.0, 0.05) var dash_multiplier: float = 1.2
## 같은 방향을 이 시간(초) 안에 두 번 누르면 대시한다.
@export_range(0.1, 0.6, 0.01) var double_tap_time: float = 0.3

@export_group("Recovery")
## 이 높이보다 아래로 떨어지면 마지막 안전 지점으로 돌아간다.
@export var fall_limit_y: float = -8.0

## 대시 중인지 여부. 이동 키를 모두 놓으면 끝난다.
var is_dashing: bool = false
## 연출 중에는 꺼서 입력을 받지 않는다.
var input_enabled: bool = true

var _spawn_transform: Transform3D
var _last_tap_action: StringName = &""
var _since_last_tap: float = INF
var _skins: Array[ShaderMaterial] = []
var _solidity: float = 1.0
var _fade_tween: Tween

@onready var _visual: Node3D = $Visual
@onready var _listening: Listening = $Listening


func _ready() -> void:
	_spawn_transform = global_transform
	($ResonanceEmitter as ResonanceEmitter).is_enabled = can_resonate
	_listening.is_enabled = can_resonate
	if camera_rig == null:
		push_warning("PlayerController: camera_rig가 비어 있어 월드 방향 기준으로 이동합니다.")


func _physics_process(delta: float) -> void:
	if global_position.y < fall_limit_y:
		respawn()
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	# get_vector는 대각선 입력의 길이도 1로 제한한다.
	var input: Vector2 = Input.get_vector(
			&"move_left", &"move_right", &"move_forward", &"move_back")
	if not input_enabled:
		input = Vector2.ZERO
	var yaw: float = camera_rig.get_yaw() if camera_rig != null else 0.0
	var direction: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)

	_update_dash(input, delta)
	if camera_rig != null:
		camera_rig.wide_view = is_dashing
		camera_rig.narrow_view = _listening.amount
	var speed: float = walk_speed * (dash_multiplier if is_dashing else 1.0)
	speed *= lerpf(1.0, _listening.move_ratio, _listening.amount)

	var rate: float = deceleration if direction.is_zero_approx() else acceleration
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not direction.is_zero_approx():
		var facing: float = atan2(-direction.x, -direction.z)
		_visual.rotation.y = lerp_angle(
				_visual.rotation.y, facing, 1.0 - exp(-turn_speed * delta))

	move_and_slide()


## 연출에서 몸을 이쪽으로 돌린다. 0이면 월드의 -Z를 본다.
func face(yaw: float, seconds: float) -> void:
	var start: float = _visual.rotation.y
	var step: Callable = func(weight: float) -> void:
		_visual.rotation.y = lerp_angle(start, yaw, weight)
	# 물리 보간과 어긋나 떨리지 않도록 물리 시간에 맞춘다.
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(step, 0.0, 1.0, seconds)


## 추락했을 때 돌아올 지점을 바꾼다.
func set_respawn_point(point: Transform3D) -> void:
	_spawn_transform = point


## 카메라가 사물에 다가갈 때 화면을 가리지 않도록 모습을 지우거나 되돌린다.
## 반투명하게 만들면 옷 속과 머리카락 속이 비쳐 보이므로, 점점이 흩어지듯 사라지게 한다.
func set_faded(faded: bool, seconds: float) -> void:
	if _skins.is_empty():
		_prepare_skins()
	if _fade_tween != null:
		_fade_tween.kill()
	_visual.show()
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_solidity, _solidity, 0.0 if faded else 1.0, seconds)
	_fade_tween.tween_callback(_finish_fade.bind(faded))


func _finish_fade(faded: bool) -> void:
	_visual.visible = not faded


func _set_solidity(value: float) -> void:
	_solidity = value
	for skin: ShaderMaterial in _skins:
		skin.set_shader_parameter(&"solidity", value)


## 이 캐릭터만 사라지도록 재질을 따로 복사해 둔다.
func _prepare_skins() -> void:
	for node: Node in _visual.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var original: ShaderMaterial = mesh.mesh.surface_get_material(i) as ShaderMaterial
			if original == null:
				continue
			var skin: ShaderMaterial = original.duplicate() as ShaderMaterial
			mesh.set_surface_override_material(i, skin)
			_skins.append(skin)


func respawn() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	is_dashing = false
	# 순간 이동이 보간되어 화면을 가로지르는 것을 막는다.
	reset_physics_interpolation()
	if camera_rig != null:
		camera_rig.wide_view = false
		camera_rig.snap_to_target()
	respawned.emit()


func _update_dash(input: Vector2, delta: float) -> void:
	_since_last_tap += delta
	for action: StringName in MOVE_ACTIONS:
		if not Input.is_action_just_pressed(action):
			continue
		if action == _last_tap_action and _since_last_tap <= double_tap_time:
			is_dashing = true
		_last_tap_action = action
		_since_last_tap = 0.0
	# 귀를 기울이는 동안에는 달리지 않는다.
	if input.is_zero_approx() or _listening.is_listening():
		is_dashing = false
