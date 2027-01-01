class_name StoryCamera
extends Camera3D
## 연출용 카메라. 플레이어 카메라에서 부드럽게 넘겨받고 돌려준다.

@export var rig: CameraRig


## 지금 보이는 화면에서 출발해 목표 위치로 움직인다.
func move_to(pose: Node3D, seconds: float) -> void:
	_take_over()
	await _glide(pose.global_transform, seconds)


## 처음부터 이 위치에서 시작한다.
func cut_to(pose: Node3D) -> void:
	_take_over()
	global_transform = pose.global_transform


## 플레이어 카메라 자리로 돌아가 화면을 넘겨준다.
func give_back(seconds: float) -> void:
	var start: Transform3D = global_transform
	# 돌아가는 동안 플레이어 카메라가 움직여도 정확히 그 자리에서 이어지게 한다.
	var step: Callable = func(weight: float) -> void:
		global_transform = start.interpolate_with(rig.get_camera().global_transform, weight)
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(step, 0.0, 1.0, seconds)
	await tween.finished
	rig.get_camera().make_current()


func _take_over() -> void:
	if current:
		return
	global_transform = rig.get_camera().global_transform
	fov = rig.get_camera().fov
	make_current()


func _glide(goal: Transform3D, seconds: float) -> void:
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "global_transform", goal, seconds)
	await tween.finished
