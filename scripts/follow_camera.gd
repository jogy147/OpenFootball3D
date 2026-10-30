extends Camera3D
class_name FollowCamera

@export var target_path: NodePath
@export var ball_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 14.5, 19.5)
@export var smooth_speed: float = 5.5
@export var ball_weight: float = 0.62
@export var max_x_pan: float = 22.0
@export var max_z_pan: float = 9.0

var target: Node3D = null
var ball_target: Node3D = null


func _ready() -> void:
	if not target_path.is_empty():
		target = get_node_or_null(target_path)
	if not ball_path.is_empty():
		ball_target = get_node_or_null(ball_path)


func _physics_process(delta: float) -> void:
	if target == null and ball_target == null:
		return

	var focus_pos := Vector3.ZERO
	if target != null and ball_target != null:
		focus_pos = target.global_position.lerp(ball_target.global_position, ball_weight)
	elif target != null:
		focus_pos = target.global_position
	else:
		focus_pos = ball_target.global_position

	# Classic TV Broadcast Camera clamping so the pitch and North Tribune stay framed
	var clamped_focus := Vector3(
		clampf(focus_pos.x, -max_x_pan, max_x_pan),
		0.0,
		clampf(focus_pos.z * 0.55, -max_z_pan, max_z_pan)
	)

	var desired_position := clamped_focus + offset
	global_position = global_position.lerp(desired_position, clampf(smooth_speed * delta, 0.0, 1.0))

	var look_target := Vector3(clamped_focus.x, 0.5, focus_pos.z * 0.35)
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)
