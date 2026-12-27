extends CharacterBody3D
class_name Player

# Core Physics & Gameplay Tunables (derived from PlayerData attributes)
@export var move_speed: float = 7.5
@export var sprint_speed: float = 10.2
@export var acceleration: float = 18.0
@export var pass_power: float = 5.4
@export var shoot_power: float = 10.5
@export var shoot_lift: float = 1.65
@export var interact_distance: float = 1.65
@export var dribble_push_force: float = 1.15

# Player Attributes (30 - 99 scale, synced with PlayerData)
@export var attr_speed: float = 78.0
@export var attr_stamina: float = 80.0
@export var attr_shot_power: float = 78.0
@export var attr_pass_accuracy: float = 78.0
@export var attr_ball_control: float = 78.0

# Team & Role State
@export var team_side: String = "Home" # "Home" (+X attack in 1st half) or "Away" (-X attack)
@export var role: String = "ST"        # "GK", "DEF", "MID", "ST"
@export var shirt_number: int = 9
@export var is_human_controlled: bool = false
@export var ai_enabled: bool = true

# Navigation & Boundary Clamping (Strict field bounds so NO player ever reaches the tribunes)
@export var pitch_half_length: float = 30.0
@export var pitch_half_width: float = 20.0
var allow_out_of_bounds_for_set_piece: bool = false

var player_data: PlayerData = null
var home_position: Vector3 = Vector3.ZERO
var facing_direction: Vector3 = Vector3(1.0, 0.0, 0.0)
var simulated_input_dir: Vector2 = Vector2.ZERO
var is_sprinting: bool = false
var current_stamina: float = 100.0
var tackle_cooldown: float = 0.0
var dribble_touch_cooldown: float = 0.0
var ai_decision_cooldown: float = 0.0
var switch_input_grace_timer: float = 0.0

# Jump & Gravity Physics (Controlled jumping without physics launch glitches)
@export var jump_velocity: float = 4.2
@export var max_jump_height: float = 1.15
var jump_cooldown: float = 0.0
var is_jumping: bool = false

var ball_ref: Ball = null
var match_context: Node = null
var visual: HumanoidVisual = null
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	add_to_group("player")
	# CRITICAL FIX FOR BUG #3 (Players flying into the air):
	# Layer 4 = Players; Mask = 1 (Ground & Walls ONLY).
	# Players do NOT physically collide with Ball (Layer 2) or other CharacterBodies (Layer 4) via rigid depenetration.
	# Instead, horizontal spacing & ball dribbling are handled cleanly in _physics_process,
	# and motion_mode = MOTION_MODE_GROUNDED + floor_block_on_wall prevents any upward launch!
	collision_layer = 4
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_block_on_wall = true
	floor_max_angle = deg_to_rad(35.0)
	axis_lock_linear_y = false

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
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
	var p_name_str := ""
	if data != null:
		role = data.role
		shirt_number = data.shirt_number
		attr_speed = data.speed
		attr_stamina = data.stamina
		attr_shot_power = data.shot_power
		attr_pass_accuracy = data.pass_accuracy
		attr_ball_control = data.ball_control
		current_stamina = data.current_stamina
		p_name_str = data.player_name
	_recompute_stats_from_attributes()
	facing_direction = Vector3(1.0, 0.0, 0.0) if team_side == "Home" else Vector3(-1.0, 0.0, 0.0)
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	if visual != null:
		visual.apply_kit(jersey_col, shorts_col, socks_col, shirt_number, p_name_str)
		visual.set_active_indicator(is_human_controlled)


func _recompute_stats_from_attributes() -> void:
	move_speed = lerpf(4.65, 6.8, clampf((attr_speed - 40.0) / 59.0, 0.0, 1.0))
	sprint_speed = move_speed * 1.30
	pass_power = lerpf(4.0, 6.0, clampf((attr_pass_accuracy - 40.0) / 59.0, 0.0, 1.0))
	shoot_power = lerpf(7.5, 11.5, clampf((attr_shot_power - 40.0) / 59.0, 0.0, 1.0))
	dribble_push_force = lerpf(1.7, 1.15, clampf((attr_ball_control - 40.0) / 59.0, 0.0, 1.0))


func set_human_controlled(active: bool) -> void:
	is_human_controlled = active
	if active:
		is_sprinting = false
		switch_input_grace_timer = 0.08
	else:
		simulated_input_dir = Vector2.ZERO
		is_sprinting = false
	if visual != null:
		visual.set_active_indicator(active)


