extends Camera3D
class_name FollowCamera

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 12.0, 14.0)
@export var smooth_speed: float = 6.0
@export var look_ahead_factor: float = 0.25

var target: Node3D = null


func _ready() -> void:
	if not target_path.is_empty():
		target = get_node_or_null(target_path)


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var target_pos := target.global_position
	var desired_position := target_pos + offset
	global_position = global_position.lerp(desired_position, clampf(smooth_speed * delta, 0.0, 1.0))
	look_at(target_pos + Vector3(0.0, 0.6, 0.0), Vector3.UP)
