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
var stumble_timer: float = 0.0          # Slowed down after a missed tackle
var penalty_instinct := 0.0     # Runs for a moment after a penalty is taken
var penalty_fooled := false     # Guesses the wrong corner
var penalty_human := false      # A human stands in goal: he dances on the line and picks the corner himself
var dive_called := false
var dive_call := 0.0            # Side of the pitch he wants to dive to, 0: stay in the middle
var _dived := false
var _space := 0.0               # Step to the side that opens the way for a pass
var _space_until := 0.0
var _marked: Player = null
var _mark_spot := Vector3.ZERO
var _mark_until := 0.0
var lunge_time := 0.0           # A human tackle goes for the ball for a moment instead of a single instant
const LUNGE_SECONDS := 0.36
const LUNGE_SPEED := 8.2
var talent := ""                # Speciality, see talents.gd
var came_on := false            # Substituted in
var fatigue: float = 0.0                # Lowers the stamina ceiling; only a substitution brings fresh legs
var injured: bool = false
var contact_timer: float = 0.0

# Goalkeeper: reaction, dive and holding the ball in the hands
const GK_REACTION_TIME := 0.17
const GK_DIVE_TIME := 0.62
const GK_DIVE_SPEED := 5.2
const GK_REACH_STANDING := 0.62
const GK_REACH_DIVING := 1.5          # Body, arms and gloves in the dive direction
var gk_holding: bool = false
var gk_feet := false              # Has put the ball down, may not pick it up again
var gk_dive_timer: float = 0.0
var gk_recover_timer: float = 0.0
var gk_dive_dir: float = 0.0           # -1 / +1 along Z, 0 = stays on the feet
var gk_dive_speed: float = 0.0
var gk_threat_time: float = 0.0
var gk_last_ball: Vector3 = Vector3.INF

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
	visual.set_active_indicator(is_human_controlled, match_context.ring_color(self) if match_context != null and match_context.has_method("ring_color") else Color(1.0, 0.88, 0.12))


func setup_from_data(
	data: PlayerData,
	p_team_side: String,
	p_home_pos: Vector3,
	jersey_col: Color,
	shorts_col: Color,
	socks_col: Color,
	slot: int = -1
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
		talent = data.talent
		came_on = false
		# The lineup slot decides who keeps goal. Swapping or selling players in the
		# career menu must never leave a team without (or with two) goalkeepers.
		if slot == 0:
			role = "GK"
		elif slot > 0 and role == "GK":
			role = "DEF"
	_recompute_stats_from_attributes()
	reset_match_state()
	facing_direction = Vector3(_attack_x(), 0.0, 0.0)
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	if visual != null:
		visual.apply_kit(jersey_col, shorts_col, socks_col, shirt_number, p_name_str)
		visual.set_art_variant(team_side, role, shirt_number)
		visual.set_active_indicator(is_human_controlled, match_context.ring_color(self) if match_context != null and match_context.has_method("ring_color") else Color(1.0, 0.88, 0.12))


func _recompute_stats_from_attributes() -> void:
	move_speed = lerpf(3.35, 5.2, clampf((attr_speed - 40.0) / 59.0, 0.0, 1.0))
	if talent == "sprinter":
		move_speed *= 1.07
	sprint_speed = move_speed * 1.34
	pass_power = lerpf(3.3, 5.1, clampf((attr_pass_accuracy - 40.0) / 59.0, 0.0, 1.0))
	shoot_power = lerpf(7.5, 11.5, clampf((attr_shot_power - 40.0) / 59.0, 0.0, 1.0))
	dribble_push_force = lerpf(1.7, 1.15, clampf((attr_ball_control - 40.0) / 59.0, 0.0, 1.0))


func leave_pitch() -> void:
	ai_enabled = false
	is_human_controlled = false
	visual.set_active_indicator(false)
	velocity = Vector3.ZERO
	set_physics_process(false)
	hide()
	global_position = Vector3(0.0, -30.0, 0.0)


func enter_pitch() -> void:
	ai_enabled = true
	injured = false
	fatigue = 0.0
	current_stamina = 100.0
	set_physics_process(true)
	show()


func reset_match_state() -> void:
	gk_holding = false
	gk_dive_timer = 0.0
	gk_recover_timer = 0.0
	gk_threat_time = 0.0
	gk_last_ball = Vector3.INF
	stumble_timer = 0.0
	ai_decision_cooldown = 0.0
	lunge_time = 0.0
	penalty_instinct = 0.0
	penalty_human = false
	dive_called = false
	_dived = false


func set_human_controlled(active: bool) -> void:
	is_human_controlled = active
	if active:
		is_sprinting = false
		switch_input_grace_timer = 0.08
	else:
		simulated_input_dir = Vector2.ZERO
		is_sprinting = false
	if visual != null:
		# Ring and name tag only for the players sitting at this computer
		var here: bool = team_side == "Home" or (match_context != null and match_context.couch == 1)
		visual.set_active_indicator(active and here, match_context.ring_color(self) if match_context != null else Color(1.0, 0.88, 0.12))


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
	if stumble_timer > 0.0:
		stumble_timer -= delta

	# Check if match is paused for a set piece or menu
	var match_allows_play := true
	if match_context != null and "match_state" in match_context:
		# GameManager.MatchState.PLAYING == 0
		if match_context.get("match_state") != 0 or match_context.is_paused():
			match_allows_play = false

	var input_dir := Vector2.ZERO
	var wants_sprint := false

	if not match_allows_play or penalty_human:
		input_dir = Vector2.ZERO # The keeper on his line is moved by the penalty itself
		wants_sprint = false
	elif is_human_controlled or simulated_input_dir.length_squared() > 0.001:
		input_dir = _get_movement_input()
		var collects := input_dir == Vector2.ZERO and ball_ref != null and ball_ref.controlled_by == null and ball_ref.intended_receiver == self
		if collects:
			input_dir = _run_to_pass() # Played to the human: he meets the ball unless steered elsewhere
		if collects:
			wants_sprint = true
		else:
			wants_sprint = is_sprinting or (is_human_controlled and match_context != null and match_context.human_sprint(self))
	elif ai_enabled:
		input_dir = _compute_ai_movement_and_actions(delta)
		wants_sprint = is_sprinting

	# Stamina consumption & recovery
	if wants_sprint and input_dir.length_squared() > 0.05 and current_stamina > 5.0:
		var drain_rate := lerpf(6.2, 2.6, clampf((attr_stamina - 40.0) / 59.0, 0.0, 1.0))
		current_stamina = maxf(0.0, current_stamina - drain_rate * (0.6 if talent == "dauerlaeufer" else 1.0) * delta)
	else:
		wants_sprint = false
		current_stamina = minf(100.0 - fatigue, current_stamina + 3.5 * delta)
	if match_allows_play:
		# Running costs the same share of a match whatever match length is set.
		var pace: float = match_context.match_speed_minutes_per_sec / 0.25 if match_context != null else 1.0
		var effort := Vector2(velocity.x, velocity.z).length() * (2.1 - attr_stamina / 70.0)
		fatigue = minf(55.0, fatigue + effort * 0.024 * pace * (0.5 if talent == "dauerlaeufer" else 1.0) * delta)

	if player_data != null:
		player_data.current_stamina = current_stamina

	var move_vec := Vector3(input_dir.x, 0.0, input_dir.y)
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var stamina_factor := lerpf(0.76, 1.0, clampf(current_stamina / 100.0, 0.0, 1.0))
	var current_max_speed := (sprint_speed if wants_sprint else move_speed) * stamina_factor * (1.0 + 0.05 * minf(ai_edge(), 1.4))
	if ball_ref != null and ball_ref.controlled_by == self:
		current_max_speed *= (0.93 if wants_sprint else 0.88) if talent != "zauberer" else 0.99
	if came_on and talent == "joker":
		current_max_speed *= 1.07
	if stumble_timer > 0.0:
		current_max_speed *= 0.35
	if injured:
		current_max_speed *= 0.55
	if gk_holding:
		current_max_speed *= 0.6
	if gk_dive_timer > 0.0 or gk_recover_timer > 0.0:
		move_vec = Vector3.ZERO

	if lunge_time > 0.0:
		_lunge(delta, match_allows_play)
	elif move_vec.length_squared() > 0.001:
		var desired_angle := atan2(-move_vec.x, -move_vec.z)
		rotation.y = rotate_toward(rotation.y, desired_angle, delta * (5.0 if ball_ref != null and ball_ref.controlled_by == self else 7.0))
		facing_direction = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		velocity.x = move_toward(velocity.x, move_vec.x * current_max_speed, grip_acceleration() * delta)
		velocity.z = move_toward(velocity.z, move_vec.z * current_max_speed, grip_acceleration() * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, grip_acceleration() * delta)
		velocity.z = move_toward(velocity.z, 0.0, grip_acceleration() * delta)

	if role == "GK" and match_allows_play and ball_ref != null and ai_enabled:
		_update_goalkeeper(delta)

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
	if gk_holding and is_human_controlled:
		_stay_in_box()

	# Update 3D humanoid limb animation
	if visual != null:
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		visual.update_animation(delta, horiz_speed)



# Difficulty: -1.6 (easy) ... +1 (hard) for the computer's team, 0 for everybody else.
func ai_edge() -> float:
	return match_context.ai_edge(self) if match_context != null and match_context.has_method("ai_edge") else 0.0


func grip_acceleration() -> float:
	return acceleration * (match_context.weather.grip() if match_context != null and match_context.weather != null else 1.0)


# +1 when this team attacks towards +X. The teams change ends at half-time.
func _attack_x() -> float:
	if match_context != null and match_context.has_method("attack_sign"):
		return match_context.attack_sign(team_side)
	return 1.0 if team_side == "Home" else -1.0


# A shot is a fast free ball that will cross the keeper's line inside the goal frame.
func _predict_shot() -> Dictionary:
	if is_instance_valid(ball_ref.controlled_by):
		return {}
	var v := ball_ref.linear_velocity
	var gap := global_position.x - ball_ref.global_position.x
	if v.x * -_attack_x() < 6.5 or gap * v.x <= 0.0:
		return {}
	var t := gap / v.x
	if t > 1.3:
		return {}
	var z := ball_ref.global_position.z + v.z * t
	var y := ball_ref.global_position.y + v.y * t - 0.5 * gravity * t * t
	if absf(z) > 4.4 or y > 2.9:
		return {}
	return {"t": t, "z": z, "y": maxf(y, 0.2)}


func _update_goalkeeper(delta: float) -> void:
	var ball_pos := ball_ref.global_position
	var previous := gk_last_ball
	gk_last_ball = ball_pos
	if ball_ref.controlled_by != self:
		gk_holding = false
		if ball_ref.controlled_by != null:
			gk_feet = false

	if gk_dive_timer > 0.0:
		gk_dive_timer -= delta
		# The dive clip moves the body too, so the capsule only covers part of the way.
		velocity.z = gk_dive_dir * gk_dive_speed
		velocity.x = 0.0
		if gk_dive_timer <= 0.0:
			gk_recover_timer = 0.55
			velocity.z = 0.0
	elif gk_recover_timer > 0.0:
		gk_recover_timer -= delta

	penalty_instinct = maxf(0.0, penalty_instinct - delta)
	var reaction := GK_REACTION_TIME * (0.8 if talent == "katze" else 1.0)
	if penalty_instinct > 0.0:
		# From the spot there is hardly time to react, except for the specialist
		reaction = GK_REACTION_TIME * (0.9 if talent == "elferkiller" else 1.7)
	reaction *= 1.0 - 0.18 * ai_edge()
	var shot := _predict_shot()
	if penalty_human:
		if penalty_instinct <= 0.0 or ball_ref.controlled_by == self:
			penalty_human = false
		elif not _dived:
			_human_dive(shot)
	elif shot.is_empty():
		gk_threat_time = 0.0
	else:
		gk_threat_time += delta
		if gk_dive_timer <= 0.0 and gk_recover_timer <= 0.0 and gk_threat_time >= reaction and shot.t < 0.55:
			_start_save(shot)

	if ball_ref.controlled_by == null and previous.is_finite():
		_try_save_contact(previous, ball_pos)

	# A keeper always watches the ball instead of turning his back while sidestepping.
	if not gk_holding and gk_recover_timer <= 0.0:
		var look := ball_pos - global_position
		look.y = 0.0
		if look.length_squared() > 0.25 and look.x * _attack_x() > 0.0:
			rotation.y = rotate_toward(rotation.y, atan2(-look.x, -look.z), delta * 9.0)
			facing_direction = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))


