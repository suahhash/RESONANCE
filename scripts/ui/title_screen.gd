class_name TitleScreen
extends Node3D
## 타이틀 화면. 비 내리는 밤의 도시에서 주인공이 고개를 숙이고 서 있다.
## 메뉴를 옮길 때마다 막대가 한 음씩 울리고, 파동이 퍼지고, 창문들이 답한다.

@export_file("*.tscn") var first_scene: String = "res://scenes/story/studio.tscn"
@export var target: ResonanceTarget
@export var musician: CharacterAnimator
@export var echo: WindowEcho
## 본 게임에서 바뀐 복원 상태를 처음으로 되돌릴 재질.
@export var materials: Array[ShaderMaterial] = []
## 메뉴 순서대로 울리는 음.
@export var notes: Array[AudioStream] = []
@export_range(-40.0, 0.0, 0.5) var note_volume_db: float = -10.0
@export var wave_radius: float = 16.0
@export var wave_time: float = 3.2
## 아무것도 하지 않을 때 스스로 울리는 간격(초).
@export var idle_interval: float = 9.0

@export_group("Music")
## 화면이 나타난 뒤 피아노가 시작될 때까지의 시간(초).
@export_range(0.0, 10.0, 0.1) var music_delay: float = 1.5

@export_group("Start")
## 시작을 누르면 주인공이 고개를 드는 시간(초).
@export_range(0.2, 5.0, 0.1) var raise_time: float = 1.8
## 고개를 들기 시작하고 화면이 어두워지기까지의 시간(초).
@export_range(0.0, 5.0, 0.1) var fade_delay: float = 1.3

var _pulse_id: int = 0
var _wave: Tween
var _idle: float = 0.0
var _is_leaving: bool = false

@onready var _menu: MenuList = %Menu
@onready var _heading_and_menu: Control = _menu.get_parent()
@onready var _settings: SettingsPanel = %Settings
@onready var _notes: Node = $Notes
@onready var _piano: AudioStreamPlayer = $Piano


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameSettings.apply(get_tree())
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"restore_radius", 0.0)
		material.set_shader_parameter(&"glow_color", target.glow_color)
		material.set_shader_parameter(&"glow_energy", 0.3)
	RenderingServer.global_shader_parameter_set(&"wave_strength", 0.0)
	# 재생기의 음원을 바꾸면 울리던 소리가 끊긴다. 음마다 재생기를 따로 둬서 겹쳐 울리게 한다.
	for stream: AudioStream in notes:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = note_volume_db
		player.max_polyphony = 6
		player.bus = &"SFX"
		_notes.add_child(player)
	(%Start as Button).pressed.connect(_on_start_pressed)
	(%OpenSettings as Button).pressed.connect(_on_settings_pressed)
	(%Quit as Button).pressed.connect(get_tree().quit)
	_menu.selection_moved.connect(ring)
	_settings.closed.connect(_on_settings_closed)
	_menu.open()
	var opening: Tween = create_tween()
	opening.tween_interval(maxf(music_delay, 0.001))
	opening.tween_callback(_piano.play)


func _process(delta: float) -> void:
	_idle += delta
	if _idle >= idle_interval:
		_send_wave()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and _settings.visible:
		get_viewport().set_input_as_handled()
		_settings.close()


## 막대를 울린다. index에 따라 음이 다르다.
func ring(index: int) -> void:
	if not notes.is_empty():
		(_notes.get_child(index % notes.size()) as AudioStreamPlayer).play()
	_send_wave()
	echo.answer(target.get_resonance_point())


func _send_wave() -> void:
	_idle = 0.0
	_pulse_id += 1
	var origin: Vector3 = target.get_resonance_point()
	target.receive_wave(_pulse_id, origin)
	RenderingServer.global_shader_parameter_set(&"wave_origin", origin)
	if _wave != null:
		_wave.kill()
	_wave = create_tween()
	_wave.tween_method(_draw_wave, 0.0, 1.0, wave_time)


func _draw_wave(progress: float) -> void:
	RenderingServer.global_shader_parameter_set(&"wave_radius", wave_radius * progress)
	RenderingServer.global_shader_parameter_set(&"wave_strength", 0.7 * (1.0 - progress))


func _on_start_pressed() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	for button: Button in _menu.get_buttons():
		button.disabled = true
	ring(0)
	PlaySession.start()
	create_tween().tween_property(_menu, "modulate:a", 0.0, 0.6)
	_raise_head()
	await get_tree().create_timer(fade_delay).timeout
	ScreenFader.travel(get_tree(), first_scene, 1.6, 0.3, 0.1)


## 숙이고 있던 고개를 들어 막대의 빛 너머를 바라본다.
func _raise_head() -> void:
	musician.stand_taller(0.35, raise_time)
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(musician, "bow", -0.55, raise_time)


func _on_settings_pressed() -> void:
	_heading_and_menu.hide()
	_settings.open()


func _on_settings_closed() -> void:
	_heading_and_menu.show()
	_menu.open(1)
