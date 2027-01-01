class_name Footsteps
extends AudioStreamPlayer3D
## 구두 소리. 발뒤꿈치가 땅에 닿는 순간마다 울린다.
## stream에 넣은 AudioStreamRandomizer가 네 가지 소리를 섞고 높낮이를 조금씩 바꾼다.

@export var animator: CharacterAnimator
## 살살 걸을 때와 힘차게 뛸 때의 음량(dB).
@export_range(-40.0, 6.0, 0.5) var soft_volume_db: float = -16.0
@export_range(-40.0, 6.0, 0.5) var hard_volume_db: float = -9.0
## 이 높이(m)보다 낮은 곳에서만 난다. 물이 고인 바닥의 찰박임에 쓴다.
@export var max_height: float = 1000.0


func _ready() -> void:
	if animator == null or stream == null:
		push_warning("Footsteps: animator와 stream이 필요해 발소리가 나지 않습니다.")
		return
	animator.foot_struck.connect(_on_foot_struck)


func _on_foot_struck(strength: float) -> void:
	var body: PlayerController = animator.body
	if body != null and not body.is_on_floor():
		return
	if animator.global_position.y > max_height:
		return
	volume_db = lerpf(soft_volume_db, hard_volume_db, strength)
	play()
