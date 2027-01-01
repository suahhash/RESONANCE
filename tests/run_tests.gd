extends SceneTree
## 화면 없이 실행하는 자동 검증. 실행 방법은 README.md 참고.
## 실패가 하나라도 있으면 종료 코드 1을 반환한다.

const MAIN_SCENE: String = "res://scenes/levels/p0_test.tscn"
const MOVE_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right"]

var _passed: int = 0
var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _rig: CameraRig


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check("메인 씬 설정", ProjectSettings.get_setting("application/run/main_scene") == MAIN_SCENE)
	for action: StringName in MOVE_ACTIONS:
		_check("입력 정의: %s" % action,
				InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty())

	await _test_landing()
	await _test_directions()
	await _test_speed_and_stop()
	await _test_gate_blocks()
	await _test_ramp()
	await _test_fall_recovery()
	await _test_pitch_limits()
	await _test_camera_follow()
	await _test_camera_wall()

	print("\n결과: 통과 %d / 실패 %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_landing() -> void:
	await _reset()
	_check("바닥에 착지", _player.is_on_floor() and absf(_player.global_position.y) < 0.05)


func _test_directions() -> void:
	# 시점을 0도, 90도로 돌려도 W는 항상 화면 안쪽이어야 한다.
	for yaw: float in [0.0, PI / 2.0]:
		for action: StringName in MOVE_ACTIONS:
			await _reset(Vector3(0, 0.05, 11))
			_rig.rotation.y = yaw
			var local: Vector3 = {
				&"move_forward": Vector3.FORWARD, &"move_back": Vector3.BACK,
				&"move_left": Vector3.LEFT, &"move_right": Vector3.RIGHT}[action]
			var moved: Vector3 = await _move([action], 30)
			moved.y = 0.0
			_check("%s 방향 (시점 %d도)" % [action, roundi(rad_to_deg(yaw))],
					moved.length() > 0.5
					and moved.normalized().dot(local.rotated(Vector3.UP, yaw)) > 0.99)


func _test_speed_and_stop() -> void:
	await _reset()
	await _move([&"move_forward", &"move_right"], 60, false)
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	_check("대각선 속도도 %.1fm/s" % _player.walk_speed, absf(speed - _player.walk_speed) < 0.05)
	_release_all()
	await _frames(30)
	_check("입력을 놓으면 정지", _player.velocity.length() < 0.01)


func _test_gate_blocks() -> void:
	await _reset(Vector3(0, 0.05, -8))
	await _move([&"move_forward"], 180)
	_check("닫힌 통로를 통과할 수 없음",
			_player.global_position.z > -11.7 and _player.global_position.z < -11.0)


func _test_ramp() -> void:
	await _reset(Vector3(-10, 0.05, 8))
	await _move([&"move_forward"], 160)
	_check("경사로를 올라 단상 도달", absf(_player.global_position.y - 2.0) < 0.05)


func _test_fall_recovery() -> void:
	await _reset()
	var spawn: Vector3 = _player.global_position
	var count: Array[int] = [0]
	_player.respawned.connect(func() -> void: count[0] += 1)
	_player.global_position = Vector3(30, 1, 0)
	await _frames(150)
	_check("추락 시 시작 지점 복귀 1회",
			count[0] == 1 and _player.global_position.distance_to(spawn) < 0.2)


func _test_pitch_limits() -> void:
	await _reset()
	_rig.apply_look(Vector2(0, 99999))
	_check("내려다보기 각도 제한", is_equal_approx(_rig.get_pitch(), deg_to_rad(_rig.min_pitch)))
	_rig.apply_look(Vector2(0, -99999))
	_check("올려다보기 각도 제한", is_equal_approx(_rig.get_pitch(), deg_to_rad(_rig.max_pitch)))


func _test_camera_follow() -> void:
	await _reset()
	await _move([&"move_forward"], 90)
	await _frames(60)
	var goal: Vector3 = _player.global_position + Vector3.UP * _rig.focus_height
	_check("카메라가 캐릭터를 따라감", _rig.global_position.distance_to(goal) < 0.1)


func _test_camera_wall() -> void:
	await _reset(Vector3(0, 0.05, 11))
	var camera: Camera3D = _rig.get_viewport().get_camera_3d()
	var open_distance: float = camera.global_position.distance_to(_rig.global_position)
	_check("열린 곳에서 카메라 거리 유지", open_distance > 4.3)
	# 통로 벽(안쪽 면 x=12.75) 앞에서 카메라를 벽 쪽(+X)으로 돌린다.
	await _reset(Vector3(11.5, 0.05, 3))
	_rig.rotation.y = PI / 2.0
	await _frames(20)
	_check("카메라가 벽을 뚫지 않음", _camera_x() < 12.75 and _camera_x() > 11.5)


func _camera_x() -> float:
	return _rig.get_viewport().get_camera_3d().global_position.x


# --- 도우미 ---

func _reset(at: Vector3 = Vector3.INF) -> void:
	_release_all()
	if is_instance_valid(_level):
		_level.free()
	_level = (load(MAIN_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(_level)
	_player = _level.get_node("Player") as PlayerController
	_rig = _level.get_node("CameraRig") as CameraRig
	if at.is_finite():
		_player.global_position = at
		_player.reset_physics_interpolation()
		_rig.snap_to_target()
	await _frames(20)


func _move(actions: Array[StringName], frames: int, release: bool = true) -> Vector3:
	var start: Vector3 = _player.global_position
	for action: StringName in actions:
		Input.action_press(action)
	await _frames(frames)
	if release:
		_release_all()
	return _player.global_position - start


func _release_all() -> void:
	for action: StringName in MOVE_ACTIONS:
		Input.action_release(action)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("  통과  ", label)
	else:
		_failed += 1
		printerr("  실패  ", label)
