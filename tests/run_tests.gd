extends SceneTree
## 화면 없이 실행하는 자동 검증. 실행 방법은 README.md 참고.
## 실패가 하나라도 있으면 종료 코드 1을 반환한다.

const MAIN_SCENE: String = "res://scenes/ui/title.tscn"
const STUDIO_SCENE: String = "res://scenes/story/studio.tscn"
const LEVEL_SCENE: String = "res://scenes/levels/p0_test.tscn"
const MOVE_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right"]
const OTHER_ACTIONS: Array[StringName] = [&"resonance", &"listen", &"restart", &"pause", &"interact", &"skip"]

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
var _blackout: float = 0.0
var _blackout_done: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 실제 플레이어의 설정 파일을 건드리지 않는다.
	GameSettings.file_path = "user://test_settings.cfg"
	GameSettings.reset(self)
	_check("메인 씬 설정", ProjectSettings.get_setting("application/run/main_scene") == MAIN_SCENE)
	_check("앱 아이콘", load(ProjectSettings.get_setting("application/config/icon")) is Texture2D)
	for action: StringName in MOVE_ACTIONS + OTHER_ACTIONS:
		_check("입력 정의: %s" % action,
				InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty())

	_check("소리: 깨짐을 막는 리미터가 켜져 있음", AudioServer.get_bus_effect_count(0) == 1
			and AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter
			and AudioServer.is_bus_effect_enabled(0, 0))
	await _test_landing()
	await _test_directions()
	await _test_speed_and_stop()
	await _test_dash()
	await _test_dash_view()
	await _test_character()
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
	await _test_echo_sides()
	await _test_echo_link()
	await _test_regions_are_separate()
	await _test_checkpoint()
	await _test_music_layers()
	await _test_progress_without_music()
	await _test_posture()
	await _test_listening()
	await _test_listening_second_area()
	await _test_window_echo()
	await _test_city_restoration()
	await _test_film_look()
	await _test_particles()
	await _test_hint()
	await _test_restart()
	await _test_resonance_tail()
	await _test_opening()
	await _test_opening_skip()
	_test_settings_storage()
	await _test_settings_effect()
	await _test_pause()
	_test_resolution()
	await _test_fonts()
	await _test_full_playthrough()

	DirAccess.remove_absolute(GameSettings.file_path)
	# 재생 중인 소리까지 정리한 뒤 끝낸다.
	if is_instance_valid(_level):
		_level.free()
	if current_scene != null:
		current_scene.free()
	await create_timer(0.3).timeout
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