# He dives where the human wants. Called early, he still waits for the right moment.
func _human_dive(shot: Dictionary) -> void:
	var soon: bool = not shot.is_empty() and shot.t < 0.5
	if not dive_called:
		if shot.is_empty() or shot.t > 0.24:
			return
		dive_call = match_context.penalty_side(self) # No button: the stick decides at the last moment
	elif not soon and penalty_instinct > 1.0:
		return
	_dived = true
	if dive_call == 0.0:
		if visual != null and not shot.is_empty() and shot.y > 1.3:
			visual.trigger_art_action("gk_catch_high")
		return
	gk_dive_timer = GK_DIVE_TIME
	var offset: float = 0.0 if shot.is_empty() else shot.z - global_position.z
	var speed := 3.0
	if offset * dive_call > 0.0:
		speed = clampf((absf(offset) - 1.05) / maxf(shot.t, 0.12), 0.0, GK_DIVE_SPEED)
	_dive_to(dive_call, speed)


func _start_save(shot: Dictionary) -> void:
	var offset: float = shot.z - global_position.z
	gk_dive_timer = GK_DIVE_TIME
	if penalty_instinct > 0.0 and penalty_fooled:
		offset = -signf(offset) * 1.9
	elif absf(offset) < 0.5:
		gk_dive_dir = 0.0
		if visual != null and shot.y > 1.3:
			visual.trigger_art_action("gk_catch_high")
		return
	# Move only as far as needed, so the gloves arrive at the ball instead of flying past it.
	_dive_to(signf(offset), clampf((absf(offset) - 1.05) / maxf(shot.t, 0.12), 0.0, GK_DIVE_SPEED))


func _dive_to(side: float, speed: float) -> void:
	gk_dive_dir = side
	gk_dive_speed = speed
	# Face straight up the pitch so the dive goes along the goal line.
	facing_direction = Vector3(_attack_x(), 0.0, 0.0)
	rotation.y = atan2(-facing_direction.x, 0.0)
	var right := facing_direction.cross(Vector3.UP)
	if visual != null:
		visual.trigger_art_action("gk_save_dive_right" if right.z * side > 0.0 else "gk_save_dive_left")


