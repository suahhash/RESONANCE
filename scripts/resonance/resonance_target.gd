class_name ResonanceTarget
extends Node3D
## 공명에 반응하는 소리 오브젝트. 파동이 닿을 때마다 울리고, 처음 닿았을 때 깨어난다.

## 파동이 닿을 때마다 발생한다.
signal responded(wave_id: int)
## 처음 깨어날 때 한 번만 발생한다.
signal activated(target: ResonanceTarget)

enum State { DORMANT, ACTIVATED }

const GROUP: StringName = &"resonance_targets"

## 파동 도착을 계산할 높이(m).
@export var resonance_height: float = 1.0
@export var glow_color: Color = Color(0.45, 0.95, 0.88)

@export_group("Sound")
## 임시음의 높이(Hz).
@export_range(80.0, 1200.0, 1.0) var tone_hz: float = 440.0
## 비워 두면 코드로 합성한 임시음을 쓴다.
@export var voice_stream: AudioStream

var state: State = State.DORMANT

var _last_wave_id: int = -1
var _pulse: float = 0.0
var _awake: float = 0.0
var _time: float = 0.0
var _material: StandardMaterial3D

@onready var _tines: Node3D = $Tines
@onready var _light: OmniLight3D = $Light
@onready var _voice: AudioStreamPlayer3D = $Voice


func _ready() -> void:
	add_to_group(GROUP)
	_voice.stream = voice_stream if voice_stream != null else ToneSynth.bell(tone_hz, 2.6)
	# 대상마다 따로 빛나도록 재질을 각자 만든다.
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.2, 0.22, 0.24)
	_material.roughness = 0.5
	_material.emission_enabled = true
	_material.emission = glow_color
	for child: Node in _tines.get_children():
		(child as MeshInstance3D).material_override = _material
	_light.light_color = glow_color
	_apply_visual()


func _process(delta: float) -> void:
	_time += delta
	_pulse *= exp(-1.8 * delta)
	_awake = move_toward(_awake, 1.0 if state == State.ACTIVATED else 0.0, delta * 1.5)
	_apply_visual()


func get_resonance_point() -> Vector3:
	return global_position + Vector3.UP * resonance_height


## 같은 파동이 두 번 전달되어도 한 번만 반응한다.
func receive_wave(wave_id: int) -> void:
	if wave_id == _last_wave_id:
		return
	_last_wave_id = wave_id
	_pulse = 1.0
	_voice.play()
	responded.emit(wave_id)
	if state == State.DORMANT:
		state = State.ACTIVATED
		activated.emit(self)


func _apply_visual() -> void:
	# 잠든 상태에서도 아주 약하게 숨 쉬듯 빛나 존재를 알린다.
	var breath: float = 0.35 + 0.25 * sin(_time * 1.6)
	_material.emission_energy_multiplier = lerpf(breath, 1.6, _awake) + _pulse * 3.0
	_light.light_energy = lerpf(breath * 0.5, 1.6, _awake) + _pulse * 3.0
	# 색을 구별하지 못해도 알 수 있도록 떨림과 형태 변화를 함께 준다.
	var spread: float = 0.16 * _awake
	var shake: float = sin(_time * 42.0) * 0.07 * _pulse
	for i: int in _tines.get_child_count():
		(_tines.get_child(i) as Node3D).rotation.z = -(i - 1) * spread + shake
