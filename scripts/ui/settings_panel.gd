class_name SettingsPanel
extends Control
## 설정 화면. 바꾸는 즉시 적용되고, 닫을 때 저장한다.

signal closed

const SLIDERS: Array[Array] = [
	["volume_master", "전체 음량"],
	["volume_music", "음악"],
	["volume_ambience", "환경음"],
	["volume_sfx", "효과음"],
	["mouse_sensitivity", "마우스 감도"],
	["film_strength", "필름 효과 세기"],
]
const TOGGLES: Array[Array] = [
	["invert_y", "마우스 상하 반전"],
	["dash_view", "시야가 넓어지고 좁아지는 효과"],
	["fullscreen", "전체 화면"],
	["film_look", "필름 효과"],
	["water_reflection", "물에 비친 모습 (끄면 가벼워짐)"],
	["full_resolution", "3D를 최고 해상도로 (켜면 무거워짐)"],
	["show_fps", "초당 화면 수 표시"],
]

var _controls: Dictionary[String, Control] = {}
var _value_labels: Dictionary[String, Label] = {}

@onready var _rows: GridContainer = %Rows
@onready var _back: Button = %Back
@onready var _reset: Button = %Reset


func _ready() -> void:
	for row: Array in SLIDERS:
		_add_slider(row[0], row[1])
	for row: Array in TOGGLES:
		_add_toggle(row[0], row[1])
	_back.pressed.connect(close)
	_reset.pressed.connect(_on_reset_pressed)
	hide()


func open() -> void:
	GameSettings.read_window_mode()
	_show_values()
	show()
	(_controls["volume_master"] as Control).grab_focus()


func close() -> void:
	if not visible:
		return
	GameSettings.save()
	hide()
	closed.emit()


func get_control(key: String) -> Control:
	return _controls[key]


func _add_slider(key: String, title: String) -> void:
	_add_label(title)
	var slider: HSlider = HSlider.new()
	slider.min_value = GameSettings.LIMITS[key].x
	slider.max_value = GameSettings.LIMITS[key].y
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(260, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_changed.bind(key))
	slider.mouse_entered.connect(slider.grab_focus)
	_rows.add_child(slider)
	_controls[key] = slider
	_add_value_label(key)


func _add_toggle(key: String, title: String) -> void:
	_add_label(title)
	var toggle: CheckButton = CheckButton.new()
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle.toggled.connect(_on_changed.bind(key))
	toggle.mouse_entered.connect(toggle.grab_focus)
	_rows.add_child(toggle)
	_controls[key] = toggle
	_add_value_label(key)


func _add_value_label(key: String) -> void:
	var label: Label = _add_label("")
	label.custom_minimum_size.x = 64
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value_labels[key] = label


func _add_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	_rows.add_child(label)
	return label


func _show_values() -> void:
	for key: String in _controls:
		var value: Variant = GameSettings.get_value(key)
		if _controls[key] is HSlider:
			(_controls[key] as HSlider).set_value_no_signal(value)
			_value_labels[key].text = "%d%%" % roundi(float(value) * 100.0)
		else:
			(_controls[key] as CheckButton).set_pressed_no_signal(value)
			_value_labels[key].text = "켜짐" if value else "꺼짐"


func _on_changed(value: Variant, key: String) -> void:
	GameSettings.set_value(get_tree(), key, value)
	_show_values()


func _on_reset_pressed() -> void:
	GameSettings.reset(get_tree())
	_show_values()
