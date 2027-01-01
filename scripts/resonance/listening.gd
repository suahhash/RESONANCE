class_name Listening
extends Node3D
## 귀 기울이기. 버튼을 누르는 동안 세상이 물러나고, 아직 잠든 소리의 방향이 드러난다.
## 귀(좌우로 나뉘는 부름), 눈(바닥의 물결과 발밑의 고리), 몸(고개)으로 같은 방향을 알려 준다.
## 퍼즐 판정에는 관여하지 않는다. 쓰지 않아도 끝까지 진행할 수 있다.

## 처음으로 충분히 귀를 기울였을 때 한 번만 발생한다.
signal first_listened

const MUSIC_BUS: StringName = &"Music"
const AMBIENCE_BUS: StringName = &"Ambience"
const OPEN_CUTOFF: float = 20000.0
## 바닥에 물결을 그릴 수 있는 소리의 수. 셰이더의 listen_a, listen_b와 짝이다.
const SLOTS: Array[String] = ["a", "b"]

@export var player: PlayerController
@export var animator: CharacterAnimator
@export var veil: ColorRect

@export_group("Feel")
## 귀를 기울이는 동안의 이동 속도 배율. 1이면 느려지지 않는다.
@export_range(0.1, 1.0, 0.05) var move_ratio: float = 0.5
## 세상이 물러나고 돌아오는 시간(초).
@export_range(0.05, 3.0, 0.05) var fade_in_time: float = 0.5
@export_range(0.05, 3.0, 0.05) var fade_out_time: float = 0.8
## 화면 가장자리가 어두워지는 정도.
@export_range(0.0, 1.0, 0.05) var veil_strength: float = 0.5

@export_group("Hearing")
## 이보다(m) 먼 소리는 들리지 않는다.
@export var hearing_range: float = 45.0
## 바로 앞과 가장 먼 곳에서의 부름 크기(dB).
@export_range(-40.0, 6.0, 0.5) var near_volume_db: float = -5.0
@export_range(-60.0, 0.0, 0.5) var far_volume_db: float = -19.0
## 부름이 들리는 동안 음악과 바람이 줄어드는 정도(dB)와 먹먹해지는 높이(Hz).
@export_range(-40.0, 0.0, 0.5) var duck_db: float = -14.0
@export_range(100.0, 8000.0, 50.0) var duck_cutoff: float = 700.0
## 바닥의 물결이 번져 오는 속도(m/s).
@export_range(0.5, 20.0, 0.5) var ripple_speed: float = 4.0

## 지금 귀를 기울인 정도(0~1).
var amount: float = 0.0
## 끄면 쓸 수 없다. 공명을 배우기 전의 장면에서 쓴다.
var is_enabled: bool = true

var _levels: Dictionary[ResonanceTarget, float] = {}
var _music_duck: float = 0.0
var _phase: float = 0.0
var _has_listened: bool = false


func _ready() -> void:
	# 일시정지하면 부름이 뚝 끊기지 않고 서서히 멎도록, 멈춘 동안에도 움직인다.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply()


func _exit_tree() -> void:
	amount = 0.0
	_music_duck = 0.0
	_levels.clear()
	_apply_buses()
	for slot: String in SLOTS:
		RenderingServer.global_shader_parameter_set("listen_" + slot, Vector4.ZERO)


func _process(delta: float) -> void:
	var wanted: bool = is_listening()
	# 다 돌아온 다음 프레임부터 쉰다. 마지막 한 번은 꼭 적용해야 효과가 남지 않는다.
	if not wanted and amount <= 0.0 and _music_duck <= 0.0 and _levels.is_empty():
		return
	amount = move_toward(amount, 1.0 if wanted else 0.0,
			delta / (fade_in_time if wanted else fade_out_time))
	if amount >= 1.0 and not _has_listened:
		_has_listened = true
		first_listened.emit()
	_phase += delta * ripple_speed
	var calling: bool = _update_levels(wanted, delta)
	# 찾을 소리가 남아 있지 않으면 음악을 가리지 않는다. 그때는 되찾은 음악에 귀를 기울인다.
	_music_duck = move_toward(_music_duck, amount if calling else 0.0, delta / fade_in_time)
	_apply()


