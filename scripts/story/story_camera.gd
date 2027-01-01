class_name StoryCamera
extends Camera3D
## 연출용 카메라. 플레이어 카메라에서 부드럽게 넘겨받고 돌려준다.

@export var rig: CameraRig


## 지금 보이는 화면에서 출발해 목표 위치로 움직인다.
func move_to(pose: Node3D, seconds: float) -> void:
	_take_over()
	await _glide(pose.global_transform, seconds)


func move_to_transform(goal: Transform3D, seconds: float) -> void:
	_take_over()
	await _glide(goal, seconds)


## 화각과 배경 흐림, 노출을 서서히 바꾼다. focus는 또렷하게 남길 거리(m).
func change_lens(new_fov: float, blur: float, exposure: float, focus: float, seconds: float) -> void:
	var lens: CameraAttributesPractical = attributes as CameraAttributesPractical
	if lens == null:
		lens = CameraAttributesPractical.new()
		lens.dof_blur_amount = 0.0
		attributes = lens
	lens.dof_blur_far_distance = focus + 0.6
	lens.dof_blur_far_transition = 4.0
	lens.dof_blur_far_enabled = true
	var tween: Tween = create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "fov", new_fov, seconds)
	# 멀리 있을 때 흐리면 주인공까지 흐려진다. 가까워진 뒤에 흐려지고, 멀어지기 전에 걷힌다.
	if blur > lens.dof_blur_amount:
		tween.tween_property(lens, "dof_blur_amount", blur, seconds * 0.35).set_delay(seconds * 0.65)
	else:
		tween.tween_property(lens, "dof_blur_amount", blur, seconds * 0.3)
	tween.tween_property(lens, "exposure_multiplier", exposure, seconds)
	await tween.finished
	# 흐림을 쓰지 않을 때는 계산도 하지 않는다.
	lens.dof_blur_far_enabled = blur > 0.0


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
