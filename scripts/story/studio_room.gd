class_name StudioRoom
extends Node3D
## 작업실의 시간. 비가 내리고 시계가 가다가, 침묵이 오면 모두 그 자리에 멈춘다.

@export var rain_window: MeshInstance3D
@export var second_hand: Node3D
@export var lamps: Array[OmniLight3D] = []
@export var window_light: Light3D
@export var world_environment: WorldEnvironment
## 창밖: 건너편 집의 창문들과 떨어지는 비, 거리의 등.
@export var neighbours: CityWindows
@export var outside_rain: GPUParticles3D
@export var street_lamp: Light3D
## 불빛 속에 떠다니는 먼지.
@export var dust: Array[GPUParticles3D] = []

## 거짓이면 비와 시계가 멈춘다.
var is_time_flowing: bool = true

var _time: float = 0.0
var _rain_material: ShaderMaterial

@onready var _rain: AudioStreamPlayer = $Rain
@onready var _clock: AudioStreamPlayer3D = $Clock


func _ready() -> void:
	_rain_material = rain_window.mesh.surface_get_material(0) as ShaderMaterial
	_rain.stream = _looped(_rain.stream)
	_clock.stream = _looped(_clock.stream)
	_rain.play()
	_clock.play()


func _process(delta: float) -> void:
	if not is_time_flowing:
		return
	_time += delta
	_rain_material.set_shader_parameter(&"rain_time", _time)
	# 초침은 똑딱 소리에 맞춰 1초마다 튕기듯 움직인다.
	var tick: float = floorf(_time) + smoothstep(0.0, 0.12, fposmod(_time, 1.0))
	second_hand.rotation.z = -tick * TAU / 60.0


## 생활음을 지금보다 작게 줄인다.
func quiet_down(amount_db: float, seconds: float) -> void:
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_rain, "volume_db", _rain.volume_db + amount_db, seconds)
	tween.tween_property(_clock, "volume_db", _clock.volume_db + amount_db, seconds)


## 모든 소리와 움직임이 그 자리에서 멎는다.
func stop_time() -> void:
	is_time_flowing = false
	_rain.stop()
	_clock.stop()
	# 떨어지던 빗줄기도 허공에 멈춘다.
	if outside_rain != null:
		outside_rain.speed_scale = 0.0
	# 불빛 속의 먼지도 그 자리에 멈춘다.
	for motes: GPUParticles3D in dust:
		motes.speed_scale = 0.0


## 빛이 천천히 사라진다.
func fade_lights(seconds: float) -> void:
	var environment: Environment = world_environment.environment
	var tween: Tween = create_tween().set_parallel()
	for lamp: OmniLight3D in lamps:
		tween.tween_property(lamp, "light_energy", 0.0, seconds)
	for motes: GPUParticles3D in dust:
		tween.tween_property(motes, "transparency", 1.0, seconds * 0.8)
	if neighbours != null:
		neighbours.put_out(seconds * 0.8)
	# 가로등 하나는 희미하게 남는다. 침묵의 공간에서 처음 보는 불빛이 바로 이것이다.
	if street_lamp != null:
		tween.tween_property(street_lamp, "light_energy", street_lamp.light_energy * 0.4, seconds)
	tween.tween_property(window_light, "light_energy", 0.0, seconds * 1.2)
	tween.tween_property(environment, "ambient_light_energy", 0.03, seconds)


func is_silent() -> bool:
	return not _rain.playing and not _clock.playing


func _looped(stream: AudioStream) -> AudioStream:
	var copy: AudioStreamOggVorbis = stream.duplicate() as AudioStreamOggVorbis
	if copy == null:
		push_warning("StudioRoom: OGG가 아닌 소리는 가져오기 설정에서 반복을 켜야 합니다.")
		return stream
	copy.loop = true
	return copy