# Swept test: a 25 m/s ball travels 0.4 m per tick and would skip a distance check.
func _try_save_contact(from: Vector3, to: Vector3) -> void:
	var speed := ball_ref.linear_velocity.length()
	if speed < 6.0 or ball_ref.linear_velocity.x * -_attack_x() <= 0.0 or from.distance_to(to) > 1.5:
		return
	var plane := global_position.x + _attack_x() * 0.25
	if (from.x - plane) * (to.x - plane) > 0.0:
		return
	var at := from.lerp(to, clampf((plane - from.x) / (to.x - from.x), 0.0, 1.0)) if not is_equal_approx(from.x, to.x) else to
	var offset := at.z - global_position.z
	var diving := gk_dive_timer > 0.0 and gk_dive_dir != 0.0
	var reach := GK_REACH_DIVING if diving and offset * gk_dive_dir > -0.2 else GK_REACH_STANDING
	if absf(offset) > reach or at.y > (2.25 if not diving else 2.0):
		return
	var mate_played := ball_ref.last_touch_team == team_side and ball_ref.last_touch_player != self
	if match_context != null and match_context.has_method("may_touch"):
		if not match_context.may_touch(self) or not match_context.events._in_own_box(self, global_position):
			return # No hands outside the area
		if mate_played and speed < 15.0:
			# A pass back from a team-mate: he stops it with the foot, hands are not allowed.
			ball_ref.global_position = Vector3(plane + _attack_x() * 0.35, 0.25, at.z)
			ball_ref.take_control(self)
			match_context.note_touch(self)
			gk_feet = true
			match_context.keeper_has_ball(self)
			return
	# Hard shots and fingertips are harder to hold. Skill comes from ball control.
	var skill := clampf((attr_ball_control - 50.0) / 45.0, 0.0, 1.0)
	var stretch := absf(offset) / reach
	if talent == "katze" and penalty_instinct <= 0.0:
		skill += 0.3
	skill += 0.35 * ai_edge()
	var save_chance := 0.94 - 0.58 * stretch * stretch - clampf((speed - 17.0) / 12.0, 0.0, 1.0) * 0.24 + skill * 0.08
	if randf() > save_chance:
		ball_ref.linear_velocity *= 0.8 # Slips through the gloves
		return
	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	if speed > 11.0 and match_context != null and match_context.has_method("register_save"):
		match_context.register_save(self)
	if speed < 15.0 + skill * 5.0 and stretch < 0.6 and not mate_played:
		catch_ball()
		return
	# Parry: wide and away from goal, never back into the net.
	var side := signf(offset) if absf(offset) > 0.12 else (1.0 if randf() < 0.5 else -1.0)
	ball_ref.release_control(0.22)
	ball_ref.global_position = Vector3(plane + _attack_x() * 0.35, maxf(at.y, 0.3), at.z)
	if absf(at.z) > 0.9 and signf(at.z) == side and randf() < 0.75:
		# Tipped around the post: corner kick
		ball_ref.linear_velocity = Vector3(-_attack_x() * randf_range(1.5, 2.6), randf_range(1.5, 3.0), side * randf_range(9.0, 11.5))
	else:
		ball_ref.linear_velocity = Vector3(_attack_x() * randf_range(1.0, 4.5), randf_range(1.0, 3.0), side * randf_range(5.0, 9.0))


# ------------------------------------------------------------------ keeper, played by a human

# Reach in metres for a tap ... full power, and how the ball flies.
const KEEPER_KICKS := {
	"throw": [5.0, 25.0],      # By hand: short, exact
	"punt": [20.0, 50.0],      # Out of the hands with the foot: high and far
	"dropkick": [14.0, 38.0],  # Half-volley: flat and fast
}
const SHOT_LIMIT := 0.75           # Share of the power bar up to which a shot stays under control
const BOX_DEPTH := 9.5
const BOX_HALF_WIDTH := 10.0


static func keeper_kind(action: String) -> String:
	return {"pass": "throw", "shoot": "punt", "curl": "dropkick", "chip": "dropkick"}.get(action, "")


func keeper_aim() -> Vector3:
	var steer := _get_movement_input()
	if steer.length() > 0.3:
		return Vector3(steer.x, 0.0, steer.y).normalized()
	return facing_direction if facing_direction.x * _attack_x() > -0.3 else Vector3(_attack_x(), 0.0, 0.0)


func keeper_target(kind: String, charge: float, aim: Vector3) -> Vector3:
	var reach: Array = KEEPER_KICKS[kind]
	var point := global_position + aim * lerpf(reach[0], reach[1], charge if charge > 0.0 else 0.4)
	return Vector3(clampf(point.x, -pitch_half_length + 1.0, pitch_half_length - 1.0), 0.0, clampf(point.z, -pitch_half_width + 1.0, pitch_half_width - 1.0))


# Plays the ball away; returns the team-mate it is meant for.
func keeper_release(kind: String, charge: float = 0.0, aim: Vector3 = Vector3.ZERO) -> Player:
	if aim == Vector3.ZERO:
		aim = keeper_aim()
	var target := keeper_target(kind, charge, aim)
	var mate: Player = null
	if kind == "throw" and charge <= 0.0:
		mate = match_context.find_best_pass_target(self, aim) # A tap finds the free man
	if mate == null:
		mate = match_context.closest_mate_to(self, target)
	if mate != null:
		var lead := mate.global_position + Vector3(mate.velocity.x, 0.0, mate.velocity.z) * 0.6
		if (kind == "throw" and charge <= 0.0) or Vector2(lead.x - target.x, lead.z - target.z).length() < (4.5 if kind == "throw" else 3.0):
			target = Vector3(lead.x, 0.0, lead.z)
	var skill := _skill(attr_pass_accuracy)
	var way := target - global_position
	way.y = 0.0
	var distance := way.length()
	way = _with_error(way, {"throw": 1.0, "punt": lerpf(5.0, 2.0, skill), "dropkick": lerpf(6.0, 2.5, skill)}[kind])
	way *= 1.0 + randfn(0.0, 0.01 if kind == "throw" else 0.05)
	target = global_position + way
	var from_hands := gk_holding
	gk_holding = false
	gk_feet = false
	_ready_to_strike(way)
	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	if not from_hands:
		ball_ref.global_position = global_position + facing_direction * 0.7 + Vector3(0.0, 0.3, 0.0)
	match_context.note_play(self, true)
	match kind:
		"throw":
			if distance < 9.0:
				ball_ref.kick(way.normalized(), Ball.pass_power_for(distance), 0.05)
			else:
				ball_ref.chip_to(target, 0.45 + distance * 0.042, 0.3)
		"punt": ball_ref.lob_to(target)
		"dropkick": ball_ref.chip_to(target, 0.4 + distance * 0.030, 0.4)
	ball_ref.pickup_lock = maxf(ball_ref.pickup_lock, 0.25)
	ball_ref.intended_receiver = mate
	ball_ref.human_pass_side = team_side if is_human_controlled else ""
	dribble_touch_cooldown = 0.6
	if visual != null:
		if kind == "throw":
			visual.trigger_art_action("throw_in")
		else:
			visual.trigger_shoot_anim()
	return mate


# Puts the ball down to play on with the feet. Picking it up again is not allowed.
func keeper_put_down() -> void:
	if not gk_holding:
		return
	gk_holding = false
	gk_feet = true
	ball_ref.possession_age = 0.0 # It may fall for a moment, see _update_possession