## 지금 귀를 기울이고 있는지.
func is_listening() -> bool:
	return (is_enabled and not get_tree().paused and Input.is_action_pressed(&"listen")
			and player != null and player.input_enabled)


## 지금 들리는 정도(0~1). 들리지 않으면 0.
func get_level(target: ResonanceTarget) -> float:
	return _levels.get(target, 0.0)


## 가장 가까운 부름. 없으면 null.
func get_nearest() -> ResonanceTarget:
	var nearest: ResonanceTarget = null
	for target: ResonanceTarget in _levels:
		if target.can_call() and (nearest == null
				or _distance(target) < _distance(nearest)):
			nearest = target
	return nearest


func _update_levels(wanted: bool, delta: float) -> bool:
	var calling: bool = false
	for node: Node in get_tree().get_nodes_in_group(ResonanceTarget.GROUP):
		var target: ResonanceTarget = node as ResonanceTarget
		if target == null:
			continue
		var heard: bool = wanted and target.can_call() and _distance(target) <= hearing_range
		calling = calling or heard
		var level: float = move_toward(get_level(target), 1.0 if heard else 0.0,
				delta / (fade_in_time if heard else fade_out_time))
		if level > 0.0:
			_levels[target] = level
		else:
			_levels.erase(target)
		var far: float = clampf(_distance(target) / hearing_range, 0.0, 1.0)
		target.set_call(level, lerpf(near_volume_db, far_volume_db, sqrt(far)))
	return calling


func _apply() -> void:
	_apply_buses()
	_apply_floor()
	if veil != null:
		veil.visible = amount > 0.001
		veil.modulate.a = smoothstep(0.0, 1.0, amount) * veil_strength
	if animator != null:
		var nearest: ResonanceTarget = get_nearest()
		animator.attention = smoothstep(0.0, 1.0, amount) if nearest != null else 0.0
		if nearest != null:
			animator.attention_point = nearest.get_resonance_point()


func _apply_buses() -> void:
	_muffle(MUSIC_BUS, _music_duck)
	_muffle(AMBIENCE_BUS, amount)


## 버스 음량은 설정 화면의 몫이라 건드리지 않고, 버스에 달린 효과로만 줄인다.
func _muffle(bus_name: StringName, strength: float) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	for i: int in AudioServer.get_bus_effect_count(bus):
		var effect: AudioEffect = AudioServer.get_bus_effect(bus, i)
		if effect is AudioEffectLowPassFilter:
			# 사람의 귀에 고르게 들리도록 음높이 비율로 낮춘다.
			(effect as AudioEffectLowPassFilter).cutoff_hz = (
					OPEN_CUTOFF * pow(duck_cutoff / OPEN_CUTOFF, strength))
		elif effect is AudioEffectAmplify:
			(effect as AudioEffectAmplify).volume_db = duck_db * strength
		else:
			continue
		AudioServer.set_bus_effect_enabled(bus, i, strength > 0.001)


func _apply_floor() -> void:
	if player == null or not is_inside_tree():
		return
	RenderingServer.global_shader_parameter_set(&"listen_center",
			player.get_global_transform_interpolated().origin)
	RenderingServer.global_shader_parameter_set(&"listen_phase", _phase)
	var targets: Array[ResonanceTarget] = _levels.keys()
	for i: int in SLOTS.size():
		var source: Vector4 = Vector4.ZERO
		if i < targets.size():
			var target: ResonanceTarget = targets[i]
			var at: Vector3 = target.global_position
			source = Vector4(at.x, at.y, at.z, smoothstep(0.0, 1.0, _levels[target]))
			RenderingServer.global_shader_parameter_set("listen_color_" + SLOTS[i],
					Vector3(target.glow_color.r, target.glow_color.g, target.glow_color.b))
			RenderingServer.global_shader_parameter_set(
					"listen_spacing_" + SLOTS[i], target.call_spacing)
		RenderingServer.global_shader_parameter_set("listen_" + SLOTS[i], source)


func _distance(target: ResonanceTarget) -> float:
	return global_position.distance_to(target.get_resonance_point())
