class_name PlayerController
extends CharacterBody3D
## 카메라 방향을 기준으로 움직이는 3인칭 캐릭터.
## 수치는 모두 인스펙터에서 조정할 수 있다.

## 추락 후 시작 지점으로 돌아왔을 때 발생한다.
signal respawned

@export var camera_rig: CameraRig

@export_group("Movement")
## 최고 이동 속도(m/s). 공명 파동(약 6.7m/s)보다 느려야 파동을 앞지르지 않는다.
@export_range(0.5, 10.0, 0.1) var walk_speed: float = 4.0
## 가속도(m/s²).
@export_range(1.0, 60.0, 0.5) var acceleration: float = 14.0
## 입력을 놓았을 때의 감속도(m/s²).
@export_range(1.0, 60.0, 0.5) var deceleration: float = 18.0
## 이동 방향으로 몸을 돌리는 빠르기.
@export_range(1.0, 30.0, 0.5) var turn_speed: float = 10.0

@export_group("Recovery")
## 이 높이보다 아래로 떨어지면 시작 지점으로 돌아간다.
@export var fall_limit_y: float = -8.0

var _spawn_transform: Transform3D

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	_spawn_transform = global_transform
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
	var yaw: float = camera_rig.get_yaw() if camera_rig != null else 0.0
	var direction: Vector3 = Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)

	var rate: float = deceleration if direction.is_zero_approx() else acceleration
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * walk_speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not direction.is_zero_approx():
		var facing: float = atan2(-direction.x, -direction.z)
		_visual.rotation.y = lerp_angle(
				_visual.rotation.y, facing, 1.0 - exp(-turn_speed * delta))

	move_and_slide()


func respawn() -> void:
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	# 순간 이동이 보간되어 화면을 가로지르는 것을 막는다.
	reset_physics_interpolation()
	if camera_rig != null:
		camera_rig.snap_to_target()
	respawned.emit()
