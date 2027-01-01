class_name CharacterAnimator
extends Node3D
## 주인공의 자세와 걸음.
## 사람이 걷고 뛸 때의 관절 각도를 한 걸음 주기로 적어 두고, 속도에 맞춰 섞고 빠르기를 정한다.
## 발이 땅에 닿아 있는 동안 몸이 나아간 거리만큼만 발이 뒤로 가므로 미끄러져 보이지 않는다.

## 발뒤꿈치가 땅에 닿는 순간. strength는 0(살살)~1(힘차게).
signal foot_struck(strength: float)

# 한 주기: 0은 발뒤꿈치가 닿는 순간, 1은 같은 발이 다시 닿기 직전. x는 시점, y는 각도(도).
# 엉덩이는 앞으로 드는 쪽, 무릎은 굽히는 쪽, 발목은 발끝을 드는 쪽이 양수다.
const WALK: Dictionary[String, Array] = {
	"hip": [[0, 19.2], [0.1, 19.1], [0.3, 3.9], [0.5, -14.8], [0.58, -10.8], [0.7, 8.3], [0.84, 24.8], [0.93, 26.7]],
	"knee": [[0, 6.7], [0.13, 16.8], [0.28, 9.2], [0.42, 6.2], [0.52, 19.4], [0.62, 42.8], [0.72, 57.8], [0.84, 32.1], [0.95, 3.6]],
	"ankle": [[0, 2.1], [0.07, -4.6], [0.25, 3.9], [0.44, 10.2], [0.54, -0.6], [0.62, -17.3], [0.74, -3.0], [0.88, 2.0]],
}
const RUN: Dictionary[String, Array] = {
	"hip": [[0.0, 33.0], [0.12, 24.0], [0.24, 5.0], [0.36, -13.0], [0.46, -9.0], [0.6, 16.0], [0.76, 41.0], [0.9, 40.0]],
	"knee": [[0.0, 16.0], [0.13, 37.0], [0.26, 24.0], [0.36, 17.0], [0.48, 48.0], [0.62, 84.0], [0.75, 78.0], [0.9, 34.0]],
	"ankle": [[0.0, 4.0], [0.14, 18.0], [0.26, 6.0], [0.37, -20.0], [0.5, -12.0], [0.7, 0.0], [0.9, 5.0]],
}
## 한 주기 가운데 발이 땅에 닿아 있는 비율.
const WALK_CONTACT: float = 0.6
const RUN_CONTACT: float = 0.37
const SAMPLES: int = 96

@export var body: PlayerController

@export_group("Posture")
## 구부정한 정도. 1이면 캐릭터 시트의 네 번째 자세, 0이면 곧게 선다.
@export_range(0.0, 1.0, 0.05) var slump: float = 1.0

## 귀를 기울이는 정도(0~1)와 그쪽. 고개를 들어 그쪽으로 돌린다.
var attention: float = 0.0
var attention_point: Vector3

## 고개를 더 숙인 정도. 1이면 발치를 보고, 음수면 고개를 든다. 걸을 때는 0으로 둔다.
@export_range(-1.0, 1.0, 0.05) var bow: float = 0.0

@export_group("Gait")
## 이 속도(m/s)까지는 걷고, 그 뒤로 뛰는 동작이 섞인다.
@export var walk_until: float = 2.3
## 이 속도(m/s)부터는 완전히 뛴다.
@export var run_from: float = 3.6
## 보폭. 1보다 크면 성큼성큼, 작으면 종종걸음.
@export_range(0.6, 1.5, 0.05) var stride: float = 1.1
## 뛸 때 몸이 떠오르는 높이(m).
@export_range(0.0, 0.15, 0.005) var bounce: float = 0.02

