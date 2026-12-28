extends SceneTree
## 2.2: the keeper can be played, every club has a stadium of its own, music in the menu.
var passed := 0
var failed := 0
var game: GameManager
const S := GameManager.MatchState


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		printerr("[FAIL] ", label)


func _init() -> void:
	call_deferred("run")


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func run() -> void:
	seed(22)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	await test_keeper()
	await test_goal_kick()
	await test_stadiums()
	await test_menu_music()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func hold(code: Key, frames: int) -> void:
	key(code, true)
	await wait(2)
	await wait(frames)
	key(code, false)
	await wait(3)


func fresh() -> Player:
	game.career_menu.preparation.weather_select.select(1)
	game._on_start_friendly_match(0, 1)
	game.career_menu.visible = false
	game.events.fouls_enabled = false
	for p in game.away_players:
		p.ai_enabled = false
		p.global_position = Vector3(27.0, 0.02, -18.0 + p.shirt_number)
	await wait(3)
	var keeper := game.keeper_of("Home")
	keeper.global_position = Vector3(-26.0, 0.02, 0.0)
	game.ball.reset_ball(keeper.global_position + Vector3(0.4, 1.05, 0.0))
	await wait(1)
	keeper.catch_ball()
	await wait(20)
	return keeper


func landing() -> float:
	var start := game.ball.global_position
	var guard := 0
	while guard < 260 and (game.ball.global_position.y > 0.45 or guard < 12):
		guard += 1
		await physics_frame
		if game.ball.controlled_by != null:
			break
	return Vector2(game.ball.global_position.x - start.x, game.ball.global_position.z - start.z).length()


func test_keeper() -> void:
	var keeper := await fresh()
	check(game.active_player == keeper and keeper.is_human_controlled, "Keeper with the ball is the controlled player at once")
	check(keeper.gk_holding and game.keeper_label.visible and game.aim_line.visible, "Help and landing spot are shown")
	game.switch_to_closest_home_player(true)
	check(game.active_player == keeper, "No switching while he holds the ball")
	keeper.simulated_input_dir = Vector2(1.0, 0.0)
	await wait(240)
	keeper.simulated_input_dir = Vector2.ZERO
	check(keeper.in_own_box() and keeper.gk_holding, "He walks with the ball but stays in his box")
	var reach := {}
	for entry in [["short throw", KEY_E, 20], ["long throw", KEY_E, 80], ["short punt", KEY_R, 20], ["long punt", KEY_R, 80], ["dropkick", KEY_X, 50]]:
		keeper = await fresh()
		for p in game.home_players:
			if p != keeper:
				p.ai_enabled = false
				p.global_position = Vector3(-10.0 + p.shirt_number, 0.02, 17.5)
		key(entry[1], true)
		await wait(entry[2])
		check(entry[2] < 40 or game.power_bar.visible, "Power is shown: %s" % entry[0])
		key(entry[1], false)
		await wait(2)
		var highest := 0.0
		check(not keeper.gk_holding and game.active_player != keeper, "Ball is gone, control goes to a team-mate: %s" % entry[0])
		reach[entry[0]] = await landing()
	check(reach["long throw"] > reach["short throw"] + 5.0 and reach["long punt"] > reach["short punt"] + 8.0 and reach["long punt"] > reach["long throw"] + 12.0, "Holding goes further, the foot further than the hand: %s" % str(reach))
	keeper = await fresh()
	key(KEY_F, true)
	await wait(2)
	key(KEY_F, false)
	await wait(25)
	check(not keeper.gk_holding and game.active_player == keeper and game.ball.controlled_by == keeper, "Ball put down, he plays on with his feet")
	keeper = await fresh()
	await wait(int(GameManager.KEEPER_SECONDS * 60.0) + 10)
	check(not keeper.gk_holding, "After eight seconds he has to release it")
	# Loose ball in the box and back-pass
	for from_mate in [false, true]:
		keeper = await fresh()
		keeper.gk_holding = false
		game.ball.release_control(0.0)
		game.set_active_human_player(game.home_players[8])
		game.ball.reset_ball(keeper.global_position + Vector3(0.8, 0.25, 0.0))
		game.ball.last_touch_team = "Home" if from_mate else "Away"
		game.ball.pickup_lock = 0.0
		game.ball.restart_touch_lock = 0.0
		var guard := 0
		while game.ball.controlled_by != keeper and guard < 200:
			guard += 1
			await physics_frame
		await wait(3)
		check(keeper.gk_holding != from_mate and game.active_player == keeper, "Back-pass stays at the feet" if from_mate else "Loose ball is picked up")


