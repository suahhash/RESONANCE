class_name CityWindows
extends MultiMeshInstance3D
## 한 구역의 창문들. 공명할 때마다 몇 개가 은은하게 밝아졌다 꺼지고,
## 구역이 복원되면 사람들이 돌아온 것처럼 하나둘 불이 켜진다.

const GROUP: StringName = &"city_windows"

@export var windows: WindowSet
@export var glass: Material
## 몇 번째 구역이 복원될 때 반응할지. WorldRestorer의 Region과 같은 번호.
@export var region: int = 0

## 이 상자 안의 창문만 쓴다. 크기가 0이면 모두 쓴다.
@export var limit: AABB = AABB()

@export_group("At Start")
## 처음부터 불이 켜져 있는 창문의 비율. 작업실 창밖처럼 아직 사람이 사는 도시에 쓴다.
@export_range(0.0, 1.0, 0.05) var start_ratio: float = 0.0
## 어느 창문이 켜져 있을지 정하는 번호. 같은 번호면 늘 같은 창문이다.
@export var start_seed: int = 1

@export_group("Restored")
## 복원된 뒤 불이 켜지는 창문의 비율.
@export_range(0.0, 1.0, 0.05) var lit_ratio: float = 0.4
@export_range(0.0, 2.0, 0.05) var lit_level: float = 0.75

var _levels: PackedFloat32Array = []
var _steady: PackedFloat32Array = []
var _looks: PackedColorArray = []
var _centers: PackedVector3Array = []
var _normals: PackedVector3Array = []
var _sizes: PackedVector2Array = []
# 켜지거나 꺼지는 중인 창문만 매 프레임 계산한다. 값은 [기다림, 지난 시간, 가장 밝을 때, 켜지는 시간, 머무는 시간, 꺼지는 시간]
var _blinks: Dictionary[int, PackedFloat32Array] = {}
var _wakes: Dictionary[int, PackedFloat32Array] = {}


func _ready() -> void:
	add_to_group(GROUP)
	if windows == null:
		push_warning("CityWindows: windows가 비어 있습니다.")
		return
	_pick_windows()
	_build()
	_light_at_start()
	var restorer: WorldRestorer = WorldRestorer.for_region(get_tree(), region)
	if restorer != null:
		restorer.restoration_started.connect(_on_restoration_started)


func _process(delta: float) -> void:
	for i: int in _blinks.keys():
		var blink: PackedFloat32Array = _blinks[i]
		blink[1] += delta
		_blinks[i] = blink
		if blink[1] > blink[0] + blink[3] + blink[4] + blink[5]:
			_blinks.erase(i)
		_show(i)
	for i: int in _wakes.keys():
		var wake: PackedFloat32Array = _wakes[i]
		wake[1] += delta
		_wakes[i] = wake
		_steady[i] = lerpf(wake[4], wake[2], smoothstep(wake[0], wake[0] + wake[3], wake[1]))
		if wake[1] >= wake[0] + wake[3]:
			_wakes.erase(i)
		_show(i)


func get_count() -> int:
	return _levels.size()


## 지금 밝기. 0이면 꺼져 있다.
func get_level(index: int) -> float:
	return _levels[index]


## 반짝이는 중인 창문의 수.
func get_blink_count() -> int:
	return _blinks.size()


func is_free(index: int) -> bool:
	return _steady[index] < 0.05 and not _blinks.has(index) and not _wakes.has(index)


func get_center(index: int) -> Vector3:
	return global_transform * _centers[index]


func get_normal(index: int) -> Vector3:
	return global_basis * _normals[index]


## 창문 하나를 서서히 밝혔다가 더 천천히 끈다.
func blink(index: int, wait: float, peak: float, rise: float, stay: float, fall: float) -> void:
	_blinks[index] = PackedFloat32Array([wait, 0.0, peak, rise, stay, fall])


## 켜진 창문이 이 시간(초) 안에 저마다 다른 때에 하나둘 꺼진다.
func put_out(seconds: float) -> void:
	for i: int in get_count():
		if _steady[i] > 0.0:
			_wakes[i] = PackedFloat32Array([
					randf() * seconds * 0.75, 0.0, 0.0, seconds * 0.25, _steady[i]])


func get_lit_count() -> int:
	var lit: int = 0
	for level: float in _levels:
		lit += 1 if level > 0.02 else 0
	return lit


func _on_restoration_started(origin: Vector3, speed: float) -> void:
	for i: int in get_count():
		if randf() < lit_ratio:
			# 색이 닿은 뒤 저마다 다른 때에 켜진다.
			var wait: float = get_center(i).distance_to(origin) / speed + randf() * 4.0
			_wakes[i] = PackedFloat32Array([
					wait, 0.0, lit_level * randf_range(0.55, 1.15), randf_range(0.6, 2.2), 0.0])


func _show(index: int) -> void:
	var level: float = _steady[index]
	if _blinks.has(index):
		var b: PackedFloat32Array = _blinks[index]
		var t: float = b[1] - b[0]
		var shape: float = smoothstep(0.0, b[3], t) * (1.0 - smoothstep(b[3] + b[4], b[3] + b[4] + b[5], t))
		# 오래된 전등처럼 아주 조금 일렁인다.
		level = maxf(level, b[2] * shape * (1.0 + 0.06 * sin(t * 9.0 + index)))
	_levels[index] = level
	var look: Color = _looks[index]
	look.r = level
	multimesh.set_instance_custom_data(index, look)


func _pick_windows() -> void:
	for i: int in windows.centers.size():
		if limit.size == Vector3.ZERO or limit.has_point(windows.centers[i]):
			_centers.append(windows.centers[i])
			_normals.append(windows.normals[i])
			_sizes.append(windows.sizes[i])


func _light_at_start() -> void:
	if start_ratio <= 0.0:
		return
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = start_seed
	for i: int in get_count():
		if dice.randf() < start_ratio:
			_steady[i] = lit_level * dice.randf_range(0.5, 1.15)
			_show(i)


func _build() -> void:
	var count: int = _centers.size()
	_levels.resize(count)
	_steady.resize(count)
	_looks.resize(count)
	var quad: QuadMesh = QuadMesh.new()
	quad.material = glass
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = count
	for i: int in count:
		var out: Vector3 = _normals[i]
		var size: Vector2 = _sizes[i]
		var right: Vector3 = Vector3.UP.cross(out).normalized()
		multimesh.set_instance_transform(i, Transform3D(
				Basis(right * size.x, Vector3.UP * size.y, out), _centers[i]))
		_looks[i] = Color(0.0, randf() * randf(), randf(), randf())
		multimesh.set_instance_custom_data(i, _looks[i])