var _skeleton: Skeleton3D
var _bones: Dictionary[String, int] = {}
var _curves: Dictionary[String, PackedFloat32Array] = {}
var _speed: float = 0.0
var _dash: float = 0.0
var _turn_lean: float = 0.0
var _last_yaw: float = 0.0
var _phase: float = 0.0
var _time: float = 0.0
var _thigh: float = 0.0
var _shin: float = 0.0
var _ankle_height: float = 0.0
var _hips_rest: Vector3
var _hips_height: float = 0.0
var _walk_length: float = 1.0
var _run_length: float = 2.0
var _inhale: float = 0.0
var _look: float = 0.0
var _posture_tween: Tween
var _head_tween: Tween


func _ready() -> void:
	var found: Array[Node] = find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		push_warning("CharacterAnimator: 뼈대가 없어 움직임을 만들지 않습니다.")
		set_process(false)
		return
	_skeleton = found[0] as Skeleton3D
	for i: int in _skeleton.get_bone_count():
		_bones[_skeleton.get_bone_name(i)] = i
	_hips_rest = _skeleton.get_bone_rest(_bones["hips"]).origin
	_thigh = _skeleton.get_bone_rest(_bones["lower_leg_L"]).origin.length()
	_shin = _skeleton.get_bone_rest(_bones["foot_L"]).origin.length()
	_ankle_height = _skeleton.get_bone_global_rest(_bones["foot_L"]).origin.y
	for joint: String in WALK:
		_curves["walk_" + joint] = _smooth_cycle(WALK[joint])
		_curves["run_" + joint] = _smooth_cycle(RUN[joint])
	_walk_length = _stride_length("walk_", WALK_CONTACT)
	_run_length = _stride_length("run_", RUN_CONTACT)
	_last_yaw = global_rotation.y
	_pose(1.0)


func _process(delta: float) -> void:
	_time += delta
	var goal: float = 0.0
	if body != null:
		goal = Vector2(body.velocity.x, body.velocity.z).length()
	_speed = lerpf(_speed, goal, 1.0 - exp(-11.0 * delta))
	_dash = lerpf(_dash, 1.0 if body != null and body.is_dashing else 0.0, 1.0 - exp(-7.0 * delta))
	# 방향을 틀 때는 안쪽으로 살짝 기운다.
	var yaw_speed: float = angle_difference(_last_yaw, global_rotation.y) / maxf(delta, 0.001)
	_last_yaw = global_rotation.y
	_turn_lean = lerpf(_turn_lean, clampf(yaw_speed * 0.03, -0.14, 0.14) * get_walk_amount(),
			1.0 - exp(-6.0 * delta))

	var look_goal: float = 0.0
	if attention > 0.0:
		# 뼈대는 +Z를 바라본다. 목이 돌아가는 만큼만 돌린다.
		var local: Vector3 = _skeleton.to_local(attention_point)
		look_goal = clampf(atan2(local.x, local.z), -1.15, 1.15) * attention
	_look = lerpf(_look, look_goal, 1.0 - exp(-5.0 * delta))

	var before: float = _phase
	_phase = fposmod(_phase + _speed / get_stride_length() * delta, 1.0)
	_pose(delta)
	# 왼발은 0, 오른발은 0.5에서 땅에 닿는다.
	if goal > 0.3 and get_walk_amount() > 0.35 and (_phase < before or (before < 0.5 and _phase >= 0.5)):
		foot_struck.emit(clampf(remap(_speed, 1.0, 4.8, 0.3, 1.0), 0.0, 1.0))


