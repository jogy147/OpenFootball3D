extends Node3D
class_name GameManager

signal score_updated(score_home: int, score_away: int)
signal match_event_triggered(event_text: String)
signal half_time_reached()
signal full_time_reached(score_home: int, score_away: int)

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")

var score_home: int = 0
var score_away: int = 0

# Match Clock & Rules State (90 simulated minutes; 1 real sec = 1.5 match mins -> 60s full match)
@export var match_speed_minutes_per_sec: float = 1.5
var match_minute: float = 0.0
var current_half: int = 1
var is_match_finished: bool = false
var last_event_message: String = "Anstoß!"
var goal_reset_cooldown: float = 0.0

# Teams & 22 Players
var career: CareerManager = CareerManager.new()
var home_team_data: TeamData = null
var away_team_data: TeamData = null
var home_players: Array[Player] = []
var away_players: Array[Player] = []
var active_player: Player = null

@onready var pitch: Pitch = $Pitch
@onready var ball: Ball = $Ball
@onready var player: Player = $Player
@onready var camera: FollowCamera = $FollowCamera
@onready var goal_left: GoalDetector = $GoalLeftDetector
@onready var goal_right: GoalDetector = $GoalRightDetector
@onready var score_label: Label = $HUD/ScoreLabel
var info_label: Label = null
var career_menu: CareerMenuUI = null


func _ready() -> void:
	_setup_hud_extensions()
	_setup_teams_and_players()

	if camera != null:
		camera.target = active_player
		camera.ball_target = ball

	if goal_left != null:
		goal_left.goal_scored.connect(_on_goal_scored)
	if goal_right != null:
		goal_right.goal_scored.connect(_on_goal_scored)

	_update_hud()


func _setup_hud_extensions() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return

	info_label = hud.get_node_or_null("InfoLabel") as Label
	if info_label == null:
		info_label = Label.new()
		info_label.name = "InfoLabel"
		info_label.offset_left = 20.0
		info_label.offset_top = 44.0
		info_label.offset_right = 1150.0
		info_label.offset_bottom = 80.0
		info_label.text = "[WASD] Laufen | [Shift] Sprint | [J/Space] Pass | [K/Enter] Schuss | [L] Zweikampf | [Q/Tab] Spielerwechsel | [ESC] Karrieremenü"
		hud.add_child(info_label)

	career_menu = hud.get_node_or_null("CareerMenuUI") as CareerMenuUI
	if career_menu == null:
		career_menu = CareerMenuUI.new()
		career_menu.name = "CareerMenuUI"
		career_menu.visible = false
		hud.add_child(career_menu)
		career_menu.setup(career)
		career_menu.start_match_requested.connect(_on_start_career_match)
		career_menu.quick_sim_match_requested.connect(_on_quick_sim_career_match)


func _setup_teams_and_players() -> void:
	home_team_data = career.get_user_club()
	away_team_data = career.get_next_opponent_club()

	var teams_root := get_node_or_null("Teams") as Node3D
	if teams_root == null:
		teams_root = Node3D.new()
		teams_root.name = "Teams"
		add_child(teams_root)

	home_players.clear()
	away_players.clear()

	var offsets := TeamData.get_default_433_offsets()

	# Spawn 11 Home Players (Index 9 is the primary striker, linked to $Player for full v0.1 compatibility)
	for i in range(11):
		var p_node: Player = null
		if i == 9 and player != null:
			p_node = player
		else:
			p_node = PLAYER_SCENE.instantiate() as Player
			p_node.name = "HomePlayer_%d" % (i + 1)
			teams_root.add_child(p_node)

		var home_pos := offsets[i]
		var p_data := home_team_data.squad[i]
		var jersey := home_team_data.gk_color if p_data.role == "GK" else home_team_data.primary_color
		p_node.ball_ref = ball
		p_node.match_context = self
		p_node.setup_from_data(
			p_data,
			"Home",
			home_pos,
			jersey,
			home_team_data.shorts_color,
			home_team_data.socks_color
		)
		p_node.global_position = home_pos + Vector3(0.0, 0.05, 0.0)
		home_players.append(p_node)

	# Spawn 11 Away Players (mirrored X formation, distinct Away kit colors)
	for i in range(11):
		var a_node := PLAYER_SCENE.instantiate() as Player
		a_node.name = "AwayPlayer_%d" % (i + 1)
		teams_root.add_child(a_node)

		var base_off := offsets[i]
		var away_pos := Vector3(-base_off.x, 0.0, -base_off.z)
		var a_data := away_team_data.squad[i]
		var jersey := Color(0.92, 0.55, 0.12) if a_data.role == "GK" else away_team_data.primary_color
		a_node.ball_ref = ball
		a_node.match_context = self
		a_node.setup_from_data(
			a_data,
			"Away",
			away_pos,
			jersey,
			away_team_data.shorts_color,
			away_team_data.socks_color
		)
		a_node.global_position = away_pos + Vector3(0.0, 0.05, 0.0)
		away_players.append(a_node)

	# Set primary striker (#9, $Player) as initial human-controlled player
	set_active_human_player(player)


