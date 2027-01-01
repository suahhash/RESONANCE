class_name GameSettings
extends RefCounted
## 음량, 마우스, 화면 설정을 보관하고 파일로 저장한다.
## 파일이 없거나 깨져 있으면 기본값으로 시작한다.

## 설정이 바뀌면 이 그룹의 노드에 apply_settings()를 호출한다.
const GROUP: StringName = &"settings_listener"
const SECTION: String = "settings"

const DEFAULTS: Dictionary[String, Variant] = {
	"volume_master": 1.0,
	"volume_music": 1.0,
	"volume_ambience": 1.0,
	"volume_sfx": 1.0,
	"mouse_sensitivity": 1.0,
	"invert_y": false,
	"dash_view": true,
	"fullscreen": false,
	"water_reflection": true,
	"full_resolution": false,
	"show_fps": false,
	"film_look": true,
	"film_strength": 1.0,
}
const LIMITS: Dictionary[String, Vector2] = {
	"volume_master": Vector2(0.0, 1.0),
	"volume_music": Vector2(0.0, 1.0),
	"volume_ambience": Vector2(0.0, 1.0),
	"volume_sfx": Vector2(0.0, 1.0),
	"mouse_sensitivity": Vector2(0.2, 3.0),
	"film_strength": Vector2(0.0, 1.0),
}
## 3D 화면을 그리는 세로 줄 수의 상한. 모니터가 더 촘촘하면 이만큼만 그려서 키운다.
## 글자와 메뉴는 언제나 모니터의 해상도로 그린다.
const RENDER_LINES: float = 1080.0
const BUSES: Dictionary[String, StringName] = {
	"volume_master": &"Master",
	"volume_music": &"Music",
	"volume_ambience": &"Ambience",
	"volume_sfx": &"SFX",
}

## 저장 위치. 자동 테스트는 실제 설정을 건드리지 않도록 다른 경로를 쓴다.
static var file_path: String = "user://settings.cfg"

## 창 모드를 바꾸려고 한 횟수. 자동 테스트에서 쓴다.
static var window_requests: int = 0

static var _started: bool = false
static var _values: Dictionary[String, Variant] = {}


static func get_value(key: String) -> Variant:
	_ensure_loaded()
	return _values[key]


static func set_value(tree: SceneTree, key: String, value: Variant) -> void:
	_ensure_loaded()
	_values[key] = _cleaned(key, value)
	if key == "fullscreen":
		_apply_window_mode()
	apply(tree)


static func apply(tree: SceneTree) -> void:
	_ensure_loaded()
	for key: String in BUSES:
		var bus: int = AudioServer.get_bus_index(BUSES[key])
		if bus < 0:
			push_warning("GameSettings: '%s' 오디오 버스가 없습니다." % BUSES[key])
			continue
		var volume: float = _values[key]
		AudioServer.set_bus_mute(bus, volume <= 0.001)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))
	# 게임을 켰을 때 한 번, 저장해 둔 전체 화면으로 시작한다.
	if not _started:
		_started = true
		if _values["fullscreen"]:
			_apply_window_mode()
	apply_resolution(tree)
	tree.call_group(GROUP, &"apply_settings")


static func save() -> bool:
	_ensure_loaded()
	var file: ConfigFile = ConfigFile.new()
	for key: String in _values:
		file.set_value(SECTION, key, _values[key])
	var error: Error = file.save(file_path)
	if error != OK:
		push_warning("GameSettings: 설정을 저장하지 못했습니다: %s" % error_string(error))
	return error == OK


static func reset(tree: SceneTree) -> void:
	_values.assign(DEFAULTS)
	_apply_window_mode()
	apply(tree)


## 파일에서 다시 읽는다. reload라는 이름은 스크립트의 내장 함수와 겹쳐 쓸 수 없다.
static func load_from_file() -> void:
	_values.assign(DEFAULTS)
	if not FileAccess.file_exists(file_path):
		return
	var file: ConfigFile = ConfigFile.new()
	var error: Error = file.load(file_path)
	if error != OK:
		push_warning("GameSettings: 설정 파일을 읽지 못해 기본값을 씁니다: %s" % error_string(error))
		return
	for key: String in DEFAULTS:
		_values[key] = _cleaned(key, file.get_value(SECTION, key, DEFAULTS[key]))


static func _ensure_loaded() -> void:
	if _values.is_empty():
		load_from_file()


## 형식이 다르거나 범위를 벗어난 값은 바로잡는다.
static func _cleaned(key: String, value: Variant) -> Variant:
	if typeof(DEFAULTS[key]) == TYPE_BOOL:
		return value if value is bool else DEFAULTS[key]
	if not (value is float or value is int) or is_nan(float(value)):
		return DEFAULTS[key]
	return clampf(float(value), LIMITS[key].x, LIMITS[key].y)


## 창의 크기에 맞춰 3D 화면의 해상도를 정한다. 창 크기가 바뀔 때도 부른다.
static func apply_resolution(tree: SceneTree) -> void:
	_ensure_loaded()
	tree.root.scaling_3d_scale = 1.0 if _values["full_resolution"] else get_render_scale(tree.root.size.y)


static func get_render_scale(window_lines: float) -> float:
	return clampf(RENDER_LINES / maxf(window_lines, 1.0), 0.4, 1.0)


## 창 모드를 바꿀 수 없는 곳: 화면이 없을 때와 에디터의 게임 탭 안.
static func _has_own_window() -> bool:
	return DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()


static func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [
			DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## 설정에서 켜거나 끌 때와 게임을 켰을 때만 부른다. 장면이 바뀔 때마다 부르면
## 창의 단추로 전체 화면을 켠 사람의 화면이 풀린다.
static func _apply_window_mode() -> void:
	window_requests += 1
	if not _has_own_window():
		return
	var wanted: bool = _values["fullscreen"]
	if wanted != _is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if wanted
				else DisplayServer.WINDOW_MODE_WINDOWED)


## 창의 단추로 바꾼 전체 화면을 설정에 옮겨 적는다. 설정 화면을 열 때 부른다.
static func read_window_mode() -> void:
	_ensure_loaded()
	if _has_own_window():
		_values["fullscreen"] = _is_fullscreen()
