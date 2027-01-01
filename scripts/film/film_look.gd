class_name FilmLook
extends CanvasLayer
## 화면 전체의 필름 느낌. 챕터의 감정이 바뀌면 입자, 번짐, 색채가 함께 천천히 바뀐다.
## 메뉴와 글자에는 적용되지 않는다. 설정에서 끄거나 세기를 줄일 수 있다.

## 처음의 느낌.
@export var profile: FilmProfile
@export var world_environment: WorldEnvironment

@export_group("Chapters")
## 구역을 복원할 때마다 차례로 바뀌는 느낌. restorers와 짝을 맞춘다.
@export var restorers: Array[WorldRestorer] = []
@export var restored: Array[FilmProfile] = []
@export var restore_time: float = 9.0
## 엔딩에서 바뀌는 느낌.
@export var ending: EndingDirector
@export var at_ending: FilmProfile
@export var ending_time: float = 10.0
## 오프닝에서 모든 소리가 멎은 뒤 바뀌는 느낌.
@export var opening: OpeningDirector
@export var at_silence: FilmProfile
@export var silence_time: float = 5.0

@export_group("Strength")
## 효과마다 따로 곱하는 세기. 0이면 그 효과만 꺼진다.
@export_range(0.0, 2.0, 0.05) var film_grain: float = 1.0
@export_range(0.0, 2.0, 0.05) var print_grain: float = 1.0
@export_range(0.0, 2.0, 0.05) var soft_bloom: float = 1.0
@export_range(0.0, 2.0, 0.05) var halation: float = 1.0
@export_range(0.0, 2.0, 0.05) var color: float = 1.0

@export_group("Detail")
## 입자의 크기. 720줄 화면에서의 픽셀 수.
@export_range(0.5, 4.0, 0.1) var grain_size: float = 1.2
## 1초에 입자가 바뀌는 횟수. 너무 크면 지글거린다.
@export_range(1.0, 30.0, 1.0) var grain_rate: float = 14.0
## 이보다 밝은 빛만 할레이션을 만든다.
@export_range(0.2, 0.95, 0.01) var halation_threshold: float = 0.55
@export var halation_color: Color = Color(1.0, 0.42, 0.22)

## 지금 화면에 쓰이는 값. 챕터가 바뀌는 동안에는 두 느낌의 중간이다.
var current: FilmProfile

var _from: FilmProfile
var _to: FilmProfile
var _tween: Tween
var _user: float = 1.0
var _sheet: ColorRect
var _material: ShaderMaterial


func _ready() -> void:
	# 3D 화면 바로 위, 글자와 메뉴 아래.
	layer = -1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/film_look.gdshader")
	_sheet = ColorRect.new()
	_sheet.material = _material
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	if profile == null:
		push_warning("FilmLook: profile이 비어 있어 기본값을 씁니다.")
		profile = FilmProfile.new()
	current = profile
	_soften_bloom()
	for i: int in mini(restorers.size(), restored.size()):
		restorers[i].restoration_started.connect(_on_restoration_started.bind(restored[i]))
	if ending != null and at_ending != null:
		ending.started.connect(go_to.bind(at_ending, ending_time))
	if opening != null and at_silence != null:
		opening.silence_fell.connect(go_to.bind(at_silence, silence_time))
	add_to_group(GameSettings.GROUP)
	apply_settings()


func _process(_delta: float) -> void:
	# 실행 중에 인스펙터에서 바꾼 값도 바로 보이게 매번 적용한다.
	_apply()


## 지금 느낌에서 다른 느낌으로 천천히 옮겨 간다.
func go_to(next: FilmProfile, seconds: float) -> void:
	_from = current
	_to = next
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_blend, 0.0, 1.0, maxf(seconds, 0.01))


## 설정이 바뀌면 GameSettings가 호출한다.
func apply_settings() -> void:
	_user = GameSettings.get_value("film_strength") if GameSettings.get_value("film_look") else 0.0
	_apply()


func is_active() -> bool:
	return _user > 0.001


func _on_restoration_started(_origin: Vector3, _speed: float, next: FilmProfile) -> void:
	go_to(next, restore_time)


func _blend(weight: float) -> void:
	current = _to if weight >= 1.0 else _from.blended(_to, weight)


func _apply() -> void:
	_sheet.visible = is_active()
	var tone: float = clampf(color, 0.0, 2.0) * _user
	var values: Dictionary[StringName, Variant] = {
		&"grain": current.film_grain * film_grain * _user,
		&"print_grain": current.print_grain * print_grain * _user,
		&"halation": current.halation * halation * _user,
		&"saturation": lerpf(1.0, current.saturation, tone),
		&"contrast": lerpf(1.0, current.contrast, tone),
		&"black_lift": current.black_lift * tone,
		&"shadow_tint": current.shadow_tint,
		&"light_tint": current.light_tint,
		&"tint_amount": current.tint_amount * tone,
		&"grain_size": grain_size,
		&"grain_rate": grain_rate,
		&"halation_threshold": halation_threshold,
		&"halation_color": halation_color,
	}
	for key: StringName in values:
		_material.set_shader_parameter(key, values[key])
	if world_environment != null:
		var environment: Environment = world_environment.environment
		environment.glow_enabled = is_active() and current.soft_bloom * soft_bloom > 0.001
		environment.glow_intensity = current.soft_bloom * soft_bloom * _user


## 날카로운 빛 대신 넓고 옅게 번지게 한다.
func _soften_bloom() -> void:
	if world_environment == null:
		return
	var environment: Environment = world_environment.environment
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.glow_hdr_threshold = 0.85
	environment.glow_bloom = 0.03
	for level: int in 7:
		environment.set_glow_level(level, [0.0, 0.2, 0.6, 0.8, 0.7, 0.35, 0.0][level])
