class_name MusicDirector
extends Node
## 퍼즐을 풀 때마다 음악을 한 겹씩 더한다.
## 모든 레이어는 처음부터 소리 없이 함께 재생되므로 언제 켜져도 박자가 맞는다.
## 게임 진행은 이 노드에 의존하지 않는다. 음악이 없거나 꺼져 있어도 퍼즐은 풀린다.

## 레이어가 처음 켜질 때 한 번만 발생한다.
signal layer_activated(layer_id: StringName)

const SILENT_DB: float = -80.0
## 레이어끼리 길이가 이보다(초) 더 다르면 반복할수록 어긋난다.
const LENGTH_TOLERANCE: float = 0.005

@export var puzzles: Array[PuzzleController] = []
@export var layers: Array[MusicLayer] = []
## 새 레이어가 서서히 커지는 시간(초).
@export_range(0.1, 20.0, 0.1) var fade_time: float = 4.0

@export_group("Ambience")
@export var ambience_stream: AudioStream
@export_range(-40.0, 6.0, 0.5) var ambience_volume_db: float = 0.0
## 음악이 모두 돌아왔을 때 침묵의 바람 소리가 줄어드는 정도(dB).
@export_range(-40.0, 0.0, 0.5) var ambience_duck_db: float = -9.0

var _mix: AudioStreamSynchronized
var _active: Dictionary[StringName, bool] = {}
var _levels: PackedFloat32Array = PackedFloat32Array()
var _waits: PackedFloat32Array = PackedFloat32Array()

@onready var _music: AudioStreamPlayer = $Music
@onready var _ambience: AudioStreamPlayer = $Ambience


func _ready() -> void:
	_build_mix()
	for puzzle: PuzzleController in puzzles:
		if puzzle == null:
			push_warning("MusicDirector: 비어 있는 퍼즐 연결이 있습니다.")
			continue
		puzzle.puzzle_solved.connect(_on_puzzle_solved)
	if ambience_stream != null:
		_ambience.stream = _as_loop(ambience_stream)
		_ambience.volume_db = ambience_volume_db
		_ambience.play()
	# 처음부터 들려야 하는 레이어.
	_on_puzzle_solved(&"")


func _process(delta: float) -> void:
	var sum: float = 0.0
	for i: int in layers.size():
		var goal: float = 0.0
		if is_layer_active(layers[i].id):
			_waits[i] = maxf(_waits[i] - delta, 0.0)
			goal = 1.0 if is_zero_approx(_waits[i]) else 0.0
		_levels[i] = move_toward(_levels[i], goal, delta / fade_time)
		sum += _levels[i]
		_mix.set_sync_stream_volume(i, _to_db(_levels[i], layers[i].volume_db))
	if not layers.is_empty():
		_ambience.volume_db = ambience_volume_db + ambience_duck_db * sum / layers.size()


## 레이어를 켠다. 이미 켜져 있거나 없는 레이어면 false를 돌려준다.
func activate_layer(layer_id: StringName) -> bool:
	if not _active.has(layer_id) or _active[layer_id]:
		return false
	_active[layer_id] = true
	layer_activated.emit(layer_id)
	return true


func is_layer_active(layer_id: StringName) -> bool:
	return _active.get(layer_id, false)


## 지금 들리는 크기. 0이면 무음, 1이면 다 켜진 상태.
func get_layer_level(layer_id: StringName) -> float:
	for i: int in layers.size():
		if layers[i].id == layer_id:
			return _levels[i]
	return 0.0


func _on_puzzle_solved(puzzle_id: StringName) -> void:
	for layer: MusicLayer in layers:
		if layer.unlocked_by == puzzle_id:
			activate_layer(layer.id)


func _build_mix() -> void:
	# 음원이 없는 레이어는 건너뛰어 나머지가 계속 재생되게 한다.
	for i: int in range(layers.size() - 1, -1, -1):
		if layers[i] == null or layers[i].stream == null:
			push_warning("MusicDirector: %d번 레이어에 음원이 없어 건너뜁니다." % i)
			layers.remove_at(i)
	_levels.resize(layers.size())
	_waits.resize(layers.size())
	_mix = AudioStreamSynchronized.new()
	_mix.stream_count = layers.size()
	for i: int in layers.size():
		_active[layers[i].id] = false
		_waits[i] = layers[i].delay
		_mix.set_sync_stream(i, _as_loop(layers[i].stream))
		_mix.set_sync_stream_volume(i, SILENT_DB)
		var gap: float = absf(layers[i].stream.get_length() - layers[0].stream.get_length())
		if gap > LENGTH_TOLERANCE:
			push_warning("MusicDirector: '%s'의 길이가 첫 레이어와 %.3f초 달라 점점 어긋납니다."
					% [layers[i].id, gap])
	if not layers.is_empty():
		_music.stream = _mix
		_music.play()


## 가져오기 설정과 상관없이 반복 재생되게 한다.
func _as_loop(stream: AudioStream) -> AudioStream:
	var copy: AudioStream = stream.duplicate() as AudioStream
	if copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = true
	elif copy is AudioStreamWAV:
		var wav: AudioStreamWAV = copy as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	elif copy is AudioStreamMP3:
		push_warning("MusicDirector: MP3는 반복 지점에 틈이 생깁니다. WAV나 OGG를 쓰세요.")
		(copy as AudioStreamMP3).loop = true
	return copy


func _to_db(level: float, full_db: float) -> float:
	return SILENT_DB if level <= 0.001 else maxf(linear_to_db(level) + full_db, SILENT_DB)