func in_own_box() -> bool:
	return global_position.x * _attack_x() < -pitch_half_length + BOX_DEPTH and absf(global_position.z) < BOX_HALF_WIDTH


func _stay_in_box() -> void:
	var sign_x := _attack_x()
	global_position.x = clampf(global_position.x * sign_x, -pitch_half_length + 0.4, -pitch_half_length + BOX_DEPTH - 0.4) * sign_x
	global_position.z = clampf(global_position.z, -BOX_HALF_WIDTH + 0.4, BOX_HALF_WIDTH - 0.4)


func catch_ball() -> void:
	ball_ref.take_control(self)
	if match_context != null and match_context.has_method("note_touch"):
		match_context.note_touch(self)
	gk_holding = true
	gk_feet = false
	velocity.z *= 0.3
	if match_context != null and match_context.has_method("keeper_has_ball"):
		match_context.keeper_has_ball(self)
	if visual != null and gk_dive_timer <= 0.0:
		visual.trigger_art_action("gk_catch_high")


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

	return match_context.human_direction(self) if match_context != null else Vector2.ZERO


func _compute_ai_movement_and_actions(_delta: float) -> Vector2:
	if ball_ref == null:
		return Vector2.ZERO
	var ball_pos := ball_ref.global_position
	ball_pos.y = 0.0
	var my_pos := global_position
	var dist_to_ball := Vector2(my_pos.x, my_pos.z).distance_to(Vector2(ball_pos.x, ball_pos.z))
	var attack_x := _attack_x()
	var goal := Vector3((pitch_half_length - 0.8) * attack_x, 0.0, 0.0)
	var own_goal := Vector3(-goal.x, 0.0, 0.0)
	var holder := ball_ref.controlled_by as Player
	var own_possession := holder != null and holder.team_side == team_side
	# A pass on its way is still our attack; otherwise the shape would collapse on every pass.
	if holder == null and is_instance_valid(ball_ref.intended_receiver):
		own_possession = ball_ref.intended_receiver.get("team_side") == team_side
	is_sprinting = false

	if holder == self:
		return _ai_with_ball(goal, attack_x)

	if role == "GK":
		# Stay on the line between ball and goal, a little further out for far balls.
		var depth := clampf(absf(ball_pos.x - own_goal.x) * 0.06, 0.7, 2.6)
		# One on one: come out and make the goal small. That is when a chip works.
		if holder != null and holder.team_side != team_side and match_context != null:
			var threat := absf(ball_pos.x - own_goal.x)
			if threat < 13.0 and absf(ball_pos.z) < 9.0 and match_context.is_clear_through(holder):
				depth = clampf(threat * 0.42, 1.5, 4.6)
		var gk_target := Vector3(own_goal.x + attack_x * depth, 0.0, clampf(ball_pos.z * 0.34, -2.6, 2.6))
		if holder == null and dist_to_ball < 5.0 and absf(ball_pos.x - own_goal.x) < 7.0 and absf(ball_pos.z) < 7.0 and ball_ref.linear_velocity.length() < 9.0:
			gk_target = ball_pos
			is_sprinting = true
		return _steer_towards(gk_target, 0.25)

	# A pass receiver meets the ball instead of waiting for it.
	if holder == null and ball_ref.intended_receiver == self:
		is_sprinting = true
		return _run_to_pass()

	# Only the selected defender presses; teammates keep their passing/marking lanes.
	if not own_possession and match_context != null and match_context.is_closest_chaser(self):
		if holder == null:
			is_sprinting = dist_to_ball > 4.0
			return _steer_towards(_interception_point(ball_pos), 0.35)
		if holder.gk_holding:
			return _steer_towards(Vector3(ball_pos.x - attack_x * 7.0, 0.0, ball_pos.z), 0.5)
		var approach := ball_pos - Vector3(attack_x, 0.0, 0.0) * 0.7
		is_sprinting = dist_to_ball > 3.0
		# Tugging and pushing while pressing: the longer the contact, the likelier the whistle.
		if global_position.distance_to(holder.global_position) < 1.6:
			contact_timer += _delta
		if contact_timer > 0.5:
			contact_timer = 0.0
			if match_context.events.check_foul(self, holder, 0.75):
				return Vector2.ZERO
		if dist_to_ball < 1.23 and ball_ref.possession_lock <= 0.0 and ai_decision_cooldown <= 0.0:
			ai_decision_cooldown = 0.55
			var duel := 0.52 + (attr_ball_control - holder.attr_ball_control) * 0.006
			duel += 0.09 * (ai_edge() - holder.ai_edge())
			duel += (0.16 if talent == "abraeumer" else 0.0) - (0.16 if holder.talent == "zauberer" else 0.0)
			if randf() < duel:
				if perform_tackle() and randf() < 0.4:
					# Poked away rather than won cleanly: loose balls, throw-ins, corners.
					var away := facing_direction.rotated(Vector3.UP, randf_range(-1.2, 1.2))
					ball_ref.kick(away, randf_range(2.0, 4.6), 0.15)
			else:
				# Missed: the dribbler gets a real chance to break away.
				tackle_cooldown = 1.05
				stumble_timer = 0.7
				ball_ref.possession_lock = maxf(ball_ref.possession_lock, 0.45)
				if visual != null:
					visual.trigger_art_action("tackle_slide")
				if match_context.events.check_foul(self, holder):
					return Vector2.ZERO
		return _steer_towards(approach, 0.35)

	return _steer_towards(_tactical_target(ball_pos, attack_x, own_possession), 0.8) * (0.95 if own_possession else 0.9)


# Full speed to the first point of the ball's path that can be reached in time.
func _run_to_pass() -> Vector2:
	var spot := ball_ref.global_position
	var speed := ball_ref.linear_velocity
	var height := spot.y
	const STEP := 0.1
	var time := 0.0
	while time < 3.5:
		var airborne := height > (1.7 if ball_ref.high_ball else 0.7) or speed.y > 1.0
		var gap := Vector2(spot.x - global_position.x, spot.z - global_position.z).length()
		if not airborne and maxf(0.0, gap - 0.5) <= time * sprint_speed * 0.8:
			break
		time += STEP
		speed.y -= 9.8 * STEP
		height += speed.y * STEP
		if height < 0.22:
			height = 0.22
			speed.y = 0.0
		var brake := 1.0 - (0.42 if airborne else 0.75) * STEP
		speed.x *= brake
		speed.z *= brake
		spot += Vector3(speed.x, 0.0, speed.z) * STEP
	spot.x = clampf(spot.x, -pitch_half_length + 0.5, pitch_half_length - 0.5)
	spot.z = clampf(spot.z, -pitch_half_width + 0.5, pitch_half_width - 0.5)
	var way := Vector2(spot.x - global_position.x, spot.z - global_position.z)
	if way.length() < 0.35:
		# On the spot: turn towards the ball
		way = Vector2(ball_ref.global_position.x - global_position.x, ball_ref.global_position.z - global_position.z).limit_length(0.15)
	return way.normalized() if way.length() >= 0.35 else way


func _interception_point(ball_pos: Vector3) -> Vector3:
	var v := Vector3(ball_ref.linear_velocity.x, 0.0, ball_ref.linear_velocity.z)
	var gap := ball_pos - global_position
	gap.y = 0.0
	return ball_pos + v * clampf(gap.length() / (move_speed + v.length()), 0.0, 0.9)


