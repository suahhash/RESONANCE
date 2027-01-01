class_name WorldRestorer
extends Node
## 퍼즐이 풀리면 깨어난 대상에서부터 색이 번져 나가고,
## 그 색이 통로에 닿는 순간 통로가 열린다.

signal passage_opened
## 색이 번지기 시작한 순간. 창문, 가로등, 비가 거리와 속도로 저마다의 때를 계산한다.
signal restoration_started(origin: Vector3, speed: float)

## 구역 번호. 도시의 창문과 가로등이 이 번호로 자기 구역을 찾는다.
@export var region: int = 0
@export var puzzle: PuzzleController
## 색이 번지기 시작하는 곳.
@export var source: Node3D
@export var gate: Node3D
## 색이 돌아올 지형 재질. 구역마다 다른 재질을 쓰면 구역별로 복원된다.
@export var materials: Array[ShaderMaterial] = []
@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
## 통로 너머를 밝히는 빛.
@export var beyond_light: Light3D

@export_group("Restoration")
## 색이 번지는 속도(m/s).
@export_range(1.0, 30.0, 0.5) var spread_speed: float = 6.5
## 색이 번지는 최대 거리(m). 맵 전체를 덮을 만큼 크게 둔다.
@export var spread_radius: float = 60.0
@export var restored_sky: Color = Color(0.43, 0.56, 0.61)
@export var restored_sun: Color = Color(1.0, 0.91, 0.78)
@export_range(0.0, 4.0, 0.05) var restored_sun_energy: float = 0.8
@export var restored_ambient: Color = Color(0.5, 0.56, 0.8)
@export_range(0.0, 4.0, 0.05) var restored_ambient_energy: float = 0.5
## 하늘이 밝아지는 정도. 0은 한밤중, 0.5는 푸른 새벽, 1은 여명.
@export_range(0.0, 1.0, 0.05) var restored_dawn: float = 0.5

@export_group("Gate")
## 통로가 내려가는 깊이(m)와 걸리는 시간(초).
@export var gate_drop: float = 3.7
@export_range(0.1, 10.0, 0.1) var gate_open_time: float = 2.4

var is_restoring: bool = false
var is_passage_open: bool = false

var _radius: float = 0.0
var _gate_distance: float = 0.0
var _environment: Environment
var _start_sky: Color
var _start_sun: Color
var _start_sun_energy: float
var _beyond_energy: float
var _start_ambient: Color
var _start_ambient_energy: float
var _start_dawn: float
var _sky: ShaderMaterial

@onready var _gate_voice: AudioStreamPlayer = $GateVoice


func _enter_tree() -> void:
	add_to_group("world_restorer_%d" % region)


## 이 구역을 맡은 노드를 찾는다. 없으면 null.
static func for_region(tree: SceneTree, number: int) -> WorldRestorer:
	return tree.get_first_node_in_group("world_restorer_%d" % number) as WorldRestorer


func _ready() -> void:
	_set_material_parameter(&"restore_radius", 0.0)
	_gate_voice.stream = ToneSynth.soft_tone(98.0, 3.0)
	if puzzle == null or source == null or gate == null:
		push_error("WorldRestorer: puzzle, source, gate를 모두 연결해야 합니다.")
		return
	puzzle.puzzle_solved.connect(_on_puzzle_solved)
	if beyond_light != null:
		_beyond_energy = beyond_light.light_energy
		beyond_light.light_energy = 0.0


func _physics_process(delta: float) -> void:
	if not is_restoring:
		return
	_radius = minf(_radius + spread_speed * delta, spread_radius)
	_set_material_parameter(&"restore_radius", _radius)
	_set_material_parameter(&"restore_edge",
			1.0 - smoothstep(0.5, 1.0, _radius / spread_radius))
	_apply_atmosphere(smoothstep(0.0, 1.0, _radius / spread_radius))
	if not is_passage_open and _radius >= _gate_distance:
		_open_passage()
	if _radius >= spread_radius:
		is_restoring = false


func _on_puzzle_solved(_puzzle_id: StringName) -> void:
	if is_restoring or is_passage_open:
		return
	is_restoring = true
	_gate_distance = source.global_position.distance_to(gate.global_position)
	_set_material_parameter(&"restore_origin", source.global_position)
	# 앞 구역이 바꾼 하늘과 햇빛에서 이어서 변하도록 지금 값을 기억한다.
	# 씬의 Environment는 "씬에 로컬" 설정이라 재시작하면 원래대로 돌아온다.
	if world_environment != null:
		_environment = world_environment.environment
		_start_sky = _environment.background_color
		_start_ambient = _environment.ambient_light_color
		_start_ambient_energy = _environment.ambient_light_energy
		if _environment.sky != null:
			_sky = _environment.sky.sky_material as ShaderMaterial
			_start_dawn = _sky.get_shader_parameter(&"dawn")
	if sun != null:
		_start_sun = sun.light_color
		_start_sun_energy = sun.light_energy
	restoration_started.emit(source.global_position, spread_speed)


func _open_passage() -> void:
	is_passage_open = true
	_gate_voice.play()
	var tween: Tween = create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(gate, "position:y", gate.position.y - gate_drop, gate_open_time)
	if beyond_light != null:
		tween.parallel().tween_property(
				beyond_light, "light_energy", _beyond_energy, gate_open_time)
	passage_opened.emit()


func _set_material_parameter(parameter: StringName, value: Variant) -> void:
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(parameter, value)


func _apply_atmosphere(amount: float) -> void:
	if _environment != null:
		var sky: Color = _start_sky.lerp(restored_sky, amount)
		_environment.background_color = sky
		_environment.fog_light_color = sky
		_environment.ambient_light_color = _start_ambient.lerp(restored_ambient, amount)
		_environment.ambient_light_energy = lerpf(
				_start_ambient_energy, restored_ambient_energy, amount)
	if _sky != null:
		_sky.set_shader_parameter(&"dawn", lerpf(_start_dawn, restored_dawn, amount))
	if sun != null:
		sun.light_color = _start_sun.lerp(restored_sun, amount)
		sun.light_energy = lerpf(_start_sun_energy, restored_sun_energy, amount)
