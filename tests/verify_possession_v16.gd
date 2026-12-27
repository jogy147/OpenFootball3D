extends SceneTree

func _init() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> bool:
	if not condition:
		printerr("[FAIL] ", label)
		quit(1)
	return condition

func run() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.career_menu.visible = false
	game.match_speed_minutes_per_sec = 0.0
	game.is_friendly_match = true
	for p in game.home_players + game.away_players:
		p.ai_enabled = false
		p.global_position = p.home_position + Vector3(0, 0.02, 0)
	var carrier := game.active_player
	var defender := game.away_players[3]
	carrier.global_position = Vector3(-5, 0.02, 0)
	carrier.rotation.y = -PI / 2.0
	carrier.facing_direction = Vector3.RIGHT
	game.ball.reset_ball(Vector3(-4.3, 0.25, 0))
	for i in range(10): await physics_frame
	if not check(game.ball.controlled_by == carrier, "Free ball acquired by a single player"): return
	carrier.simulated_input_dir = Vector2.RIGHT
	var start := carrier.global_position
	for i in range(100): await physics_frame
	if not check(carrier.global_position.x - start.x > 3.0, "Carrier advances with the ball"): return
	if not check(game.ball.controlled_by == carrier and game.ball.global_position.distance_to(carrier.global_position) < 1.4, "Dribble keeps ball in reach without repeated kicks"): return
	carrier.simulated_input_dir = Vector2(0, 1)
	for i in range(50): await physics_frame
	carrier.simulated_input_dir = Vector2.ZERO
	for i in range(35): await physics_frame
	if not check(game.ball.controlled_by == carrier and game.ball.global_position.distance_to(carrier.global_position) < 1.3, "Turn and stop under possession"): return
	print("[PASS] Ball reception, controlled dribbling, change of direction and stop.")
	# Defender at ball's back cannot pass/shoot or steal it by ordinary proximity.
	defender.global_position = carrier.global_position - carrier.facing_direction * 0.9
	defender.facing_direction = carrier.facing_direction
	defender.rotation.y = carrier.rotation.y
	if not check(not defender.perform_pass() and not defender.perform_shoot(), "Non-owner cannot kick controlled ball"): return
	defender.tackle_cooldown = 0
	if not check(not defender.perform_tackle(), "Shielded ball cannot be stolen from behind"): return
	if not check(game.ball.controlled_by == carrier, "Failed tackle retains possession"): return
	# A deliberate front challenge can win the ball, but immediate counter-tackle cannot.
	defender.global_position = game.ball.global_position + carrier.facing_direction * 0.65
	defender.global_position.y = 0.02
	defender.facing_direction = -carrier.facing_direction
	defender.tackle_cooldown = 0
	if not check(defender.perform_tackle() and game.ball.controlled_by == defender, "Front tackle wins control instead of kicking ball away"): return
	carrier.tackle_cooldown = 0
	if not check(not carrier.perform_tackle(), "Immediate counter tackle blocked"): return
	print("[PASS] Deliberate front tackle, shield from behind and recovery window.")
	if not check(defender.perform_pass(Vector3.LEFT, 8.0), "Owner can deliberately release pass"): return
	if not check(game.ball.controlled_by == null and game.ball.pickup_lock > 0.0, "Pass releases control with a pickup delay"): return
	game.reset_positions()
	if not check(game.ball.controlled_by == null and game.ball.pickup_lock == 0.0, "Restart clears ownership"): return
	for p in game.home_players + game.away_players: p.ai_enabled = true
	game.ball.take_control(game.active_player)
	game._update_possession(1.0 / 60.0)
	var home_count := 0
	var away_count := 0
	for p in game.home_players:
		if game.is_closest_chaser(p): home_count += 1
	for p in game.away_players:
		if game.is_closest_chaser(p): away_count += 1
	if not check(home_count == 0 and away_count == 1, "Only one defender presses and own team keeps shape"): return
	print("[PASS] Passing releases possession, reset clears control, one designated opponent presses.")
	quit(0)