func _test_character() -> void:
	await _reset(Vector3(0, 0.05, 14))
	var musician: CharacterAnimator = _player.get_node("Visual/Musician") as CharacterAnimator
	var skeleton: Skeleton3D = musician.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var steps: Array[int] = [0]
	musician.foot_struck.connect(func(_strength: float) -> void: steps[0] += 1)
	await _frames(60)
	_check("주인공: 서 있을 때는 걷지도 발소리도 없음",
			musician.get_walk_amount() < 0.01 and steps[0] == 0)
	_check("주인공: 서 있을 때 발바닥이 바닥에 닿음",
			absf(_lowest_sole(skeleton) - _player.global_position.y) < 0.015)
	for speed: float in [1.7, 4.0]:
		await _reset(Vector3(0, 0.05, 14))
		musician = _player.get_node("Visual/Musician") as CharacterAnimator
		skeleton = musician.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		_player.walk_speed = speed
		Input.action_press(&"move_forward")
		await _frames(50)
		steps[0] = 0
		musician.foot_struck.connect(func(_strength: float) -> void: steps[0] += 1)
		var sunk: float = 0.0
		var lifted: float = 0.0
		for i: int in 120:
			await _frames(1)
			var height: float = _lowest_sole(skeleton) - _player.global_position.y
			sunk = minf(sunk, height)
			lifted = maxf(lifted, height)
		Input.action_release(&"move_forward")
		var expected: float = 2.0 * speed / musician.get_stride_length() * 2.0
		var limit: float = 0.02 if speed < 2.0 else 0.08
		_check("주인공: %.1fm/s에서 발이 묻히거나 떠다니지 않음 (%.1f ~ %.1fcm)"
				% [speed, sunk * 100.0, lifted * 100.0], sunk > -0.015 and lifted < limit)
		_check("주인공: %.1fm/s에서 걸음마다 발소리 (2초에 %d번)" % [speed, steps[0]],
				absf(steps[0] - expected) <= 1.5)
	_check("주인공: 가는 쪽을 바라봄",
			skeleton.global_basis.z.normalized().dot(Vector3.FORWARD) > 0.99)
	var shoes: AudioStreamPlayer3D = _player.get_node("Footsteps") as AudioStreamPlayer3D
	_check("주인공: 구두 소리 4가지, 겹쳐도 안 끊김", shoes.max_polyphony >= 6
			and (shoes.stream as AudioStreamRandomizer).streams_count == 4)
	# 사라지는 동안 반투명해지면 옷 속이 비쳐 몸이 분리되어 보인다.
	_player.set_faded(true, 0.4)
	await _frames(12)
	var skin: ShaderMaterial = (musician.find_children("*", "MeshInstance3D", true, false)[0]
			as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	var solidity: float = skin.get_shader_parameter(&"solidity")
	_check("주인공: 흩어지듯 사라짐 (%.2f)" % solidity, solidity > 0.0 and solidity < 0.9)
	await _frames(30)
	_check("주인공: 다 사라지면 보이지 않음", not (_player.get_node("Visual") as Node3D).visible)
	_player.set_faded(false, 0.2)
	await _frames(20)
	_check("주인공: 온전히 되돌아옴", (_player.get_node("Visual") as Node3D).visible
			and is_equal_approx(skin.get_shader_parameter(&"solidity"), 1.0))
	_check("주인공: 정장에 직물 질감", float(skin.get_shader_parameter(&"weave")) > 0.0)


## 두 발의 뒤꿈치, 앞꿈치, 발끝 가운데 가장 낮은 높이.
func _lowest_sole(skeleton: Skeleton3D) -> float:
	var lowest: float = INF
	for foot: String in ["foot_L", "foot_R"]:
		var bone: int = skeleton.find_bone(foot)
		var pose: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
		var ankle: float = skeleton.get_bone_global_rest(bone).origin.y
		for point: Vector3 in [Vector3(0, -ankle, -0.046), Vector3(0, -ankle, 0.11), Vector3(0, 0.012 - ankle, 0.175)]:
			lowest = minf(lowest, (pose * point).y)
	return lowest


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
	_player.global_position = Vector3(60, 1, 0)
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


## 먼저 울린 쪽의 반대로 시간차가 나는지, 한쪽만 울리면 이어지지 않는지 본다.
func _test_echo_sides() -> void:
	var gaps: Array[float] = []
	var link: ResonanceLink
	# 낮은 소리 쪽으로 치우친 자리, 높은 소리 쪽으로 치우친 자리.
	for offset: float in [-2.0, 2.0]:
		await _reset(_on_link_axis(offset), true)
		link = _level.get_node("Link") as ResonanceLink
		link.met.connect(func(gap: float) -> void: gaps.append(gap))
		_emitter.try_emit()
		await _frames(150)
		_check("한쪽에 치우치면 이어지지 않음 (%+.0fm)" % offset,
				not link.is_linked
				and (_level.get_node("Puzzle2") as PuzzleController).state == PuzzleController.State.UNSOLVED)
	_check("시간차가 치우친 방향을 알려 줌", gaps.size() == 2 and gaps[0] > 0.5 and gaps[1] < -0.5)
	await _reset(Vector3(-5, 0.05, -23), true)
	link = _level.get_node("Link") as ResonanceLink
	var met_count: Array[int] = [0]
	link.met.connect(func(_gap: float) -> void: met_count[0] += 1)
	_emitter.try_emit()
	await _frames(150)
	_check("한쪽만 울리면 만나지 않음", met_count[0] == 0 and not link.is_linked)


func _test_echo_link() -> void:
	# 한가운데뿐 아니라, 두 대상에서 같은 거리인 선 위라면 떨어져 있어도 된다.
	for along: float in [0.0, 5.0]:
		await _reset(_on_link_bisector(along), true)
		var link: ResonanceLink = _level.get_node("Link") as ResonanceLink
		var restorer: WorldRestorer = _level.get_node("WorldRestorer2") as WorldRestorer
		var count: Array[int] = [0, 0]
		link.linked.connect(func() -> void: count[0] += 1)
		restorer.passage_opened.connect(func() -> void: count[1] += 1)
		for i: int in 3:
			_emitter.try_emit()
			await _frames(150)
		_check("같은 거리에서 공명하면 이어짐 (중심에서 %.0fm)" % along, link.is_linked)
		_check("연결과 개방은 각각 1번", count[0] == 1 and count[1] == 1)
	_player.set_physics_process(true)
	_player.global_position = Vector3(0, 0.05, -41)
	await _frames(5)
	await _move([&"move_forward"], 120)
	_check("두 번째 통로를 걸어서 통과", _player.global_position.z < -45.5)


func _test_regions_are_separate() -> void:
	await _reset(Vector3(-10, 2.05, -1))
	var first: ShaderMaterial = _restorer.materials[0]
	var second: ShaderMaterial = (_level.get_node("WorldRestorer2") as WorldRestorer).materials[0]
	_emitter.try_emit()
	await _frames(200)
	_check("첫 퍼즐은 첫 구역에만 색을 돌려줌",
			first.get_shader_parameter(&"restore_radius") > 5.0
			and is_zero_approx(second.get_shader_parameter(&"restore_radius")))


func _test_checkpoint() -> void:
	await _reset(Vector3(0, 0.05, -15))
	_player.global_position = Vector3(60, 1, -30)
	await _frames(150)
	_check("통로를 지난 뒤 떨어지면 통로 앞으로 복귀",
			_player.global_position.distance_to(Vector3(0, 0, -15)) < 0.3)


func _test_music_layers() -> void:
	for bus: String in ["Music", "Ambience", "SFX"]:
		_check("오디오 버스: %s" % bus, AudioServer.get_bus_index(bus) > 0)
	await _reset(Vector3(-10, 2.05, -1))
	var music: MusicDirector = _level.get_node("MusicDirector") as MusicDirector
	var ids: Array[StringName] = [&"first_voice", &"low_voice", &"strings", &"high_voice"]
	var lengths_match: bool = true
	for layer: MusicLayer in music.layers:
		lengths_match = lengths_match and absf(layer.stream.get_length() - 32.0) < 0.005
	_check("음악 레이어 4개, 길이가 모두 32초", music.layers.size() == 4 and lengths_match)
	_check("처음에는 음악이 들리지 않음", ids.all(func(id: StringName) -> bool:
		return not music.is_layer_active(id) and is_zero_approx(music.get_layer_level(id))))
	_check("음악은 소리 없이 미리 재생 중", (music.get_node("Music") as AudioStreamPlayer).playing)
	var count: Array[int] = [0]
	music.layer_activated.connect(func(_id: StringName) -> void: count[0] += 1)
	music.fade_time = 0.3
	for i: int in 3:
		_emitter.try_emit()
		await _frames(100)
	await create_timer(0.5).timeout
	_check("첫 퍼즐을 풀면 첫 레이어만 켜짐", count[0] == 1
			and is_equal_approx(music.get_layer_level(&"first_voice"), 1.0)
			and is_zero_approx(music.get_layer_level(&"low_voice")))
	_player.set_physics_process(false)
	_player.global_position = _on_link_bisector(0.0)
	await _frames(5)
	for i: int in 3:
		_emitter.try_emit()
		await _frames(150)
	await _until(func() -> bool: return is_equal_approx(music.get_layer_level(&"low_voice"), 1.0))
	_check("베이스가 먼저, 벨은 나중에 들어옴", is_zero_approx(music.get_layer_level(&"high_voice")))
	await _until(func() -> bool: return is_equal_approx(music.get_layer_level(&"high_voice"), 1.0))
	_check("둘째 퍼즐을 풀면 세 레이어가 차례로 더해짐", count[0] == 4
			and ids.all(func(id: StringName) -> bool:
				return is_equal_approx(music.get_layer_level(id), 1.0)))
	_check("음악 재생기는 늘어나지 않음",
			_level.get_node("MusicDirector").find_children("*", "AudioStreamPlayer", true, false).size() == 2)


func _test_progress_without_music() -> void:
	var bus: int = AudioServer.get_bus_index("Music")
	AudioServer.set_bus_mute(bus, true)
	await _reset(Vector3(-10, 2.05, -1))
	_level.get_node("MusicDirector").free()
	_emitter.try_emit()
	await _frames(200)
	_check("음악이 아예 없어도 진행됨", _restorer.is_passage_open)
	AudioServer.set_bus_mute(bus, false)


func _test_posture() -> void:
	await _reset(Vector3(-10, 2.05, -1))
	var musician: CharacterAnimator = _player.get_node("Visual/Musician") as CharacterAnimator
	var skeleton: Skeleton3D = musician.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head: int = skeleton.find_bone("head")
	var second: PuzzleController = _level.get_node("Puzzle2") as PuzzleController
	await _frames(30)
	var heights: Array[float] = [skeleton.get_bone_global_pose(head).origin.y]
	_check("자세: 처음에는 구부정함", is_equal_approx(musician.slump, 1.0))
	_emitter.try_emit()
	await _frames(40)
	_check("자세: 퍼즐을 푼 순간에는 아직 그대로", musician.slump > 0.95)
	await _frames(330)
	heights.append(skeleton.get_bone_global_pose(head).origin.y)
	_check("자세: 첫 퍼즐을 풀면 조금 펴짐", is_equal_approx(musician.slump, 0.55))
	_player.respawn()
	await _frames(20)
	_check("자세: 떨어졌다 돌아와도 유지됨", is_equal_approx(musician.slump, 0.55))
	second.puzzle_solved.emit(second.puzzle_id)
	await _frames(400)
	heights.append(skeleton.get_bone_global_pose(head).origin.y)
	_check("자세: 두 번째 퍼즐을 풀면 더 펴짐", is_equal_approx(musician.slump, 0.2))
	_check("자세: 펴질수록 머리가 높아짐 (+%.1f, +%.1fcm)" % [
			(heights[1] - heights[0]) * 100.0, (heights[2] - heights[1]) * 100.0],
			heights[1] > heights[0] + 0.005 and heights[2] > heights[1] + 0.005)
	_check("자세: 펴진 뒤에도 발이 바닥에 닿음",
			absf(_lowest_sole(skeleton) - _player.global_position.y) < 0.015)
	# 자세 연출을 없애도 진행은 막히지 않는다.
	await _reset(Vector3(-10, 2.05, -1))
	_level.get_node("PostureDirector").free()
	_emitter.try_emit()
	await _frames(200)
	_check("자세: 연출이 없어도 통로가 열림", _restorer.is_passage_open)


func _test_listening() -> void:
	await _reset(Vector3(0, 0.05, 2))
	var listening: Listening = _player.get_node("Listening") as Listening
	var musician: CharacterAnimator = _player.get_node("Visual/Musician") as CharacterAnimator
	var skeleton: Skeleton3D = musician.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var call_voice: AudioStreamPlayer3D = _target.get_node("Call") as AudioStreamPlayer3D
	var low: ResonanceTarget = _level.get_node("LowVoice") as ResonanceTarget
	(_player.get_node("Visual") as Node3D).rotation.y = 0.0
	_check("청취: 누르기 전에는 부르지 않음", not call_voice.playing and listening.amount == 0.0)
	Input.action_press(&"listen")
	await _frames(60)
	_check("청취: 누르고 있으면 막대가 이어지는 소리로 부름", listening.amount == 1.0
			and call_voice.playing and (call_voice.stream as AudioStreamOggVorbis).loop)
	_check("청취: 다음 구역의 소리는 아직 안 들림",
			listening.get_level(low) == 0.0 and listening.get_nearest() == _target)
	_check("청취: 음악과 바람이 물러남", _duck_of(&"Music") < -10.0 and _duck_of(&"Ambience") < -10.0)
	await _frames(40)
	# 막대는 왼쪽 앞에 있다. 얼굴이 그쪽을 향해야 한다.
	var face: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(
			skeleton.find_bone("head"))).basis.z
	var toward: Vector3 = _target.global_position - _player.global_position
	_check("청취: 소리 나는 쪽으로 고개를 돌림", rad_to_deg(absf(
			Vector2(face.x, face.z).angle_to(Vector2(toward.x, toward.z)))) < 12.0)
	var far_volume: float = call_voice.volume_db
	await _move([&"move_forward"], 90, false)
	_check("청취: 천천히 걸음 (%.1fm/s)" % _horizontal_speed(),
			absf(_horizontal_speed() - _player.walk_speed * listening.move_ratio) < 0.1)
	_release_all()
	_player.global_position = Vector3(-10, 2.05, -1)
	await _frames(20)
	_check("청취: 가까워지면 더 크게 들림", call_voice.volume_db > far_volume + 3.0)
	# 일시정지하면 서서히 멎고, 풀면 이어진다.
	paused = true
	await _frames(70)
	_check("청취: 일시정지하면 멎음", listening.amount == 0.0 and not call_voice.playing)
	paused = false
	await _frames(60)
	_check("청취: 이어하면 다시 들림", listening.amount == 1.0)
	_emitter.try_emit()
	await _frames(100)
	_check("청취: 귀를 기울인 채로 깨울 수 있고, 깨어난 막대는 더 부르지 않음",
			_puzzle.state == PuzzleController.State.SOLVED and not call_voice.playing)
	_check("청취: 이제 다음 구역의 소리가 부름", listening.get_nearest() == low)
	Input.action_release(&"listen")
	await _frames(70)
	_check("청취: 놓으면 모두 원래대로", listening.amount == 0.0
			and not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Music"), 0)
			and not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Ambience"), 1)
			and not (_player.get_node("Listening/Screen/Veil") as ColorRect).visible)


