class_name PuzzleController
extends Node
## 필요한 대상이 모두 깨어났는지 판단하고, 해결을 정확히 한 번만 알린다.

signal puzzle_solved(puzzle_id: StringName)

enum State { UNSOLVED, SOLVED }

@export var puzzle_id: StringName = &"p0_first_gate"
@export var required_targets: Array[ResonanceTarget] = []

var state: State = State.UNSOLVED


func _ready() -> void:
	if required_targets.is_empty():
		push_error("PuzzleController '%s': required_targets가 비어 있어 풀 수 없습니다." % puzzle_id)
	for target: ResonanceTarget in required_targets:
		if target == null:
			push_error("PuzzleController '%s': 비어 있는 대상이 있습니다." % puzzle_id)
			continue
		target.activated.connect(_on_target_activated)


func _on_target_activated(_target: ResonanceTarget) -> void:
	if state == State.SOLVED:
		return
	for target: ResonanceTarget in required_targets:
		if target == null or target.state != ResonanceTarget.State.ACTIVATED:
			return
	state = State.SOLVED
	puzzle_solved.emit(puzzle_id)
