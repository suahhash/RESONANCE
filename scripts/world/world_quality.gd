class_name WorldQuality
extends WorldEnvironment
## 화면 품질 설정을 장면에 적용하고, 켜 두면 초당 화면 수를 보여 준다.

## 물이 있는 장면에서만 켠다. 물 반사는 가장 무거운 효과라 설정에서 끌 수 있다.
@export var has_water: bool = true

var _label: Label


func _ready() -> void:
	add_to_group(GameSettings.GROUP)
	get_tree().root.size_changed.connect(_on_size_changed)
	_on_size_changed()
	apply_settings()


func _process(_delta: float) -> void:
	var window: Window = get_tree().root
	var drawn: Vector2i = Vector2i(Vector2(window.size) * window.scaling_3d_scale)
	_label.text = "초당 %d장   3D %d×%d" % [roundi(Engine.get_frames_per_second()), drawn.x, drawn.y]


## 설정이 바뀌면 GameSettings가 호출한다.
func apply_settings() -> void:
	environment.ssr_enabled = has_water and GameSettings.get_value("water_reflection")
	var wanted: bool = GameSettings.get_value("show_fps")
	if wanted and _label == null:
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = 50
		_label = Label.new()
		_label.theme = preload("res://scenes/ui/menu_theme.tres")
		_label.position = Vector2(16, 10)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 6)
		layer.add_child(_label)
		add_child(layer)
	if _label != null:
		_label.visible = wanted
	set_process(wanted)


func _on_size_changed() -> void:
	GameSettings.apply_resolution(get_tree())