func _test_listening_second_area() -> void:
	await _reset(Vector3(0, 0.05, -24))
	var listening: Listening = _player.get_node("Listening") as Listening
	var low: ResonanceTarget = _level.get_node("LowVoice") as ResonanceTarget
	var high: ResonanceTarget = _level.get_node("HighVoice") as ResonanceTarget
	_target.wake()
	Input.action_press(&"listen")
	await _frames(60)
	_check("청취: 두 막대가 함께 부름",
			listening.get_level(low) == 1.0 and listening.get_level(high) == 1.0)
	_check("청취: 물결의 간격과 소리로도 구별됨", low.call_spacing > high.call_spacing * 2.0
			and low.call_stream != high.call_stream)
	low.wake()
	high.wake()
	await _frames(90)
	_check("청취: 찾을 소리가 없으면 음악은 그대로 들림", listening.amount == 1.0
			and listening.get_nearest() == null and absf(_duck_of(&"Music")) < 0.1
			and _duck_of(&"Ambience") < -10.0)
	_player.input_enabled = false
	await _frames(70)
	_check("청취: 연출 중에는 끝나고 효과가 남지 않음", listening.amount == 0.0
			and not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"Ambience"), 0)
			and not (_player.get_node("Listening/Screen/Veil") as ColorRect).visible)
	# 누른 채로 장면이 사라져도 소리가 먹먹하게 남지 않는다.
	_player.input_enabled = true
	await _frames(40)
	_level.free()
	_level = null
	_check("청취: 누른 채로 장면을 떠나도 먹먹함이 남지 않음",
			_duck_of(&"Ambience") == 0.0 and _duck_of(&"Music") == 0.0)
	Input.action_release(&"listen")


## 귀 기울이기가 버스를 줄인 정도(dB). 꺼져 있으면 0.
func _duck_of(bus_name: StringName) -> float:
	var bus: int = AudioServer.get_bus_index(bus_name)
	for i: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectAmplify:
			return ((AudioServer.get_bus_effect(bus, i) as AudioEffectAmplify).volume_db
					if AudioServer.is_bus_effect_enabled(bus, i) else 0.0)
	return 0.0


