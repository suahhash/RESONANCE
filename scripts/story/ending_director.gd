class_name EndingDirector
extends Node
## 마지막 통로를 지나면 색을 되찾은 세계를 돌아보고 데모를 마친다.

## 마지막 통로를 지나 엔딩이 시작된 순간.
signal started
## 종료 화면의 메뉴를 쓸 수 있게 된 순간.
signal finished

@export_file("*.tscn") var title_scene: String = "res://scenes/ui/title.tscn"
@export var trigger: Area3D
@export var player: PlayerController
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
	await camera.move_to(look_back, look_back_time)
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


func _on_title_pressed() -> void:
	ScreenFader.travel(get_tree(), title_scene, 2.0, 0.5, 2.0)
