extends Camera3D
class_name FollowCamera

@export var target_path: NodePath
@export var ball_path: NodePath
@export var base_offset: Vector3 = Vector3(0.0, 14.5, 19.5)
@export var zoom_scale: float = 1.0
@export var smooth_speed: float = 2.2
@export var ball_weight: float = 0.60
@export var max_x_pan: float = 23.0
@export var max_z_pan: float = 9.5

var offset: Vector3 = Vector3(0.0, 14.5, 19.5)
var target: Node3D = null
var ball_target: Node3D = null
var ahead := Vector3.ZERO         # Extra look towards a target, for the keeper
var _ahead := Vector3.ZERO
var goal_view := 0.0              # -1 or 1: stand behind the penalty taker and look at that goal
var _was_goal_view := 0.0
var _wide_fov := 0.0


func _ready() -> void:
	offset = base_offset * zoom_scale
	if not target_path.is_empty():
		target = get_node_or_null(target_path)
	if not ball_path.is_empty():
		ball_target = get_node_or_null(ball_path)


func set_zoom_scale(new_zoom: float) -> void:
	zoom_scale = clampf(new_zoom, 0.7, 1.5)
	offset = base_offset * zoom_scale


func _physics_process(delta: float) -> void:
	if goal_view != 0.0:
		if _was_goal_view == 0.0:
			_wide_fov = fov
		_was_goal_view = goal_view
		fov = 40.0 # The goal fills more of the picture
		global_position = Vector3(goal_view * 13.6, 3.7, 0.0)
		look_at(Vector3(goal_view * 30.0, 0.9, 0.0), Vector3.UP)
		return
	if target == null and ball_target == null:
		return

	var focus_pos := Vector3.ZERO
	var dynamic_zoom := zoom_scale
	if target != null and ball_target != null:
		focus_pos = target.global_position.lerp(ball_target.global_position, ball_weight)
		var spread := Vector2(target.global_position.x, target.global_position.z).distance_to(
			Vector2(ball_target.global_position.x, ball_target.global_position.z)
		)
		dynamic_zoom = zoom_scale * clampf(1.0 + (spread - 10.0) * 0.008, 0.92, 1.18)
	elif target != null:
		focus_pos = target.global_position
	else:
		focus_pos = ball_target.global_position

	var clamped_focus := Vector3(
		clampf(focus_pos.x, -max_x_pan, max_x_pan),
		0.0,
		clampf(focus_pos.z * 0.55, -max_z_pan, max_z_pan)
	)

	_ahead = _ahead.lerp(ahead, clampf(3.0 * delta, 0.0, 1.0))
	clamped_focus.x = clampf(clamped_focus.x + _ahead.x, -max_x_pan, max_x_pan)
	clamped_focus.z = clampf(clamped_focus.z + _ahead.z * 0.5, -max_z_pan, max_z_pan)
	dynamic_zoom *= 1.0 + minf(_ahead.length() * 0.018, 0.4)

	var desired_position := clamped_focus + base_offset * dynamic_zoom
	if _was_goal_view != 0.0:
		_was_goal_view = 0.0
		fov = _wide_fov
		global_position = desired_position # A cut, no flight across the pitch
	global_position = global_position.lerp(desired_position, clampf(smooth_speed * delta, 0.0, 1.0))

	var look_target := global_position - base_offset * dynamic_zoom + Vector3(0.0, 0.5, 0.0)
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)
