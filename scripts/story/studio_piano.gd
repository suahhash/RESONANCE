class_name StudioPiano
extends Node3D
## 작업실의 피아노. 끝맺지 못한 악구와 마지막 한 음을 연주하고 건반을 함께 움직인다.
## 음원을 바꾸면 phrase_notes의 시각도 새 연주에 맞춰야 건반이 어긋나지 않는다.

## 눌린 건반이 내려가는 깊이(m).
const KEY_DEPTH: float = 0.012

## 악구의 음. x는 시각(초), y는 MIDI 음높이. tools/make_temp_studio_audio.py의 PHRASE와 같다.
@export var phrase_notes: PackedVector2Array = PackedVector2Array([
	Vector2(0.0, 50), Vector2(0.0, 69), Vector2(0.9, 74), Vector2(1.6, 71), Vector2(2.6, 59),
	Vector2(2.6, 66), Vector2(3.4, 69), Vector2(4.6, 55), Vector2(4.6, 67), Vector2(5.7, 71)])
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
