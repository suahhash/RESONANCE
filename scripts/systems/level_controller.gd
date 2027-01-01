class_name LevelController
extends Node
## 구역 전체에 적용되는 동작. 지금은 재시작만 맡는다.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart") and not ScreenFader.is_travelling(get_tree()):
		get_viewport().set_input_as_handled()
		var error: Error = get_tree().reload_current_scene()
		if error != OK:
			push_error("재시작하지 못했습니다: %s" % error_string(error))