## 숨을 크게 들이쉬며 몸을 편다. 가슴이 먼저 올라오고, 내쉬면서 새 자세에 머문다.
func stand_taller(new_slump: float, seconds: float, delay: float = 0.0) -> void:
	if _posture_tween != null:
		_posture_tween.kill()
	_posture_tween = create_tween()
	_posture_tween.tween_interval(maxf(delay, 0.001))
	_posture_tween.tween_property(self, "slump", clampf(new_slump, 0.0, 1.0), seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_posture_tween.parallel().tween_property(self, "_inhale", 1.0, seconds * 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_posture_tween.parallel().tween_property(self, "_inhale", 0.0, seconds * 0.55) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(seconds * 0.45)


## 고개를 숙이거나 든다. 값은 bow와 같다.
func move_head(new_bow: float, seconds: float) -> void:
	if _head_tween != null:
		_head_tween.kill()
	_head_tween = create_tween()
	_head_tween.tween_property(self, "bow", clampf(new_bow, -1.0, 1.0), seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 얼굴 한가운데의 위치.
func get_face_position() -> Vector3:
	return (_skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["head"])) * Vector3(0.0, 0.12, 0.05)


## 지금 걷는 정도. 0이면 서 있고 1이면 완전히 걷는다.
func get_walk_amount() -> float:
	return smoothstep(0.1, 1.2, _speed)


## 뛰는 동작이 섞인 정도.
func get_run_amount() -> float:
	return smoothstep(walk_until, run_from, _speed)


## 두 걸음(왼발과 오른발) 동안 나아가는 거리(m).
func get_stride_length() -> float:
	# 천천히 걸을 때는 보폭도 줄인다.
	return lerpf(_walk_length, _run_length, get_run_amount()) * _amplitude()


func _amplitude() -> float:
	return stride * lerpf(0.62, 1.0, smoothstep(0.3, 1.5, _speed))


func _pose(delta: float) -> void:
	var walk: float = get_walk_amount()
	var run: float = get_run_amount()
	var idle: float = (1.0 - walk) * slump
	var breath: float = sin(_time * 1.4)
	# 서 있을 때 무게중심이 아주 천천히 옮겨 간다.
	var sway: float = sin(_time * 0.45) * (1.0 - walk)
	var lowest: float = INF

	for side: String in ["L", "R"]:
		var out: float = 1.0 if side == "L" else -1.0
		var t: float = _phase if side == "L" else fposmod(_phase + 0.5, 1.0)
		var hip: float = _joint("hip", t, run) * _amplitude() * walk
		var knee: float = _joint("knee", t, run) * walk
		var ankle: float = _joint("ankle", t, run) * walk
		if side == "R":
			# 가만히 서 있을 때는 한쪽 무릎에 힘이 풀려 있다.
			hip += 8.0 * idle
			knee += 15.0 * idle
			ankle += 7.0 * idle
		hip = deg_to_rad(hip)
		knee = deg_to_rad(knee)
		ankle = deg_to_rad(ankle)
		# 뼈를 X축으로 돌리면 음수가 앞이다. 다리를 모아 일직선에 가깝게 딛는다.
		_rotate("upper_leg_" + side, Quaternion(Vector3.BACK, -out * deg_to_rad(2.5) * walk)
				* Quaternion(Vector3.RIGHT, -hip))
		_rotate("lower_leg_" + side, Quaternion(Vector3.RIGHT, knee))
		_rotate("foot_" + side, Quaternion(Vector3.RIGHT, -ankle))
		lowest = minf(lowest, _sole_height(hip, knee, ankle))

		# 팔은 반대쪽 다리와 함께, 조금 늦게 따라 흔들린다.
		var arm_time: float = t + 0.5 - 0.04
		var swing: float = cos(arm_time * TAU)
		var reach: float = lerpf(17.0, 25.0, run) * lerpf(1.25, 1.0, slump) * swing - lerpf(2.0, 7.0, run)
		var bend: float = lerpf(13.0 + 7.0 * swing, 52.0 + 12.0 * swing, run)
		var upper: float = deg_to_rad(reach * walk - 1.5 * slump * (1.0 - walk))
		var hang: float = -out * deg_to_rad(lerpf(14.0, 11.0, walk * run) + breath * 0.3)
		_rotate("upper_arm_" + side, Quaternion(Vector3.RIGHT, -upper) * Quaternion(Vector3.BACK, hang))
		# 아래팔은 앞으로, 그리고 몸 안쪽으로 살짝 굽는다.
		_rotate("lower_arm_" + side, Quaternion(Vector3.UP, -out * deg_to_rad(12.0 * walk))
				* Quaternion(Vector3.RIGHT, -deg_to_rad(lerpf(7.0, bend, walk))))
		_rotate("hand_" + side, Quaternion(Vector3.RIGHT, deg_to_rad(6.0 * sin(arm_time * TAU) * walk))
				* Quaternion(Vector3(-out * 0.3, 0.954, 0.0), out * deg_to_rad(74.0)))

	# 낮은 쪽 발바닥이 땅에 닿도록 몸 높이를 맞추고, 뛸 때는 두 발이 뜨는 순간을 더한다.
	var air: float = pow(maxf(-cos((_phase - 0.18) * 2.0 * TAU), 0.0), 1.5) * bounce * run * walk
	var height: float = -lowest + air
	_hips_height = lerpf(_hips_height, height, 1.0 - exp(-30.0 * delta))
	var step: float = sin((_phase + 0.06) * TAU)   # +1이면 왼발로 딛는 중
	var shift: float = 0.020 * step * walk * (1.0 - 0.5 * run) + 0.012 * sway + 0.014 * idle
	_skeleton.set_bone_pose_position(_bones["hips"],
			_hips_rest + Vector3(shift, _hips_height, 0.0))

	var twist: float = cos(_phase * TAU)   # +1이면 왼발이 가장 앞
	var lean: float = lerpf(2.0, 7.0, run) * walk + 5.0 * _dash
	_rotate("hips", Quaternion(Vector3.UP, -deg_to_rad(lerpf(5.0, 7.0, run)) * twist * walk)
			* Quaternion(Vector3.BACK, deg_to_rad(3.2 * step * walk + 2.0 * idle + 0.6 * sway) + _turn_lean)
			* Quaternion(Vector3.RIGHT, deg_to_rad(lean * 0.45)))
	_rotate("spine", Quaternion(Vector3.UP, deg_to_rad(lerpf(4.0, 6.0, run)) * twist * walk)
			* Quaternion(Vector3.BACK, -deg_to_rad(2.4 * step * walk + 1.2 * idle))
			* Quaternion(Vector3.RIGHT, deg_to_rad(3.0 * slump + lean * 0.35 + breath * 0.4)))
	_rotate("chest", Quaternion(Vector3.UP, deg_to_rad(lerpf(5.0, 8.0, run)) * twist * walk)
			* Quaternion(Vector3.BACK, -deg_to_rad(1.0 * step * walk))
			* Quaternion(Vector3.RIGHT, deg_to_rad(6.5 * slump + lean * 0.2 + breath * 0.6 - 5.0 * _inhale)))
	# 몸이 펴지면 어깨가 뒤로 열리고 목이 길어진다. 뒤에서 따라가는 카메라로도 알아볼 수 있게 한다.
	var open: float = clampf(1.0 - slump + 0.5 * _inhale, 0.0, 1.3)
	_shift("upper_arm_L", Vector3(0.013, 0.012, -0.014) * open)
	_shift("upper_arm_R", Vector3(-0.013, 0.012, -0.014) * open)
	_shift("neck", Vector3(0.0, 0.016, -0.004) * open)
	# 머리는 몸이 흔들려도 앞을 본다. 걸음마다 고개가 아주 조금 끄덕인다.
	var nod: float = sin((_phase - 0.05) * 2.0 * TAU) * walk
	_rotate("neck", Quaternion(Vector3.UP, _look * 0.4 - deg_to_rad(lerpf(2.5, 4.0, run)) * twist * walk)
			* Quaternion(Vector3.RIGHT, deg_to_rad(11.0 * slump - lean * 0.5 + nod * 0.8 - 3.0 * _inhale - 4.0 * attention * slump
			+ 9.0 * bow)))
	_rotate("head", Quaternion(Vector3.UP, _look * 0.6 - deg_to_rad(1.5) * twist * walk)
			* Quaternion(Vector3.BACK, deg_to_rad(8.0 * idle + 1.0 * sway) - _turn_lean * 0.5)
			* Quaternion(Vector3.RIGHT, deg_to_rad(4.5 * slump - lean * 0.45 - breath * 0.4 + nod * 0.6 - 4.0 * _inhale - 5.0 * attention * slump
			+ 10.0 * bow)))


## 엉덩이 높이를 그대로 뒀을 때 발바닥의 가장 낮은 곳(뒤꿈치, 앞꿈치, 발끝)의 높이.
func _sole_height(hip: float, knee: float, ankle: float) -> float:
	var ankle_y: float = (_thigh + _shin) - _thigh * cos(hip) - _shin * cos(knee - hip)
	var pitch: float = knee - hip - ankle   # 양수면 발끝이 아래로
	var lowest: float = INF
	for point: Vector2 in [Vector2(-0.046, 0.0), Vector2(0.11, 0.0), Vector2(0.175, 0.012)]:
		var drop: float = (point.y - _ankle_height) * cos(pitch) - point.x * sin(pitch)
		lowest = minf(lowest, ankle_y + _ankle_height + drop)
	return lowest


## 발이 땅에 닿아 있는 동안 몸에 대해 뒤로 밀리는 거리로 한 주기의 이동 거리를 구한다.
func _stride_length(prefix: String, contact: float) -> float:
	var from: float = _ankle_forward(prefix, 0.03)
	var to: float = _ankle_forward(prefix, contact - 0.05)
	# 발을 뗄 때는 앞꿈치로 밀기 때문에 그만큼 더 간다.
	return (from - to) / (contact - 0.08) * 1.06


func _ankle_forward(prefix: String, t: float) -> float:
	var hip: float = deg_to_rad(_sample(_curves[prefix + "hip"], t))
	var knee: float = deg_to_rad(_sample(_curves[prefix + "knee"], t))
	return _thigh * sin(hip) + _shin * sin(hip - knee)


func _joint(joint: String, t: float, run: float) -> float:
	return lerpf(_sample(_curves["walk_" + joint], t), _sample(_curves["run_" + joint], t), run)


func _sample(curve: PackedFloat32Array, t: float) -> float:
	var at: float = fposmod(t, 1.0) * SAMPLES
	var index: int = int(at) % SAMPLES
	return lerpf(curve[index], curve[(index + 1) % SAMPLES], at - floorf(at))


## 몇 개의 각도를 끊김 없이 이어지는 한 주기의 곡선으로 만든다.
func _smooth_cycle(keys: Array) -> PackedFloat32Array:
	var curve: PackedFloat32Array = PackedFloat32Array()
	curve.resize(SAMPLES)
	var count: int = keys.size()
	for i: int in SAMPLES:
		var t: float = float(i) / SAMPLES
		var k: int = count - 1
		while k > 0 and float(keys[k][0]) > t:
			k -= 1
		var times: Array[float] = []
		var values: Array[float] = []
		for offset: int in [-1, 0, 1, 2]:
			var index: int = k + offset
			times.append(float(keys[posmod(index, count)][0]) + floorf(float(index) / count))
			values.append(float(keys[posmod(index, count)][1]))
		curve[i] = cubic_interpolate_in_time(values[1], values[2], values[0], values[3],
				(t - times[1]) / (times[2] - times[1]),
				times[2] - times[1], times[0] - times[1], times[3] - times[1])
	return curve


func _shift(bone: String, offset: Vector3) -> void:
	_skeleton.set_bone_pose_position(_bones[bone],
			_skeleton.get_bone_rest(_bones[bone]).origin + offset)


func _rotate(bone: String, pose: Quaternion) -> void:
	_skeleton.set_bone_pose_rotation(_bones[bone], pose)
