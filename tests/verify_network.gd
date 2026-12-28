extends SceneTree
## Two real processes on one computer. Start with tests/verify_network.sh
var passed := 0
var failed := 0
var game: GameManager
var role := ""
var online := false # Through the relay server instead of directly
const S := GameManager.MatchState


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] %s: %s" % [role, label])
	else:
		failed += 1
		printerr("[FAIL] %s: %s" % [role, label])


func _init() -> void:
	call_deferred("run")


func wait_until(condition: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await physics_frame
	return condition.call()


func pause(seconds: float) -> void:
	await wait_until(func() -> bool: return false, seconds)


func run() -> void:
	role = OS.get_cmdline_user_args()[0]
	online = OS.get_cmdline_user_args().size() > 1
	seed(5)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	if role == "host":
		await run_host()
	else:
		await run_guest()
	print("%s results: %d passed, %d failed" % [role, passed, failed])
	quit(1 if failed > 0 else 0)


func run_host() -> void:
	if online:
		game.net.relay_server = "127.0.0.1"
		check(game.net.host_online(), "Match opened")
		check(await wait_until(func() -> bool: return not game.net.is_connecting(), 5.0) and game.net.room_code.length() == 6, "Relay gives a code")
		var file := FileAccess.open(OS.get_cmdline_user_args()[1], FileAccess.WRITE)
		file.store_string(NetGame.show_code(game.net.room_code).to_lower())
		file.close()
	else:
		check(game.net.host_game(), "Match opened")
	check(await wait_until(func() -> bool: return game.net.guest_id != 0, 20.0), "Guest arrived")
	await wait_until(func() -> bool: return game.net.other_team != null, 5.0)
	check(game.net.other_team != null and game.net.other_team.team_id == "hamburg_nord", "Guest brings his own team")
	game.career_menu.preparation.weather_select.select(2) # Rain
	game._on_start_network_match(0, -1)
	check(game.weather.kind == 1, "Host chooses the weather")
	game.events.fouls_enabled = false
	check(game.net.hosting_match() and game.away_active != null, "Guest has a player")
	for p in game.home_players + game.away_players:
		p.ai_enabled = false
	var mine := game.away_active
	mine.global_position = Vector3(0.0, 0.02, 8.0)
	game.ball.reset_ball(Vector3(12.0, 0.3, -12.0))
	check(await wait_until(func() -> bool: return mine.global_position.x < -4.0, 8.0), "Guest runs with his player")
	check(await wait_until(func() -> bool: return game.net.guest_direction == Vector2.ZERO, 5.0), "Guest stops")
	mine = game.away_active
	mine.velocity = Vector3.ZERO
	mine.global_position = Vector3(-14.0, 0.02, 0.0)
	game.ball.reset_ball(Vector3(-14.6, 0.3, 0.0))
	check(await wait_until(func() -> bool: return Vector3(game.ball.linear_velocity).length() > 10.0, 8.0), "Guest shoots")
	check(await wait_until(func() -> bool: return game.is_paused(), 30.0), "Guest opens the coach menu and the match rests")
	check(await wait_until(func() -> bool: return not game.events._waiting_changes.is_empty() or game.events.substitutions_left.Away == 4, 8.0), "Guest's change is noted")
	game.events.run_substitutions() # As at the next stop of play
	check(await wait_until(func() -> bool: return game.events.substitutions_left.Away == 4, 8.0), "Guest substitutes")
	check(await wait_until(func() -> bool: return game.events.formation.Away == "4-4-2", 8.0), "Guest changes formation")
	check(await wait_until(func() -> bool: return not game.is_paused(), 8.0), "Match goes on")
	if game.match_state != S.PLAYING:
		await wait_until(func() -> bool: return game.match_state == S.PLAYING, 20.0)
	for p in game.home_players + game.away_players:
		p.ai_enabled = false
	game.events.commit_foul(game.home_players[4], game.away_players[6], false, "yellow")
	game.events._foul.hurt = false
	check(await wait_until(func() -> bool: return game.match_state == S.FREE_KICK and game.events.awaiting_kick, 12.0), "Host waits for the guest's free kick")
	check(await wait_until(func() -> bool: return game.match_state == S.PLAYING, 12.0), "Guest takes the free kick")
	game.ball.last_touch_team = "Home"
	game.ball.reset_ball(Vector3(2.0, 0.3, 20.7))
	check(await wait_until(func() -> bool: return game.match_state == S.THROW_IN and game.events.awaiting_kick, 6.0), "Host waits for the guest's throw-in")
	check(await wait_until(func() -> bool: return game.match_state == S.PLAYING and game.set_piece_timer > 1.0, 9.0), "Guest throws")
	await pause(1.5)
	if game.match_state != S.PLAYING:
		await wait_until(func() -> bool: return game.match_state == S.PLAYING, 20.0)
	game.events._setup_penalty("Away")
	check(await wait_until(func() -> bool: return game.match_state == S.PLAYING, 12.0) and game.events.penalty_aim.x > 0.6, "Guest aims and takes his penalty (%s)" % game.events.penalty_aim)
	await pause(1.5)
	await wait_until(func() -> bool: return game.match_state == S.PLAYING, 20.0)
	game.events._setup_penalty("Home")
	var guest_keeper := game.away_active
	check(guest_keeper.role == "GK" and guest_keeper.penalty_human, "The guest stands in goal against my penalty")
	game.events.take_kick("shoot", 0.66)
	check(game.match_state == S.PENALTY, "I have to wait for the whistle")
	check(await wait_until(func() -> bool: return guest_keeper.dive_called, 10.0) and game.events.penalty_dance > 0.4 and guest_keeper.dive_call != 0.0, "The guest danced (%.1f m) and chose a corner" % game.events.penalty_dance)
	game.events.take_kick("shoot", 0.66)
	await pause(3.0)
	await wait_until(func() -> bool: return game.match_state == S.PLAYING, 20.0)
	await pause(4.0) # The commentator finishes his sentence
	var hurt := game.away_players[7]
	game.events.injure(hurt)
	check(game.is_paused() and hurt.injured, "An injury in the guest's team waits for his decision")
	check(await wait_until(func() -> bool: return not hurt.injured and not game.is_paused(), 12.0), "Guest replaced the injured player")
	for i in range(3):
		if game.match_state != S.PLAYING:
			await wait_until(func() -> bool: return game.match_state == S.PLAYING, 20.0)
	game.score_home = 3
	game.current_half = 1
	game.match_minute = 44.99
	await wait_until(func() -> bool: return game.match_state == S.HALF_TIME, 12.0)
	check(await wait_until(func() -> bool: return game.career_menu.visible, 25.0), "Half-time menu opens")
	await pause(1.0)
	game.career_menu.visible = false
	await pause(1.0)
	check(game.match_state == S.HALF_TIME, "Second half waits for the guest")
	check(await wait_until(func() -> bool: return game.match_state == S.PLAYING and game.sides_swapped, 15.0), "Second half starts when both are ready")
	check(await wait_until(func() -> bool: return game.net.guest_id == 0, 20.0), "Guest leaves")
	await pause(0.5)
	check(game.away_active == null and not game.is_paused(), "Computer takes over")
	game.net.leave("")


func run_guest() -> void:
	await pause(1.0)
	game.career_menu.preparation.open(game.career, "network")
	game.career_menu.preparation.club_select.select(2)
	game.career_menu.preparation._on_club_changed()
	if online:
		game.net.relay_server = "localhost"
		check(NetGame.read_code("192.168.1.2") == "" and NetGame.read_code("k7m-4px") == "K7M4PX", "Codes and addresses are told apart")
		game.net.join_online("ZZZZZZ")
		check(await wait_until(func() -> bool: return "kein offenes" in game.career_menu.network_status.text, 5.0), "Wrong code is explained")
		await wait_until(func() -> bool: return FileAccess.file_exists(OS.get_cmdline_user_args()[1]), 10.0)
		await pause(0.3)
		game.career_menu.network_address.text = FileAccess.get_file_as_string(OS.get_cmdline_user_args()[1])
		game.career_menu._join()
		check(game.net.is_connecting(), "Joining with the code")
	else:
		check(game.net.join_game("127.0.0.1"), "Joining")
	check(await wait_until(func() -> bool: return game.net.guest_match(), 20.0), "Match starts here too")
	check(await wait_until(func() -> bool: return game.active_player != null and game.active_player.team_side == "Away", 5.0), "Own player is on the away team")
	await pause(0.6)
	var start := game.active_player.global_position
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.physical_keycode = KEY_A
	key.pressed = true
	Input.parse_input_event(key)
	check(await wait_until(func() -> bool: return game.active_player.global_position.x < start.x - 4.0, 8.0), "Own player moves on the guest's screen")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await wait_until(func() -> bool: return game.ball.global_position.x < -13.0, 5.0)
	await pause(0.3)
	game._human_action("shoot")
	await pause(2.5)
	await wait_until(func() -> bool: return game.match_state == S.PLAYING, 25.0) # He may have scored
	await pause(0.3)
	game.open_coach_menu("Trainer")
	await pause(0.5)
	var leaving := game.away_players[8]
	var name_before := leaving.player_data.player_name
	game.career_menu._refresh_coach()
	game.career_menu.coach_pitch_list.select(8)
	game.career_menu.coach_bench_list.select(3)
	game.career_menu._on_coach_substitute()
	check(await wait_until(func() -> bool: return leaving.player_data.player_name != name_before, 5.0), "Substitution shows up on the guest's screen")
	check(game.events.substitutions_left.Away == 4, "Four changes left")
	game.net.send_coach("formation", 1, 0)
	await pause(0.5)
	game.career_menu.visible = false
	check(await wait_until(func() -> bool: return game.match_state == S.FREE_KICK and game.events.awaiting_kick, 30.0), "Guest sees his free kick")
	check(game.goal_panel.visible, "Banner is shown")
	await pause(0.5)
	game._human_action("shoot")
	check(await wait_until(func() -> bool: return game.match_state == S.THROW_IN and game.events.awaiting_kick, 20.0), "Guest sees his throw-in")
	await pause(0.4)
	check("EINWURF" in game.keeper_label.text and game.keeper_label.visible and game.aim_line.visible, "with help and landing spot")
	game._human_action("pass")
	check(await wait_until(func() -> bool: return game.match_state == S.PENALTY and game.events.awaiting_kick, 25.0), "Guest sees his penalty")
	await pause(0.2)
	check(game.penalty_mark.visible and game.camera.goal_view != 0.0, "from behind the taker, with a target")
	key = key.duplicate()
	key.keycode = KEY_D
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	await pause(0.4)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	check(await wait_until(func() -> bool: return "FREI" in game.goal_banner.text, 8.0), "Guest hears the whistle")
	game._human_action("shoot", 0.66)
	await pause(1.0)
	check(await wait_until(func() -> bool: return game.match_state == S.PENALTY and game.on_the_line(), 30.0), "Guest is the keeper")
	key = key.duplicate()
	key.pressed = true
	Input.parse_input_event(key)
	check(await wait_until(func() -> bool: return "FREI" in game.goal_banner.text, 8.0), "Whistle again")
	await pause(0.2)
	game._press_action("shoot", KEY_R)
	await pause(0.3)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	check(await wait_until(func() -> bool: return game.career_menu.visible, 35.0), "Injury calls the guest")
	await pause(0.3)
	game.career_menu._on_coach_substitute()
	await pause(0.5)
	game.career_menu.visible = false
	check(await wait_until(func() -> bool: return game.match_state == S.HALF_TIME, 25.0), "Guest sees half-time")
	check(game.score_home == 3, "Score is the same")
	check(game.weather.kind == 1, "Same weather for the guest")
	check(await wait_until(func() -> bool: return game.stats_summary().get("rows", []).size() >= 10, 5.0), "Guest receives the statistics")
	check(game.commentary._last.has("halbzeit"), "Guest hears the commentator (%s)" % ", ".join(game.commentary._last.keys()))
	check(await wait_until(func() -> bool: return game.career_menu.visible and game.career_menu.current_tab == CareerMenuUI.ScreenTab.COACH, 25.0), "Guest gets his own half-time menu")
	await pause(3.5)
	game.career_menu.visible = false
	check(await wait_until(func() -> bool: return game.match_state == S.PLAYING and game.sides_swapped, 10.0), "Second half with changed ends")
	await pause(1.0)
	game.net.leave("")
	await pause(0.3)
	check(game.career_menu.visible and game.career_menu.current_tab == CareerMenuUI.ScreenTab.NETWORK, "Back in the network menu")
	game.career_menu.visible = false
	game._on_start_friendly_match(2, 3)
	await pause(0.2)
	game._human_action("pass")
	game.ball.linear_velocity = Vector3(6.0, 0.0, 0.0)
	var rest := game.ball.global_position
	var walkers := game.home_players.map(func(p: Player) -> Vector3: return p.global_position)
	await pause(1.5)
	var moved := 0
	for i in range(11):
		moved += 1 if game.home_players[i].global_position.distance_to(walkers[i]) > 0.3 else 0
	check(game.ball.global_position.distance_to(rest) > 1.0 and moved > 3 and not game.net.is_online(), "A local match works afterwards")