func _test_window_echo() -> void:
	await _reset(Vector3(0, 0.05, 11))
	var blocks: Array[Node] = get_nodes_in_group(CityWindows.GROUP)
	_check("창문: 처음에는 모두 꺼져 있음", _count_lit(blocks, 0.001) == 0)
	var total: int = 0
	for round: int in 4:
		_emitter.try_emit()
		await _frames(1)
		var blinking: int = 0
		for block: Node in blocks:
			blinking += (block as CityWindows).get_blink_count()
		total += blinking
		if round == 0:
			_check("창문: 공명하면 7개쯤 답함 (%d개)" % blinking, blinking >= 6 and blinking <= 8)
			var steepest: float = 0.0
			var brightest: float = 0.0
			var before: Dictionary[int, float] = {}
			for i: int in 60:
				await _frames(1)
				for index: int in (blocks[0] as CityWindows).get_count():
					var level: float = (blocks[0] as CityWindows).get_level(index)
					steepest = maxf(steepest, absf(level - before.get(index, 0.0)))
					brightest = maxf(brightest, level)
					before[index] = level
			_check("창문: 1초 안에 밝아지고, 번쩍이지 않고 서서히 변함 (한 프레임에 %.3f)" % steepest,
					brightest > 0.25 and steepest < 0.05)
		await _frames(360)
	_check("창문: 다시 꺼짐", _count_lit(blocks, 0.001) == 0)
	_check("창문: 누를 때마다 답함 (4번에 %d개)" % total, total >= 24 and total <= 32)
	_check("창문: 퍼즐과는 상관없음", _puzzle.state == PuzzleController.State.UNSOLVED)


func _test_city_restoration() -> void:
	await _reset(Vector3(-10, 2.05, -1))
	var near: CityWindows = _level.get_node("City/Windows") as CityWindows
	var far: CityWindows = _level.get_node("City/WindowsSecond") as CityWindows
	var rain: Rain = _level.get_node("Rain") as Rain
	var lamp: CityLamp = _level.get_node("City/LampSquare") as CityLamp
	var guide: CityLamp = _level.get_node("City/LampQuay") as CityLamp
	var clock: TowerClock = _level.get_node("City/Clock") as TowerClock
	var birds: Awakening = _level.get_node("City/Birds") as Awakening
	_check("도시: 처음에는 비가 오고 가로등 하나만 켜져 있음",
			rain.intensity == 1.0 and lamp.energy == 0.0 and guide.energy > 0.0)
	_emitter.try_emit()
	await _frames(900)
	var ratio: float = float(_count_lit([near], 0.2)) / near.get_count()
	_check("도시: 첫 복원 뒤 그 구역 창문 일부에 불이 켜짐 (%d%%)" % roundi(ratio * 100.0),
			ratio > 0.3 and ratio < 0.5)
	_check("도시: 다음 구역은 아직 어둡고 시계도 멈춰 있음",
			_count_lit([far], 0.2) == 0 and not clock.is_running)
	_check("도시: 비가 잦아들고 가로등과 새가 돌아옴", is_equal_approx(rain.intensity, rain.stages[1])
			and lamp.energy > 1.0 and birds.is_awake and birds.visible)
	var second: PuzzleController = _level.get_node("Puzzle2") as PuzzleController
	second.puzzle_solved.emit(second.puzzle_id)
	await _frames(700)
	var sky: ShaderMaterial = (_level.get_node("WorldEnvironment") as WorldEnvironment) \
			.environment.sky.sky_material as ShaderMaterial
	_check("도시: 둘째 복원 뒤 비가 그치고 여명이 오고 시계가 감", rain.intensity == 0.0
			and is_equal_approx(float(sky.get_shader_parameter(&"dawn")), 1.0) and clock.is_running
			and _count_lit([far], 0.2) > 0)
	# 물 위에서는 찰박이고, 단상 위에서는 구두 소리만 난다.
	var splash: Footsteps = _player.get_node("Splashes") as Footsteps
	await _frames(60)
	await _move([&"move_back"], 30)
	var dry: bool = not splash.playing
	_player.global_position = Vector3(0, 0.05, 8)
	await _frames(10)
	await _move([&"move_forward"], 40)
	_check("도시: 물 위에서만 찰박임", dry and splash.playing)
	GameSettings.set_value(self, "water_reflection", false)
	_check("도시: 물 반사를 끌 수 있음",
			not (_level.get_node("WorldEnvironment") as WorldEnvironment).environment.ssr_enabled)
	GameSettings.set_value(self, "water_reflection", true)


func _count_lit(blocks: Array, above: float) -> int:
	var lit: int = 0
	for block: CityWindows in blocks:
		for i: int in block.get_count():
			lit += 1 if block.get_level(i) > above else 0
	return lit


func _test_film_look() -> void:
	await _reset(Vector3(0, 0.05, 11))
	var film: FilmLook = _level.get_node("FilmLook") as FilmLook
	var sheet: ColorRect = film.get_child(0) as ColorRect
	var material: ShaderMaterial = sheet.material as ShaderMaterial
	var glow: Environment = (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check("필름: 화면 바로 위, 글자와 메뉴 아래", film.layer < 0 and sheet.visible)
	# 효과마다 따로 끌 수 있다.
	var parameters: Dictionary[String, StringName] = {"film_grain": &"grain",
			"print_grain": &"print_grain", "halation": &"halation", "color": &"tint_amount"}
	var separate: bool = true
	for key: String in parameters:
		film.set(key, 0.0)
		await _frames(2)
		for other: String in parameters:
			var value: float = material.get_shader_parameter(parameters[other])
			separate = separate and (value == 0.0) == (other == key)
		film.set(key, 1.0)
	film.soft_bloom = 0.0
	await _frames(2)
	separate = separate and not glow.glow_enabled
	film.soft_bloom = 1.0
	_check("필름: 입자, 인쇄, 할레이션, 색, 번짐을 따로 끌 수 있음", separate)
	GameSettings.set_value(self, "film_strength", 0.5)
	await _frames(2)
	_check("필름: 설정에서 세기를 줄일 수 있음", is_equal_approx(
			float(material.get_shader_parameter(&"grain")), film.current.film_grain * 0.5))
	GameSettings.set_value(self, "film_look", false)
	await _frames(2)
	_check("필름: 설정에서 모두 끌 수 있음", not sheet.visible and not glow.glow_enabled)
	GameSettings.set_value(self, "film_look", true)
	GameSettings.set_value(self, "film_strength", 1.0)
	# 복원될수록 입자가 걷히고 색이 살아난다. 한 번에 바뀌지 않고 이어서 변한다.
	var grains: Array[float] = [film.current.film_grain]
	var colors: Array[float] = [film.current.saturation]
	var steepest: float = 0.0
	for id: String in ["Puzzle", "Puzzle2"]:
		var puzzle: PuzzleController = _level.get_node(id) as PuzzleController
		var last: float = film.current.film_grain
		puzzle.puzzle_solved.emit(puzzle.puzzle_id)
		for i: int in 600:
			await process_frame
			steepest = maxf(steepest, absf(film.current.film_grain - last))
			last = film.current.film_grain
		grains.append(film.current.film_grain)
		colors.append(film.current.saturation)
	film.go_to(film.at_ending, 0.5)
	await _frames(60)
	grains.append(film.current.film_grain)
	colors.append(film.current.saturation)
	_check("필름: 복원될수록 입자가 걷힘 %s" % [grains],
			grains[0] > grains[1] and grains[1] > grains[2] and grains[2] > grains[3])
	_check("필름: 복원될수록 색이 살아남 %s" % [colors],
			colors[0] < colors[1] and colors[1] < colors[2] and colors[2] < colors[3])
	_check("필름: 서서히 바뀜", steepest < 0.01)


func _test_hint() -> void:
	await _reset()
	var hint: ControlHint = _level.get_node("UI/ControlHint") as ControlHint
	_check("오프닝에서 배운 이동은 다시 안내하지 않음", hint.text == "")
	await _move([&"move_forward"], 60)
	_check("움직이면 귀 기울이기와 공명 안내",
			hint.text.contains(hint.listen_text) and hint.text.contains(hint.resonance_text))
	Input.action_press(&"listen")
	await _frames(60)
	Input.action_release(&"listen")
	_check("귀를 기울여 보면 공명 안내만 남음", hint.text == hint.resonance_text)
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
			and not (_level.get_node("MusicDirector") as MusicDirector).is_layer_active(&"first_voice")
			and _player.global_position.distance_to(Vector3(0, 0, 14)) < 0.2
			and is_equal_approx((_player.get_node("Visual/Musician") as CharacterAnimator).slump, 1.0)
			and absf(environment.background_color.r - 0.03) < 0.002)
	_emitter.try_emit()
	_player.global_position = Vector3(-10, 2.05, -1)
	await _frames(100)
	_emitter.try_emit()
	await _frames(200)
	_check("재시작 후에도 다시 풀 수 있음", _restorer.is_passage_open)
	current_scene = null