func set_active_human_player(new_active: Player) -> void:
	if new_active == null:
		return
	for hp in home_players:
		hp.set_human_controlled(hp == new_active)
	active_player = new_active
	player = new_active
	if camera != null:
		camera.target = active_player


func switch_to_closest_home_player() -> Player:
	if ball == null or home_players.is_empty():
		return active_player
	var best_p: Player = active_player
	var best_dist := 99999.0
	for hp in home_players:
		if hp.role == "GK" and home_players.size() > 1:
			continue
		var d := hp.global_position.distance_to(ball.global_position)
		if hp == active_player:
			d += 0.5 # Slight bias so pressing Q switches to the next closest teammate
		if d < best_dist:
			best_dist = d
			best_p = hp
	set_active_human_player(best_p)
	return best_p


func find_best_pass_target(passer: Player) -> Player:
	var teammates := home_players if passer.team_side == "Home" else away_players
	var best_mate: Player = null
	var best_score := -9999.0
	var my_pos := passer.global_position
	var fwd := passer.facing_direction.normalized()

	for mate in teammates:
		if mate == passer or mate == null:
			continue
		var diff := mate.global_position - my_pos
		diff.y = 0.0
		var dist := diff.length()
		if dist < 2.2 or dist > 26.0:
			continue
		var dir := diff / dist
		var align := fwd.dot(dir)
		if align < -0.15:
			continue
		var score := align * 14.0 - absf(dist - 10.0) * 0.45
		if score > best_score:
			best_score = score
			best_mate = mate
	return best_mate


func is_closest_chaser(candidate: Player) -> bool:
	if ball == null:
		return false
	var team_list := home_players if candidate.team_side == "Home" else away_players
	var closest: Player = null
	var best_dist := 99999.0
	for p in team_list:
		if p == null or p.role == "GK" or p.is_human_controlled:
			continue
		var d := Vector2(p.global_position.x, p.global_position.z).distance_to(
			Vector2(ball.global_position.x, ball.global_position.z)
		)
		if d < best_dist:
			best_dist = d
			closest = p
	return closest == candidate


func _physics_process(delta: float) -> void:
	if goal_reset_cooldown > 0.0:
		goal_reset_cooldown -= delta

	if career_menu != null and career_menu.visible:
		return

	if not is_match_finished:
		var prev_minute := match_minute
		match_minute += delta * match_speed_minutes_per_sec

		# Half-time check at 45:00
		if current_half == 1 and prev_minute < 45.0 and match_minute >= 45.0:
			current_half = 2
			match_minute = 45.0
			last_event_message = "Halbzeit! Seitenwechsel & Anstoß 2. Halbzeit"
			match_event_triggered.emit(last_event_message)
			half_time_reached.emit()
			reset_positions()

		# Full-time check at 90:00
		elif current_half == 2 and match_minute >= 90.0:
			match_minute = 90.0
			is_match_finished = true
			last_event_message = "Abpfiff! Endstand %s %d : %d %s" % [
				home_team_data.short_name, score_home, score_away, away_team_data.short_name
			]
			career.record_user_match_and_simulate_rest(score_home, score_away)
			match_event_triggered.emit(last_event_message)
			full_time_reached.emit(score_home, score_away)

		_check_out_of_bounds_rules()
		_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q or event.keycode == KEY_TAB:
			switch_to_closest_home_player()
			_update_hud()
		elif event.keycode == KEY_ESCAPE or event.keycode == KEY_M:
			if career_menu != null:
				career_menu.visible = not career_menu.visible


func _check_out_of_bounds_rules() -> void:
	if ball == null or pitch == null or goal_reset_cooldown > 0.0:
		return

	var bx := ball.global_position.x
	var bz := ball.global_position.z
	var half_l := pitch.pitch_length * 0.5
	var half_w := pitch.pitch_width * 0.5

	# 1. Sideline Throw-In (Einwurf)
	if absf(bz) > half_w + 0.35:
		var throw_z := clampf(bz, -half_w + 0.4, half_w - 0.4)
		var throw_x := clampf(bx, -half_l + 1.0, half_l - 1.0)
		goal_reset_cooldown = 0.5
		ball.reset_ball(Vector3(throw_x, 0.4, throw_z))
		last_event_message = "Einwurf bei %.0f m!" % throw_x
		match_event_triggered.emit(last_event_message)
		return

	# 2. Goal Line Out (Corner Kick / Goal Kick) when outside goal mouth
	if absf(bx) > half_l + 0.35 and absf(bz) > pitch.goal_width * 0.5 + 0.15:
		goal_reset_cooldown = 0.5
		var corner_z := (half_w - 0.8) * (1.0 if bz >= 0.0 else -1.0)
		if bx > half_l:
			if ball.last_touch_team == "Away":
				# Corner for Home
				ball.reset_ball(Vector3(half_l - 0.8, 0.4, corner_z))
				last_event_message = "Eckball für %s!" % home_team_data.short_name
			else:
				# Goal Kick for Away
				ball.reset_ball(Vector3(half_l - 5.5, 0.4, 0.0))
				last_event_message = "Abstoß für %s!" % away_team_data.short_name
		else:
			if ball.last_touch_team == "Home":
				# Corner for Away
				ball.reset_ball(Vector3(-half_l + 0.8, 0.4, corner_z))
				last_event_message = "Eckball für %s!" % away_team_data.short_name
			else:
				# Goal Kick for Home
				ball.reset_ball(Vector3(-half_l + 5.5, 0.4, 0.0))
				last_event_message = "Abstoß für %s!" % home_team_data.short_name
		match_event_triggered.emit(last_event_message)