func _physics_process(delta: float) -> void:
	if tackle_cooldown > 0.0:
		tackle_cooldown -= delta
	if dribble_touch_cooldown > 0.0:
		dribble_touch_cooldown -= delta
	if ai_decision_cooldown > 0.0:
		ai_decision_cooldown -= delta
	if switch_input_grace_timer > 0.0:
		switch_input_grace_timer -= delta
	if jump_cooldown > 0.0:
		jump_cooldown -= delta

	# Check if match is paused for a set piece or menu
	var match_allows_play := true
	if match_context != null and "match_state" in match_context:
		# GameManager.MatchState.PLAYING == 0
		if match_context.get("match_state") != 0 or (match_context.career_menu != null and match_context.career_menu.visible):
			match_allows_play = false

	var input_dir := Vector2.ZERO
	var wants_sprint := false

	if not match_allows_play:
		input_dir = Vector2.ZERO
		wants_sprint = false
	elif is_human_controlled or simulated_input_dir.length_squared() > 0.001:
		input_dir = _get_movement_input()
		wants_sprint = is_sprinting or Input.is_key_pressed(KEY_SHIFT) or (is_human_controlled and match_context != null and match_context.controller_sprinting())
	elif ai_enabled:
		input_dir = _compute_ai_movement_and_actions(delta)
		wants_sprint = is_sprinting

	# Stamina consumption & recovery
	if wants_sprint and input_dir.length_squared() > 0.05 and current_stamina > 5.0:
		var drain_rate := lerpf(6.2, 2.6, clampf((attr_stamina - 40.0) / 59.0, 0.0, 1.0))
		current_stamina = maxf(0.0, current_stamina - drain_rate * delta)
	else:
		wants_sprint = false
		current_stamina = minf(100.0, current_stamina + 3.5 * delta)

	if player_data != null:
		player_data.current_stamina = current_stamina

	var move_vec := Vector3(input_dir.x, 0.0, input_dir.y)
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var stamina_factor := lerpf(0.76, 1.0, clampf(current_stamina / 100.0, 0.0, 1.0))
	var current_max_speed := (sprint_speed if wants_sprint else move_speed) * stamina_factor

	if move_vec.length_squared() > 0.001:
		facing_direction = move_vec.normalized()
		velocity.x = move_toward(velocity.x, move_vec.x * current_max_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_vec.z * current_max_speed, acceleration * delta)
		rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	# Soft horizontal separation between nearby players so 22 players never stack on the same spot
	_apply_horizontal_player_separation(delta)

	# CRITICAL FIX FOR BUG #3: Controlled jump & gravity physics without depenetration launches.
	# Since collision_mask = 1 (ground & boundary walls only), move_and_slide() never produces
	# upward depenetration impulses from the ball or other players.
	if not is_on_floor() or is_jumping:
		velocity.y = clampf(velocity.y - gravity * delta, -12.0, jump_velocity)
	else:
		velocity.y = 0.0

	move_and_slide()

	# Reliable landing & strict vertical height ceiling
	if global_position.y <= 0.03 and velocity.y <= 0.0:
		global_position.y = 0.02
		velocity.y = 0.0
		is_jumping = false
	elif is_on_floor() and velocity.y <= 0.0:
		is_jumping = false
		velocity.y = 0.0

	# Enforce strict vertical ceiling (max_jump_height) & NaN/Inf recovery
	if not global_position.is_finite():
		global_position = home_position + Vector3(0.0, 0.02, 0.0)
		velocity = Vector3.ZERO
		is_jumping = false
	elif global_position.y > max_jump_height:
		global_position.y = max_jump_height
		if velocity.y > 0.0:
			velocity.y = 0.0
	elif global_position.y < -0.15:
		global_position.y = 0.02
		velocity.y = 0.0
		is_jumping = false

	# CRITICAL FIX FOR BUG #1: Enforce strict playable pitch boundaries so NO player can ever walk onto tribunes
	_enforce_navigation_bounds()

	# Controlled proximity dribbling (since Ball is on Layer 2 and does not push CharacterBody3D upward)
	if match_allows_play and ball_ref != null and ball_ref.restart_touch_lock <= 0.0 and dribble_touch_cooldown <= 0.0:
		var flat_my := Vector2(global_position.x, global_position.z)
		var flat_ball := Vector2(ball_ref.global_position.x, ball_ref.global_position.z)
		var d_ball := flat_my.distance_to(flat_ball)
		if d_ball < 0.68 and ball_ref.global_position.y < 1.1:
			var horiz_speed := Vector2(velocity.x, velocity.z).length()
			if horiz_speed > 0.35:
				dribble_touch_cooldown = 0.14
				ball_ref.last_touch_team = team_side
				ball_ref.last_touch_player = self
				var push_dir := facing_direction.normalized()
				ball_ref.linear_velocity = Vector3(
					push_dir.x * (horiz_speed + dribble_push_force),
					minf(ball_ref.linear_velocity.y, 0.4),
					push_dir.z * (horiz_speed + dribble_push_force)
				)

	# Update 3D humanoid limb animation
	if visual != null:
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		visual.update_animation(delta, horiz_speed)



