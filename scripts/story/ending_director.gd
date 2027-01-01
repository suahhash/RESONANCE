class_name EndingDirector
extends Node
## 마지막 통로를 지나면 색을 되찾은 세계를 돌아보고,
## 고개를 드는 주인공의 얼굴에 한 번 다가갔다가 멀어지며 데모를 마친다.

## 마지막 통로를 지나 엔딩이 시작된 순간.
signal started
## 종료 화면의 메뉴를 쓸 수 있게 된 순간.
signal finished

@export_file("*.tscn") var title_scene: String = "res://scenes/ui/title.tscn"
@export var trigger: Area3D
@export var player: PlayerController
@export var animator: CharacterAnimator
@export var rig: CameraRig
@export var camera: StoryCamera
@export var pause_menu: PauseMenu
@export var control_hint: Control

@export_group("Shots")
@export var look_back: Node3D
@export var farewell: Node3D

@export_group("Timing")
@export var look_back_time: float = 5.0
@export var farewell_time: float = 11.0

@export_group("Close Up")
## 얼굴로 다가가는 시간(초).
@export var close_up_time: float = 4.5
## 얼굴 앞에 머무는 시간(초). 이 사이에 고개를 든다. 0이면 클로즈업을 건너뛴다.
@export_range(0.0, 8.0, 0.1) var close_up_hold: float = 3.5
## 얼굴까지의 거리(m).
@export_range(0.6, 3.0, 0.05) var close_up_distance: float = 0.95
## 정면에서 옆으로 비켜선 각도(도). 양수면 주인공의 왼쪽.
@export_range(-80.0, 80.0, 1.0) var close_up_angle: float = -7.0
## 화각(도). 작을수록 얼굴이 크고 배경이 좁다.
@export_range(15.0, 75.0, 1.0) var close_up_fov: float = 30.0
## 배경이 흐려지는 정도. 0이면 흐리지 않는다.
@export_range(0.0, 0.3, 0.01) var close_up_blur: float = 0.08
## 클로즈업 동안의 노출. 1보다 작으면 햇빛 받은 셔츠가 하얗게 날아가지 않는다.
@export_range(0.4, 1.2, 0.05) var close_up_exposure: float = 0.75

var has_ended: bool = false

@onready var _screen: Control = %EndingScreen
@onready var _menu: MenuList = %Menu
@onready var _time_label: Label = %PlayTime


func _ready() -> void:
	_screen.hide()
	trigger.body_entered.connect(_on_trigger_entered)
	(%ToTitle as Button).pressed.connect(_on_title_pressed)
	(%Quit as Button).pressed.connect(get_tree().quit)


func _on_trigger_entered(body: Node3D) -> void:
	if has_ended or body != player:
		return
	has_ended = true
	PlaySession.hold()
	_time_label.text = "플레이 시간   %s" % PlaySession.get_text()
	control_hint.hide()
	player.input_enabled = false
	rig.input_enabled = false
	started.emit()
	_play()


func _play() -> void:
	# 어느 쪽으로 뛰어들었든 카메라가 있는 앞을 보게 한다.
	player.face(0.0, 2.5)
	await camera.move_to(look_back, look_back_time)
	if close_up_hold > 0.0 and animator != null:
		await _close_up()
	# 멀어지는 동안 글자가 떠오른다.
	camera.move_to(farewell, farewell_time)
	_screen.modulate.a = 0.0
	_screen.show()
	_menu.hide()
	var tween: Tween = create_tween()
	tween.tween_interval(farewell_time * 0.3)
	tween.tween_property(_screen, "modulate:a", 1.0, 2.5)
	tween.tween_interval(1.5)
	await tween.finished
	pause_menu.is_enabled = false
	_menu.show()
	_menu.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	finished.emit()


## 숙인 얼굴로 다가가, 고개를 드는 동안 머문다.
func _close_up() -> void:
	var wide: float = camera.fov
	animator.move_head(0.75, close_up_time * 0.6)
	camera.change_lens(close_up_fov, close_up_blur, close_up_exposure, close_up_distance, close_up_time)
	var face: Vector3 = animator.get_face_position()
	var side: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(close_up_angle))
	var from: Vector3 = face + side * close_up_distance + Vector3.DOWN * 0.06
	# 얼굴을 한가운데가 아니라 조금 옆에 두어, 바라보는 쪽에 여백을 남긴다.
	var right: Vector3 = side.cross(Vector3.DOWN)
	var pose: Transform3D = Transform3D(Basis.IDENTITY, from).looking_at(face + right * 0.07 + Vector3.DOWN * 0.03)
	await camera.move_to_transform(pose, close_up_time)
	animator.move_head(-0.35, close_up_hold * 0.75)
	await get_tree().create_timer(close_up_hold, false).timeout
	camera.change_lens(wide, 0.0, 1.0, close_up_distance, farewell_time * 0.5)


func _on_title_pressed() -> void:
	ScreenFader.travel(get_tree(), title_scene, 2.0, 0.5, 2.0)