## 쿨다운마다 연달아 울려도 앞 소리가 잘리지 않고, 모두 피아노 음원인지 본다.
func _test_resonance_tail() -> void:
	await _reset()
	var heard: Dictionary[String, bool] = {}
	for path: String in ["Player/ResonanceEmitter", "FirstVoice", "LowVoice", "HighVoice"]:
		var voice: AudioStreamPlayer3D = _level.get_node(path + "/Voice") as AudioStreamPlayer3D
		_check("%s: 피아노 소리" % path,
				voice.stream != null and voice.stream.resource_path.contains("temp_piano_"))
		heard[voice.stream.resource_path] = true
		_check("%s: 겹쳐 울려도 잘리지 않음" % path,
				voice.max_polyphony >= ceili(voice.stream.get_length() / _emitter.cooldown))
	_check("네 소리의 음이 모두 다름", heard.size() == 4)


func _open_studio() -> OpeningDirector:
	if is_instance_valid(_level):
		_level.free()
	_release_all()
	change_scene_to_file(STUDIO_SCENE)
	await scene_changed
	return current_scene.get_node("OpeningDirector") as OpeningDirector


func _test_opening() -> void:
	# 연출을 빨리 돌려 확인한다.
	Engine.time_scale = 6.0
	var opening: OpeningDirector = await _open_studio()
	var studio: Node = current_scene
	var room: StudioRoom = studio.get_node("Room") as StudioRoom
	var player: PlayerController = studio.get_node("Player") as PlayerController
	var rig: CameraRig = studio.get_node("CameraRig") as CameraRig
	var start: Vector3 = player.global_position
	_check("오프닝: 생활음이 들림", not room.is_silent())
	var lit_before: int = (studio.get_node("Outside/Windows") as CityWindows).get_lit_count()
	Input.action_press(&"move_forward")
	await _frames(40)
	Input.action_release(&"move_forward")
	_check("오프닝: 연출 중에는 움직이지 않음", Vector2(player.global_position.x - start.x,
			player.global_position.z - start.z).length() < 0.05)
	await opening.control_given
	_check("오프닝: 조작권과 카메라가 돌아옴", player.input_enabled and rig.input_enabled
			and studio.get_viewport().get_camera_3d() == rig.get_camera())
	_check("오프닝: 작업실에서는 공명할 수 없음",
			not (player.get_node("ResonanceEmitter") as ResonanceEmitter).try_emit())
	Input.action_press(&"move_forward")
	await _frames(30)
	Input.action_release(&"move_forward")
	_check("오프닝: 이제 움직임", player.global_position.distance_to(start) > 0.3)

	for spot_name: String in ["Window", "Desk", "EmptyChair"]:
		var spot: Interactable = studio.get_node("Spots/" + spot_name) as Interactable
		player.global_position = spot.global_position + Vector3(0, 0.02, 0) \
				+ (Vector3(0.7, 0, -0.5) if spot_name == "EmptyChair" else Vector3(-0.6, 0, 0.6))
		await _frames(10)
		await _press(&"interact")
		_check("오프닝: %s 살펴보기" % spot_name,
				spot.times_examined == 1 and not opening.has_control())
		await create_timer(12.0).timeout
		_check("오프닝: %s에서 F를 다시 누를 때까지 머묾" % spot_name,
				not opening.has_control() and opening.hint.text == OpeningDirector.RETURN_HINT)
		await _press(&"interact")
		await _until(opening.has_control)
		_check("오프닝: %s에서 F로 돌아옴" % spot_name,
				opening.has_control() and spot.times_examined == 1)
	_check("오프닝: 살펴본 뒤 조작권과 모습이 돌아옴",
			opening.has_control() and (player.get_node("Visual") as Node3D).visible)
	var neighbours: CityWindows = studio.get_node("Outside/Windows") as CityWindows
	_check("오프닝: 건너편 집 창문 일부가 켜져 있고, 살펴보는 동안 그대로임 (%d개)" % lit_before,
			lit_before > 20 and lit_before < neighbours.get_count() * 0.5
			and neighbours.get_lit_count() == lit_before)
	# 카메라가 다가가는 도중에 눌러도 돌아온다.
	await _press(&"interact")
	await _press(&"interact")
	await _until(opening.has_control, 10.0)
	_check("오프닝: 다가가는 중에 F를 눌러도 돌아옴", opening.has_control())

	var piano: StudioPiano = studio.get_node("Piano") as StudioPiano
	var all_keys: bool = true
	for note: Vector2 in piano.phrase_notes:
		all_keys = all_keys and piano.get_key(int(note.y)) != null
	_check("오프닝: 연주할 건반이 모두 있음", all_keys and piano.get_key(piano.last_note) != null)
	player.global_position = Vector3(-1.75, 0.02, -0.9)
	await _frames(10)
	await _press(&"interact")
	await _until(opening.has_control)
	_check("오프닝: 첫 연주 뒤에는 아직 소리가 남아 있음", opening.has_control() and not room.is_silent())
	var silences: Array[int] = [0]
	opening.silence_fell.connect(func() -> void: silences[0] += 1)
	await _press(&"interact")
	await opening.silence_fell
	_check("오프닝: 불빛 속의 먼지도 멈춤", room.dust.size() == 2
			and room.dust.all(func(motes: GPUParticles3D) -> bool: return motes.speed_scale == 0.0))
	_check("오프닝: 한 음에 비와 시계가 멎음", room.is_silent() and not room.is_time_flowing
			and (studio.get_node("Outside/Drops") as GPUParticles3D).speed_scale == 0.0)
	_check("오프닝: 그 순간 창문들은 아직 켜져 있음", neighbours.get_lit_count() == lit_before)
	await create_timer(opening.silence_time + 0.5).timeout
	_check("오프닝: 장면이 바뀌기 전에 창문이 모두 꺼짐", neighbours.get_lit_count() == 0)
	_watch_blackout()
	await scene_changed
	await _until(func() -> bool: return _blackout_done, 20.0)
	_check("오프닝: 침묵의 공간까지 암전 3초 이하 (%.1f초)" % _blackout, _blackout <= 3.05)
	_check("오프닝: 침묵의 공간으로 이동", current_scene.scene_file_path == LEVEL_SCENE and silences[0] == 1)
	await _until(func() -> bool: return not ScreenFader.is_travelling(self))
	_check("오프닝: 화면이 밝아지고 가림막이 사라짐", not ScreenFader.is_travelling(self))
	_check("오프닝: 도착하면 조작과 공명이 가능",
			(current_scene.get_node("Player") as PlayerController).input_enabled
			and (current_scene.get_node("Player/ResonanceEmitter") as ResonanceEmitter).try_emit())
	Engine.time_scale = 1.0
	current_scene.free()