func _apply_horizontal_player_separation(delta: float) -> void:
	if match_context == null:
		return
	var min_sep := 0.82
	var my_pos := Vector2(global_position.x, global_position.z)
	for group_name in ["home_players", "away_players"]:
		var list_val: Variant = match_context.get(group_name)
		if typeof(list_val) != TYPE_ARRAY:
			continue
		var arr: Array = list_val
		for other_var in arr:
			var other := other_var as Player
			if other == null or other == self:
				continue
			var o_pos := Vector2(other.global_position.x, other.global_position.z)
			var diff := my_pos - o_pos
			var dist := diff.length()
			if dist > 0.001 and dist < min_sep:
				var push := (diff / dist) * ((min_sep - dist) * 10.0)
				velocity.x += push.x * delta * 12.0
				velocity.z += push.y * delta * 12.0


func _enforce_navigation_bounds() -> void:
	# Allow a 0.9m sideline margin during active play (or 1.6m when taking a throw-in/corner).
	# The North Tribune starts at Z = -24.5m and Goal Stands at X = +-35.2m, so clamping to
	# X in [-30.8, 30.8] and Z in [-20.8, 20.8] guarantees 100% that NO player ever reaches the stands!
	var margin_x := 1.4 if allow_out_of_bounds_for_set_piece else 0.75
	var margin_z := 1.4 if allow_out_of_bounds_for_set_piece else 0.75
	var max_x := pitch_half_length + margin_x
	var max_z := pitch_half_width + margin_z

	if global_position.x < -max_x:
		global_position.x = -max_x
		if velocity.x < 0.0:
			velocity.x = 0.0
	elif global_position.x > max_x:
		global_position.x = max_x
		if velocity.x > 0.0:
			velocity.x = 0.0

	if global_position.z < -max_z:
		global_position.z = -max_z
		if velocity.z < 0.0:
			velocity.z = 0.0
	elif global_position.z > max_z:
		global_position.z = max_z
		if velocity.z > 0.0:
			velocity.z = 0.0


func _get_movement_input() -> Vector2:
	if simulated_input_dir.length_squared() > 0.001:
		return simulated_input_dir
	if not is_human_controlled:
		return Vector2.ZERO

	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.y -= 1.0
	if dir == Vector2.ZERO and match_context != null:
		return match_context.controller_movement()
	return dir