func _tactical_target(ball_pos: Vector3, attack_x: float, own_possession: bool) -> Vector3:
	var target := home_position
	var back_line := -99.0
	if own_possession:
		# The whole team moves up; forwards offer themselves ahead of the ball.
		var style := _style()
		var push: Array = {"DEF": [-1.0, 1.5, 4.0, 7.0, 10.0], "MID": [2.0, 5.5, 9.0, 12.0, 15.0], "ST": [7.0, 10.0, 9.0, 10.0, 11.0]}.get(role, [5.0, 5.0, 5.0, 5.0, 5.0])
		target.x += ball_pos.x * [0.55, 0.60, 0.66, 0.72, 0.78][style + 2] + attack_x * float(push[style + 2])
		target.z = home_position.z + ball_pos.z * 0.12
		if role == "ST":
			var ahead := ball_pos.x * attack_x + 5.5
			target.x = attack_x * clampf(maxf(target.x * attack_x, ahead), -10.0, pitch_half_length - 4.5)
			if ball_pos.x * attack_x > 14.0:
				target.z *= 0.6 # Attack the box
		elif role == "MID" and ball_pos.x * attack_x > 12.0:
			target.x = attack_x * minf(target.x * attack_x, pitch_half_length - 11.0)
		if role != "ST" and _offers_ahead(style):
			# Somebody to play to: in front of the ball, each in his own lane
			var ahead := ball_pos.x * attack_x + (6.0 if role == "MID" else 3.0) + absf(home_position.z) * 0.18
			target.x = attack_x * clampf(maxf(target.x * attack_x, ahead), -16.0, pitch_half_length - (9.0 if role == "MID" else 11.0))
		if style > -2:
			_find_space(target, ball_pos)
			target.z = clampf(target.z + _space, -18.5, 18.5)
		# Forward at once when the ball is won, not at a walking pace
		var behind := (target.x - global_position.x) * attack_x
		if behind > [99.0, 4.0, 4.5, 3.0, 2.0][style + 2] and current_stamina > 30.0:
			is_sprinting = true
		elif style > -2 and absf(target.z - global_position.z) > 2.0 and current_stamina > 45.0:
			is_sprinting = true # A quick start leaves the marker behind
		# Step out of the marker's shadow to open a passing lane.
		if match_context != null:
			target += match_context.dribble_escape(self) * 1.8
	else:
		target.x += ball_pos.x * 0.52 - attack_x * 1.8
	if not own_possession:
		target.x += attack_x * 2.5 * _style()
		target.z = home_position.z * 0.8 + ball_pos.z * 0.26
		if role == "DEF" and ball_pos.x * attack_x < -12.0:
			target.x = -attack_x * (pitch_half_length - 6.5)
			target.z = home_position.z * 0.45 + ball_pos.z * 0.35
		elif role == "DEF":
			# The back four holds one line behind the ball, forwards beyond it are offside.
			back_line = clampf(ball_pos.x * attack_x - 7.5, -20.0, -5.0)
			if match_context != null:
				back_line += 1.8 * _style()
			target.x = attack_x * back_line
		if role != "ST" and match_context != null:
			var mark: Player = match_context.opponent_near(self, target, 6.5)
			if mark != null:
				# He sees every step a moment later, and far from the ball he leaves more room.
				var now: float = match_context.match_clock
				if mark != _marked or now >= _mark_until or now < _mark_until - 2.0:
					_marked = mark
					_mark_spot = mark.global_position
					_mark_until = now + 0.65 - 0.15 * ai_edge() + 0.03 * float(shirt_number % 5)
				var far := clampf((mark.global_position.distance_to(ball_pos) - 7.0) / 11.0, 0.0, 1.0)
				var goal_side := _mark_spot - Vector3(attack_x * lerpf(1.3, 3.2, far), 0.0, 0.0)
				target = target.lerp(Vector3(goal_side.x, 0.0, goal_side.z), lerpf(0.6, 0.38, far))
				if back_line > -90.0 and match_context.events.offside_enabled:
					target.x = attack_x * maxf(target.x * attack_x, back_line - 0.4) # Never drops behind the line
	# Stay behind the last defender until the ball is played.
	if own_possession and match_context != null and match_context.events.offside_enabled:
		var line: float = match_context.offside_line(team_side) - 0.45
		if role == "ST":
			# Forwards play on the edge and sometimes start too early.
			var run := sin(match_context.match_clock * 0.7 + shirt_number * 1.9)
			line += 1.5 * maxf(0.0, run)
			if run > 0.0 and line - ball_pos.x * attack_x < 15.0:
				target.x = attack_x * line # On the shoulder of the last defender
				is_sprinting = run > 0.75
		target.x = attack_x * minf(target.x * attack_x, line)
	return target


# Looks a few times a second for the spot nearby where a pass from the man on the ball would reach him.
func _find_space(target: Vector3, ball_pos: Vector3) -> void:
	if match_context == null or match_context.match_clock < _space_until and match_context.match_clock > _space_until - 1.0:
		return
	_space_until = match_context.match_clock + 0.8 + 0.05 * float(shirt_number % 9)
	var best := -INF
	var chosen := 0.0
	for shift: float in [_space, 0.0, -3.0, 3.0, -5.5, 5.5]:
		var spot := Vector3(target.x, 0.0, clampf(target.z + shift, -18.5, 18.5))
		var way := spot - ball_pos
		var length := way.length()
		if length < 4.0:
			continue
		var direction := way / length
		var room := 6.0
		var lane := 3.0
		for opponent in match_context.players_of("Away" if team_side == "Home" else "Home"):
			var at := Vector3(opponent.global_position.x, 0.0, opponent.global_position.z)
			room = minf(room, at.distance_to(spot))
			var along := (at - ball_pos).dot(direction)
			if along > 0.5 and along < length:
				lane = minf(lane, (at - ball_pos - direction * along).length())
		var crowd := 6.0
		for mate in match_context.players_of(team_side):
			if mate != self and mate.role != "GK":
				crowd = minf(crowd, Vector2(mate.global_position.x - spot.x, mate.global_position.z - spot.z).length())
		var score := minf(room, 4.0) + lane * 1.6 + crowd * 0.35 - absf(shift) * 0.12 + (0.6 if shift == _space else 0.0)
		if score > best:
			best = score
			chosen = shift
	_space = chosen


func _style() -> int:
	return clampi(int(match_context.events.tactic[team_side]), -2, 2) if match_context != null else 0


# Which midfielders and full-backs get in front of the ball when we have it: 0, 1, 1, 3 and all with both backs
func _offers_ahead(style: int) -> bool:
	if style == -2 or match_context == null:
		return false
	var ball_side: float = signf(ball_ref.global_position.z) if absf(ball_ref.global_position.z) > 1.0 else 1.0
	var wide := absf(home_position.z)
	if role == "DEF":
		return wide > 7.0 and (style == 2 or (style == 1 and home_position.z * ball_side > 0.0))
	if role != "MID":
		return false
	if style >= 1:
		return style == 2 or wide > 2.0 or ball_ref.global_position.x * _attack_x() > 0.0
	return wide > 2.0 and (style == 0 or home_position.z * ball_side > 0.0)


