extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _require(condition: bool, message: String) -> bool:
	if not condition:
		printerr("[FAIL] ", message)
		quit(1)
	return condition

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(main)
	await physics_frame
	main.career_menu.visible = false
	main.is_friendly_match = true
	main.match_speed_minutes_per_sec = 0.0
	# Real viewport key events: new compact keys plus legacy alternatives.
	for p in main.home_players + main.away_players:
		p.ai_enabled = false
	for key in [KEY_E, KEY_J, KEY_SPACE, KEY_R, KEY_K, KEY_ENTER, KEY_F, KEY_L]:
		main.reset_positions()
		main.match_state = GameManager.MatchState.PLAYING
		main.active_player.tackle_cooldown = 0.0
		main.active_player.global_position = Vector3(-1, 0.02, 0)
		main.ball.reset_ball(Vector3(0, 0.35, 0))
		main.ball.last_touch_player = null
		main._send_key_tap(root, key)
		if not _require(main.ball.last_touch_player == main.active_player, "Key action %s" % OS.get_keycode_string(key)): return
	main.match_state = GameManager.MatchState.CORNER
	main.ball.last_touch_player = null
	main._send_key_tap(root, KEY_R)
	if not _require(main.ball.last_touch_player == null, "Manual action blocked during corner"): return
	for p in main.home_players + main.away_players:
		p.ai_enabled = true
	print("[PASS] Compact/legacy keyboard actions through the viewport and corner input guard.")
	var variants := {}
	for i in range(100):
		main.reset_positions()
		main.match_state = GameManager.MatchState.PLAYING
		main.goal_reset_cooldown = 0.0
		var goal_sign := 1.0 if i % 2 == 0 else -1.0
		var side_sign := 1.0 if floori(i / 2.0) % 2 == 0 else -1.0
		main.ball.last_touch_team = "Away" if goal_sign > 0 else "Home"
		main.ball.reset_ball(Vector3(goal_sign * 30.6, 0.35, side_sign * 12.0))
		await physics_frame
		await physics_frame
		if not _require(main.match_state == GameManager.MatchState.CORNER, "Corner awarded #%d" % i): return
		var variant := main.corner_variant
		variants[variant] = true
		main.events.take_kick("pass" if variant == 0 else "shoot")
		for j in range(40):
			await physics_frame
			if main.match_state == GameManager.MatchState.PLAYING: break
		if not _require(main.match_state == GameManager.MatchState.PLAYING, "Restart completed #%d" % i): return
		var v := main.ball.linear_velocity
		if not _require(v.x * goal_sign < 0 and v.z * side_sign < 0, "Inward ball direction #%d: %s" % [i, v]): return
		for j in range(30):
			await physics_frame
			if not _require(main.match_state == GameManager.MatchState.PLAYING, "Immediate repeated stoppage #%d after %d frames" % [i, j]): return
		if not _require(absf(main.ball.global_position.x) < 30 and absf(main.ball.global_position.z) < 20, "Ball inside pitch #%d" % i): return
	if not _require(variants.size() == 3, "All corner variants used"): return
	print("[PASS] 100 corner restarts: four corners, three variants, inward release and 0.5 s of uninterrupted active play.")
	# A genuine subsequent corner is still allowed.
	main.goal_reset_cooldown = 0.0
	main.ball.reset_ball(Vector3(30.6, 0.35, 12))
	main.ball.last_touch_team = "Away"
	await physics_frame
	await physics_frame
	if not _require(main.match_state == GameManager.MatchState.CORNER, "Legitimate subsequent corner"): return
	print("[PASS] Genuine subsequent corner remains legal.")
	quit(0)
