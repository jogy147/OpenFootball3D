extends SceneTree
## Version 1.7: goalkeeper, shooting AI, goal line rules, crowd, walk-out, settings, career guard.
## godot --headless --fixed-fps 60 --path . -s res://tests/verify_match_v17.gd
var passed := 0
var failed := 0
var game: GameManager


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		printerr("[FAIL] ", label)


func _init() -> void:
	call_deferred("run")


func new_play() -> void:
	if game._is_goal_presentation():
		game._finish_goal_presentation()
	game.reset_positions("Home")
	game._transition_to_state(GameManager.MatchState.PLAYING)
	game.goal_reset_cooldown = 0.0


func run() -> void:
	seed(17)
	var had_settings := FileAccess.file_exists(CareerMenuUI.SETTINGS_PATH)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.career_menu.visible = false
	game.half_time_break_enabled = false # Half-time has its own test (1.8)
	game.events.fouls_enabled = false

	await test_walk_out()
	await test_goalkeeper()
	await test_goal_line()
	await test_crowd()
	await test_atmosphere()
	await test_autonomous_match()
	await test_career_guard()
	if had_settings:
		print("[SKIP] Settings test: would overwrite the saved settings of this user")
	else:
		await test_settings()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_walk_out() -> void:
	game._on_start_friendly_match(0, 1)
	check(game.match_state == GameManager.MatchState.PRE_MATCH, "Match starts with the walk-out")
	check(game.audio.is_music_playing(), "Walk-out music plays")
	while game.intro.elapsed < game.intro.arrival + 0.5:
		await physics_frame
	var in_row := true
	for p in game.home_players + game.away_players:
		in_row = in_row and absf(p.global_position.z - MatchIntro.ROW_Z) < 0.05
	check(in_row, "All 22 players stand in one row")
	var ticks := 0
	while game.match_state == GameManager.MatchState.PRE_MATCH and ticks < 1200:
		await physics_frame
		ticks += 1
	check(game.match_state == GameManager.MatchState.PLAYING and game.ball.visible and game.away_players[3].is_physics_processing(), "Kick-off follows and the players are active again")
	game._on_start_friendly_match(0, 1)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	game._input(key)
	check(game.match_state == GameManager.MatchState.PLAYING, "Space skips the walk-out")
	game.audio.set_music_enabled(false)
	game._on_start_friendly_match(0, 1)
	await create_timer(0.4).timeout
	check(not game.audio.is_music_playing(), "Music switched off stays off")
	game.audio.set_music_enabled(true)
	game._finish_pre_match()
	game.pre_match_enabled = false


func test_goalkeeper() -> void:
	game.goal_presentation_enabled = false
	var keeper := game.keeper_of("Away")
	var shooter := game.home_players[9]
	var goals := 0
	var shots := 0
	for z in [-7.0, -3.5, 0.0, 3.5, 7.0]:
		for distance in [9.0, 12.0, 15.0]:
			for repeat in range(4):
				new_play()
				for p in game.home_players + game.away_players:
					p.ai_enabled = p == keeper
					if p != keeper:
						p.global_position = Vector3(-20.0, 0.02, p.home_position.z)
				shooter.set_human_controlled(false)
				shooter.global_position = Vector3(30.0 - distance, 0.02, z)
				game.ball.reset_ball(shooter.global_position + Vector3(0.7, 0.25, 0.0))
				game.ball.take_control(shooter)
				for i in range(70): # let the keeper find his position
					await physics_frame
				var before := game.score_home
				shooter.facing_direction = Vector3.RIGHT
				if not is_instance_valid(game.ball.controlled_by):
					game.ball.take_control(shooter)
				if not shooter.ai_shoot(Vector3(29.2, 0.0, 0.0), 5.0):
					continue
				shots += 1
				for i in range(110):
					await physics_frame
					if game.match_state != GameManager.MatchState.PLAYING:
						break
				goals += game.score_home - before
	print("       %d goals from %d free shots" % [goals, shots])
	check(shots >= 50 and goals > shots * 0.2 and goals < shots * 0.75, "Goalkeeper is neither useless nor unbeatable")
	for p in game.home_players + game.away_players:
		p.ai_enabled = true


func test_goal_line() -> void:
	var cases := [
		["Ball over the bar is a goal kick, not a goal", Vector3(27.0, 2.9, 0.0), Vector3(6.0, 3.0, 0.0), 0, GameManager.MatchState.GOAL_KICK],
		["Ball on the line is not a goal", Vector3(29.95, 0.22, 0.0), Vector3.ZERO, 0, GameManager.MatchState.PLAYING],
		["Ball behind the line is a goal", Vector3(29.0, 0.4, 1.0), Vector3(12.0, 1.0, 0.0), 1, GameManager.MatchState.GOAL_CELEBRATION]]
	for case: Array in cases:
		new_play()
		for p in game.home_players + game.away_players:
			p.ai_enabled = false
			p.global_position = Vector3(-15.0, 0.02, p.home_position.z)
		var before := game.score_home
		game.ball.reset_ball(case[1])
		game.ball.linear_velocity = case[2]
		var ticks := 0
		while ticks < 90 and game.match_state == GameManager.MatchState.PLAYING:
			await physics_frame
			ticks += 1
		check(game.score_home - before == case[3] and game.match_state == case[4], case[0])
	for p in game.home_players + game.away_players:
		p.ai_enabled = true