# Decisions of the player on the ball: shoot, pass or dribble.
func _ai_with_ball(goal: Vector3, attack_x: float) -> Vector2:
	var my_pos := global_position
	var age := ball_ref.possession_age
	var pressure: float = match_context.nearest_opponent_distance(self) if match_context != null else 10.0
	if role == "GK":
		if age > 1.3 and ai_decision_cooldown <= 0.0:
			ai_decision_cooldown = 0.5
			var target: Player = match_context.find_best_pass_target(self) if match_context != null else null
			if gk_holding and randf() < 0.35:
				keeper_release("punt" if randf() < 0.7 else "dropkick", randf_range(0.25, 0.9), Vector3(attack_x, 0.0, randf_range(-0.5, 0.5)).normalized())
			elif target != null:
				perform_pass(target.global_position - my_pos, my_pos.distance_to(target.global_position), target)
			elif age > 3.0:
				perform_pass(Vector3(attack_x, 0.0, 0.0), 18.0)
		return Vector2.ZERO

	if ai_decision_cooldown <= 0.0 and age > 0.30:
		ai_decision_cooldown = 0.22
		var to_goal := goal - my_pos
		to_goal.y = 0.0
		var distance := to_goal.length()
		# 1 in front of goal, 0 on the goal line next to the post
		var angle := clampf(absf(to_goal.x) / maxf(distance, 0.1), 0.0, 1.0)
		if distance < 15.5 and angle > 0.45:
			var wish := clampf((16.0 - distance) / 12.0, 0.0, 1.0) * angle
			if match_context != null and not match_context.lane_is_free(self, to_goal.normalized(), minf(distance, 5.0), 0.55):
				wish *= 0.35
			if (distance < 6.5 and angle > 0.6) or randf() < wish * 0.17:
				if ai_shoot(goal, pressure):
					return Vector2.ZERO
		var mate: Player = match_context.find_best_pass_target(self) if match_context != null else null
		if mate != null:
			var advance := (mate.global_position.x - my_pos.x) * attack_x
			var wants_pass := pressure < 1.9 or (advance > 3.0 and randf() < 0.22) or age > 3.2
			if wants_pass and (advance > -7.0 or pressure < 1.4):
				var lead := mate.global_position + Vector3(mate.velocity.x, 0.0, mate.velocity.z) * 0.45
				if perform_pass(lead - my_pos, my_pos.distance_to(lead), mate):
					return Vector2.ZERO

		if pressure < 1.7 and my_pos.x * attack_x < -13.0:
			# No way out near the own goal: clear it long towards the wing.
			var wing := signf(my_pos.z) if absf(my_pos.z) > 1.0 else (1.0 if randf() < 0.5 else -1.0)
			var clearance := Vector3(attack_x, 0.0, wing * randf_range(0.35, 1.1)).normalized()
			ball_ref.last_touch_team = team_side
			ball_ref.last_touch_player = self
			match_context.note_play(self, false)
			ball_ref.kick(clearance, randf_range(6.0, 8.0), randf_range(1.2, 2.2))
			if visual != null:
				visual.trigger_shoot_anim()
			return Vector2.ZERO

	var carry := my_pos + Vector3(attack_x * 6.0, 0.0, 0.0)
	if absf(home_position.z) > 7.0:
		carry.z = lerpf(my_pos.z, signf(home_position.z) * (pitch_half_width - 4.0), 0.5)
	# Cut inside near the box instead of running over the goal line.
	var progress := my_pos.x * attack_x
	if progress > pitch_half_length - 9.0:
		carry = carry.lerp(Vector3(goal.x - attack_x * 5.0, 0.0, 0.0), 0.6)
	carry.x = clampf(carry.x, -pitch_half_length + 3.0, pitch_half_length - 3.0)
	carry.z = clampf(carry.z, -pitch_half_width + 3.0, pitch_half_width - 3.0)
	if match_context != null:
		carry += match_context.dribble_escape(self) * 3.5
		is_sprinting = match_context.lane_is_free(self, Vector3(attack_x, 0.0, 0.0), 6.0, 2.0)
	return _steer_towards(carry, 0.7)


# Aim for the corner the keeper covers less, with an error that depends on skill and pressure.
func ai_shoot(goal: Vector3, pressure: float) -> bool:
	var corner := 1.0 if randf() < 0.5 else -1.0
	var keeper: Player = match_context.keeper_of("Away" if team_side == "Home" else "Home") if match_context != null else null
	if keeper != null and randf() < 0.75:
		corner = -1.0 if keeper.global_position.z > global_position.z * 0.3 else 1.0
	var aim := Vector3(goal.x + _attack_x() * 0.8, 0.0, corner * randf_range(1.5, 3.1))
	var distance := Vector2(aim.x - global_position.x, aim.z - global_position.z).length()
	if distance > 10.0 and randf() < (0.45 if talent in ["fernschuss", "flanke"] else 0.18):
		return perform_curl(aim)
	if keeper != null and distance > 7.0 and absf(keeper.global_position.x) < pitch_half_length - 2.8 and randf() < 0.35:
		return perform_chip_shot(corner * randf_range(0.3, 2.2))
	return perform_shoot(aim - global_position, randf_range(0.85, 1.65), clampf(2.6 - pressure, 0.0, 2.0))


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
	if match_context != null and match_context.has_method("may_touch") and not match_context.may_touch(self):
		return false # Played it himself at the restart
	if b.pickup_lock > 0.0:
		return false
	var dist := Vector2(global_position.x, global_position.z).distance_to(Vector2(b.global_position.x, b.global_position.z))
	return dist <= interact_distance


func perform_pass(custom_direction: Vector3 = Vector3.ZERO, target_distance: float = 0.0, receiver: Player = null) -> bool:
	if not can_interact_with_ball():
		return false
	if gk_holding:
		_drop_from_hands()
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
		power = Ball.pass_power_for(target_distance)
		dir = _with_error(dir, lerpf(7.0, 2.0, _skill(attr_pass_accuracy)) * (0.35 if talent == "spielmacher" else 1.0) * (1.0 - 0.25 * ai_edge()))
	if match_context != null and match_context.has_method("note_play"):
		match_context.note_play(self, true)
	ball_ref.kick(dir, power, 0.035)
	ball_ref.intended_receiver = receiver
	dribble_touch_cooldown = 0.25
	if visual != null:
		visual.trigger_pass_anim()
	return true


# charge 0 = tapped: the right weight for the best placed team-mate.
# charge up to 1 = held: the player decides how far the ball goes.
const SHORTEST_PASS := 6.0
const LONGEST_PASS := 34.0

func perform_human_pass(charge: float) -> bool:
	if not can_interact_with_ball():
		return false
	var steer := _get_movement_input()
	var aim := Vector3(steer.x, 0.0, steer.y).normalized() if steer.length() > 0.3 else facing_direction
	var mate: Player = null
	var way := aim
	var distance := 9.0
	if charge <= 0.0:
		mate = match_context.find_best_pass_target(self, aim)
		if mate != null:
			way = mate.global_position + Vector3(mate.velocity.x, 0.0, mate.velocity.z) * 0.45 - global_position
			distance = Vector2(way.x, way.z).length()
	else:
		distance = lerpf(SHORTEST_PASS, LONGEST_PASS, charge)
		mate = match_context.pass_target_at(self, aim, distance)
		if mate != null:
			way = mate.global_position + Vector3(mate.velocity.x, 0.0, mate.velocity.z) * 0.45 - global_position
		else:
			mate = match_context.closest_mate_to(self, global_position + aim * distance)
	if not perform_pass(way, distance, mate):
		return false
	ball_ref.human_pass_side = team_side
	return true


func _skill(value: float) -> float:
	return clampf((value - 45.0) / 50.0, 0.0, 1.0)


