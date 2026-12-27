extends CharacterBody3D
class_name Player

# Core Physics & Gameplay Tunables (derived from PlayerData attributes)
@export var move_speed: float = 7.5
@export var sprint_speed: float = 10.2
@export var acceleration: float = 8.5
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
		visual.set_art_variant(team_side, role, shirt_number)
		visual.set_active_indicator(is_human_controlled)


func _recompute_stats_from_attributes() -> void:
	move_speed = lerpf(3.35, 5.2, clampf((attr_speed - 40.0) / 59.0, 0.0, 1.0))
	sprint_speed = move_speed * 1.34
	pass_power = lerpf(3.3, 5.1, clampf((attr_pass_accuracy - 40.0) / 59.0, 0.0, 1.0))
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
	if ball_ref != null and ball_ref.controlled_by == self:
		current_max_speed *= 0.84 if wants_sprint else 0.78

	if move_vec.length_squared() > 0.001:
		var desired_angle := atan2(-move_vec.x, -move_vec.z)
		rotation.y = rotate_toward(rotation.y, desired_angle, delta * (5.0 if ball_ref != null and ball_ref.controlled_by == self else 7.0))
		facing_direction = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		velocity.x = move_toward(velocity.x, move_vec.x * current_max_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_vec.z * current_max_speed, acceleration * delta)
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

	# Update 3D humanoid limb animation
	if visual != null:
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		visual.update_animation(delta, horiz_speed)



func _apply_horizontal_player_separation(delta: float) -> void:
	if match_context == null:
		return
	var min_sep := 0.90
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
				velocity.x += push.x * delta * 4.0
				velocity.z += push.y * delta * 4.0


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
	var ball_pos := ball_ref.global_position
	ball_pos.y = 0.0
	var my_pos := global_position
	var dist_to_ball := Vector2(my_pos.x, my_pos.z).distance_to(Vector2(ball_pos.x, ball_pos.z))
	var attack_x := 1.0 if team_side == "Home" else -1.0
	var goal := Vector3((pitch_half_length - 0.8) * attack_x, 0.0, 0.0)
	var own_goal := Vector3(-goal.x, 0.0, 0.0)
	var holder := ball_ref.controlled_by as Player
	var own_possession := holder != null and holder.team_side == team_side
	is_sprinting = false

	# The owner carries the ball before choosing a deliberate action.
	if holder == self:
		var pressure: float = match_context.nearest_opponent_distance(self) if match_context != null else 10.0
		var mate: Player = match_context.find_best_pass_target(self) if match_context != null else null
		if ball_ref.possession_age > 1.20 and ai_decision_cooldown <= 0.0:
			ai_decision_cooldown = 0.65
			if role != "GK" and my_pos.distance_to(goal) < 12.5 and absf(my_pos.z) < 9.0:
				if perform_shoot(goal - my_pos): return Vector2.ZERO
			if mate != null and (role == "GK" or pressure < 2.4 or ball_ref.possession_age > 3.1):
				var distance := my_pos.distance_to(mate.global_position)
				if perform_pass(mate.global_position - my_pos, distance, mate): return Vector2.ZERO
		if role == "GK":
			if ball_ref.possession_age > 1.3: perform_pass(Vector3(attack_x, 0, 0), 15.0)
			return Vector2.ZERO
		var carry_goal := my_pos + Vector3(attack_x * 6.0, 0.0, 0.0)
		carry_goal.x = clampf(carry_goal.x, -pitch_half_length + 3.0, pitch_half_length - 3.0)
		carry_goal.z = clampf(my_pos.z * 0.72, -pitch_half_width + 3.0, pitch_half_width - 3.0)
		if match_context != null:
			carry_goal += match_context.dribble_escape(self) * 3.5
		return _steer_towards(carry_goal, 0.7)

	if role == "GK":
		var gk_target := Vector3(own_goal.x + attack_x * 1.4, 0.0, clampf(ball_pos.z * 0.5, -3.0, 3.0))
		if holder == null and dist_to_ball < 4.0 and absf(ball_pos.x - own_goal.x) < 6.0:
			gk_target = ball_pos
		return _steer_towards(gk_target, 0.4)

	# Only the selected defender presses; teammates keep their passing/marking lanes.
	if not own_possession and match_context != null and match_context.is_closest_chaser(self):
		if holder == null:
			var interception := ball_pos + Vector3(ball_ref.linear_velocity.x, 0.0, ball_ref.linear_velocity.z) * 0.15
			is_sprinting = dist_to_ball > 7.0
			return _steer_towards(interception, 0.45)
		var approach := ball_pos - Vector3(attack_x, 0.0, 0.0) * 0.7
		if dist_to_ball < 1.23 and ball_ref.possession_lock <= 0.0 and ai_decision_cooldown <= 0.0:
			ai_decision_cooldown = 0.55
			perform_tackle()
		return _steer_towards(approach, 0.35)

	var shift_x := ball_pos.x * 0.34 + attack_x * (3.0 if own_possession else -1.8)
	var shift_z := ball_pos.z * (0.12 if own_possession else 0.24)
	# Wide players stay wide when attacking. Defenders compact behind the ball.
	var width_factor := 1.0 if own_possession else 0.82
	var tactical_target := Vector3(home_position.x + shift_x, 0.0, home_position.z * width_factor + shift_z)
	return _steer_towards(tactical_target, 1.05) * 0.82