func _compute_ai_movement_and_actions(_delta: float) -> Vector2:
	if ball_ref == null:
		return Vector2.ZERO

	# Clamp AI perception of ball to within the pitch lines so AI never chases an out-of-bounds ball
	var raw_ball := ball_ref.global_position
	var ball_pos := Vector3(
		clampf(raw_ball.x, -pitch_half_length + 0.3, pitch_half_length - 0.3),
		0.0,
		clampf(raw_ball.z, -pitch_half_width + 0.3, pitch_half_width - 0.3)
	)
	var my_pos := global_position
	var dist_to_ball := Vector2(my_pos.x, my_pos.z).distance_to(Vector2(ball_pos.x, ball_pos.z))
	var attack_dir_x := 1.0 if team_side == "Home" else -1.0
	var target_goal_pos := Vector3((pitch_half_length - 0.2) * attack_dir_x, 0.0, 0.0)
	var own_goal_pos := Vector3(-(pitch_half_length - 0.2) * attack_dir_x, 0.0, 0.0)

	# 1. Goalkeeper AI (strictly stays inside penalty box)
	if role == "GK":
		is_sprinting = false
		var gk_x := own_goal_pos.x + attack_dir_x * 1.6
		var gk_z := clampf(ball_pos.z * 0.52, -3.0, 3.0)
		if dist_to_ball < 4.5 and absf(ball_pos.x - own_goal_pos.x) < 7.5:
			gk_x = clampf(ball_pos.x, -pitch_half_length + 0.6, pitch_half_length - 0.6)
			gk_z = clampf(ball_pos.z, -6.5, 6.5)
		if can_interact_with_ball() and ai_decision_cooldown <= 0.0:
			ai_decision_cooldown = 0.85
			perform_pass(Vector3(attack_dir_x, 0.0, clampf(-my_pos.z * 0.12, -0.45, 0.45)).normalized())
		return _steer_towards(Vector3(gk_x, 0.0, gk_z), 0.30)

	# 2. If AI can interact with the ball: shoot, pass, or dribble inside pitch bounds
	if can_interact_with_ball() and ai_decision_cooldown <= 0.0:
		ai_decision_cooldown = 0.75
		var dist_to_opp_goal := Vector2(my_pos.x, my_pos.z).distance_to(Vector2(target_goal_pos.x, target_goal_pos.z))
		if dist_to_opp_goal < 18.0:
			var aim_z := clampf(-my_pos.z * 0.25, -2.2, 2.2)
			var shot_dir := (Vector3(target_goal_pos.x, 0.0, aim_z) - my_pos).normalized()
			perform_shoot(shot_dir)
			return Vector2(shot_dir.x, shot_dir.z)

		if match_context != null and match_context.has_method("find_best_pass_target"):
			var mate: Player = match_context.find_best_pass_target(self)
			if mate != null:
				var mate_advance := (mate.global_position.x - my_pos.x) * attack_dir_x
				if mate_advance > 3.0:
					var pass_dir := (mate.global_position - my_pos).normalized()
					perform_pass(pass_dir)
					return Vector2(pass_dir.x, pass_dir.z)

		var dribble_target := target_goal_pos
		if absf(my_pos.x) > pitch_half_length - 3.0:
			dribble_target.x = signf(my_pos.x) * (pitch_half_length - 6.0)
		if absf(my_pos.z) > pitch_half_width - 3.0:
			dribble_target.z = signf(my_pos.z) * (pitch_half_width - 6.0)
		var dribble_dir := (dribble_target - my_pos).normalized()
		ball_ref.last_touch_team = team_side
		ball_ref.last_touch_player = self
		ball_ref.kick(dribble_dir, 2.3, 0.0)
		return Vector2(dribble_dir.x, dribble_dir.z)

	# 3. Designated chaser pursues clamped ball position
	var is_designated_chaser := false
	if match_context != null and match_context.has_method("is_closest_chaser"):
		is_designated_chaser = match_context.is_closest_chaser(self)
	elif dist_to_ball < 10.0:
		is_designated_chaser = true

	if is_designated_chaser:
		is_sprinting = dist_to_ball > 3.5
		if dist_to_ball <= interact_distance * 1.10 and ball_ref.last_touch_team != team_side:
			perform_tackle()
		return _steer_towards(ball_pos, 0.22)

	# 4. Tactical formation positioning strictly clamped inside the pitch
	is_sprinting = false
	var ball_shift_x := ball_pos.x * 0.36
	var ball_shift_z := ball_pos.z * 0.20
	var tactical_target := Vector3(
		clampf(home_position.x + ball_shift_x, -pitch_half_length + 2.5, pitch_half_length - 2.5),
		0.0,
		clampf(home_position.z + ball_shift_z, -pitch_half_width + 2.0, pitch_half_width - 2.0)
	)
	return _steer_towards(tactical_target, 0.65)


func _steer_towards(target_pos: Vector3, stop_radius: float) -> Vector2:
	var clamped_target := Vector3(
		clampf(target_pos.x, -pitch_half_length + 0.4, pitch_half_length - 0.4),
		0.0,
		clampf(target_pos.z, -pitch_half_width + 0.4, pitch_half_width - 0.4)
	)
	var diff := Vector2(clamped_target.x - global_position.x, clamped_target.z - global_position.z)
	if diff.length() <= stop_radius:
		return Vector2.ZERO
	return diff.normalized()


func can_interact_with_ball(target_ball: Ball = null) -> bool:
	var b := target_ball if target_ball != null else ball_ref
	if b == null or b.restart_touch_lock > 0.0 or b.global_position.y > global_position.y + 1.35:
		return false
	var dist := Vector2(global_position.x, global_position.z).distance_to(Vector2(b.global_position.x, b.global_position.z))
	return dist <= interact_distance


func perform_pass(custom_direction: Vector3 = Vector3.ZERO) -> bool:
	if not can_interact_with_ball():
		return false
	var dir := custom_direction
	if dir.length_squared() <= 0.001:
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
	ball_ref.kick(dir, pass_power, 0.12)
	dribble_touch_cooldown = 0.25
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
	dribble_touch_cooldown = 0.30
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
	dribble_touch_cooldown = 0.25
	return true


func perform_jump() -> bool:
	# Prevent double jumps, cooldown bypass, or jumping while already airborne
	if is_jumping or jump_cooldown > 0.0:
		return false
	if not is_on_floor() and global_position.y > 0.08:
		return false
	is_jumping = true
	jump_cooldown = 0.75
	velocity.y = jump_velocity
	return true
