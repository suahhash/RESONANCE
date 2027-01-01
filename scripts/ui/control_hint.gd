class_name ControlHint
extends Label
## 처음에 필요한 조작만 차례로 알려 주고, 해 보면 사라진다.

@export var player: Node3D
@export var emitter: ResonanceEmitter
## 이동을 이미 배운 뒤라면 끈다. 공명 안내만 나온다.
@export var teach_move: bool = true
@export_multiline var move_text: String = "W A S D   이동 (두 번 누르면 대시)     마우스   둘러보기"
@export_multiline var resonance_text: String = "E   공명"
## 이만큼(m) 움직이면 다음 안내로 넘어간다.
@export var move_distance: float = 2.5

var _start: Vector3
var _learning_move: bool = true


func _ready() -> void:
	if player == null or emitter == null:
		push_warning("ControlHint: player와 emitter가 필요해 안내를 숨깁니다.")
		hide()
		set_process(false)
		return
	_start = player.global_position
	text = move_text if teach_move else ""
	emitter.wave_started.connect(_on_wave_started, CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	if _learning_move and player.global_position.distance_to(_start) > move_distance:
		_learning_move = false
		text = resonance_text


func _on_wave_started(_wave_id: int) -> void:
	set_process(false)
	create_tween().tween_property(self, "modulate:a", 0.0, 0.8)
