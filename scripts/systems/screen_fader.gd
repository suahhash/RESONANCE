class_name ScreenFader
extends CanvasLayer
## 화면을 어둡게 한 뒤 다음 장면으로 넘어가고 다시 밝힌다.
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
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.modulate.a = 0.0
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)


func _run(scene_path: String, fade_out: float, hold: float, fade_in: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_cover, "modulate:a", 1.0, fade_out)
	tween.tween_interval(hold)
	await tween.finished
	var error: Error = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("ScreenFader: '%s' 장면을 열지 못했습니다: %s" % [scene_path, error_string(error)])
	else:
		# 새 장면이 준비된 다음 밝힌다.
		await get_tree().scene_changed
	tween = create_tween()
	tween.tween_property(_cover, "modulate:a", 0.0, fade_in)
	await tween.finished
	queue_free()
