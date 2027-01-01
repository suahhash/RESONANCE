extends SceneTree
## 화면 없이 실행하는 자동 검증. 실행 방법은 README.md 참고.
## 실패가 하나라도 있으면 종료 코드 1을 반환한다.

const MAIN_SCENE: String = "res://scenes/levels/p0_test.tscn"
const MOVE_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right"]
const OTHER_ACTIONS: Array[StringName] = [&"resonance", &"restart", &"release_mouse"]

var _passed: int = 0
var _failed: int = 0
var _level: Node3D
var _player: PlayerController
var _rig: CameraRig
var _emitter: ResonanceEmitter
var _target: ResonanceTarget
var _puzzle: PuzzleController
var _restorer: WorldRestorer
var _gate: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check("메인 씬 설정", ProjectSettings.get_setting("application/run/main_scene") == MAIN_SCENE)
	for action: StringName in MOVE_ACTIONS + OTHER_ACTIONS:
		_check("입력 정의: %s" % action,
				InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty())

	await _test_landing()
	await _test_directions()
	await _test_speed_and_stop()
	await _test_dash()
	await _test_dash_view()
	await _test_gate_blocks()
	await _test_ramp()
	await _test_fall_recovery()
	await _test_pitch_limits()
	await _test_camera_follow()
	await _test_camera_wall()
	await _test_cooldown()
	await _test_wave_range()
	await _test_activation_zone()
	await _test_wave_arrival_time()
	await _test_puzzle_and_passage()
	await _test_no_duplicate_reward()
	await _test_silent_progress()
	await _test_linked_glow()
	await _test_hint()
	await _test_restart()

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


func _test_dash() -> void:
	var dash_speed: float = _player.walk_speed * 1.2
	for action: StringName in MOVE_ACTIONS:
		await _reset(Vector3(0, 0.05, 11))
		await _move([action], 4)
		await _frames(4)
		await _move([action], 30, false)
		_check("%s 두 번: 대시 %.1fm/s" % [action, dash_speed],
				_player.is_dashing and absf(_horizontal_speed() - dash_speed) < 0.05)
	_release_all()
	await _frames(20)
	_check("키를 놓으면 대시 종료", not _player.is_dashing)
	await _move([&"move_forward"], 30, false)
	_check("한 번만 누르면 평소 속도",
			not _player.is_dashing and absf(_horizontal_speed() - _player.walk_speed) < 0.05)
	await _reset(Vector3(0, 0.05, 11))
	await _move([&"move_forward"], 4)
	await _frames(30)
	await _move([&"move_forward"], 10, false)
	_check("천천히 두 번 누르면 대시 아님", not _player.is_dashing)
	await _reset(Vector3(0, 0.05, 11))
	await _move([&"move_forward"], 4)
	await _move([&"move_left"], 4)
	await _move([&"move_forward"], 10, false)
	_check("사이에 다른 방향을 누르면 대시 아님", not _player.is_dashing)


func _test_dash_view() -> void:
	await _reset(Vector3(0, 0.05, 14))
	var camera: Camera3D = _rig.get_viewport().get_camera_3d()
	var base: float = camera.fov
	await _move([&"move_forward"], 30, false)
	_check("걸을 때는 시야 그대로", is_equal_approx(camera.fov, base))
	_release_all()
	await _frames(25)
	await _move([&"move_forward"], 4)
	await _move([&"move_forward"], 10, false)
	# 시야는 화면 프레임 기준으로 변하므로 실제 시간을 기다린다.
	await create_timer(0.8).timeout
	_check("대시하면 시야가 넓어짐 (%.0f도 → %.0f도)" % [base, camera.fov],
			camera.fov > base + _rig.dash_fov_boost * 0.9)
	_release_all()
	await create_timer(1.2).timeout
	_check("멈추면 시야가 돌아옴", absf(camera.fov - base) < 0.3)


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


func _test_cooldown() -> void:
	await _reset()
	_check("첫 공명 발동", _emitter.try_emit())
	_check("쿨다운 중에는 발동 안 됨", not _emitter.try_emit())
	await _frames(int(_emitter.cooldown * 60.0) - 6)
	_check("쿨다운이 끝나기 직전에도 안 됨", not _emitter.try_emit())
	await _frames(10)
	_check("쿨다운 후 다시 발동", _emitter.try_emit())


func _test_wave_range() -> void:
	# 대상과 공명 지점은 둘 다 발밑 1m 높이라 수평 거리가 곧 실제 거리다.
	await _reset(_beside_target(_emitter.max_radius + 0.4), true)
	_check("파동 범위 밖이면 반응 없음", await _emit_and_count_responses() == 0)
	await _reset(_beside_target(_emitter.max_radius - 0.4), true)
	_check("파동 범위 안이면 반응함", await _emit_and_count_responses() == 1)
	_check("멀리서는 반응만 하고 깨어나지 않음", _target.state == ResonanceTarget.State.DORMANT)


