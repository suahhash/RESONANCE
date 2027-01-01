class_name ResonanceLink
extends Node3D
## 두 소리 오브젝트를 잇는 "메아리의 시간차" 퍼즐.
## 파동이 닿은 쪽부터 빛줄기가 상대를 향해 뻗는다. 두 줄기가 만나는 자리는
## 도착 시간의 차이를 그대로 보여 준다. 동시에 닿으면 정확히 한가운데서 만나 이어진다.
## 먼저 울린 쪽의 줄기가 길어지므로, 플레이어는 짧은 쪽으로 다가가면 된다.

## 두 줄기가 만났을 때. time_gap은 b가 a보다 늦은 시간(초)이며 음수면 a가 늦었다.
signal met(time_gap: float)
## 한가운데서 만나 이어졌을 때 한 번만 발생한다.
signal linked

@export var voice_a: ResonanceTarget
@export var voice_b: ResonanceTarget

@export_group("Timing")
## 이 시간(초) 안에 둘 다 울리면 동시에 울린 것으로 본다.
@export_range(0.02, 1.0, 0.01) var tolerance: float = 0.2
## 빛줄기가 뻗는 속도(m/s).
@export_range(2.0, 40.0, 0.5) var beam_speed: float = 10.0
## 이어지지 못한 빛이 사라지는 시간(초).
@export_range(0.1, 3.0, 0.1) var fade_time: float = 0.9

var is_linked: bool = false

var _length: float = 0.0
var _wave_id: int = -1
var _clock: float = 0.0
var _arrival_a: float = -1.0
var _arrival_b: float = -1.0
var _meeting: bool = false
var _reach_a: float = 0.0
var _reach_b: float = 0.0
var _fade: float = 0.0
var _flash: float = 0.0
var _material_a: StandardMaterial3D
var _material_b: StandardMaterial3D
var _center_material: StandardMaterial3D

@onready var _groove: MeshInstance3D = $Groove
@onready var _beam_a: MeshInstance3D = $BeamA
@onready var _beam_b: MeshInstance3D = $BeamB
@onready var _center: MeshInstance3D = $Center
@onready var _spark: OmniLight3D = $Spark


func _ready() -> void:
	if voice_a == null or voice_b == null:
		push_error("ResonanceLink: voice_a와 voice_b를 모두 연결해야 합니다.")
		set_process(false)
		set_physics_process(false)
		return
	_place_between_voices()
	_material_a = _glow_material(voice_a.glow_color)
	_material_b = _glow_material(voice_b.glow_color)
	_center_material = _glow_material(voice_a.glow_color.lerp(voice_b.glow_color, 0.5))
	_beam_a.material_override = _material_a
	_beam_b.material_override = _material_b
	_center.material_override = _center_material
	_spark.light_color = _center_material.emission
	voice_a.responded.connect(_on_voice_responded.bind(true))
	voice_b.responded.connect(_on_voice_responded.bind(false))
	_apply_visual()


func _physics_process(delta: float) -> void:
	if is_linked or _wave_id < 0 or _meeting:
		return
	_clock += delta
	_reach_a = _reach(_arrival_a)
	_reach_b = _reach(_arrival_b)
	if _arrival_a >= 0.0 and _arrival_b >= 0.0 and _reach_a + _reach_b >= _length:
		_meet()


func _process(delta: float) -> void:
	_flash *= exp(-3.0 * delta)
	if is_linked:
		_fade = 1.0
	elif _meeting or _is_lonely_beam_done():
		_fade = move_toward(_fade, 0.0, delta / fade_time)
	_apply_visual()


func _on_voice_responded(wave_id: int, is_a: bool) -> void:
	if is_linked:
		return
	if wave_id != _wave_id:
		_wave_id = wave_id
		_clock = 0.0
		_arrival_a = -1.0
		_arrival_b = -1.0
		_reach_a = 0.0
		_reach_b = 0.0
		_meeting = false
		_fade = 1.0
	if is_a:
		_arrival_a = _clock
	else:
		_arrival_b = _clock


func _meet() -> void:
	_meeting = true
	# 프레임 사이에 겹친 길이를 덜어 정확한 만남의 자리를 구한다.
	var overlap: float = (_reach_a + _reach_b - _length) * 0.5
	_reach_a -= overlap
	_reach_b -= overlap
	_flash = 1.0
	_spark.position.x = _reach_a - _length * 0.5
	var time_gap: float = _arrival_b - _arrival_a
	met.emit(time_gap)
	if absf(time_gap) <= tolerance:
		is_linked = true
		_reach_a = _length * 0.5
		_reach_b = _length * 0.5
		_spark.position.x = 0.0
		voice_a.wake()
		voice_b.wake()
		linked.emit()


func _reach(arrival: float) -> float:
	return 0.0 if arrival < 0.0 else minf((_clock - arrival) * beam_speed, _length)


## 한쪽만 울려서 빛줄기가 혼자 끝까지 갔는지 확인한다.
func _is_lonely_beam_done() -> bool:
	return maxf(_reach_a, _reach_b) >= _length


func _place_between_voices() -> void:
	var a: Vector3 = voice_a.global_position
	var b: Vector3 = voice_b.global_position
	_length = a.distance_to(b)
	global_position = (a + b) * 0.5
	var axis: Vector3 = (b - a).normalized()
	rotation = Vector3(0.0, atan2(-axis.z, axis.x), 0.0)
	_groove.scale.x = _length
	# 중앙 고리의 크기가 곧 허용 오차다. 고리 안에서 만나면 이어진다.
	var ring: float = maxf(tolerance * beam_speed * 0.5, 0.2)
	_center.scale = Vector3(ring, 1.0, ring)


func _apply_visual() -> void:
	_draw_beam(_beam_a, _reach_a, -1.0)
	_draw_beam(_beam_b, _reach_b, 1.0)
	_material_a.emission_energy_multiplier = 0.8 * _fade + _flash * 1.2
	_material_b.emission_energy_multiplier = 0.8 * _fade + _flash * 1.2
	_center_material.emission_energy_multiplier = (
			1.0 if is_linked else 0.25) + (_flash * 1.5 if is_linked else 0.0)
	_spark.light_energy = _flash * 5.0 + (1.2 if is_linked else 0.0)


func _draw_beam(beam: MeshInstance3D, reach: float, side: float) -> void:
	beam.visible = reach > 0.01 and _fade > 0.01
	if not beam.visible:
		return
	# 사라질 때는 가늘어진다.
	beam.scale = Vector3(reach, 1.0, maxf(_fade, 0.05))
	beam.position.x = side * (_length - reach) * 0.5


func _glow_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.17, 0.2)
	material.emission_enabled = true
	material.emission = color
	return material
