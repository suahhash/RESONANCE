class_name MusicLayer
extends Resource
## 음악의 한 겹. 어떤 퍼즐을 풀면 들리기 시작하는지 정한다.

@export var id: StringName = &""
## 이 퍼즐(PuzzleController의 puzzle_id)을 풀면 들린다. 비워 두면 처음부터 들린다.
@export var unlocked_by: StringName = &""
## 모든 레이어는 길이와 템포가 같아야 한다. 규격은 docs/AUDIO_DESIGN.md 참고.
@export var stream: AudioStream
@export_range(-40.0, 6.0, 0.5) var volume_db: float = 0.0
