class_name Interactable
extends Node3D
## 가까이 가면 살펴볼 수 있는 사물. 카메라가 focus 위치로 다가가 잠시 머문다.

## 살펴보기 시작했을 때. 사물마다 다른 변화는 이 신호를 듣는 쪽에서 만든다.
signal examined(times: int)

@export var prompt: String = "F   살펴보기"
## 이 거리(m) 안에 들어오면 안내가 나온다.
@export_range(0.3, 5.0, 0.1) var reach: float = 1.5
## 카메라가 다가갈 위치와 방향.
@export var focus: Node3D
## 켜져 있으면 F를 다시 누를 때까지 카메라가 머문다.
@export var stays_until_return: bool = true

var times_examined: int = 0

@onready var _voice: AudioStreamPlayer3D = get_node_or_null("Voice")


func distance_to(point: Vector3) -> float:
	var offset: Vector3 = point - global_position
	return Vector2(offset.x, offset.z).length()


func examine() -> void:
	times_examined += 1
	if _voice != null:
		_voice.play()
	examined.emit(times_examined)