func _with_error(dir: Vector3, degrees: float) -> Vector3:
	return dir.rotated(Vector3.UP, deg_to_rad(randfn(0.0, degrees)))


func _drop_from_hands() -> void:
	gk_holding = false
	ball_ref.global_position = global_position + facing_direction * 0.7 + Vector3(0.0, 0.3, 0.0)
	ball_ref.linear_velocity = Vector3.ZERO


# Human shots: holding up/down picks the corner, otherwise the shot follows the player's
# facing but is kept inside the posts when he is roughly facing the goal.
func _assisted_shot_direction() -> Vector3:
	var line := Vector3((pitch_half_length + 0.5) * _attack_x(), 0.0, 0.0)
	var to_goal := line - global_position
	to_goal.y = 0.0
	if to_goal.length() > 24.0 or facing_direction.dot(to_goal.normalized()) < 0.70:
		return facing_direction
	var aim_z := 0.0
	var steer := _get_movement_input().y
	if absf(steer) > 0.3:
		aim_z = signf(steer) * 2.85
	elif facing_direction.x * _attack_x() > 0.05:
		aim_z = clampf(global_position.z + facing_direction.z * absf(to_goal.x / facing_direction.x), -2.85, 2.85)
	line.z = aim_z
	return line - global_position


# A tap is the usual shot. Holding gives more power; past the last quarter it climbs and strays.
func perform_human_shot(charge: float = 0.0, lift: float = -1.0) -> bool:
	if charge <= 0.0:
		return perform_shoot(Vector3.ZERO, lift)
	var over := maxf(0.0, charge - SHOT_LIMIT) / (1.0 - SHOT_LIMIT)
	var base := lift if lift >= 0.0 else shoot_lift
	return perform_shoot(Vector3.ZERO, base * lerpf(0.45, 1.05, minf(charge / SHOT_LIMIT, 1.0)) + over * 1.7, over * 1.6, lerpf(0.72, 1.24, charge))


func perform_human_curl(charge: float = 0.0) -> bool:
	return perform_curl(Vector3.INF, -1.0, charge)


func perform_shoot(custom_direction: Vector3 = Vector3.ZERO, lift: float = -1.0, pressure: float = 0.0, boost: float = 1.0) -> bool:
	if not can_interact_with_ball():
		return false
	if gk_holding:
		_drop_from_hands()
	var dir := custom_direction if custom_direction.length_squared() > 0.001 else _assisted_shot_direction()
	dir.y = 0.0
	dir = dir.normalized()
	facing_direction = dir
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)

	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	var spread := lerpf(4.5, 1.6, _skill(attr_shot_power)) + pressure * 1.6
	var force := shoot_power * boost
	var to_line := pitch_half_length - global_position.x * _attack_x()
	if talent == "knipser" and to_line < 12.0:
		spread *= 0.45
	elif talent == "fernschuss" and to_line >= 12.0:
		spread *= 0.5
		force *= 1.12
	elif talent == "joker" and came_on:
		spread *= 0.55
	spread *= 1.0 - 0.28 * ai_edge()
	dir = _with_error(dir, spread)
	if match_context != null and match_context.has_method("note_play"):
		match_context.note_play(self, false)
	ball_ref.kick(dir, force, lift if lift >= 0.0 else shoot_lift)
	if match_context != null and match_context.has_method("register_shot"):
		match_context.register_shot(self)
	dribble_touch_cooldown = 0.30
	if visual != null:
		visual.trigger_shoot_anim()
	return true


func _ready_to_strike(aim: Vector3) -> void:
	facing_direction = Vector3(aim.x, 0.0, aim.z).normalized()
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	ball_ref.last_touch_team = team_side
	ball_ref.last_touch_player = self
	if match_context != null and match_context.has_method("note_play"):
		match_context.note_play(self, false)
	dribble_touch_cooldown = 0.30


# Curled shot: a little slower, but it bends round the wall and the keeper into the far corner.
func perform_curl(target: Vector3 = Vector3.INF, lift: float = -1.0, charge: float = 0.0) -> bool:
	if not can_interact_with_ball() or gk_holding:
		return false
	var human := not target.is_finite()
	if human:
		var way := _assisted_shot_direction()
		if absf(way.x) < 0.5:
			way = facing_direction * 14.0
		if way.length() < 2.0:
			way = way.normalized() * 16.0 # Not at goal: a curled long ball
		target = global_position + way
		if absf(target.x) > pitch_half_length - 1.0 and absf(target.z) < 0.6:
			# No corner chosen: the far one, seen from the shooter
			target.z = -signf(global_position.z) * 2.6 if absf(global_position.z) > 0.8 else (2.6 if randf() < 0.5 else -2.6)
	target.y = 0.0
	var distance := Vector2(target.x - ball_ref.global_position.x, target.z - ball_ref.global_position.z).length()
	_ready_to_strike(target - global_position)
	var spread := lerpf(3.4, 1.1, _skill(attr_shot_power)) * (0.6 if talent in ["fernschuss", "flanke", "knipser"] else 1.0) * (1.0 - 0.28 * ai_edge())
	target.z += distance * tan(deg_to_rad(randfn(0.0, spread)))
	# Outwards first: away from the middle of the goal, seen from the ball
	var bend := clampf(7.0 + distance * 0.45, 8.0, 17.0)
	var outward := signf(target.z) if absf(target.z) > 0.3 else 1.0
	var degrees := bend * outward * -signf(target.x - ball_ref.global_position.x)
	var speed := lerpf(15.0, 21.0, _skill(attr_shot_power)) * (1.0 if charge <= 0.0 else lerpf(0.80, 1.18, charge))
	# Under the bar at the goal line
	var seconds := distance / (speed * 0.86)
	var rise := lift if lift >= 0.0 else clampf((randf_range(0.7, 1.7) + 4.9 * seconds * seconds) / maxf(seconds, 0.2), 1.0, 7.5)
	rise += maxf(0.0, charge - SHOT_LIMIT) / (1.0 - SHOT_LIMIT) * 3.0
	ball_ref.curl_to(target, speed, rise, degrees)
	if match_context != null and match_context.has_method("register_shot"):
		match_context.register_shot(self)
	if visual != null:
		visual.trigger_shoot_anim()
	return true


# Chip over the keeper. aim_z: where it should cross the line.
func perform_chip_shot(aim_z: float = 0.0) -> bool:
	if not can_interact_with_ball() or gk_holding:
		return false
	var target := Vector3(pitch_half_length * _attack_x(), 0.0, aim_z)
	var distance := Vector2(target.x - ball_ref.global_position.x, target.z - ball_ref.global_position.z).length()
	_ready_to_strike(target - global_position)
	var touch := lerpf(1.0, 0.45, _skill(attr_ball_control)) * (1.0 - 0.28 * ai_edge())
	target.z += randfn(0.0, 0.8) * touch
	ball_ref.chip_to(target, 0.95 + distance * 0.052, maxf(0.3, 1.0 + randfn(0.0, 0.75) * touch))
	if match_context != null and match_context.has_method("register_shot"):
		match_context.register_shot(self)
	if visual != null:
		visual.trigger_pass_anim()
	return true


