class_name StudioPiano
extends Node3D
## 작업실의 피아노. 끝맺지 못한 악구와 마지막 한 음을 연주하고 건반을 함께 움직인다.
## 음원을 바꾸면 phrase_notes의 시각도 새 연주에 맞춰야 건반이 어긋나지 않는다.

## 눌린 건반이 내려가는 깊이(m).
const KEY_DEPTH: float = 0.012

## 악구의 음. x는 시각(초), y는 MIDI 음높이. 디렉터의 독주 피아노 앞부분을 듣고 옮겨 적었다.
## Dm11 - A/B - Bb7에서 멈추고, 돌아가야 할 Dm11은 비워 둔다.
@export var phrase_notes: PackedVector2Array = PackedVector2Array([
	Vector2(0.0, 53), Vector2(0.0, 57), Vector2(0.0, 60), Vector2(0.0, 62), Vector2(0.12, 64),
	Vector2(1.5, 60), Vector2(1.75, 67), Vector2(2.02, 64), Vector2(2.93, 62),
	Vector2(4.01, 47), Vector2(4.01, 57), Vector2(4.01, 59), Vector2(4.01, 61), Vector2(4.01, 64), Vector2(4.01, 66),
	Vector2(5.53, 46), Vector2(5.53, 56), Vector2(5.53, 58), Vector2(5.53, 62), Vector2(5.53, 65)])
## 마지막에 누르는 음. 다음 공간의 첫 소리 오브젝트와 같은 A4다.
@export var last_note: int = 69

@onready var _keys: Node3D = $Keys
@onready var _phrase: AudioStreamPlayer = $Phrase
@onready var _last: AudioStreamPlayer = $LastNote


func play_phrase() -> void:
	_phrase.play()
	for note: Vector2 in phrase_notes:
		_press(int(note.y), note.x, 0.45)


## 마지막 음을 누르고 건반을 누른 채로 둔다.
func play_last_note() -> void:
	_last.play()
	_press(last_note, 0.0, -1.0)


func get_key(midi: int) -> Node3D:
	return _keys.get_node_or_null("Key%d" % midi) as Node3D


func _press(midi: int, delay: float, held: float) -> void:
	var key: Node3D = get_key(midi)
	if key == null:
		push_warning("StudioPiano: %d번 건반이 없습니다." % midi)
		return
	var rest: float = key.get_meta(&"rest_y", key.position.y)
	key.set_meta(&"rest_y", rest)
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(delay, 0.001))
	tween.tween_property(key, "position:y", rest - KEY_DEPTH, 0.05)
	if held >= 0.0:
		tween.tween_interval(held)
		tween.tween_property(key, "position:y", rest, 0.15)
