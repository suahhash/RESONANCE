class_name Awakening
extends Node3D
## 색이 지나가면 자라나는 것들(나뭇잎, 전깃줄의 새). 그 전에는 보이지 않는다.

## 몇 번째 구역이 복원될 때 반응할지. WorldRestorer의 Region과 같은 번호.
@export var region: int = 0
@export_range(0.1, 10.0, 0.1) var grow_time: float = 2.5

var is_awake: bool = false


func _ready() -> void:
	hide()
	var restorer: WorldRestorer = WorldRestorer.for_region(get_tree(), region)
	if restorer != null:
		restorer.restoration_started.connect(_on_restoration_started)


func _on_restoration_started(origin: Vector3, speed: float) -> void:
	for child: Node in get_children():
		(child as Node3D).scale = Vector3.ONE * 0.01
	var tween: Tween = create_tween()
	tween.tween_interval(global_position.distance_to(origin) / speed)
	tween.tween_callback(show)
	tween.tween_callback(func() -> void: is_awake = true)
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for child: Node in get_children():
		tween.parallel().tween_property(child, "scale", Vector3.ONE,
				grow_time * randf_range(0.5, 1.0)).set_delay(randf() * grow_time * 0.6)
