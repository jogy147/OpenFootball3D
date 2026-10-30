extends CharacterBody3D
class_name Player

# Core Physics & Gameplay Tunables (derived from PlayerData attributes)
@export var move_speed: float = 7.5
@export var sprint_speed: float = 10.5
@export var acceleration: float = 26.0
@export var pass_power: float = 5.2
@export var shoot_power: float = 10.0
@export var shoot_lift: float = 1.65
@export var interact_distance: float = 1.65
@export var dribble_push_force: float = 1.15

# Player Attributes (50 - 99 scale, synced with PlayerData)
@export var attr_speed: float = 78.0
@export var attr_stamina: float = 80.0
@export var attr_shot_power: float = 78.0
@export var attr_pass_accuracy: float = 78.0
@export var attr_ball_control: float = 78.0

# Team & Role State
@export var team_side: String = "Home" # "Home" (+X attack) or "Away" (-X attack)
@export var role: String = "ST"        # "GK", "DEF", "MID", "ST"
@export var shirt_number: int = 9
@export var is_human_controlled: bool = false
@export var ai_enabled: bool = true

var player_data: PlayerData = null
var home_position: Vector3 = Vector3.ZERO
var facing_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
var simulated_input_dir: Vector2 = Vector2.ZERO
var is_sprinting: bool = false
var current_stamina: float = 100.0
var tackle_cooldown: float = 0.0
var ai_decision_cooldown: float = 0.0

var ball_ref: Ball = null
var match_context: Node = null
var visual: HumanoidVisual = null
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	add_to_group("player")
	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.36
		cap.height = 1.75
		col.shape = cap
		col.position = Vector3(0.0, 0.875, 0.0)
		add_child(col)

	visual = get_node_or_null("HumanoidVisual") as HumanoidVisual
	if visual == null:
		visual = HumanoidVisual.new()
		visual.name = "HumanoidVisual"
		add_child(visual)

	_recompute_stats_from_attributes()
	visual.set_active_indicator(is_human_controlled)


func setup_from_data(
	data: PlayerData,
	p_team_side: String,
	p_home_pos: Vector3,
	jersey_col: Color,
	shorts_col: Color,
	socks_col: Color
) -> void:
	player_data = data
	team_side = p_team_side
	home_position = p_home_pos
	if data != null:
		role = data.role
		shirt_number = data.shirt_number
		attr_speed = data.speed
		attr_stamina = data.stamina
		attr_shot_power = data.shot_power
		attr_pass_accuracy = data.pass_accuracy
		attr_ball_control = data.ball_control
		current_stamina = data.current_stamina
	_recompute_stats_from_attributes()
	facing_direction = Vector3(1.0, 0.0, 0.0) if team_side == "Home" else Vector3(-1.0, 0.0, 0.0)
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	if visual != null:
		visual.apply_kit(jersey_col, shorts_col, socks_col, shirt_number)
		visual.set_active_indicator(is_human_controlled)


func _recompute_stats_from_attributes() -> void:
	# Convert 30..99 attribute scale into responsive 3D speeds and forces
	move_speed = lerpf(5.8, 8.6, clampf((attr_speed - 40.0) / 59.0, 0.0, 1.0))
	sprint_speed = move_speed * 1.32
	pass_power = lerpf(4.2, 6.8, clampf((attr_pass_accuracy - 40.0) / 59.0, 0.0, 1.0))
	shoot_power = lerpf(7.8, 12.2, clampf((attr_shot_power - 40.0) / 59.0, 0.0, 1.0))
	dribble_push_force = lerpf(1.45, 0.92, clampf((attr_ball_control - 40.0) / 59.0, 0.0, 1.0))


func set_human_controlled(active: bool) -> void:
	is_human_controlled = active
	if visual != null:
		visual.set_active_indicator(active)