func _test_opening_skip() -> void:
	# 누르는 시간을 재는 검사라 정상 속도로 돌린다.
	var opening: OpeningDirector = await _open_studio()
	Input.action_press(&"skip")
	await create_timer(opening.skip_hold * 0.5).timeout
	Input.action_release(&"skip")
	await create_timer(1.5).timeout
	_check("오프닝: Enter를 짧게 누르면 건너뛰지 않음",
			current_scene.scene_file_path == STUDIO_SCENE and not ScreenFader.is_travelling(self))
	Input.action_press(&"skip")
	await _until(func() -> bool:
		return current_scene != null and current_scene.scene_file_path == LEVEL_SCENE, 20.0)
	Input.action_release(&"skip")
	_check("오프닝: Enter를 길게 누르면 건너뜀", current_scene.scene_file_path == LEVEL_SCENE)
	await _until(func() -> bool: return not ScreenFader.is_travelling(self))


func _test_settings_storage() -> void:
	GameSettings.set_value(self, "volume_music", 0.35)
	GameSettings.set_value(self, "invert_y", true)
	GameSettings.set_value(self, "mouse_sensitivity", 99.0)
	_check("설정: 저장됨", GameSettings.save())
	GameSettings.reset(self)
	GameSettings.load_from_file()
	_check("설정: 다시 읽어도 그대로",
			is_equal_approx(GameSettings.get_value("volume_music"), 0.35)
			and GameSettings.get_value("invert_y") == true)
	_check("설정: 범위를 벗어난 값은 바로잡음",
			is_equal_approx(GameSettings.get_value("mouse_sensitivity"), 3.0))
	var file: FileAccess = FileAccess.open(GameSettings.file_path, FileAccess.WRITE)
	file.store_string("[settings]\nvolume_music=\"크게\"\nvolume_sfx=-5\ninvert_y=3\n")
	file.close()
	GameSettings.load_from_file()
	_check("설정: 이상한 값이 들어 있으면 기본값이나 범위 안으로",
			is_equal_approx(GameSettings.get_value("volume_music"), 1.0)
			and is_equal_approx(GameSettings.get_value("volume_sfx"), 0.0)
			and GameSettings.get_value("invert_y") == false)
	GameSettings.reset(self)
	GameSettings.save()


func _test_settings_effect() -> void:
	await _reset()
	_rig.apply_look(Vector2(100, 0))
	var normal: float = absf(_rig.get_yaw())
	GameSettings.set_value(self, "mouse_sensitivity", 2.0)
	_rig.rotation.y = 0.0
	_rig.apply_look(Vector2(100, 0))
	_check("설정: 감도 200%면 두 배로 회전", absf(absf(_rig.get_yaw()) - normal * 2.0) < 0.001)
	var before: float = _rig.get_pitch()
	_rig.apply_look(Vector2(0, 20))
	var usual: float = _rig.get_pitch() - before
	GameSettings.set_value(self, "invert_y", true)
	before = _rig.get_pitch()
	_rig.apply_look(Vector2(0, 20))
	_check("설정: 상하 반전", (_rig.get_pitch() - before) * usual < 0.0)
	GameSettings.set_value(self, "volume_music", 0.0)
	GameSettings.set_value(self, "volume_sfx", 0.5)
	_check("설정: 음량이 버스에 적용됨",
			AudioServer.is_bus_mute(AudioServer.get_bus_index("Music"))
			and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) + 6.02) < 0.1)
	GameSettings.reset(self)


func _test_pause() -> void:
	await _reset()
	current_scene = _level
	var menu: PauseMenu = _level.get_node("PauseMenu") as PauseMenu
	await _press(&"pause")
	_check("일시정지: ESC로 멈춤", paused and menu.visible)
	var at: Vector3 = _player.global_position
	Input.action_press(&"move_forward")
	await _frames(20)
	await _press(&"resonance")
	Input.action_release(&"move_forward")
	_check("일시정지: 멈춘 동안 움직이지도 공명하지도 않음",
			_player.global_position.distance_to(at) < 0.001 and _emitter.is_ready_to_emit())
	var music: AudioStreamPlayer = _level.get_node("MusicDirector/Music") as AudioStreamPlayer
	await create_timer(0.5).timeout
	_check("일시정지: 음악과 환경음은 끊기지 않음", music.playing
			and (_level.get_node("MusicDirector/Ambience") as AudioStreamPlayer).can_process()
			and music.can_process() and (_emitter.get_node("Voice") as Node).can_process()
			and (_target.get_node("Voice") as Node).can_process())
	(menu.get_node("%OpenSettings") as Button).pressed.emit()
	var settings: SettingsPanel = menu.get_node("%Settings") as SettingsPanel
	_check("일시정지: 설정이 열림", settings.visible)
	(settings.get_control("volume_ambience") as HSlider).value = 0.4
	await _press(&"pause")
	_check("일시정지: ESC로 설정만 닫힘", not settings.visible and menu.visible and paused)
	GameSettings.load_from_file()
	_check("일시정지: 바꾼 설정이 저장됨",
			is_equal_approx(GameSettings.get_value("volume_ambience"), 0.4))
	await _press(&"pause")
	_check("일시정지: ESC로 계속", not paused and not menu.visible)
	_player.global_position = Vector3(3, 0.05, 10)
	menu.pause()
	(menu.get_node("%Restart") as Button).pressed.emit()
	await _frames(20)
	_bind(current_scene as Node3D)
	_check("일시정지: 다시 시작하면 처음 위치에서 움직일 수 있음",
			not paused and _player.global_position.distance_to(Vector3(0, 0, 14)) < 0.2)
	GameSettings.reset(self)
	GameSettings.save()
	_level.free()


