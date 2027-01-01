class_name PostureDirector
extends Node
## 퍼즐을 풀 때마다 주인공의 구부정한 자세가 조금씩 펴진다.
## 음악처럼 진행과 분리되어 있어, 이 노드가 없어도 퍼즐은 풀린다.

@export var animator: CharacterAnimator
@export var puzzles: Array[PuzzleController] = []
## 퍼즐을 하나 풀 때마다 이 값으로 바뀐다. 첫 값이 첫 퍼즐을 푼 뒤의 구부정한 정도.
@export var slump_steps: Array[float] = [0.55, 0.2]
## 색이 번지기 시작한 뒤 숨을 들이쉴 때까지의 시간(초).
@export_range(0.0, 5.0, 0.1) var delay: float = 1.0
## 몸이 펴지는 데 걸리는 시간(초).
@export_range(0.5, 10.0, 0.1) var rise_time: float = 4.0

@export_group("Ending")
## 엔딩이 시작되면 마지막으로 숨을 들이쉬고 완전히 곧게 선다.
@export var ending: EndingDirector
@export_range(0.0, 1.0, 0.05) var ending_slump: float = 0.0
## 카메라가 뒤돌아 주인공을 비출 때까지 기다리는 시간(초).
@export_range(0.0, 10.0, 0.1) var ending_delay: float = 4.2

var _solved: int = 0


func _ready() -> void:
	if animator == null:
		push_warning("PostureDirector: animator가 비어 있어 자세가 바뀌지 않습니다.")
		return
	for puzzle: PuzzleController in puzzles:
		if puzzle == null:
			push_warning("PostureDirector: 비어 있는 퍼즐 연결이 있습니다.")
			continue
		puzzle.puzzle_solved.connect(_on_puzzle_solved)
	if ending != null:
		ending.started.connect(_on_ending_started)


func _on_ending_started() -> void:
	animator.stand_taller(ending_slump, rise_time, ending_delay)


func _on_puzzle_solved(_puzzle_id: StringName) -> void:
	if slump_steps.is_empty():
		return
	var goal: float = slump_steps[mini(_solved, slump_steps.size() - 1)]
	_solved += 1
	animator.stand_taller(goal, rise_time, delay)