func test_goal_kick() -> void:
	var keeper := await fresh()
	keeper.gk_holding = false
	game.ball.release_control(0.0)
	game._setup_set_piece(S.GOAL_KICK, "Home", Vector3(-24.8, 0.35, 0.0))
	game.events.prepare_goal_kick("Home")
	await wait(60)
	check(game.match_state == S.GOAL_KICK and game.active_player == keeper and game.keeper_label.visible, "Goal kick waits for the player")
	await hold(KEY_R, 60)
	check(game.match_state == S.PLAYING and await landing() > 25.0, "Long goal kick")
	game._setup_set_piece(S.GOAL_KICK, "Away", Vector3(24.8, 0.35, 0.0))
	game.events.prepare_goal_kick("Away")
	var waited := 0
	while game.match_state != S.PLAYING and waited < 480: # Everybody has to leave the box first
		waited += 1
		await physics_frame
	print("  goal kick of the computer after %.1f s" % (waited / 60.0))
	check(game.match_state == S.PLAYING, "The computer takes its goal kick itself")


func test_stadiums() -> void:
	var shapes := {}
	var tunnel_free := true
	for i in game.career.clubs.size():
		game._on_start_friendly_match(i, (i + 3) % 46)
		game.career_menu.visible = false
		await wait(2)
		check(game.pitch.art_size == "city:" + game.career.clubs[i].team_id and game.pitch.crowd.fan_count > (1200 if i < 16 or i > 31 else 500), "%s: %d fans" % [game.pitch.art_size, game.pitch.crowd.fan_count])
		var building := game.pitch.art_stadium.get_node("Building") as MeshInstance3D
		if i < 16:
			shapes["%d %s" % [building.mesh.get_faces().size(), building.mesh.get_aabb().size.snapped(Vector3.ONE)]] = true
		# Nothing may stand on the pitch or in the players' way out of the tunnel.
		for name in ["Building", "SouthTop"]:
			var part := game.pitch.art_stadium.get_node(name) as MeshInstance3D
			for v: Vector3 in part.mesh.get_faces():
				if absf(v.x) < 34.9 and absf(v.z) < 24.9 and v.y > 0.1 and v.y < 9.0:
					tunnel_free = false
					printerr("in the way: ", game.pitch.art_size, " ", v)
					break
	check(shapes.size() == 16, "All 16 stadiums have a different shape")
	check(tunnel_free, "No part of any stadium stands on the pitch")
	game.camera.global_position = Vector3(0, 16, 24)
	game.pitch.hide_roof_for(game.camera)
	check(not game.pitch.art_stadium.get_node("SouthTop").visible, "The south roof is out of the camera's way")
	game.camera.global_position = Vector3(90, 60, 120)
	game.pitch.hide_roof_for(game.camera)
	check(game.pitch.art_stadium.get_node("SouthTop").visible, "and back for the flight")


func test_menu_music() -> void:
	game.career_menu.visible = true
	for i in 120:
		await process_frame
	check(game.audio.is_menu_music_playing() and not game.audio._menu.stream_paused, "Music plays in the menu")
	game.career_menu.visible = false
	for i in 120:
		await process_frame
	check(game.audio._menu.stream_paused, "and pauses during the match")
	game.audio.set_music_enabled(false)
	game.career_menu.visible = true
	for i in 60:
		await process_frame
	check(game.audio._menu.stream_paused, "The music switch in the settings counts here too")
