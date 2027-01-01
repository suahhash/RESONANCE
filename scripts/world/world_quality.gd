class_name WorldQuality
extends WorldEnvironment
## 화면 품질 설정을 장면에 적용한다. 물 반사는 가장 무거운 효과라 끌 수 있게 했다.

var _label: Label


func _ready() -> void:
	add_to_group(GameSettings.GROUP)
	apply_settings()


func _process(_delta: float) -> void:
	_label.text = "초당 %d장" % roundi(Engine.get_frames_per_second())


## 설정이 바뀌면 GameSettings가 호출한다.
func apply_settings() -> void:
	environment.ssr_enabled = GameSettings.get_value("water_reflection")
	var wanted: bool = GameSettings.get_value("show_fps")
	if wanted and _label == null:
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = 50
		_label = Label.new()
		_label.position = Vector2(16, 10)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 6)
		layer.add_child(_label)
		add_child(layer)
	if _label != null:
		_label.visible = wanted
	set_process(wanted)