func test_crowd() -> void:
	new_play()
	for size in ["small", "medium", "large"]:
		game.pitch.apply_art("low", size)
		check(game.pitch.crowd.fan_count > 800 and game.pitch.crowd.fan_count < 12000, "Fans on the stands: %s stadium (%d)" % [size, game.pitch.crowd.fan_count])
	game._on_asset_quality_changed("low", "medium")
	game.pitch.crowd.celebrate(true, 1.0, 1.0)
	await create_timer(0.8).timeout
	check(game.pitch.crowd._cheer["home"] > 0.9 and game.pitch.crowd._cheer["away"] == 0.0, "Only the scoring side cheers")
	await create_timer(4.0).timeout
	check(game.pitch.crowd._cheer["home"] == 0.0, "Fans sit down again")


func test_atmosphere() -> void:
	new_play()
	for p in game.home_players + game.away_players:
		p.ai_enabled = false
		p.global_position = Vector3(-15.0, 0.02, p.home_position.z)
	game.ball.reset_ball(Vector3(0.0, 0.3, 0.0))
	await create_timer(4.0).timeout
	var calm := game.audio._murmur.volume_db
	check(game.audio.is_murmur_playing(), "Fans are audible during play")
	game.ball.reset_ball(Vector3(27.0, 0.3, 0.0))
	await create_timer(1.2).timeout
	check(game.audio._murmur.volume_db > calm + 5.0, "Fans get louder when the ball is close to the goal")
	for sound in ["standard_fanfare", "standard_jubel", "standard_kulisse", "standard_raunen", "standard_pfiff"]:
		var stream := MatchAudio.find_sound(sound)
		var gain := MatchAudio.gain_for(stream, -18.0)
		check(stream != null and gain > -15.0 and gain < 15.0, "Sound is levelled: %s (%.1f dB)" % [sound, gain])
	game.career_menu.visible = true
	await create_timer(1.6).timeout
	check(not game.audio.is_murmur_playing(), "Silence in the menu")
	game.career_menu.visible = false
	for p in game.home_players + game.away_players:
		p.ai_enabled = true


func test_autonomous_match() -> void:
	game.pre_match_enabled = false
	game._on_start_friendly_match(3, 4)
	game.active_player.set_human_controlled(false)
	var lost_ball := 0
	var injuries := 0
	var stuck := false
	for i in range(60 * 600):
		await physics_frame
		if game.match_state == GameManager.MatchState.FULL_TIME:
			break
		if game.active_player.is_human_controlled:
			game.active_player.set_human_controlled(false)
		if game.career_menu.visible: # An injury calls the coach
			injuries += 1
			game.career_menu._on_coach_substitute()
			game.career_menu.visible = false
		var out := absf(game.ball.global_position.x) > 30.6 or absf(game.ball.global_position.z) > 20.6
		lost_ball = lost_ball + 1 if out and game.match_state == GameManager.MatchState.PLAYING else 0
		stuck = stuck or lost_ball > 240
	var home: Dictionary = game.match_stats["Home"]
	var away: Dictionary = game.match_stats["Away"]
	print("       state %d, minute %.1f, stuck %s, injuries %d" % [game.match_state, game.match_minute, stuck, injuries])
	print("       %d:%d, shots %d:%d, saves %d:%d" % [game.score_home, game.score_away, home.shots, away.shots, home.saves, away.saves])
	check(game.match_state == GameManager.MatchState.FULL_TIME and not stuck, "Full match runs to the final whistle without a lost ball")
	check(home.shots + away.shots >= 6, "Both teams create chances")
	check(game.goal_panel.visible, "Full-time panel shows the result")


func test_career_guard() -> void:
	game.career = CareerManager.new()
	game.career.current_matchday = 1
	game._on_start_career_match()
	game._on_quick_sim_career_match()
	check(game.career.current_matchday == 2 and game.match_state == GameManager.MatchState.FULL_TIME, "Simulating ends the open match")
	for i in range(30):
		await physics_frame
	check(game.career.current_matchday == 2, "The aborted match is not booked a second time")
	var team := game.career.get_user_club()
	team.swap_lineup_players(0, 9)
	game._on_start_career_match()
	var keepers := game.home_players.filter(func(p: Player) -> bool: return p.role == "GK")
	check(keepers.size() == 1 and keepers[0] == game.home_players[0], "Exactly one goalkeeper after a lineup swap")


func test_settings() -> void:
	var menu := game.career_menu
	menu.setting_controls["music"].button_pressed = false
	menu.setting_controls["duration"].select(2)
	menu.setting_controls["duration"].item_selected.emit(2)
	await process_frame
	var second := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(second)
	await process_frame
	check(not second.audio.music_enabled and is_equal_approx(second.match_speed_minutes_per_sec, 90.0 / 600.0), "Music switch and match length survive a restart")
	DirAccess.remove_absolute(CareerMenuUI.SETTINGS_PATH)
	second.queue_free()
