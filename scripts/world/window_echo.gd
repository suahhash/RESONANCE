class_name WindowEcho
extends Node
## 공명에 창문들이 답한다. 지금 화면에 보이는 꺼진 창문 가운데 몇 개를 골라,
## 파동이 지나가듯 가까운 곳부터 은은하게 밝혔다 끈다. 퍼즐 판정에는 관여하지 않는다.

## 비워 두면 스스로 답하지 않고, answer()를 부를 때만 답한다(타이틀 화면).
@export var emitter: ResonanceEmitter

## 한 번 공명할 때 반짝이는 창문의 수. 실제로는 하나쯤 많거나 적다.
@export_range(0, 30, 1) var count: int = 7
## 가장 밝을 때의 밝기 범위.
@export var peak_min: float = 0.4
@export var peak_max: float = 0.85
## 밝아지는 시간과 꺼지는 시간(초). 창문마다 조금씩 다르다.
@export_range(0.1, 5.0, 0.1) var rise_time: float = 0.9
@export_range(0.1, 10.0, 0.1) var fall_time: float = 2.6
## 불빛이 번져 가는 속도(m/s). 가까운 창문이 먼저 답한다.
@export_range(1.0, 100.0, 1.0) var spread_speed: float = 26.0
## 고른 창문끼리 떨어져 있어야 하는 거리(m).
@export_range(0.0, 20.0, 0.5) var spacing: float = 3.0
@export var max_distance: float = 60.0


func _ready() -> void:
	if emitter != null:
		emitter.wave_started.connect(_on_wave_started)


func _on_wave_started(_wave_id: int) -> void:
	answer(emitter.global_position)


## here에서 울린 소리에 창문들이 답한다.
func answer(here: Vector3) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var from: Vector3 = camera.global_position
	var found: Array[Array] = []
	for node: Node in get_tree().get_nodes_in_group(CityWindows.GROUP):
		var block: CityWindows = node as CityWindows
		for i: int in block.get_count():
			var at: Vector3 = block.get_center(i)
			if (block.is_free(i) and from.distance_to(at) < max_distance
					and block.get_normal(i).dot(from - at) > 1.0
					and camera.is_position_in_frustum(at)):
				found.append([block, i])
	found.shuffle()
	var goal: int = count + randi_range(-1, 1)
	var chosen: Array[Vector3] = []
	# 가장 가까운 창문은 거의 바로 답하도록 그만큼 당긴다.
	var nearest: float = INF
	for entry: Array in found:
		nearest = minf(nearest, here.distance_to((entry[0] as CityWindows).get_center(entry[1])))
	# 가려진 창문을 고르지 않도록 시선을 쏘아 확인한다. 너무 오래 찾지는 않는다.
	for entry: Array in found.slice(0, 160):
		if chosen.size() >= goal:
			break
		var block: CityWindows = entry[0]
		var at: Vector3 = block.get_center(entry[1])
		if _is_crowded(at, chosen) or not _can_see(from, at + block.get_normal(entry[1]) * 0.6):
			continue
		chosen.append(at)
		block.blink(entry[1], (here.distance_to(at) - nearest) / spread_speed + randf() * 0.5,
				randf_range(peak_min, peak_max), rise_time * randf_range(0.7, 1.4),
				randf_range(0.1, 0.7), fall_time * randf_range(0.75, 1.35))


func _is_crowded(at: Vector3, chosen: Array[Vector3]) -> bool:
	for other: Vector3 in chosen:
		if other.distance_to(at) < spacing:
			return true
	return false


func _can_see(from: Vector3, to: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_viewport().find_world_3d().direct_space_state.intersect_ray(ray).is_empty()