func _steer_towards(target_pos: Vector3, stop_radius: float) -> Vector2:
	var clamped_target := Vector3(clampf(target_pos.x, -pitch_half_length + 0.5, pitch_half_length - 0.5), 0.0, clampf(target_pos.z, -pitch_half_width + 0.5, pitch_half_width - 0.5))
	var diff := Vector2(clamped_target.x - global_position.x, clamped_target.z - global_position.z)
	var distance := diff.length()
	if distance <= stop_radius:
		return Vector2.ZERO
	return diff.normalized() * clampf((distance - stop_radius) / 2.2, 0.18, 1.0)


func can_interact_with_ball(target_ball: Ball = null) -> bool:
	var b := target_ball if target_ball != null else ball_ref
	if b == null or b.restart_touch_lock > 0.0 or b.global_position.y > global_position.y + 1.35:
		return false
	if is_instance_valid(b.controlled_by):
		return b.controlled_by == self
	if b.pickup_lock > 0.0:
		return false
	var dist := Vector2(global_position.x, global_position.z).distance_to(Vector2(b.global_position.x, b.global_position.z))
	return dist <= interact_distance


func perform_pass(custom_direction: Vector3 = Vector3.ZERO, target_distance: float = 0.0, receiver: Player = null) -> bool:
	if not can_interact_with_ball():
		return false
	var dir := custom_direction
	if dir.length_squared() <= 0.001:
		if match_context != null and match_context.has_method("find_best_pass_target"):
			var mate: Player = match_context.find_best_pass_target(self)
			if mate != null:
				dir = (mate.global_position - global_position).normalized()
				target_distance = mate.global_position.distance_to(global_position)
				receiver = mate
		if dir.length_squared() <= 0.001:
			dir = facing_direction

	dir.y = 0.0
	dir = dir.normalized()
	facing_direction = dir
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)

	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	var power := pass_power
	if target_distance > 0.0:
		power = clampf(2.0 + target_distance * 0.16, 2.4, pass_power + 0.8)
	ball_ref.kick(dir, power, 0.035)
	ball_ref.intended_receiver = receiver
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
	if tackle_cooldown > 0.0 or ball_ref == null:
		return false
	# A tackle is an intentional action, never a proximity kick.
	tackle_cooldown = 1.05
	if visual != null:
		visual.trigger_art_action("tackle_slide")
	if ball_ref.restart_touch_lock > 0.0 or ball_ref.pickup_lock > 0.0 or ball_ref.global_position.y > global_position.y + 0.8:
		return false
	var holder := ball_ref.controlled_by as Player
	if holder == self or (holder != null and holder.team_side == team_side):
		return false
	var to_ball := ball_ref.global_position - global_position
	to_ball.y = 0.0
	if to_ball.length() > 1.22 or facing_direction.dot(to_ball.normalized()) < 0.30:
		return false
	if holder != null:
		if ball_ref.possession_lock > 0.0:
			return false
		var from_holder := global_position - holder.global_position
		from_holder.y = 0.0
		# The owner shields the ball from challenges from behind.
		if from_holder.length() > 1.8 or holder.facing_direction.dot(from_holder.normalized()) < -0.20:
			return false
	ball_ref.take_control(self)
	dribble_touch_cooldown = 0.4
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
	if visual != null:
		visual.trigger_art_action("header_jump")
	return true
