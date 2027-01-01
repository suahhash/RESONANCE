class_name CityLamp
extends Node3D
## 가로등이나 전등. 꺼져 있다가 색이 지나가면 잠깐 깜빡이고 켜진다.

## 몇 번째 구역이 복원될 때 반응할지. WorldRestorer의 Region과 같은 번호.
@export var region: int = 0
## 복원되기 전의 밝기. 0이면 꺼져 있다.
@export_range(0.0, 10.0, 0.05) var idle_energy: float = 0.0
@export_range(0.0, 10.0, 0.05) var lit_energy: float = 2.4
## 복원 전에 약하게 떨리는 정도.
@export_range(0.0, 1.0, 0.05) var flicker: float = 0.25
@export var bulb: MeshInstance3D
@export var color: Color = Color(1.0, 0.72, 0.42)

var energy: float = 0.0

var _time: float = 0.0
var _is_lit: bool = false
var _glow: StandardMaterial3D

@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	_time = randf() * 20.0
	_light.light_color = color
	if bulb != null:
		_glow = StandardMaterial3D.new()
		_glow.albedo_color = Color(0.32, 0.33, 0.35)
		_glow.roughness = 0.3
		_glow.emission_enabled = true
		_glow.emission = color
		bulb.material_override = _glow
	energy = idle_energy
	_apply(energy)
	set_process(idle_energy > 0.0)
	var restorer: WorldRestorer = WorldRestorer.for_region(get_tree(), region)
	if restorer != null:
		restorer.restoration_started.connect(_on_restoration_started)


func _process(delta: float) -> void:
	_time += delta
	if not _is_lit:
		# 접촉이 나쁜 등처럼 가끔 어두워진다.
		var dip: float = smoothstep(0.55, 0.95, sin(_time * 1.3) * sin(_time * 0.57 + 1.0)) * flicker
		_apply(energy * (1.0 - dip - 0.04 * sin(_time * 23.0) * flicker))


func _on_restoration_started(origin: Vector3, speed: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(global_position.distance_to(origin) / speed + 0.3)
	tween.tween_callback(func() -> void: _is_lit = true)
	tween.tween_method(_apply, idle_energy, lit_energy * 0.5, 0.5)
	tween.tween_method(_apply, lit_energy * 0.5, lit_energy * 0.25, 0.25)
	tween.tween_method(_apply, lit_energy * 0.25, lit_energy, 1.4)


func _apply(value: float) -> void:
	_light.light_energy = value
	_light.visible = value > 0.001
	if _is_lit:
		energy = value
	if _glow != null:
		_glow.emission_energy_multiplier = value * 1.3