func _physics_process(delta: float) -> void:
	if tackle_cooldown > 0.0:
		tackle_cooldown -= delta
	if ai_decision_cooldown > 0.0:
		ai_decision_cooldown -= delta

	if not is_on_floor():
		velocity.y -= gravity * delta

	var input_dir := Vector2.ZERO
	var wants_sprint := false

	if is_human_controlled or simulated_input_dir.length_squared() > 0.001:
		input_dir = _get_movement_input()
		wants_sprint = is_sprinting or Input.is_key_pressed(KEY_SHIFT)
	elif ai_enabled:
		input_dir = _compute_ai_movement_and_actions(delta)
		wants_sprint = is_sprinting

	# Stamina consumption & recovery
	if wants_sprint and input_dir.length_squared() > 0.05 and current_stamina > 5.0:
		var drain_rate := lerpf(6.5, 2.8, clampf((attr_stamina - 40.0) / 59.0, 0.0, 1.0))
		current_stamina = maxf(0.0, current_stamina - drain_rate * delta)
	else:
		wants_sprint = false
		current_stamina = minf(100.0, current_stamina + 3.2 * delta)

	if player_data != null:
		player_data.current_stamina = current_stamina

	var move_vec := Vector3(input_dir.x, 0.0, input_dir.y)
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var stamina_factor := lerpf(0.75, 1.0, clampf(current_stamina / 100.0, 0.0, 1.0))
	var current_max_speed := (sprint_speed if wants_sprint else move_speed) * stamina_factor

	if move_vec.length_squared() > 0.001:
		facing_direction = move_vec.normalized()
		velocity.x = move_toward(velocity.x, move_vec.x * current_max_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_vec.z * current_max_speed, acceleration * delta)
		rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	move_and_slide()

	# Dribble ball guidance & last touch tracking
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is Ball:
			var b := collider as Ball
			b.last_touch_team = team_side
			b.last_touch_player = self
			var push_dir := -col.get_normal()
			push_dir.y = 0.0
			if push_dir.length_squared() > 0.001:
				b.apply_central_impulse(push_dir.normalized() * dribble_push_force * delta * 9.0)

	# Update 3D humanoid limb animation
	if visual != null:
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		visual.update_animation(delta, horiz_speed)

	# Keyboard actions for active human player
	if is_human_controlled:
		if Input.is_action_just_pressed("ui_accept"):
			perform_pass()
		if Input.is_action_just_pressed("ui_select"):
			perform_shoot()


func _unhandled_input(event: InputEvent) -> void:
	if not is_human_controlled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J:
			perform_pass()
		elif event.keycode == KEY_K:
			perform_shoot()
		elif event.keycode == KEY_L:
			perform_tackle()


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