## 막대가 온전히 울릴 때만 빛이 떠오르고, 복원된 구역에만 작은 빛이 나타나는지 본다.
func _test_particles() -> void:
	await _reset(Vector3(0, 0.05, 8))
	var sparks: GPUParticles3D = _target.get_node("Motes") as GPUParticles3D
	var first: GPUParticles3D = _level.get_node("MotesA") as GPUParticles3D
	var second: GPUParticles3D = _level.get_node("MotesB") as GPUParticles3D
	_check("파티클: 처음에는 떠다니는 빛이 없음", not sparks.emitting and not first.emitting and not second.emitting)
	_target.receive_wave(9001, _target.get_resonance_point() + Vector3(8, 0, 0))
	await _frames(3)
	_check("파티클: 멀리서 온 파동에는 떠오르지 않음", not sparks.emitting)
	_target.receive_wave(9002, _target.get_resonance_point())
	await _frames(3)
	_check("파티클: 온전히 울리면 막대에서 떠오름", sparks.emitting)
	await _until(func() -> bool: return first.emitting, 10.0)
	_check("파티클: 복원된 구역에만 나타남", first.emitting and not second.emitting)


## 촘촘한 모니터에서는 3D만 적당한 해상도로 그리는지, 붓 자국 그림이 빠진 재질은 없는지 본다.
func _test_resolution() -> void:
	_check("해상도: 1080줄까지는 그대로", is_equal_approx(GameSettings.get_render_scale(720.0), 1.0)
			and is_equal_approx(GameSettings.get_render_scale(1080.0), 1.0))
	_check("해상도: 더 촘촘하면 1080줄로 그림", is_equal_approx(GameSettings.get_render_scale(1440.0), 0.75)
			and is_equal_approx(GameSettings.get_render_scale(2160.0), 0.5))
	GameSettings.set_value(self, "full_resolution", true)
	_check("해상도: 설정을 켜면 최고 해상도", is_equal_approx(root.scaling_3d_scale, 1.0))
	GameSettings.set_value(self, "full_resolution", false)
	var bare: Array[String] = []
	for folder: String in ["res://resources/world/", "res://resources/studio/", "res://resources/character/"]:
		for file: String in ResourceLoader.list_directory(folder):
			var material: ShaderMaterial = load(folder + file) as ShaderMaterial
			if material == null:
				continue
			for uniform: Dictionary in material.shader.get_shader_uniform_list():
				if uniform["name"] in ["stroke_map", "noise_map"] and material.get_shader_parameter(uniform["name"]) == null:
					bare.append(file)
	_check("해상도: 붓 자국 그림이 빠진 재질 없음 %s" % [bare], bare.is_empty())