func _test_activation_zone() -> void:
	# 단상 바로 옆 바닥: 수평으로는 가깝지만 2m 아래다.
	await _reset(Vector3(-7.6, 0.05, -3.4))
	_check("단상 아래에서는 문이 열리지 않음",
			await _emit_and_count_responses() == 1
			and _target.state == ResonanceTarget.State.DORMANT
			and _puzzle.state == PuzzleController.State.UNSOLVED)
	# 경사로 중간: 높이는 비슷해지지만 아직 멀다.
	await _reset(Vector3(-10, 1.4, 2.5))
	await _emit_and_count_responses()
	_check("경사로에서는 깨어나지 않음", _target.state == ResonanceTarget.State.DORMANT)
	await _reset(_beside_target(_target.activation_radius + 0.2), true)
	await _emit_and_count_responses()
	_check("영역 경계 바로 밖은 깨어나지 않음", _target.state == ResonanceTarget.State.DORMANT)
	await _reset(_beside_target(_target.activation_radius - 0.2), true)
	await _emit_and_count_responses()
	_check("영역 경계 바로 안은 깨어남", _target.state == ResonanceTarget.State.ACTIVATED)
	await _reset(Vector3(-7.6, 0.05, -3.4))
	_emitter.try_emit()
	await _frames(100)
	_player.global_position = Vector3(-10, 2.05, -1.5)
	await _frames(10)
	_emitter.try_emit()
	await _frames(60)
	_check("약한 반응 뒤에 올라가서 다시 공명하면 깨어남",
			_target.state == ResonanceTarget.State.ACTIVATED)


func _test_wave_arrival_time() -> void:
	await _reset(_beside_target(4.0), true)
	var arrival: Array[int] = [-1]
	_target.responded.connect(func(_id: int) -> void:
		arrival[0] = Engine.get_physics_frames())
	var start: int = Engine.get_physics_frames()
	_emitter.try_emit()
	await _frames(90)
	var seconds: float = (arrival[0] - start) / 60.0
	_check("4m 거리에는 약 0.6초 뒤 도착 (%.2f초)" % seconds, absf(seconds - 0.6) < 0.05)


func _test_puzzle_and_passage() -> void:
	await _reset(Vector3(-10, 2.05, -1))
	var closed_y: float = _gate.global_position.y
	_emitter.try_emit()
	await _frames(40)
	_check("대상이 깨어나면 퍼즐 해결", _puzzle.state == PuzzleController.State.SOLVED)
	_check("색이 닿기 전에는 통로가 닫혀 있음",
			not _restorer.is_passage_open and is_equal_approx(_gate.global_position.y, closed_y))
	await _frames(330)
	_check("통로가 열림",
			_restorer.is_passage_open and _gate.global_position.y < closed_y - 3.5)
	_player.global_position = Vector3(0, 0.05, -8)
	await _frames(5)
	await _move([&"move_forward"], 120)
	_check("열린 통로를 걸어서 통과", _player.global_position.z < -13.5)


func _test_no_duplicate_reward() -> void:
	await _reset(Vector3(-10, 2.05, -1))
	var count: Dictionary[String, int] = {"깨어남": 0, "반응": 0, "해결": 0, "개방": 0}
	_target.activated.connect(func(_t: ResonanceTarget) -> void: count["깨어남"] += 1)
	_target.responded.connect(func(_id: int) -> void: count["반응"] += 1)
	_puzzle.puzzle_solved.connect(func(_id: StringName) -> void: count["해결"] += 1)
	_restorer.passage_opened.connect(func() -> void: count["개방"] += 1)
	var nodes_before: int = 0
	for i: int in 8:
		_emitter.try_emit()
		await _frames(100)
		if i == 4:
			nodes_before = root.get_tree().get_node_count()
	_check("공명 8번에 반응도 8번", count["반응"] == 8)
	_check("깨어남, 해결, 개방은 각각 1번",
			count["깨어남"] == 1 and count["해결"] == 1 and count["개방"] == 1)
	_check("반복해도 노드가 늘지 않음", root.get_tree().get_node_count() == nodes_before)


func _test_silent_progress() -> void:
	AudioServer.set_bus_mute(0, true)
	await _reset(Vector3(-10, 2.05, -1))
	for player: Node in _level.find_children("*", "AudioStreamPlayer3D", true, false):
		(player as AudioStreamPlayer3D).stream = null
	_emitter.try_emit()
	await _frames(200)
	_check("소리가 없어도 통로가 열림", _restorer.is_passage_open)
	AudioServer.set_bus_mute(0, false)