func _compute_ai_movement_and_actions(_delta: float) -> Vector2:
	if ball_ref == null:
		return Vector2.ZERO

	var ball_pos := ball_ref.global_position
	var my_pos := global_position
	var dist_to_ball := Vector2(my_pos.x, my_pos.z).distance_to(Vector2(ball_pos.x, ball_pos.z))
	var attack_dir_x := 1.0 if team_side == "Home" else -1.0
	var target_goal_pos := Vector3(30.0 * attack_dir_x, 0.0, 0.0)
	var own_goal_pos := Vector3(-30.0 * attack_dir_x, 0.0, 0.0)

	# 1. Goalkeeper AI
	if role == "GK":
		is_sprinting = false
		var gk_x := own_goal_pos.x + attack_dir_x * 1.8
		var gk_z := clampf(ball_pos.z * 0.55, -3.1, 3.1)
		if dist_to_ball < 4.2 and abs(ball_pos.x - own_goal_pos.x) < 7.0:
			gk_x = ball_pos.x
			gk_z = ball_pos.z
		if can_interact_with_ball() and ai_decision_cooldown <= 0.0:
			ai_decision_cooldown = 0.45
			perform_pass(Vector3(attack_dir_x, 0.0, clampf(-my_pos.z * 0.1, -0.4, 0.4)).normalized())
		return _steer_towards(Vector3(gk_x, 0.0, gk_z), 0.35)

	# 2. If AI is in range of the ball: shoot, pass, or dribble towards opponent goal
	if can_interact_with_ball() and ai_decision_cooldown <= 0.0:
		ai_decision_cooldown = 0.38
		var dist_to_opp_goal := Vector2(my_pos.x, my_pos.z).distance_to(Vector2(target_goal_pos.x, target_goal_pos.z))
		if dist_to_opp_goal < 17.5:
			var aim_z := clampf(-my_pos.z * 0.25, -2.2, 2.2)
			var shot_dir := (Vector3(target_goal_pos.x, 0.0, aim_z) - my_pos).normalized()
			perform_shoot(shot_dir)
			return Vector2(shot_dir.x, shot_dir.z)

		# Look for an open forward teammate to pass to
		if match_context != null and match_context.has_method("find_best_pass_target"):
			var mate: Player = match_context.find_best_pass_target(self)
			if mate != null:
				var mate_advance := (mate.global_position.x - my_pos.x) * attack_dir_x
				if mate_advance > 3.5:
					var pass_dir := (mate.global_position - my_pos).normalized()
					perform_pass(pass_dir)
					return Vector2(pass_dir.x, pass_dir.z)

		# Otherwise dribble toward opponent goal
		var dribble_dir := (target_goal_pos - my_pos).normalized()
		ball_ref.last_touch_team = team_side
		ball_ref.last_touch_player = self
		ball_ref.kick(dribble_dir, 2.1, 0.0)
		return Vector2(dribble_dir.x, dribble_dir.z)

	# 3. Determine whether this AI player is the designated chaser for its team
	var is_designated_chaser := false
	if match_context != null and match_context.has_method("is_closest_chaser"):
		is_designated_chaser = match_context.is_closest_chaser(self)
	elif dist_to_ball < 11.0:
		is_designated_chaser = true

	if is_designated_chaser:
		is_sprinting = dist_to_ball > 3.5
		if dist_to_ball <= interact_distance * 1.15 and ball_ref.last_touch_team != team_side:
			perform_tackle()
		return _steer_towards(ball_pos, 0.2)

	# 4. Tactical formation positioning shifted dynamically by ball X position
	is_sprinting = false
	var ball_shift_x := ball_pos.x * 0.38
	var ball_shift_z := ball_pos.z * 0.22
	var tactical_target := Vector3(
		clampf(home_position.x + ball_shift_x, -26.0, 26.0),
		0.0,
		clampf(home_position.z + ball_shift_z, -17.5, 17.5)
	)
	return _steer_towards(tactical_target, 0.75)


func _steer_towards(target_pos: Vector3, stop_radius: float) -> Vector2:
	var diff := Vector2(target_pos.x - global_position.x, target_pos.z - global_position.z)
	if diff.length() <= stop_radius:
		return Vector2.ZERO
	return diff.normalized()


func can_interact_with_ball(target_ball: Ball = null) -> bool:
	var b := target_ball if target_ball != null else ball_ref
	if b == null:
		return false
	var dist := Vector2(global_position.x, global_position.z).distance_to(Vector2(b.global_position.x, b.global_position.z))
	return dist <= interact_distance


func perform_pass(custom_direction: Vector3 = Vector3.ZERO) -> bool:
	if not can_interact_with_ball():
		return false
	var dir := custom_direction
	if dir.length_squared() <= 0.001:
		# Smart assist: if match_context has a teammate in facing cone, aim toward them
		if match_context != null and match_context.has_method("find_best_pass_target"):
			var mate: Player = match_context.find_best_pass_target(self)
			if mate != null:
				dir = (mate.global_position - global_position).normalized()
		if dir.length_squared() <= 0.001:
			dir = facing_direction

	dir.y = 0.0
	dir = dir.normalized()
	facing_direction = dir
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)

	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	ball_ref.kick(dir, pass_power, 0.15)
	if visual != null:
		visual.trigger_pass_anim()
	return true


func perform_shoot(custom_direction: Vector3 = Vector3.ZERO) -> bool:
	if not can_interact_with_ball():
		return false
	var dir := custom_direction if custom_direction.length_squared() > 0.001 else facing_direction
	dir.y = 0.0
	dir = dir.normalized()
	facing_direction = dir
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)

	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	ball_ref.kick(dir, shoot_power, shoot_lift)
	if visual != null:
		visual.trigger_shoot_anim()
	return true


func perform_tackle() -> bool:
	if tackle_cooldown > 0.0:
		return false
	tackle_cooldown = 0.65
	if visual != null:
		visual.trigger_pass_anim()
	if not can_interact_with_ball():
		return false
	var dir := facing_direction.normalized()
	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	ball_ref.kick(dir, pass_power * 0.85, 0.1)
	return true
