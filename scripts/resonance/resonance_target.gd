class_name ResonanceTarget
extends Node3D
## 공명에 반응하는 소리 오브젝트.
## 멀리서 온 파동에는 약하게 떨리기만 하고, 가까이에서 같은 높이로 공명해야 깨어난다.

## 파동이 닿을 때마다 발생한다.
signal responded(wave_id: int)
## 처음 깨어날 때 한 번만 발생한다.
signal activated(target: ResonanceTarget)

enum State { DORMANT, ACTIVATED }

const GROUP: StringName = &"resonance_targets"

## 깨우지 못한 파동에 대한 반응의 세기와 음량(dB).
const WEAK_PULSE: float = 0.3
const WEAK_VOLUME_DB: float = -16.0

## 파동 도착을 계산할 높이(m).
@export var resonance_height: float = 1.0

@export_group("Activation Zone")
## 끄면 혼자서는 깨어나지 않고 울리기만 한다. 다른 소리와 이어져야 깨어난다(ResonanceLink).
@export var wakes_alone: bool = true
## 깨우려면 이 수평 거리(m) 안에서 공명해야 한다.
@export_range(0.5, 20.0, 0.1) var activation_radius: float = 2.5
## 깨우려면 높이 차이가 이 값(m)보다 작아야 한다. 아래층이나 옆 바닥에서 열리는 것을 막는다.
@export_range(0.1, 10.0, 0.1) var activation_height: float = 1.0

@export_group("Look")
@export var glow_color: Color = Color(0.45, 0.95, 0.88)
## 막대의 굵기와 높이 비율. 낮은 소리는 굵고 짧게, 높은 소리는 가늘고 길게.
@export var tine_scale: Vector3 = Vector3.ONE

@export_group("Sound")
## 울릴 때 나는 소리. 대상마다 다른 음을 넣는다.
@export var voice_stream: AudioStream

var state: State = State.DORMANT
## 지금의 발광 세기. 연결된 문이 같은 값으로 빛난다.
var glow_energy: float = 0.0
var glow_light_energy: float = 0.0

var _last_wave_id: int = -1
var _pulse: float = 0.0
var _awake: float = 0.0
var _time: float = 0.0
var _material: StandardMaterial3D

@onready var _tines: Node3D = $Tines
@onready var _light: OmniLight3D = $Light
@onready var _voice: AudioStreamPlayer3D = $Voice
@onready var _full_volume_db: float = _voice.volume_db


func _ready() -> void:
	add_to_group(GROUP)
	_voice.stream = voice_stream
	for child: Node in _tines.get_children():
		(child as MeshInstance3D).material_override = get_glow_material()
	_tines.scale = tine_scale
	_light.light_color = glow_color
	_apply_visual()


func _process(delta: float) -> void:
	_time += delta
	_pulse *= exp(-1.8 * delta)
	_awake = move_toward(_awake, 1.0 if state == State.ACTIVATED else 0.0, delta * 1.5)
	_apply_visual()


func get_resonance_point() -> Vector3:
	return global_position + Vector3.UP * resonance_height


## 막대의 발광 재질. 문에도 같은 재질을 써서 항상 똑같이 빛나게 한다.
## 대상마다 따로 빛나도록 처음 요청될 때 각자 만든다.
func get_glow_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.2, 0.22, 0.24)
		_material.roughness = 0.5
		_material.emission_enabled = true
		_material.emission = glow_color
	return _material


## 공명이 시작된 곳이 깨울 수 있는 영역 안인지 확인한다.
func is_in_activation_zone(origin: Vector3) -> bool:
	var offset: Vector3 = origin - get_resonance_point()
	return (absf(offset.y) <= activation_height
			and Vector2(offset.x, offset.z).length() <= activation_radius)


## 같은 파동이 두 번 전달되어도 한 번만 반응한다.
func receive_wave(wave_id: int, origin: Vector3) -> void:
	if wave_id == _last_wave_id:
		return
	_last_wave_id = wave_id
	var can_wake: bool = is_in_activation_zone(origin)
	# 이미 깨어났거나 짝이 필요한 대상은 어디서 공명해도 온전히 울린다.
	var full: bool = can_wake or not wakes_alone or state == State.ACTIVATED
	_pulse = 1.0 if full else WEAK_PULSE
	_voice.volume_db = _full_volume_db + (0.0 if full else WEAK_VOLUME_DB)
	_voice.play()
	responded.emit(wave_id)
	if can_wake and wakes_alone:
		wake()


## 대상을 깨운다. 이미 깨어 있으면 아무 일도 하지 않는다.
func wake() -> void:
	if state == State.ACTIVATED:
		return
	state = State.ACTIVATED
	_pulse = 1.0
	activated.emit(self)


func _apply_visual() -> void:
	# 잠든 상태에서도 아주 약하게 숨 쉬듯 빛나 존재를 알린다.
	var breath: float = 0.35 + 0.25 * sin(_time * 1.6)
	glow_energy = lerpf(breath, 1.6, _awake) + _pulse * 3.0
	glow_light_energy = lerpf(breath * 0.5, 1.6, _awake) + _pulse * 3.0
	_material.emission_energy_multiplier = glow_energy
	_light.light_energy = glow_light_energy
	# 색을 구별하지 못해도 알 수 있도록 떨림과 형태 변화를 함께 준다.
	var spread: float = 0.16 * _awake
	var shake: float = sin(_time * 42.0) * 0.07 * _pulse
	for i: int in _tines.get_child_count():
		(_tines.get_child(i) as Node3D).rotation.z = -(i - 1) * spread + shake
