class_name MenuList
extends VBoxContainer
## 세로 메뉴. 마우스를 올린 버튼이 곧 선택된 버튼이 되어
## 마우스와 키보드의 선택 표시가 따로 놀지 않게 한다.

## 선택이 바뀌었을 때. 처음 열릴 때는 발생하지 않는다.
signal selection_moved(index: int)

var _is_opening: bool = false


func _ready() -> void:
	for button: Button in get_buttons():
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(_on_button_focused.bind(button))


func get_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child: Node in get_children():
		if child is Button:
			buttons.append(child as Button)
	return buttons


## 첫 버튼(또는 지정한 버튼)을 선택한 상태로 연다.
func open(index: int = 0) -> void:
	_is_opening = true
	get_buttons()[index].grab_focus()
	_is_opening = false


func _on_button_focused(button: Button) -> void:
	if not _is_opening:
		selection_moved.emit(get_buttons().find(button))
