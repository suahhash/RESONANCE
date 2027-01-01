class_name RestoredMotes
extends GPUParticles3D
## 색이 돌아온 구역에 떠오르는 작은 빛. 도시가 다시 숨 쉬는 느낌을 준다.
## 보이는 것일 뿐이라 이 노드가 없어도 게임은 그대로 진행된다.

## 이 구역이 복원되면 나타난다. WorldRestorer의 region과 같은 번호.
@export var region: int = 0
## 색이 번지기 시작한 뒤 떠오르기까지의 시간(초).
@export_range(0.0, 20.0, 0.1) var delay: float = 2.5
## 다 떠오를 때까지 걸리는 시간(초).
@export_range(0.1, 30.0, 0.1) var gather_time: float = 6.0


func _ready() -> void:
	emitting = false
	var restorer: WorldRestorer = WorldRestorer.for_region(get_tree(), region)
	if restorer == null:
		push_warning("RestoredMotes: %d번 구역의 WorldRestorer가 없습니다." % region)
		return
	restorer.restoration_started.connect(_on_restoration_started, CONNECT_ONE_SHOT)


func _on_restoration_started(_origin: Vector3, _speed: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(delay, 0.001))
	tween.tween_callback(_begin)
	tween.tween_property(self, "amount_ratio", 1.0, gather_time)


func _begin() -> void:
	amount_ratio = 0.05
	emitting = true
