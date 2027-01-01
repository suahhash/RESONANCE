class_name Checkpoint
extends Area3D
## 지나가면 추락했을 때 돌아올 지점이 이곳으로 바뀐다.


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		(body as PlayerController).set_respawn_point(global_transform)