func _on_goal_scored(scoring_team: String, _goal_name: String) -> void:
	if goal_reset_cooldown > 0.0:
		return
	goal_reset_cooldown = 0.5
	if scoring_team == "Home":
		score_home += 1
		last_event_message = "TOR für %s! (%d')" % [home_team_data.short_name if home_team_data else "HOME", int(match_minute)]
	else:
		score_away += 1
		last_event_message = "TOR für %s! (%d')" % [away_team_data.short_name if away_team_data else "AWAY", int(match_minute)]
	match_event_triggered.emit(last_event_message)
	_update_hud()
	reset_positions()


func _on_start_career_match() -> void:
	score_home = 0
	score_away = 0
	match_minute = 0.0
	current_half = 1
	is_match_finished = false
	home_team_data = career.get_user_club()
	away_team_data = career.get_next_opponent_club()

	# Refresh player data & kits for the selected clubs
	for i in range(mini(11, home_players.size())):
		var hp := home_players[i]
		var pd := home_team_data.squad[i]
		var j_col := home_team_data.gk_color if pd.role == "GK" else home_team_data.primary_color
		hp.setup_from_data(pd, "Home", hp.home_position, j_col, home_team_data.shorts_color, home_team_data.socks_color)

	for i in range(mini(11, away_players.size())):
		var ap := away_players[i]
		var ad := away_team_data.squad[i]
		var j_col := Color(0.92, 0.55, 0.12) if ad.role == "GK" else away_team_data.primary_color
		ap.setup_from_data(ad, "Away", ap.home_position, j_col, away_team_data.shorts_color, away_team_data.socks_color)

	last_event_message = "Spieltag %d: %s vs %s" % [career.current_matchday - 1, home_team_data.short_name, away_team_data.short_name]
	reset_positions()
	_update_hud()


func _on_quick_sim_career_match() -> void:
	var h_ovr := career.get_user_club().get_team_rating()
	var a_ovr := career.get_next_opponent_club().get_team_rating()
	var sim_h := maxi(0, int(round(float(h_ovr - a_ovr + 76) / 36.0)))
	var sim_a := maxi(0, int(round(float(a_ovr - h_ovr + 72) / 39.0)))
	score_home = sim_h
	score_away = sim_a
	career.record_user_match_and_simulate_rest(sim_h, sim_a)
	last_event_message = "Simuliert: %d : %d" % [sim_h, sim_a]
	_update_hud()


func _update_hud() -> void:
	if score_label != null:
		var h_name := home_team_data.short_name if home_team_data != null else "HOME"
		var a_name := away_team_data.short_name if away_team_data != null else "AWAY"
		var active_str := "#%d" % active_player.shirt_number if active_player != null else "#9"
		if active_player != null and active_player.player_data != null:
			active_str = "#%d %s (Ausdauer: %d%%)" % [
				active_player.shirt_number,
				active_player.player_data.player_name,
				int(active_player.current_stamina)
			]
		score_label.text = "OpenFootball3D v1.0 | %s (HOME %d : %d AWAY) %s | %02d:00 (%d.HZ) | Aktiv: %s | %s" % [
			h_name, score_home, score_away, a_name, int(match_minute), current_half, active_str, last_event_message
		]
	score_updated.emit(score_home, score_away)


func reset_positions() -> void:
	if ball != null:
		ball.reset_ball(Vector3(0.0, 0.5, 0.0))

	for hp in home_players:
		if hp != null:
			hp.global_position = hp.home_position + Vector3(0.0, 0.05, 0.0)
			hp.velocity = Vector3.ZERO
			hp.facing_direction = Vector3(1.0, 0.0, 0.0)

	for ap in away_players:
		if ap != null:
			ap.global_position = ap.home_position + Vector3(0.0, 0.05, 0.0)
			ap.velocity = Vector3.ZERO
			ap.facing_direction = Vector3(-1.0, 0.0, 0.0)

	if active_player != null:
		active_player.global_position = Vector3(-2.0, 0.05, 0.0)
		active_player.velocity = Vector3.ZERO
		active_player.facing_direction = Vector3(1.0, 0.0, 0.0)