## 화면의 모든 글자가 지정한 글꼴 안에 있는지 본다. 없는 글자는 컴퓨터마다 다르게 보인다.
func _test_fonts() -> void:
	var korean: FontFile = load("res://assets/fonts/GowunBatang-Bold.ttf") as FontFile
	var latin: FontFile = load("res://assets/fonts/LeagueGothic.ttf") as FontFile
	var theme: Theme = load("res://scenes/ui/menu_theme.tres") as Theme
	_check("글꼴: 기본은 고운바탕", (theme.default_font as FontVariation).base_font == korean)
	_check("글꼴: 제목은 League Gothic",
			(theme.get_font(&"font", &"Poster") as FontVariation).base_font == latin)
	_check("글꼴: 만든 사람 이름은 League Gothic",
			(theme.get_font(&"font", &"Byline") as FontVariation).base_font == latin)
	var missing: Array[String] = []
	var unthemed: Array[String] = []
	for path: String in ["res://scenes/ui/title.tscn", "res://scenes/story/studio.tscn",
			"res://scenes/levels/p0_test.tscn"]:
		var scene: Node = (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		await process_frame
		for type: String in ["Label", "Button"]:
			for node: Node in scene.find_children("*", type, true, false):
				var control: Control = node as Control
				var font: FontVariation = control.get_theme_font(&"font") as FontVariation
				if font == null or not font.base_font in [korean, latin]:
					unthemed.append(String(control.name))
					continue
				for letter: String in String(control.get(&"text")):
					if letter != "\n" and not font.base_font.has_char(letter.unicode_at(0)) \
							and not korean.has_char(letter.unicode_at(0)):
						missing.append(letter)
		scene.free()
		paused = false
	_check("글꼴: 글꼴이 빠진 글자칸 없음 %s" % [unthemed], unthemed.is_empty())
	_check("글꼴: 글꼴에 없는 글자 없음 %s" % [missing], missing.is_empty())
	_check("글꼴: 라이선스 파일이 함께 들어 있음",
			FileAccess.file_exists("res://assets/fonts/LeagueGothic_OFL.txt")
			and FileAccess.file_exists("res://assets/fonts/GowunBatang_OFL.txt"))


## 얼굴이 화면 안에 크게 들어오고, 그 사이에 고개를 드는지 본다.
func _check_close_up(ending: EndingDirector) -> void:
	await create_timer(ending.look_back_time + ending.close_up_time + 0.1).timeout
	var camera: Camera3D = ending.camera
	var face: Vector3 = ending.animator.get_face_position()
	var at: Vector2 = camera.unproject_position(face) / camera.get_viewport().get_visible_rect().size
	_check("전체: 클로즈업에 얼굴이 들어옴 (%.2f, %.2f)" % [at.x, at.y],
			not camera.is_position_behind(face) and at.x > 0.25 and at.x < 0.75 and at.y > 0.3 and at.y < 0.7)
	_check("전체: 얼굴 가까이 다가감", camera.global_position.distance_to(face) < ending.close_up_distance + 0.15)
	_check("전체: 주인공이 카메라 쪽을 봄",
			absf(wrapf((_player.get_node("Visual") as Node3D).rotation.y, -PI, PI)) < 0.05)
	var bowed: float = ending.animator.bow
	await create_timer(ending.close_up_hold * 0.85).timeout
	_check("전체: 클로즈업 동안 고개를 듦", bowed > 0.5 and ending.animator.bow < 0.0)


## 타이틀에서 종료 화면을 거쳐 다시 타이틀까지, 플레이어처럼 처음부터 끝까지 간다.
func _test_full_playthrough() -> void:
	change_scene_to_file(MAIN_SCENE)
	await scene_changed
	await _frames(5)
	var title: Node = current_scene
	_check("전체: 타이틀에서 시작이 선택되어 있음", (title.get_node("%Start") as Button).has_focus())
	await _press_key(KEY_DOWN)
	_check("전체: 방향키로 메뉴 이동", (title.get_node("%OpenSettings") as Button).has_focus())
	await _press_key(KEY_UP)
	var ringing: int = 0
	for note: Node in title.get_node("Notes").get_children():
		ringing += 1 if (note as AudioStreamPlayer).playing else 0
	var piano: AudioStreamPlayer = title.get_node("Piano") as AudioStreamPlayer
	await _until(func() -> bool: return piano.playing, 5.0)
	_check("전체: 타이틀에 독주 피아노가 32초로 반복됨", piano.playing and piano.bus == &"Music"
			and absf(piano.stream.get_length() - 32.0) < 0.005 and piano.get(&"parameters/looping") == true)
	_check("전체: 메뉴를 옮겨도 앞 음이 끊기지 않고 겹침", ringing == 2)
	var blinking: int = 0
	for block: Node in get_nodes_in_group(CityWindows.GROUP):
		blinking += (block as CityWindows).get_blink_count()
	_check("전체: 메뉴를 옮기면 창문들이 답함 (%d개)" % blinking, blinking >= 8)
	var musician: CharacterAnimator = title.get_node("Musician") as CharacterAnimator
	var skeleton: Skeleton3D = musician.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var bone: int = skeleton.find_bone("head")
	var bowed: float = rad_to_deg(asin(skeleton.get_bone_global_pose(bone).basis.z.y))
	var window_requests: int = GameSettings.window_requests
	await _press_key(KEY_ENTER)
	await create_timer(1.9).timeout
	var raised: float = rad_to_deg(asin(skeleton.get_bone_global_pose(bone).basis.z.y))
	_check("전체: 시작하면 숙였던 고개를 듦 (%.0f도에서 %.0f도로)" % [bowed, raised],
			bowed < -25.0 and raised > -5.0)
	await create_timer(0.8).timeout
	_check("전체: 화면이 바뀔 때 소리도 서서히 줄어듦",
			AudioServer.get_bus_volume_db(0) < -6.0 and _is_scene(MAIN_SCENE))
	_watch_blackout()
	await _until(_is_scene.bind(STUDIO_SCENE), 30.0)
	_check("전체: 시작하면 작업실", _is_scene(STUDIO_SCENE))
	await _frames(3)
	_check("전체: 새 장면은 원래 음량으로 시작", absf(AudioServer.get_bus_volume_db(0)) < 0.1)
	await _until(func() -> bool: return _blackout_done, 20.0)
	_check("전체: 타이틀에서 작업실까지 암전 3초 이하 (%.1f초)" % _blackout, _blackout <= 3.05)
	Input.action_press(&"skip")
	await _until(_is_scene.bind(LEVEL_SCENE), 30.0)
	Input.action_release(&"skip")
	await _until(func() -> bool: return not ScreenFader.is_travelling(self))
	_bind(current_scene as Node3D)
	_check("전체: 침묵의 공간 도착", _is_scene(LEVEL_SCENE))
	_check("전체: 장면이 바뀌어도 전체 화면을 건드리지 않음",
			GameSettings.window_requests == window_requests)

	await _walk_to(Vector3(-10, 0, 8))
	await _walk_to(Vector3(-10, 2, -1.5))
	await _press(&"resonance")
	await _until(func() -> bool: return _gate.global_position.y < -1.7)
	_check("전체: 첫 통로가 열림", _restorer.is_passage_open)
	await _walk_to(Vector3(-7, 0, -1.5))
	await _walk_to(Vector3(0, 0, -8))
	await _walk_to(Vector3(0, 0, -20))
	await _walk_to(Vector3(0.8, 0, -29.6))
	await _press(&"resonance")
	var second_gate: Node3D = _level.get_node("Gate2") as Node3D
	await _until(func() -> bool: return second_gate.global_position.y < -1.7)
	_check("전체: 두 번째 통로가 열림", second_gate.global_position.y < -1.7)
	await _walk_to(Vector3(0, 0, -41))
	var ending: EndingDirector = _level.get_node("EndingDirector") as EndingDirector
	await _walk_to(Vector3(0, 0, -48), func() -> bool: return ending.has_ended)
	_check("전체: 통로를 지나면 엔딩", ending.has_ended and not _player.input_enabled)
	await _check_close_up(ending)
	await ending.finished
	_check("전체: 클로즈업이 끝나면 화각과 흐림이 돌아옴", absf(ending.camera.fov - _rig.get_camera().fov) < 0.5
			and not (ending.camera.attributes as CameraAttributesPractical).dof_blur_far_enabled)
	_check("전체: 엔딩에서 주인공이 곧게 섬",
			(_player.get_node("Visual/Musician") as CharacterAnimator).slump < 0.01)
	_check("전체: 종료 화면과 플레이 시간",
			(ending.get_node("%EndingScreen") as Control).visible
			and (ending.get_node("%PlayTime") as Label).text.contains("분")
			and (ending.get_node("%EndingScreen/Center/Box/Thanks") as Label).text == "by Suah Baek"
			and (ending.get_node("%ToTitle") as Button).has_focus())
	_check("전체: 종료 화면에서는 일시정지가 열리지 않음",
			not (_level.get_node("PauseMenu") as PauseMenu).pause())
	await _press_key(KEY_ENTER)
	await _until(_is_scene.bind(MAIN_SCENE), 30.0)
	_check("전체: 타이틀로 돌아옴", _is_scene(MAIN_SCENE) and not paused)
	await _until(func() -> bool: return not ScreenFader.is_travelling(self))


# --- 도우미 ---

## 화면이 완전히 어두워진 순간부터 다 밝아질 때까지의 시간을 잰다.
func _watch_blackout() -> void:
	_blackout = 0.0
	_blackout_done = false
	var was_dark: bool = false
	while true:
		await process_frame
		var light: float = 1.0
		var fader: Node = get_first_node_in_group(ScreenFader.GROUP)
		if fader != null:
			light *= 1.0 - (fader.get_child(0) as ColorRect).modulate.a
		if _is_scene(STUDIO_SCENE):
			light *= 1.0 - (current_scene.get_node("OpeningDirector") as OpeningDirector).cover.modulate.a
		was_dark = was_dark or light < 0.01
		if was_dark:
			_blackout += root.get_process_delta_time()
			if light > 0.99:
				break
	_blackout_done = true


func _is_scene(path: String) -> bool:
	return current_scene != null and current_scene.scene_file_path == path


## 이동 키로 목표 지점까지 걸어간다. 순간 이동 없이 실제로 갈 수 있는 길인지 확인한다.
func _walk_to(goal: Vector3, stop: Callable = Callable()) -> void:
	for i: int in 900:
		var offset: Vector3 = goal - _player.global_position
		offset.y = 0.0
		if offset.length() < 0.15 or (stop.is_valid() and stop.call()):
			break
		_rig.rotation.y = atan2(-offset.x, -offset.z)
		Input.action_press(&"move_forward")
		await physics_frame
	Input.action_release(&"move_forward")
	await _frames(20)


func _press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame



## 조건이 참이 될 때까지 기다린다. 너무 오래 걸리면 포기해 테스트가 멈추지 않게 한다.
func _until(condition: Callable, limit: float = 60.0) -> void:
	var deadline: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame


## 대상에서 수평으로 distance만큼 떨어진 허공. 물리를 멈춰 떨어지지 않게 쓴다.
func _beside_target(distance: float) -> Vector3:
	return _target.global_position + Vector3(0, 0, 1) * distance


## 두 소리를 잇는 선 위에서 중심으로부터 offset만큼 떨어진 곳. +가 높은 소리 쪽.
func _on_link_axis(offset: float) -> Vector3:
	return Vector3(-1, 0.0, -32) + Vector3(0.8, 0, -0.6) * offset


## 두 소리에서 같은 거리인 선 위에서 중심으로부터 distance만큼 떨어진 곳.
func _on_link_bisector(distance: float) -> Vector3:
	return Vector3(-1, 0.0, -32) + Vector3(0.6, 0, 0.8) * distance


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
	_level = (load(LEVEL_SCENE) as PackedScene).instantiate() as Node3D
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
