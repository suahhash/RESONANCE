class_name OpeningDirector
extends Node
## 1장 오프닝의 흐름.
## 어둠 속의 생활음 → 작업실 → 자유롭게 둘러보기 → 끝맺지 못한 연주 → 한 음 → 침묵 → 다음 공간

## 플레이어에게 조작권이 넘어간 순간.
signal control_given
## 모든 소리가 멎은 순간.
signal silence_fell

@export_file("*.tscn") var next_scene: String = "res://scenes/levels/p0_test.tscn"
@export var player: PlayerController
@export var rig: CameraRig
@export var camera: StoryCamera
@export var room: StudioRoom
@export var piano: StudioPiano
@export var interactables: Array[Interactable] = []
@export var piano_spot: Interactable
@export var hint: Label
@export var skip_hint: Label
@export var cover: ColorRect

@export_group("Shots")
@export var intro_start: Node3D
@export var intro_end: Node3D
@export var silence_shot: Node3D

@export_group("Timing")
## 검은 화면에서 소리만 들리는 시간(초).
@export var black_time: float = 1.2
## 그 뒤 화면이 밝아지는 시간(초).
@export var reveal_time: float = 1.4
@export var intro_time: float = 7.0
## 악구가 끝난 뒤 여운까지의 시간(초).
@export var phrase_time: float = 8.0
## 모든 것이 멎은 채로 머무는 시간(초).
@export var silence_time: float = 7.0
## 멎은 뒤 빛이 사라지기 시작할 때까지의 시간(초).
@export var frozen_time: float = 3.0
## Enter를 이만큼(초) 누르고 있으면 오프닝을 건너뛴다.
@export var skip_hold: float = 0.8

const RETURN_HINT: String = "F   돌아가기"
const MOVE_HINT: String = "W A S D   이동     마우스   둘러보기"

var _has_control: bool = false
var _has_moved: bool = false
var _leaving: bool = false
var _is_examining: bool = false
var _return_asked: bool = false
var _skip_held: float = 0.0
var _start: Vector3


func _ready() -> void:
	hint.text = ""
	cover.show()
	_start = player.global_position
	_set_control(false)
	_play_intro()


func _process(delta: float) -> void:
	_update_skip(delta)
	if not _has_control:
		hint.text = RETURN_HINT if _is_examining and not _return_asked else ""
		return
	_has_moved = _has_moved or player.global_position.distance_to(_start) > 0.8
	var spot: Interactable = find_spot()
	if spot != null:
		hint.text = spot.prompt
	else:
		hint.text = "" if _has_moved else MOVE_HINT


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact"):
		return
	if _is_examining:
		# 카메라가 다가가는 중에 눌러도 기억해 두었다가 바로 돌아간다.
		_return_asked = true
	elif _has_control:
		var spot: Interactable = find_spot()
		if spot == piano_spot:
			_use_piano()
		elif spot != null:
			_examine(spot)


func has_control() -> bool:
	return _has_control


## 손이 닿는 사물 가운데 가장 가까운 것.
func find_spot() -> Interactable:
	var best: Interactable = null
	var best_distance: float = INF
	for spot: Interactable in interactables:
		var distance: float = spot.distance_to(player.global_position)
		if distance <= spot.reach and distance < best_distance:
			best = spot
			best_distance = distance
	return best


func _play_intro() -> void:
	camera.cut_to(intro_start)
	await _wait(black_time)
	create_tween().tween_property(cover, "modulate:a", 0.0, reveal_time)
	await camera.move_to(intro_end, intro_time)
	await camera.give_back(1.8)
	create_tween().tween_property(skip_hint, "modulate:a", 0.0, 1.0)
	_set_control(true)
	control_given.emit()


func _examine(spot: Interactable) -> void:
	_set_control(false)
	_is_examining = true
	_return_asked = false
	spot.examine()
	player.set_faded(true, 0.7)
	await camera.move_to(spot.focus, 1.4)
	while spot.stays_until_return and not _return_asked:
		await get_tree().process_frame
	_is_examining = false
	player.set_faded(false, 0.9)
	await camera.give_back(1.2)
	_set_control(true)


func _use_piano() -> void:
	_set_control(false)
	piano_spot.examine()
	player.set_faded(true, 0.7)
	await camera.move_to(piano_spot.focus, 1.6)
	if piano_spot.times_examined == 1:
		piano.play_phrase()
		# 연주가 멈출 즈음부터 생활음이 멀어진다.
		room.quiet_down(-9.0, phrase_time)
		await _wait(phrase_time)
		piano_spot.prompt = "F   다시 연주하기"
		player.set_faded(false, 0.9)
		await camera.give_back(1.4)
		_set_control(true)
	else:
		await _wait(0.6)
		_fall_silent()


func _fall_silent() -> void:
	piano.play_last_note()
	# 건반이 바닥에 닿는 순간 세상의 소리가 멎는다. 남는 것은 사라져 가는 한 음뿐이다.
	await _wait(0.12)
	room.stop_time()
	silence_fell.emit()
	_dim_after_pause()
	await camera.move_to(silence_shot, silence_time)
	_leave(2.0, 0.6)


func _dim_after_pause() -> void:
	await _wait(frozen_time)
	room.fade_lights(silence_time - frozen_time + 1.0)
	# 카메라가 충분히 물러난 뒤에야 홀로 선 모습이 드러난다.
	await _wait(0.6)
	player.set_faded(false, 1.6)


func _leave(fade_out: float, hold: float) -> void:
	if _leaving:
		return
	_leaving = true
	_set_control(false)
	ScreenFader.travel(get_tree(), next_scene, fade_out, hold, 2.2)


func _update_skip(delta: float) -> void:
	if _leaving:
		return
	_skip_held = _skip_held + delta if Input.is_action_pressed(&"skip") else 0.0
	if _skip_held >= skip_hold:
		_leave(0.6, 0.2)


func _set_control(enabled: bool) -> void:
	_has_control = enabled and not _leaving
	player.input_enabled = _has_control
	rig.input_enabled = _has_control


func _wait(seconds: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(seconds, 0.001))
	await tween.finished
