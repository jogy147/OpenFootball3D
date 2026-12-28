extends SceneTree
## 2.4.3: winning the ball, the man on the ball is played, own keeper at penalties, menus by controller, window sizes.

const S := GameManager.MatchState
var game: GameManager
var passed := 0
var failed := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	passed += 1 if ok else 0
	failed += 0 if ok else 1
	print("[%s] %s" % ["PASS" if ok else "FAIL", text])


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func pad(index: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = down
	root.push_input(event)


func tap(index: JoyButton) -> void:
	pad(index, true)
	pad(index, false)


func fresh() -> void:
	game.pre_match_enabled = false
	game._on_start_friendly_match(0, 1)
	game.career_menu.visible = false
	game.commentary.silence()
	game.match_speed_minutes_per_sec = 0.0
	await wait(3)
	game._transition_to_state(S.PLAYING)


func quiet() -> void:
	for p in game.home_players + game.away_players:
		p.ai_enabled = false
		p.global_position = Vector3(-26.0, 0.02, -18.0 + p.shirt_number * 0.8 + (12.0 if p.team_side == "Away" else 0.0))


func _run() -> void:
	seed(243)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await wait(5)
	game.events.fouls_enabled = false
	await test_tackle()
	await test_holder()
	await test_keeper()
	await test_offside_still()
	await test_menu()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


# The opponent dribbles towards the human or away from him; one press of the button from "gap" metres.
func duel(gap: float, run: Vector2, from: Vector3) -> bool:
	await fresh()
	quiet()
	var me := game.active_player
	var foe := game.away_players[8]
	foe.global_position = Vector3(0.0, 0.02, 0.0)
	foe.facing_direction = Vector3(run.x, 0.0, run.y).normalized()
	foe.rotation.y = atan2(-foe.facing_direction.x, -foe.facing_direction.z)
	game.ball.reset_ball(foe.facing_direction * 0.8 + Vector3(0.0, 0.22, 0.0))
	game.ball.take_control(foe)
	foe.simulated_input_dir = run
	await wait(45)
	var at := game.ball.global_position + from * gap
	me.global_position = Vector3(at.x, 0.02, at.z)
	me.facing_direction = -from
	me.rotation.y = atan2(from.x, from.z)
	me.tackle_cooldown = 0.0
	game._play_action(me, "tackle", 0.0)
	for i in 30:
		await physics_frame
		if game.ball.controlled_by == me:
			foe.simulated_input_dir = Vector2.ZERO
			return true
	foe.simulated_input_dir = Vector2.ZERO
	return false


func test_tackle() -> void:
	for gap in [0.8, 1.5, 2.2]:
		check(await duel(gap, Vector2(-0.8, 0.0), Vector3.LEFT), "From the front, %.1f m to the ball" % gap)
		check(await duel(gap, Vector2(-0.8, 0.0), Vector3(0.0, 0.0, 1.0)), "From the side, %.1f m" % gap)
	check(not await duel(3.9, Vector2(0.8, 0.0), Vector3.LEFT), "Not from far behind")
	await fresh()
	quiet()
	game._play_action(game.active_player, "tackle", 0.0)
	await wait(60)
	check(game.active_player.tackle_cooldown <= 0.0, "A miss costs less than a second")
	game.start_training("einfuehrung")
	await wait(3)
	game.training.tutorial.step = 6
	game.training.next()
	await wait(5)
	var me := game.active_player
	key(KEY_D, true)
	for i in 240:
		await physics_frame
		if me.global_position.distance_to(game.ball.global_position) < 2.3:
			break
	key(KEY_D, false)
	game._human_action("tackle")
	await wait(30)
	check(game.training.tutorial.step == 7, "The lesson in the introduction works with an early press")


func test_holder() -> void:
	await fresh()
	quiet()
	var mate := game.home_players[4]
	mate.ai_enabled = true
	var me := game.active_player
	mate.global_position = Vector3(5.0, 0.02, 5.0)
	game.ball.reset_ball(Vector3(5.3, 0.25, 5.0))
	await wait(40)
	check(game.ball.controlled_by == mate and game.active_player == mate and mate.is_human_controlled and not me.is_human_controlled, "A team-mate wins the ball: he is played at once")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(game.active_player == mate, "No switching away from the ball")
	# A whole stretch of play: the holder is never an unplayed team-mate
	await fresh()
	var wrong := 0
	var seen := {}
	for i in 3600:
		await physics_frame
		var holder := game.ball.controlled_by as Player
		if game.match_state == S.PLAYING and holder != null and holder.team_side == "Home":
			seen[holder] = true
			if not holder.is_human_controlled:
				wrong += 1
			elif i % 90 == 0:
				holder.perform_human_pass(0.0)
	check(wrong == 0 and seen.size() > 1, "One minute of play: always the man on the ball (%d men, %d wrong)" % [seen.size(), wrong])


func test_keeper() -> void:
	for swapped in [false, true]:
		await fresh()
		if swapped:
			game.swap_sides()
		game.events._setup_penalty("Away")
		await wait(3)
		var keeper := game.keeper_of("Home")
		check(game.active_player == keeper and keeper.is_human_controlled, "Penalty against me: I am the keeper")
		var x := game.camera.unproject_position(keeper.global_position).x
		key(KEY_D, true)
		await wait(25)
		key(KEY_D, false)
		check(game.camera.unproject_position(keeper.global_position).x > x + 2.0, "He dances to the right on the screen")
		check(absf(absf(keeper.global_position.x) - 29.55) < 0.1, "and stays on his line")
		key(KEY_D, true)
		await wait(90)
		key(KEY_D, false)
		check(absf(keeper.global_position.z) < 1.9, "but in front of the goal")
		check(game.match_state == S.PENALTY and not game.events.penalty_open, "Two seconds later nobody has shot yet")
		game._human_action("shoot")
		check(not keeper.dive_called, "Before the whistle he does not jump")
		var open := 0
		while not game.events.penalty_open and open < 300:
			open += 1
			await physics_frame
		check("FREI" in game.goal_banner.text, "Then the whistle releases the ball")
		await wait(20)
		check(game.match_state == S.PENALTY, "The taker still takes his time")
		game._press_action("shoot", KEY_R)
		check(keeper.dive_called and game.charging == "", "Now the button is his jump")
	var right := await saves(1)
	var wrong := await saves(-1)
	var none := await saves(0)
	print("       saved: right corner %.2f, wrong %.2f, standing %.2f" % [right, wrong, none])
	check(right > 0.45 and right < 0.95 and wrong < 0.12 and none < 0.35, "The right corner is worth it")
	# Bait: standing on one side lures him to the other
	var lured := 0
	for i in 40:
		game.events._setup_penalty("Away")
		var side := signf(game.ball.global_position.x)
		game.keeper_of("Home").global_position.z = side * 1.0
		game.events._computer_penalty()
		lured += 1 if game.events.penalty_aim.x < 0.0 else 0
		game._transition_to_state(S.PLAYING)
	check(lured > 26, "He can be lured into a corner (%d of 40)" % lured)
	await fresh()
	game.events._setup_penalty("Away")
	var guard := 0
	while (game.match_state != S.PLAYING or game.active_player.role == "GK") and guard < 2400:
		guard += 1
		await physics_frame
		if game._is_goal_presentation():
			game._finish_goal_presentation()
	check(guard < 2400 and game.active_player.role != "GK" and game.active_player.is_human_controlled, "Afterwards an outfield player again (%d)" % guard)
	# Shoot-out: every second kick in goal
	await fresh()
	game.knockout = true
	game.current_half = 4
	game.match_minute = 119.999
	guard = 0
	var kept := 0
	var last := false
	game.match_speed_minutes_per_sec = 0.25
	while not game.is_match_finished and guard < 40000:
		guard += 1
		await physics_frame
		var mine := game.match_state == S.PENALTY and game.active_player.penalty_human
		if mine and not last:
			kept += 1
		last = mine
		if mine and game.events.penalty_open and not game.active_player.dive_called:
			game._human_action("shoot")
		if game.match_state == S.PENALTY and game.events.awaiting_kick:
			game.events.penalty_aim = Vector2(2.6, 0.6)
			game._human_action("shoot", 0.66)
	check(game.is_match_finished and kept >= 3, "Shoot-out with me in goal %d times: %s" % [kept, game.shootout.score_text()])
	check(not game.keeper_of("Home").penalty_human or not game.shootout.active, "and it ends")


# share of saves when the human goes to the side of the ball (1), the other one (-1) or stays (0)
func saves(guess: int) -> float:
	await fresh()
	var held := 0
	const COUNT := 60
	for i in COUNT:
		for p in game.home_players + game.away_players:
			p.reset_match_state()
			p.velocity = Vector3.ZERO
		game.goal_reset_cooldown = 0.0
		game._transition_to_state(S.PLAYING)
		game.set_active_human_player(game.home_players[9])
		game.events._setup_penalty("Away")
		await wait(3)
		game.events.penalty_open = true
		var before := game.score_away
		var keeper := game.keeper_of("Home")
		var touched := false
		game.events._computer_penalty()
		keeper.dive_called = true
		keeper.dive_call = signf(game.ball.linear_velocity.z) * guess
		for k in 80:
			await physics_frame
			touched = touched or game.ball.last_touch_player == keeper
			if game.score_away > before:
				touched = false
				break
		held += 1 if touched else 0
		if game._is_goal_presentation():
			game._finish_goal_presentation()
	return held / float(COUNT)


# The whistle comes late, the picture shows the moment of the pass.
func test_offside_still() -> void:
	await fresh()
	quiet()
	var passer := game.home_players[6]
	var runner := game.home_players[9]
	passer.global_position = Vector3(2.0, 0.02, 0.0)
	runner.global_position = Vector3(16.0, 0.02, 3.0)
	for i in range(1, 5):
		game.away_players[i].global_position = Vector3(13.0, 0.02, -8.0 + i * 4.0)
	game.ball.reset_ball(Vector3(2.8, 0.25, 0.0))
	game.note_play(passer, true)
	check(runner in game.events.offside_players, "Three metres beyond the last man: offside")
	# Until the ball arrives he comes back and the defenders fall back
	runner.global_position = Vector3(11.0, 0.02, 3.0)
	for i in range(1, 5):
		game.away_players[i].global_position = Vector3(20.0, 0.02, -8.0 + i * 4.0)
	game.ball.reset_ball(Vector3(11.3, 0.25, 3.0))
	check(game.events.check_offside(runner), "Whistle")
	await wait(60)
	check(absf(runner.global_position.x - 16.0) < 0.3 and absf(game.away_players[2].global_position.x - 13.0) < 0.3 and game.offside_mark.visible, "The picture shows where they stood at the pass")
	check("3,0 m" in game.goal_banner.text, "and by how much: %s" % game.goal_banner.text.replace("\n", " / "))
	for i in 400:
		await physics_frame
		if game.match_state == S.FREE_KICK:
			break
	check(game.match_state == S.FREE_KICK and game.set_piece_team == "Away" and absf(game.ball.global_position.x - 11.0) < 0.6, "Then the free kick where he took the ball")
	await fresh()


func owner() -> Control:
	return root.gui_get_focus_owner()


func test_menu() -> void:
	var menu := game.career_menu
	game.start_training("halten")
	await wait(3)
	check(game.match_state == S.PENALTY and game.active_player.penalty_human, "Training: saving penalties")
	var guard := 0
	while game.training.attempts < 3 and guard < 3000:
		guard += 1
		await physics_frame
		if game.events.penalty_open and game.active_player.penalty_human and not game.active_player.dive_called:
			key(KEY_D, true)
			await wait(2)
			game._human_action("tackle")
			key(KEY_D, false)
	check(game.training.attempts == 3, "Three penalties one after the other, %d saved" % game.training.hits)
	game.start_training("zweikampf")
	await wait(3)
	guard = 0
	while game.training.attempts < 2 and guard < 1500:
		guard += 1
		await physics_frame
		var way := game.ball.global_position - game.active_player.global_position
		game.active_player.simulated_input_dir = Vector2(way.x, way.z).normalized()
		if game.match_state == S.PLAYING and game.active_player.global_position.distance_to(game.ball.global_position) < 2.0 and game.ball.controlled_by == game.training._rival:
			game._human_action("tackle")
	check(game.training.hits == 2, "Training: winning the ball (%d of %d)" % [game.training.hits, game.training.attempts])
	await fresh()
	game._set_controller_prompt(true)
	menu.visible = true
	# Everything on every screen can be reached without the mouse
	for tab: int in CareerMenuUI.ScreenTab.values():
		if tab == CareerMenuUI.ScreenTab.PREPARE:
			menu.open_preparation("friendly")
		elif tab == CareerMenuUI.ScreenTab.COACH:
			menu.open_coach("Test", null)
		elif tab == CareerMenuUI.ScreenTab.STATS:
			menu.show_statistics(game.stats_summary(), CareerMenuUI.ScreenTab.MAIN_MENU)
		else:
			menu.show_tab(tab)
		await wait(3)
		var all := menu._controller_controls()
		menu.controller_focus_first()
		var seen := {}
		for i in all.size():
			seen[owner()] = true
			tap(JOY_BUTTON_RIGHT_SHOULDER)
		check(all.size() > 0 and seen.size() == all.size(), "%s: RB reaches all %d" % [CareerMenuUI.ScreenTab.keys()[tab], all.size()])
		# and with the stick alone
		var reach := {all[0]: true}
		var todo: Array[Control] = [all[0]]
		while not todo.is_empty():
			var at: Control = todo.pop_back()
			for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if at is OptionButton and way.x != 0:
					continue
				var others := all.duplicate()
				others.erase(at)
				at.grab_focus()
				if at is ItemList and at.item_count > 0:
					at.select(0 if way.y < 0 else at.item_count - 1)
				if way.x != 0 and menu._controller_neighbour(at.get_global_rect(), others, way) == null:
					continue
				menu.controller_move(way)
				if not reach.has(owner()):
					reach[owner()] = true
					todo.append(owner())
		var missing := all.filter(func(c: Control) -> bool: return not reach.has(c)).map(func(c: Control) -> String: return str(c.name) + " " + (str(c.get("text")) if c is Button else ""))
		check(missing.is_empty(), "%s: the stick alone as well %s" % [CareerMenuUI.ScreenTab.keys()[tab], missing])
	# A substitution from beginning to end
	menu.open_coach("Test", null)
	await wait(3)
	check(owner() == menu.coach_pitch_list, "Coach: the men on the pitch come first")
	for i in 20:
		if menu.coach_pitch_list.get_selected_items()[0] == 5:
			break
		tap(JOY_BUTTON_DPAD_DOWN if menu.coach_pitch_list.get_selected_items()[0] < 5 else JOY_BUTTON_DPAD_UP)
	var out: Player = menu.coach_pitch_list.get_item_metadata(5)
	var name_out := out.player_data
	tap(JOY_BUTTON_A)
	check(owner() == menu.coach_bench_list, "A: on to the bench")
	var into: PlayerData = menu.coach_bench_list.get_item_metadata(menu.coach_bench_list.get_selected_items()[0])
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_A)
	check(game.home_players.any(func(p: Player) -> bool: return p.player_data == into) and not game.home_players.any(func(p: Player) -> bool: return p.player_data == name_out), "A, A: he comes on")
	tap(JOY_BUTTON_B)
	check(not menu.visible, "B: back to the match")
	# Writing the code of a network match
	menu.visible = true
	menu.show_tab(CareerMenuUI.ScreenTab.NETWORK)
	menu.network_address.text = ""
	await wait(2)
	menu._controller_focus(menu.network_address)
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_DPAD_DOWN)
	for i in 10:
		tap(JOY_BUTTON_DPAD_DOWN)
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_DPAD_DOWN)
	check(menu.network_address.text.length() == 2, "Letters by stick: %s" % menu.network_address.text)
	tap(JOY_BUTTON_B)
	check(menu.typing == null and menu.current_tab == CareerMenuUI.ScreenTab.NETWORK, "B only ends the writing")
	tap(JOY_BUTTON_B)
	check(menu.current_tab == CareerMenuUI.ScreenTab.MAIN_MENU, "and then goes back")
	menu.open_preparation("friendly")
	tap(JOY_BUTTON_START)
	check(not menu.visible, "Start in the preparation kicks off")
	menu.visible = true
	menu.focus_frame.hide()
	await wait(2)
	check(menu.focus_frame.visible, "The chosen button has a bright frame")
	menu.visible = false
