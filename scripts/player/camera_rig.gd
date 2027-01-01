class_name CameraRig
extends Node3D
## 대상을 부드럽게 따라가며 마우스로 회전하는 3인칭 카메라.
## 좌우 회전은 이 노드, 상하 회전과 벽 충돌은 SpringArm3D가 맡는다.

@export var target: Node3D

@export_group("Look")
## 마우스 1픽셀당 회전 각도(도).
@export_range(0.01, 1.0, 0.01) var mouse_sensitivity: float = 0.12
@export var invert_y: bool = false
@export_range(-89.0, 0.0, 1.0) var min_pitch: float = -60.0
@export_range(0.0, 89.0, 1.0) var max_pitch: float = 35.0
## 시작할 때의 상하 각도(도). 음수면 내려다본다.
@export_range(-89.0, 89.0, 1.0) var start_pitch: float = -14.0

@export_group("Follow")
## 클수록 캐릭터에 빠르게 붙는다.
@export_range(1.0, 40.0, 0.5) var follow_speed: float = 12.0
## 캐릭터 발에서 바라보는 지점까지의 높이(m).
@export var focus_height: float = 1.4

@export_group("Dash View")
## 대시할 때 넓어지는 시야각(도). 어지러우면 0으로 끈다.
@export_range(0.0, 25.0, 0.5) var dash_fov_boost: float = 7.0
## 시야가 넓어지고 돌아오는 빠르기.
@export_range(1.0, 20.0, 0.5) var dash_fov_speed: float = 6.0

@export_group("Listening View")
## 귀를 기울일 때 좁아지는 시야각(도). 0이면 끈다.
@export_range(0.0, 25.0, 0.5) var listen_fov_cut: float = 6.0

## 귀를 기울인 정도(0~1)만큼 시야를 좁힌다. 캐릭터가 바꾼다.
var narrow_view: float = 0.0
## 켜져 있는 동안 시야를 넓힌다. 캐릭터가 대시 상태에 맞춰 바꾼다.
var wide_view: bool = false
## 연출 중에는 꺼서 마우스로 시점이 돌아가지 않게 한다.
var input_enabled: bool = true

# 플레이어가 설정 화면에서 고른 값. 위의 기본값에 곱하거나 더해진다.
var _user_sensitivity: float = 1.0
var _user_invert: bool = false
var _user_dash_view: bool = true

@onready var _spring_arm: SpringArm3D = $SpringArm3D
@onready var _camera: Camera3D = $SpringArm3D/Camera3D
@onready var _base_fov: float = _camera.fov


func _ready() -> void:
	add_to_group(GameSettings.GROUP)
	GameSettings.apply(get_tree())
	_spring_arm.rotation.x = deg_to_rad(clampf(start_pitch, min_pitch, max_pitch))
	if target == null:
		push_warning("CameraRig: target이 비어 있어 카메라가 따라가지 않습니다.")
	else:
		snap_to_target()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if input_enabled:
			apply_look((event as InputEventMouseMotion).screen_relative)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		# 연출이나 종료 화면에서는 커서를 가져가지 않는다.
		if input_enabled:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	var goal_fov: float = _base_fov
	if _user_dash_view:
		goal_fov += (dash_fov_boost if wide_view else 0.0) - listen_fov_cut * narrow_view
	_camera.fov = lerpf(_camera.fov, goal_fov, 1.0 - exp(-dash_fov_speed * delta))
	if not is_instance_valid(target):
		return
	# 물리 보간된 위치를 따라가야 고주사율 화면에서 떨리지 않는다.
	var goal: Vector3 = _focus_point(target.get_global_transform_interpolated().origin)
	global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))


## 설정이 바뀌면 GameSettings가 호출한다.
func apply_settings() -> void:
	_user_sensitivity = GameSettings.get_value("mouse_sensitivity")
	_user_invert = GameSettings.get_value("invert_y")
	_user_dash_view = GameSettings.get_value("dash_view")


## 마우스 이동량(픽셀)만큼 시점을 돌린다.
func apply_look(relative: Vector2) -> void:
	var degrees_per_pixel: float = mouse_sensitivity * _user_sensitivity
	rotation.y = wrapf(rotation.y - deg_to_rad(relative.x * degrees_per_pixel), -PI, PI)
	var vertical: float = relative.y if invert_y != _user_invert else -relative.y
	_spring_arm.rotation.x = clampf(
			_spring_arm.rotation.x + deg_to_rad(vertical * degrees_per_pixel),
			deg_to_rad(min_pitch), deg_to_rad(max_pitch))


func get_camera() -> Camera3D:
	return _camera


func get_yaw() -> float:
	return rotation.y


func get_pitch() -> float:
	return _spring_arm.rotation.x


## 보간 없이 즉시 대상 위치로 옮긴다.
func snap_to_target() -> void:
	if is_instance_valid(target):
		global_position = _focus_point(target.global_position)


func _focus_point(origin: Vector3) -> Vector3:
	return origin + Vector3.UP * focus_height
