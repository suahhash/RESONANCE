class_name ControlHint
extends Label
## 처음에 필요한 조작만 차례로 알려 주고, 해 보면 사라진다.

@export var player: Node3D
@export var emitter: ResonanceEmitter
## 비워 두면 귀 기울이기는 안내하지 않는다.
@export var listening: Listening
## 이동을 이미 배운 뒤라면 끈다. 귀 기울이기와 공명 안내만 나온다.
@export var teach_move: bool = true
@export_multiline var move_text: String = "W A S D   이동 (두 번 누르면 대시)     마우스   둘러보기"
@export_multiline var listen_text: String = "Q   누르고 있으면 귀 기울이기"
@export_multiline var resonance_text: String = "E   공명"
## 이만큼(m) 움직이면 다음 안내로 넘어간다.
@export var move_distance: float = 2.5
## 공명을 해 본 뒤에도 귀 기울이기 안내를 남겨 두는 시간(초).
@export var linger_time: float = 12.0

var _start: Vector3
var _learning_move: bool = true
var _needs_listen: bool = false
var _needs_resonance: bool = true
var _tween: Tween


func _ready() -> void:
	if player == null or emitter == null:
		push_warning("ControlHint: player와 emitter가 필요해 안내를 숨깁니다.")
		hide()
		set_process(false)
		return
	_start = player.global_position
	text = move_text if teach_move else ""
	emitter.wave_started.connect(_on_wave_started, CONNECT_ONE_SHOT)
	if listening != null:
		_needs_listen = true
		listening.first_listened.connect(_on_first_listened, CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	if _learning_move and player.global_position.distance_to(_start) > move_distance:
		_learning_move = false
		_show_remaining()


func _on_first_listened() -> void:
	_needs_listen = false
	_show_remaining()


func _on_wave_started(_wave_id: int) -> void:
	_needs_resonance = false
	_show_remaining()
	if _needs_listen:
		await get_tree().create_timer(linger_time, false).timeout
		_needs_listen = false
		_show_remaining()


## 아직 해 보지 않은 조작만 남긴다. 다 해 봤으면 서서히 사라진다.
func _show_remaining() -> void:
	var parts: PackedStringArray = []
	if _needs_listen:
		parts.append(listen_text)
	if _needs_resonance:
		parts.append(resonance_text)
	if parts.is_empty():
		_learning_move = false
		if _tween == null:
			_tween = create_tween()
			_tween.tween_property(self, "modulate:a", 0.0, 0.8)
	else:
		_learning_move = false
		text = "        ".join(parts)
