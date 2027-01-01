class_name ScreenFader
extends CanvasLayer
## 화면과 소리를 함께 줄인 뒤 다음 장면으로 넘어가고 다시 밝힌다.
## 장면이 바뀌어도 남아 있다가 다 밝아지면 스스로 사라진다.

const GROUP: StringName = &"screen_fader"

var _cover: ColorRect


## 장면 전환을 시작한다. 이미 전환 중이면 아무 일도 하지 않고 false를 돌려준다.
static func travel(tree: SceneTree, scene_path: String,
		fade_out: float = 2.0, hold: float = 1.0, fade_in: float = 2.5) -> bool:
	if is_travelling(tree):
		return false
	var fader: ScreenFader = ScreenFader.new()
	fader.add_to_group(GROUP)
	tree.root.add_child(fader)
	fader._run(scene_path, fade_out, hold, fade_in)
	return true


static func is_travelling(tree: SceneTree) -> bool:
	return tree.get_first_node_in_group(GROUP) != null


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.modulate.a = 0.0
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)


func _run(scene_path: String, fade_out: float, hold: float, fade_in: float) -> void:
	# 어두워지는 동안 다음 장면을 미리 읽어 두면 암전이 길어지지 않는다.
	ResourceLoader.load_threaded_request(scene_path)
	var tween: Tween = create_tween()
	tween.tween_property(_cover, "modulate:a", 1.0, fade_out)
	# 장면이 바뀔 때 울리던 소리가 뚝 끊기지 않도록 미리 서서히 줄인다.
	var volume: float = GameSettings.get_value("volume_master")
	tween.parallel().tween_method(_set_master_volume, volume, 0.0, fade_out)
	tween.tween_interval(hold)
	await tween.finished
	get_tree().paused = false
	var next: PackedScene = ResourceLoader.load_threaded_get(scene_path) as PackedScene
	var error: Error = (get_tree().change_scene_to_packed(next) if next != null
			else get_tree().change_scene_to_file(scene_path))
	if error != OK:
		push_error("ScreenFader: '%s' 장면을 열지 못했습니다: %s" % [scene_path, error_string(error)])
	else:
		# 새 장면이 준비된 다음 밝힌다.
		await get_tree().scene_changed
	# 새 장면의 소리는 설정한 음량으로 시작한다.
	GameSettings.apply(get_tree())
	tween = create_tween()
	tween.tween_property(_cover, "modulate:a", 0.0, fade_in)
	await tween.finished
	queue_free()


func _set_master_volume(volume: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
