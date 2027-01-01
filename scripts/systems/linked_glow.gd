class_name LinkedGlow
extends Node3D
## 막힌 문을 소리 오브젝트와 같은 색, 같은 박자로 빛나게 한다.
## 둘이 이어져 있다는 것을 말 없이 알려 주는 표현이며 퍼즐 판정에는 관여하지 않는다.
## 소리 오브젝트가 둘이면 이 노드도 둘을 두고 무늬를 나눠 맡긴다.

@export var source: ResonanceTarget
@export var restorer: WorldRestorer
## 은은하게 빛날 문 표면. 비워 두면 무늬와 조명만 빛난다.
@export var panel: MeshInstance3D
## 문 표면의 밝기 비율. 막대 무늬는 소리 오브젝트와 항상 똑같이 빛난다.
@export_range(0.0, 1.0, 0.05) var panel_ratio: float = 0.35

var _fade: float = 1.0
var _panel_material: ShaderMaterial

@onready var _bars: Node3D = $Bars
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	if source == null:
		push_warning("LinkedGlow: source가 비어 있어 문이 빛나지 않습니다.")
		set_process(false)
		return
	for bar: Node in _bars.get_children():
		(bar as MeshInstance3D).material_override = source.get_glow_material()
	if panel != null:
		_panel_material = panel.mesh.surface_get_material(0) as ShaderMaterial
		_panel_material.set_shader_parameter(&"glow_color", source.glow_color)
	_light.light_color = source.glow_color
	if restorer != null:
		restorer.passage_opened.connect(_on_passage_opened)


func _process(_delta: float) -> void:
	if _panel_material != null:
		_panel_material.set_shader_parameter(
				&"glow_energy", source.glow_energy * panel_ratio * _fade)
	_light.light_energy = source.glow_light_energy * _fade


func _on_passage_opened() -> void:
	# 바닥 아래로 내려간 문의 빛이 새어 나오지 않게 한다.
	create_tween().tween_property(self, "_fade", 0.0, restorer.gate_open_time)