# The chip button: over the keeper when the goal is near and in sight, otherwise a high pass.
func perform_human_chip(charge: float) -> bool:
	if not can_interact_with_ball() or gk_holding:
		return false
	var steer := _get_movement_input()
	var goal := Vector3(pitch_half_length * _attack_x(), 0.0, 0.0) - global_position
	goal.y = 0.0
	var aim := Vector3(steer.x, 0.0, steer.y).normalized() if steer.length() > 0.3 else facing_direction
	if goal.length() < 21.0 and aim.dot(goal.normalized()) > 0.45:
		return perform_chip_shot(signf(steer.y) * 2.2 if absf(steer.y) > 0.3 else 0.0)
	var distance := lerpf(10.0, LONGEST_PASS, charge) if charge > 0.0 else 17.0
	var mate: Player = match_context.pass_target_at(self, aim, distance)
	var target := global_position + aim * distance
	if mate != null:
		target = mate.global_position + Vector3(mate.velocity.x, 0.0, mate.velocity.z) * 0.9
	else:
		mate = match_context.closest_mate_to(self, target)
	target.x = clampf(target.x, -pitch_half_length + 1.0, pitch_half_length - 1.0)
	target.z = clampf(target.z, -pitch_half_width + 1.0, pitch_half_width - 1.0)
	_ready_to_strike(target - global_position)
	match_context.stats.pass_played(self)
	ball_ref.lob_to(target)
	ball_ref.intended_receiver = mate
	ball_ref.human_pass_side = team_side
	if visual != null:
		visual.trigger_pass_anim()
	return true


func perform_tackle() -> bool:
	if tackle_cooldown > 0.0 or ball_ref == null:
		return false
	# A tackle is an intentional action, never a proximity kick.
	tackle_cooldown = 1.05
	if visual != null:
		visual.trigger_art_action("tackle_slide")
	if is_human_controlled:
		if _win_ball():
			return true
		if ball_ref.controlled_by != self:
			lunge_time = LUNGE_SECONDS
		return false
	if ball_ref.restart_touch_lock > 0.0 or ball_ref.pickup_lock > 0.0 or ball_ref.global_position.y > global_position.y + 0.8:
		return false
	if match_context != null and match_context.has_method("may_touch") and not match_context.may_touch(self):
		return false
	var holder := ball_ref.controlled_by as Player
	if holder == self or (holder != null and (holder.team_side == team_side or holder.gk_holding)):
		return false
	var to_ball := ball_ref.global_position - global_position
	to_ball.y = 0.0
	if to_ball.length() > 1.22 or facing_direction.dot(to_ball.normalized()) < 0.30:
		return false
	if holder != null:
		if ball_ref.possession_lock > 0.0:
			_report_missed_tackle(holder)
			return false
		var from_holder := global_position - holder.global_position
		from_holder.y = 0.0
		# The owner shields the ball from challenges from behind.
		if from_holder.length() > 1.8 or holder.facing_direction.dot(from_holder.normalized()) < -0.20:
			_report_missed_tackle(holder)
			return false
	ball_ref.take_control(self)
	if match_context != null and match_context.has_method("note_touch"):
		if holder != null:
			match_context.stats.add(self, "tackles")
		match_context.note_touch(self)
	dribble_touch_cooldown = 0.4
	return true


# The human goes for the ball: every step of the lunge can win it.
func _lunge(delta: float, allowed: bool) -> void:
	lunge_time -= delta
	var holder := ball_ref.controlled_by as Player
	if not allowed or not is_human_controlled or holder == self or (holder != null and (holder.team_side == team_side or holder.gk_holding)):
		lunge_time = 0.0
		return
	var way := ball_ref.global_position + ball_ref.linear_velocity * 0.08 - global_position
	way.y = 0.0
	if way.length() < 4.5:
		rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), delta * 14.0)
		facing_direction = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	else:
		way = facing_direction # Nothing there to be won
	velocity.x = move_toward(velocity.x, way.normalized().x * LUNGE_SPEED, 60.0 * delta)
	velocity.z = move_toward(velocity.z, way.normalized().z * LUNGE_SPEED, 60.0 * delta)
	if _win_ball():
		return
	if lunge_time <= 0.0:
		lunge_time = 0.0
		tackle_cooldown = 0.35
		stumble_timer = 0.25
		if holder != null:
			match_context.events.check_foul(self, holder, 0.7)


func _win_ball() -> bool:
	if ball_ref.restart_touch_lock > 0.0 or ball_ref.pickup_lock > 0.0 or ball_ref.global_position.y > global_position.y + 0.8:
		return false
	if match_context != null and match_context.has_method("may_touch") and not match_context.may_touch(self):
		return false
	var holder := ball_ref.controlled_by as Player
	if holder == self or (holder != null and (holder.team_side == team_side or holder.gk_holding or ball_ref.possession_lock > 0.65)):
		return false
	var to_ball := ball_ref.global_position - global_position
	to_ball.y = 0.0
	if to_ball.length() > (1.5 if talent == "abraeumer" else 1.35) or facing_direction.dot(to_ball.normalized()) < 0.0:
		return false
	if holder != null:
		# Only straight from behind does the body of the owner still shield the ball.
		var from_holder := global_position - holder.global_position
		from_holder.y = 0.0
		if holder.facing_direction.dot(from_holder.normalized()) < -0.6:
			return false
	ball_ref.take_control(self)
	match_context.note_touch(self)
	if holder != null:
		match_context.stats.add(self, "tackles")
		holder.stumble_timer = 0.45 # Time to get away with the ball
		holder.tackle_cooldown = maxf(holder.tackle_cooldown, 0.8)
	lunge_time = 0.0
	tackle_cooldown = 0.4
	dribble_touch_cooldown = 0.4
	return true


func _report_missed_tackle(holder: Player) -> void:
	if match_context != null and match_context.events != null:
		match_context.events.check_foul(self, holder)


# Attackers head at goal or lay the ball off, defenders clear it.
func head_ball() -> void:
	var ball := ball_ref
	if match_context.events.check_offside(self):
		return
	match_context.note_touch(self)
	match_context.note_play(self, false)
	var goal := Vector3((pitch_half_length + 0.4) * _attack_x(), 0.0, 0.0)
	var to_goal := goal - ball.global_position
	to_goal.y = 0.0
	var follow := ball.human_pass_side == team_side
	var direction := Vector3.ZERO
	if to_goal.length() < 11.0:
		var corner := signf(ball.global_position.z) if randf() < 0.35 else -signf(ball.global_position.z)
		if is_human_controlled and absf(_get_movement_input().y) > 0.3:
			corner = signf(_get_movement_input().y) # The human picks the corner
		direction = _with_error(to_goal + Vector3(0.0, 0.0, corner * randf_range(1.2, 3.0)), lerpf(12.0, 7.0, _skill(attr_shot_power)) * (0.6 if talent == "turm" else 1.0))
		ball.release_control(0.25)
		ball.linear_velocity = direction.normalized() * lerpf(10.0, 14.0, _skill(attr_shot_power)) + Vector3.UP * randf_range(-2.0, 1.6)
		match_context.register_shot(self)
	else:
		var defending := ball.last_touch_team != team_side
		direction = Vector3(_attack_x(), 0.0, randf_range(-1.1, 1.1))
		ball.release_control(0.25)
		ball.linear_velocity = direction.normalized() * (randf_range(9.0, 13.0) if defending else 5.5) + Vector3.UP * (3.4 if defending else 0.8)
		if follow:
			ball.human_pass_side = team_side
	ball.last_touch_team = team_side
	ball.last_touch_player = self
	facing_direction = direction.normalized()
	rotation.y = atan2(-facing_direction.x, -facing_direction.z)
	if visual != null:
		visual.trigger_art_action("header_jump")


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
