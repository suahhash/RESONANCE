class_name TowerClock
extends Node3D
## 시계탑. 침묵 속에서는 멈춰 있고, 복원되면 다시 간다.

## 몇 번째 구역이 복원될 때 반응할지. WorldRestorer의 Region과 같은 번호.
@export var region: int = 0
## 멈춰 있는 시각(시). 2.6이면 2시 36분.
@export_range(0.0, 12.0, 0.01) var stopped_at: float = 2.6
## 다시 갈 때의 빠르기. 1이면 실제 시간과 같다.
@export var rate: float = 12.0

var is_running: bool = false

var _hours: float = 0.0

@onready var _hour_hand: Node3D = $HourHand
@onready var _minute_hand: Node3D = $MinuteHand


func _ready() -> void:
	_hours = stopped_at
	_show_time()
	set_process(false)
	var restorer: WorldRestorer = WorldRestorer.for_region(get_tree(), region)
	if restorer != null:
		restorer.restoration_started.connect(_on_restoration_started)


func _process(delta: float) -> void:
	_hours = fmod(_hours + delta * rate / 3600.0, 12.0)
	_show_time()


func _on_restoration_started(origin: Vector3, speed: float) -> void:
	await get_tree().create_timer(global_position.distance_to(origin) / speed, false).timeout
	is_running = true
	set_process(true)


func _show_time() -> void:
	_hour_hand.rotation.z = -_hours / 12.0 * TAU
	_minute_hand.rotation.z = -fmod(_hours, 1.0) * TAU
