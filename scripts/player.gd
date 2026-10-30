extends CharacterBody3D
class_name Player

@export var move_speed: float = 7.5
@export var sprint_speed: float = 10.5
@export var acceleration: float = 25.0
@export var pass_power: float = 4.5
@export var shoot_power: float = 9.0
@export var shoot_lift: float = 1.6
@export var interact_distance: float = 1.6
@export var dribble_push_force: float = 1.2

var facing_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
var simulated_input_dir: Vector2 = Vector2.ZERO
var is_sprinting: bool = false
var ball_ref: Ball = null
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	add_to_group("player")
	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		col.shape = cap
		col.position = Vector3(0.0, 0.9, 0.0)
		add_child(col)

	if get_node_or_null("MeshInstance3D") == null:
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = "MeshInstance3D"
		var cap_mesh := CapsuleMesh.new()
		cap_mesh.radius = 0.4
		cap_mesh.height = 1.8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.12, 0.38, 0.85)
		cap_mesh.material = mat
		mesh_inst.mesh = cap_mesh
		mesh_inst.position = Vector3(0.0, 0.9, 0.0)
		add_child(mesh_inst)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	var input_dir := _get_movement_input()
	var move_vec := Vector3(input_dir.x, 0.0, input_dir.y)
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var current_max_speed := sprint_speed if (is_sprinting or Input.is_key_pressed(KEY_SHIFT)) else move_speed

	if move_vec.length_squared() > 0.001:
		facing_direction = move_vec.normalized()
		velocity.x = move_toward(velocity.x, move_vec.x * current_max_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_vec.z * current_max_speed, acceleration * delta)
		rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	move_and_slide()

	# Light dribble push when running into the ball
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is Ball:
			var push_dir := -col.get_normal()
			push_dir.y = 0.0
			if push_dir.length_squared() > 0.001:
				(collider as Ball).apply_central_impulse(push_dir.normalized() * dribble_push_force * delta * 10.0)

	# Keyboard actions for Pass (J or Space) and Shoot (K or Enter)
	if Input.is_action_just_pressed("ui_accept"):
		perform_pass()
	if Input.is_action_just_pressed("ui_select"):
		perform_shoot()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J:
			perform_pass()
		elif event.keycode == KEY_K:
			perform_shoot()


func _get_movement_input() -> Vector2:
	if simulated_input_dir.length_squared() > 0.001:
		return simulated_input_dir

	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
		dir.y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
		dir.y -= 1.0
	return dir


func can_interact_with_ball(target_ball: Ball = null) -> bool:
	var b := target_ball if target_ball != null else ball_ref
	if b == null:
		return false
	var dist := Vector2(global_position.x, global_position.z).distance_to(Vector2(b.global_position.x, b.global_position.z))
	return dist <= interact_distance


func perform_pass(custom_direction: Vector3 = Vector3.ZERO) -> bool:
	if not can_interact_with_ball():
		return false
	var dir := custom_direction if custom_direction.length_squared() > 0.001 else facing_direction
	dir.y = 0.0
	ball_ref.kick(dir, pass_power, 0.15)
	return true


func perform_shoot(custom_direction: Vector3 = Vector3.ZERO) -> bool:
	if not can_interact_with_ball():
		return false
	var dir := custom_direction if custom_direction.length_squared() > 0.001 else facing_direction
	dir.y = 0.0
	ball_ref.kick(dir, shoot_power, shoot_lift)
	return true