func _test_linked_glow() -> void:
	await _reset(Vector3(-10, 2.05, -1))
	var tine: MeshInstance3D = _target.get_node("Tines/TineA") as MeshInstance3D
	var bar: MeshInstance3D = _gate.get_node("Glow/Bars/BarA") as MeshInstance3D
	var gate_light: OmniLight3D = _gate.get_node("Glow/Light") as OmniLight3D
	var target_light: OmniLight3D = _target.get_node("Light") as OmniLight3D
	_check("문과 막대가 같은 빛 재질", bar.material_override != null
			and bar.material_override == tine.material_override)
	_check("문과 막대의 조명 색이 같음", gate_light.light_color == target_light.light_color)
	_check("잠든 동안에도 문이 빛남", gate_light.light_energy > 0.01)
	_emitter.try_emit()
	await _frames(40)
	_check("막대가 울리면 문도 함께 밝아짐", gate_light.light_energy > 1.0)
	await _frames(330)
	# 밝기는 화면 프레임 기준이라 실제 시간으로 기다린다.
	await create_timer(_restorer.gate_open_time + 0.3).timeout
	_check("문이 내려가면 문의 빛이 꺼짐", gate_light.light_energy < 0.01)


func _test_hint() -> void:
	await _reset()
	var hint: ControlHint = _level.get_node("UI/ControlHint") as ControlHint
	_check("처음에는 이동 안내", hint.text == hint.move_text)
	await _move([&"move_forward"], 60)
	_check("움직이면 공명 안내", hint.text == hint.resonance_text)
	_emitter.try_emit()
	# 안내는 화면 프레임 기준으로 사라지므로 실제 시간을 기다린다.
	await create_timer(1.0).timeout
	_check("공명하면 안내가 사라짐", hint.modulate.a < 0.05)


func _test_restart() -> void:
	await _reset(Vector3(-10, 2.05, -1))
	current_scene = _level
	await _press(&"resonance")
	await _frames(300)
	_check("E키 입력으로 공명", _restorer.is_passage_open)
	await _press(&"restart")
	await _frames(20)
	_bind(current_scene as Node3D)
	var environment: Environment = (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check("R키로 재시작하면 처음 상태",
			_target.state == ResonanceTarget.State.DORMANT
			and _puzzle.state == PuzzleController.State.UNSOLVED
			and not _restorer.is_passage_open
			and is_equal_approx(_gate.global_position.y, 1.75)
			and _player.global_position.distance_to(Vector3(0, 0, 14)) < 0.2
			and absf(environment.background_color.r - 0.43) < 0.01)
	_emitter.try_emit()
	_player.global_position = Vector3(-10, 2.05, -1)
	await _frames(100)
	_emitter.try_emit()
	await _frames(200)
	_check("재시작 후에도 다시 풀 수 있음", _restorer.is_passage_open)
	current_scene = null


# --- 도우미 ---

## 대상에서 수평으로 distance만큼 떨어진 허공. 물리를 멈춰 떨어지지 않게 쓴다.
func _beside_target(distance: float) -> Vector3:
	return _target.global_position + Vector3(0, 0, 1) * distance


func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEvent = InputMap.action_get_events(action)[0].duplicate() as InputEvent
		(event as InputEventKey).pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _reset(at: Vector3 = Vector3.INF, frozen: bool = false) -> void:
	_release_all()
	if is_instance_valid(_level):
		_level.free()
	_level = (load(MAIN_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(_level)
	_bind(_level)
	if at.is_finite():
		_player.global_position = at
		_player.reset_physics_interpolation()
		_rig.snap_to_target()
	_player.set_physics_process(not frozen)
	await _frames(20)


## 공명을 한 번 울리고 대상이 몇 번 반응했는지 센다.
func _emit_and_count_responses() -> int:
	var count: Array[int] = [0]
	_target.responded.connect(func(_id: int) -> void: count[0] += 1)
	_emitter.try_emit()
	await _frames(90)
	return count[0]


func _horizontal_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _bind(level: Node3D) -> void:
	_level = level
	_player = level.get_node("Player") as PlayerController
	_rig = level.get_node("CameraRig") as CameraRig
	_emitter = level.get_node("Player/ResonanceEmitter") as ResonanceEmitter
	_target = level.get_node("FirstVoice") as ResonanceTarget
	_puzzle = level.get_node("Puzzle") as PuzzleController
	_restorer = level.get_node("WorldRestorer") as WorldRestorer
	_gate = level.get_node("Gate") as Node3D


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
