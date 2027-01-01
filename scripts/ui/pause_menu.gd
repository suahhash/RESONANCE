class_name PauseMenu
extends CanvasLayer
## ESC로 여는 일시정지 화면. 게임이 멈춰 있는 동안에도 동작한다.

@export_file("*.tscn") var title_scene: String = "res://scenes/ui/title.tscn"

## 끄면 ESC를 눌러도 열리지 않는다. 종료 화면이 나온 뒤에 쓴다.
var is_enabled: bool = true

@onready var _menu: MenuList = %Menu
@onready var _settings: SettingsPanel = %Settings


func _ready() -> void:
	hide()
	(%Resume as Button).pressed.connect(resume)
	(%OpenSettings as Button).pressed.connect(_on_settings_pressed)
	(%Restart as Button).pressed.connect(_on_restart_pressed)
	(%ToTitle as Button).pressed.connect(_on_title_pressed)
	_settings.closed.connect(_on_settings_closed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		return
	get_viewport().set_input_as_handled()
	if _settings.visible:
		_settings.close()
	elif visible:
		resume()
	else:
		pause()


func pause() -> bool:
	if visible or not is_enabled or ScreenFader.is_travelling(get_tree()):
		return false
	get_tree().paused = true
	PlaySession.hold()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_menu.show()
	_menu.open()
	return true


func resume() -> void:
	_close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _close() -> void:
	hide()
	PlaySession.resume()
	get_tree().paused = false


func _on_settings_pressed() -> void:
	_menu.hide()
	_settings.open()


func _on_settings_closed() -> void:
	_menu.show()
	_menu.open(1)


func _on_restart_pressed() -> void:
	_close()
	var error: Error = get_tree().reload_current_scene()
	if error != OK:
		push_error("재시작하지 못했습니다: %s" % error_string(error))


func _on_title_pressed() -> void:
	# 화면이 어두워지는 동안 게임이 다시 움직이지 않도록, 멈춘 채로 넘어간다.
	is_enabled = false
	_menu.hide()
	ScreenFader.travel(get_tree(), title_scene, 0.8, 0.2, 1.2)
