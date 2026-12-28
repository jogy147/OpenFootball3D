extends SceneTree
## 2.3: television graphics, throw-ins, two players at one computer, own keys, introduction, scorers, names, chants.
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
	seed(23)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	await test_keys()
	await test_throw_in()
	await test_hud()
	await test_couch_against()
	await test_couch_together()
	await test_restart()
	await test_tutorial()
	test_scorers()
	await test_names()
	await test_chants()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func hold(code: Key, frames: int = 3) -> void:
	key(code, true)
	await wait(2 + frames)
	key(code, false)
	await wait(3)


func pad(button: JoyButton, down: bool, device: int) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = down
	event.pressure = 1.0 if down else 0.0
	Input.parse_input_event(event)


func stick(x: float, y: float, device: int) -> void:
	for axis in 2:
		var event := InputEventJoypadMotion.new()
		event.device = device
		event.axis = [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y][axis]
		event.axis_value = [x, y][axis]
		Input.parse_input_event(event)


func fresh(couch: int = 0) -> void:
	game.career_menu.preparation.weather_select.select(1)
	game.career_menu.couch_mode = couch
	game._on_start_friendly_match(0, 1)
	game.career_menu.visible = false
	game.events.fouls_enabled = false
	await wait(4)


func test_keys() -> void:
	var menu := game.career_menu
	menu.visible = true
	menu.show_tab(CareerMenuUI.ScreenTab.KEYS)
	check(menu.keys == game.keys and menu.keys_panel.visible, "Key screen works on the keys of the match")
	check(menu.keys_cells["0/shoot"].text == "R" and menu.keys_cells["2/shoot"].text == "B", "Shows the defaults")
	menu.keys_cells["0/shoot"].pressed.emit()
	await hold(KEY_G)
	check(game.keys.keys[0].shoot == [KEY_G] and menu.keys_cells["0/shoot"].text == "G", "New key taken over")
	menu.keys_cells["0/pass"].pressed.emit()
	await hold(KEY_G)
	check(game.keys.keys[0].pass == [KEY_G] and game.keys.keys[0].shoot.is_empty(), "One key never does two things")
	menu.keys_cells["2/jump"].pressed.emit()
	pad(JOY_BUTTON_A, true, 0)
	await wait(2)
	pad(JOY_BUTTON_A, false, 0)
	await wait(2)
	check(game.keys.pad.jump == JOY_BUTTON_A and game.keys.pad.pass == JOY_BUTTON_Y, "Controller buttons swap places")
	menu.keys_cells["0/curl"].pressed.emit()
	await hold(KEY_ESCAPE)
	check(menu.visible and game.keys.keys[0].curl == [KEY_X], "Escape only cancels")
	var other := Bindings.new()
	var config := ConfigFile.new()
	config.load(CareerMenuUI.SETTINGS_PATH)
	other.restore(config)
	check(other.keys[0].pass == [KEY_G] and other.pad.jump == JOY_BUTTON_A, "Survives a restart")
	menu.visible = false
	await fresh()
	game.ball.take_control(game.active_player)
	await wait(5)
	await hold(KEY_G)
	check(game.ball.controlled_by == null, "The new key passes in the match")
	check("[G] Pass" in game.keys.fill("{pass} Pass", false) and "[Y] Pass" in game.keys.fill("{pass} Pass", true), "Hints name the new keys")
	menu.keys.reset()
	menu._keys_were_changed()
	check(game.keys.keys[0].pass.has(KEY_E) and game.keys.pad.pass == JOY_BUTTON_A, "Back to the defaults")
	config.load(CareerMenuUI.SETTINGS_PATH)


func throw_in(side: String, z: float) -> void:
	game.ball.last_touch_team = "Away" if side == "Home" else "Home"
	game.ball.reset_ball(Vector3(3.0, 0.23, 20.6 * z))
	var guard := 0
	while game.match_state != S.THROW_IN and guard < 40:
		guard += 1
		await physics_frame
	await wait(3)


func test_throw_in() -> void:
	await fresh()
	await throw_in("Home", 1.0)
	check(game.match_state == S.THROW_IN and game.events.awaiting_kick, "The throw-in waits for the player")
	check(game.active_player == game.set_piece_taker and game.ball.global_position.y > 1.7, "He holds the ball over his head")
	check(game.keeper_label.visible and "EINWURF" in game.keeper_label.text and game.aim_line.visible, "Help and landing spot")
	await wait(120)
	check(game.match_state == S.THROW_IN, "Nothing happens by itself")
	var taker := game.set_piece_taker
	var mate := game.set_piece_receiver
	await hold(KEY_E)
	check(game.match_state == S.PLAYING and game.active_player != taker, "A tap throws to a team-mate who takes over")
	var got := false
	for i in 150:
		await physics_frame
		if game.ball.controlled_by != null:
			got = (game.ball.controlled_by as Player).team_side == "Home"
			break
	check(got, "The throw arrives (%s), got by %s, ball %s" % [mate.player_data.player_name, game.ball.controlled_by, game.ball.global_position])
	var reach := []
	for frames in [14, 75]:
		await fresh()
		await throw_in("Home", -1.0)
		for p in game.home_players + game.away_players:
			if p != game.set_piece_taker:
				p.set_physics_process(false)
				p.global_position = Vector3(-25.0, 0.02, -15.0 + p.shirt_number)
		game.set_piece_receiver = null
		key(KEY_S, true)
		await hold(KEY_R, frames)
		key(KEY_S, false)
		var guard := 0
		while game.ball.global_position.y > 0.4 and guard < 200:
			guard += 1
			await physics_frame
		reach.append(game.ball.global_position.z + 20.0)
	check(reach[1] > reach[0] + 4.0 and reach[1] < 21.0, "Holding throws further: %s" % str(reach))
	await fresh()
	await throw_in("Home", 1.0)
	await wait(640)
	check(game.match_state != S.THROW_IN, "After ten seconds it is taken anyway")
	await fresh()
	await throw_in("Away", 1.0)
	check(not game.events.awaiting_kick, "The computer throws by itself")
	await wait(60)
	check(game.match_state == S.PLAYING, "and quickly")


func test_hud() -> void:
	await fresh()
	check(game.tv.visible and not game.score_label.visible, "Television graphics instead of the old line")
	game.tv.help_time = 0.0
	await hold(KEY_F1)
	check(game.tv.help_time > 5.0, "F1 shows the keys")
	await hold(KEY_F1)
	check(game.tv.help_time == 0.0, "and hides them")
	var corner := game.tv._spot(Vector3(30.0, 0.0, 20.0))
	check(corner.is_equal_approx(TvHud.MAP.end), "The map covers the whole pitch")
	game._toggle_menu()
	check(not game.tv.visible, "Hidden behind the menu")
	game._toggle_menu()


func quiet() -> void:
	for p in game.home_players + game.away_players:
		p.ai_enabled = p.is_human_controlled


func test_couch_against() -> void:
	game.career_menu.open_preparation("couch")
	check(game.career_menu.preparation.couch_row.visible, "Choice between against and together")
	await fresh(1)
	check(game.couch == 1 and game.away_active != null and game.away_active.is_human_controlled, "The second player has the away team")
	check(game.ai_edge(game.away_players[5]) == 0.0, "No computer bonus for him")
	check(game.keys.shared_keyboard and game.second_pad == -1, "Without controllers both share the keyboard")
	quiet()
	var first := game.active_player
	var second := game.away_active
	var a := first.global_position
	var b := second.global_position
	key(KEY_W, true)
	key(KEY_DOWN, true)
	await wait(40)
	key(KEY_W, false)
	key(KEY_DOWN, false)
	check(first.global_position.z < a.z - 0.8 and absf(first.global_position.x - a.x) < 1.0, "WASD moves only the first")
	check(second.global_position.z > b.z + 0.8, "The arrows move only the second")
	game.ball.reset_ball(second.global_position + Vector3(0.5, 0.22, 0.0))
	game.ball.take_control(second)
	await wait(5)
	await hold(KEY_R)
	check(game.ball.controlled_by == second, "The keys of the first do nothing for the second")
	await hold(KEY_PERIOD)
	check(game.ball.controlled_by == null and game.ball.last_touch_player == second, "The second shoots with his own key")
	await fresh(1)
	var before := game.away_active
	await hold(KEY_B)
	check(game.away_active != before and game.away_active.is_human_controlled and not before.is_human_controlled, "He switches players")
	await throw_in("Away", -1.0)
	check(game.events.awaiting_kick and game.away_active == game.set_piece_taker and "EINWURF" in game.keeper_label.text and "[,]" in game.keeper_label.text, "His throw-in, his keys in the help")
	await hold(KEY_E)
	check(game.match_state == S.THROW_IN, "The first player cannot take it")
	await hold(KEY_COMMA)
	check(game.match_state == S.PLAYING, "He takes it")
	await fresh(1)
	game.ball.last_touch_team = "Home"
	game._setup_set_piece(S.CORNER, "Away", Vector3(-29.65, 0.35, 19.65))
	game.events.prepare_corner("Away")
	await wait(3)
	check(game.events.awaiting_kick and game.aim_line.visible and "[.]" in game.goal_banner.text, "Corner of the second player")
	await hold(KEY_PERIOD, 30)
	check(game.match_state == S.PLAYING, "He crosses")
	await fresh(1)
	game.events._setup_penalty("Away")
	while not game.events.penalty_open: # The first player is in goal and dances
		await physics_frame
	await hold(KEY_PERIOD)
	check(game.match_state == S.PLAYING and game.ball.last_touch_team == "Away", "and takes his penalty")
	# Two controllers
	game.end_couch()
	await fresh()
	game.start_couch(1, [0, 1])
	quiet()
	check(game.second_pad >= 0 and game.controller.device != game.second_pad, "Two controllers: one each")
	first = game.active_player
	second = game.away_active
	second.global_position = Vector3(12.0, 0.02, -8.0)
	a = first.global_position
	b = second.global_position
	stick(0.0, 1.0, game.second_pad)
	await wait(40)
	check(second.global_position.z > b.z + 0.8 and a.distance_to(first.global_position) < 1.0, "The second controller moves only the second: %s, %.2f" % [second.global_position - b, a.distance_to(first.global_position)])
	stick(0.0, 0.0, game.second_pad)
	game.ball.take_control(second)
	game.ball.global_position = second.global_position + second.facing_direction * 0.7 + Vector3(0.0, 0.22, 0.0)
	await wait(5)
	pad(JOY_BUTTON_B, true, game.second_pad)
	await wait(3)
	pad(JOY_BUTTON_B, false, game.second_pad)
	await wait(3)
	check(game.ball.controlled_by == null and game.ball.last_touch_player == second, "B on the second controller shoots")
	pad(JOY_BUTTON_START, true, game.second_pad)
	await wait(2)
	pad(JOY_BUTTON_START, false, game.second_pad)
	check(game.career_menu.visible, "He may pause as well")
	game.career_menu.visible = false
	game.end_couch()
	await fresh()
	game.start_couch(1, [3])
	check(game.second_pad == 3 and not game.keys.shared_keyboard, "One controller: it belongs to the second, the first keeps the keyboard")
	await fresh()
	check(game.couch == 0 and game.away_active == null and not game.away_players.any(func(p: Player) -> bool: return p.is_human_controlled), "The next match is a normal one")


func test_couch_together() -> void:
	await fresh(2)
	check(game.couch == 2 and game.partner != null and game.partner != game.active_player, "Two players in one team")
	check(game.home_players.filter(func(p: Player) -> bool: return p.is_human_controlled).size() == 2, "Exactly two are controlled")
	check(game.away_active == null and not game.human_away(), "The opponent stays with the computer")
	var mine := game.active_player
	var his := game.partner
	await hold(KEY_B)
	check(game.partner != his and game.active_player == mine, "The partner switches without taking the first one's man")
	for i in 6:
		await hold(KEY_TAB)
		if game.active_player == game.partner:
			break
	check(game.active_player != game.partner, "The first never gets the partner's man")
	his = game.partner
	game.set_active_human_player(his)
	check(game.active_player == his and game.partner != his and game.partner.is_human_controlled, "If he has to, they swap")
	var ok := true
	for i in 1500:
		await physics_frame
		if game.match_state == S.PLAYING and i % 40 == 0:
			key([KEY_E, KEY_COMMA, KEY_R, KEY_PERIOD, KEY_F, KEY_MINUS][(i / 40) % 6], (i / 40) % 2 == 0)
		var count := game.home_players.filter(func(p: Player) -> bool: return p.is_human_controlled).size()
		if count != 2 or game.partner == game.active_player:
			ok = false
			break
	for code in [KEY_E, KEY_COMMA, KEY_R, KEY_PERIOD, KEY_F, KEY_MINUS]:
		key(code, false)
	check(ok, "Always two men during 25 seconds of play")
	game.partner = game.partner
	his = game.partner
	game.events.send_off(his)
	check(game.partner != his and game.partner.is_human_controlled, "After a red card he gets another man")


func test_restart() -> void:
	for walk_in in [false, true]:
		game.pre_match_enabled = walk_in
		await fresh()
		if not walk_in:
			game.goal_reset_cooldown = 0.0
			game.ball.last_touch_player = game.home_players[9]
			game._on_goal_scored("Home", "")
		await wait(20)
		game.pre_match_enabled = false
		await fresh()
		check(not game.ball.freeze and game.ball.is_physics_processing() and game.ball.visible, "New match out of the %s: the ball rolls" % ("walk-in" if walk_in else "celebration"))


func test_tutorial() -> void:
	game.career_menu.tutorial_done = false
	game.start_training("einfuehrung")
	await wait(3)
	var guide := game.training.tutorial
	check(guide.step == 0 and "[" not in game.goal_banner.text.get_slice("\n", 0) and "WASD" in game.goal_banner.text, "Begins with running")
	for i in Tutorial.STEPS.size():
		var kind: String = Tutorial.STEPS[i][0]
		var tries := 0
		while guide.step == i and tries < 9:
			tries += 1
			while game.training._pause > 0.0:
				await physics_frame
			await wait(5)
			await solve(kind)
			await wait(10)
			if guide.step == i and tries > 2:
				print("   again: ", game.goal_banner.text.replace("\n", " / "), " me ", game.active_player.global_position, " ball ", game.ball.global_position, " holder ", game.ball.controlled_by, " ring ", game.training.ring_position())
		check(guide.step == i + 1, "Lesson %s after %d tries" % [kind, tries])
		if guide.step != i + 1:
			break
	await wait(300)
	check(game.career_menu.visible and game.career_menu.tutorial_done and game.career_menu.btn_intro.text == "Einführung", "Ends in the menu and is remembered")
	await fresh()
	check(game.home_players.size() == 11 and game.home_players.all(func(p: Player) -> bool: return p.is_physics_processing()), "Everybody is back for the next match")


# Plays a lesson the way a person would.
func solve(kind: String) -> void:
	var me := game.active_player
	var start := game.training.tutorial.step
	match kind:
		"laufen", "sprint", "zweikampf":
			for i in 500:
				var goal := game.training.ring_position() if kind != "zweikampf" else game.ball.global_position
				var way := goal - me.global_position
				me.simulated_input_dir = Vector2(way.x, way.z).normalized()
				if kind == "zweikampf" and way.length() < 1.15 and i % 80 == 0 or (kind == "zweikampf" and way.length() < 1.1 and me.tackle_cooldown <= 0.0):
					await hold(KEY_F)
				await physics_frame
				if game.training.tutorial.step != start or game.training._pause > 0.0:
					break
			me.simulated_input_dir = Vector2.ZERO
		"pass": await hold(KEY_E)
		"weit": await hold(KEY_E, 36)
		"schuss": await hold(KEY_R)
		"effet": await hold([KEY_X, KEY_V][randi() % 2])
		"torwart":
			check(me.role == "GK" and me.gk_holding, "The keeper has the ball in his hands")
			await hold(KEY_E, 20)
	for i in 420:
		await physics_frame
		if game.training._pause > 0.0:
			break


func test_scorers() -> void:
	var career := CareerManager.new()
	career.start_new_career(0)
	var mine := career.get_user_club()
	var star := mine.squad[9]
	career.record_user_match_and_simulate_rest(3, 0, null, "", {star: 3})
	check(star.goals == 3 and mine.squad.all(func(p: PlayerData) -> bool: return p == star or p.goals == 0), "Goals of the played match count for the scorer")
	var ok := true
	while not career.is_season_over():
		career.record_user_match_and_simulate_rest(1, 1)
		if career.season_report.is_empty() and career.current_matchday > 1:
			for club in career.clubs:
				var total := 0
				for p in club.squad:
					total += p.goals
				if club != mine and total != club.goals_for:
					ok = false
	check(ok, "Every league goal has a scorer, cup goals are left out")
	var list := career.top_scorers(1)
	var sorted := true
	for i in range(1, list.size()):
		sorted = sorted and list[i - 1][0].goals >= list[i][0].goals
	check(sorted and list.size() == 15 and list[0][0].role != "GK" and list[0][0].goals >= 5, "Sorted list, best: %s %d" % [list[0][0].player_name, list[0][0].goals])
	check(career.season_report.any(func(t: String) -> bool: return t.begins_with("Torschützenkönig")), "Top scorer in the season report")
	career.save_career("user://scorers.json")
	var again := CareerManager.new()
	again.load_career("user://scorers.json")
	check(again.top_scorers(1)[0][0].goals == list[0][0].goals, "Saved and loaded")
	var table := LeagueTable.new()
	table.view = 4
	table.show_career(career)
	check("TORJÄGER" in table._heading.text and table._grid.get_child_count() >= 9 * 16, "List is shown")
	table.free()
	career.start_new_season()
	check(career.top_scorers(1).is_empty() and career.top_scorers(2).is_empty(), "Everybody starts at zero in the new season")


func test_names() -> void:
	var missing := []
	var unknown := []
	for club in game.career.clubs.slice(0, 32):
		for p in club.squad:
			var name := NameCalls.surname(p)
			if NameCalls.number_of(name) == 9999:
				unknown.append(name)
			for kind in ["tor", "ball"]:
				if not ResourceLoader.exists(NameCalls.file(name, kind) + ".mp3"):
					missing.append(name)
	for entry in NameCalls.NAMES.split(" "): # Also those who come up later
		for kind in ["tor", "ball"]:
			if not ResourceLoader.exists(NameCalls.file(entry.trim_suffix("*"), kind) + ".mp3"):
				missing.append(entry)
	check(unknown.is_empty(), "All players have a line %s" % str(unknown.slice(0, 5)))
	check(missing.is_empty(), "and a recording, missing %d" % missing.size())
	check(NameCalls.file("Baltaçoğlu", "tor").ends_with("/baltacoglu_tor") and NameCalls.file("Mbarendé", "ball").ends_with("/mbarende_ball"), "File names without accents")
	await fresh()
	var heard: Array[String] = []
	game.commentary.line_spoken.connect(func(what: String, _n: int) -> void: heard.append(what))
	game.commentary.silence()
	var scorer := game.home_players[9]
	game.ball.last_touch_player = scorer
	game.ball.last_touch_team = "Home"
	game.goal_reset_cooldown = 0.0
	game._on_goal_scored("Home", "")
	for i in 700:
		await physics_frame
		if heard.size() > 1:
			break
	check(heard.size() > 1 and heard[0].begins_with("tor_") and heard[1] == "@tor:" + NameCalls.surname(scorer.player_data), "Goal line, then the name: %s" % str(heard))
	check(NameCalls.surname(scorer.player_data) in game.commentary._label.text, "Name in the subtitle")
	game._skip_presentation()


func test_chants() -> void:
	game.audio._cheer.stop()
	await fresh()
	var missing := 0
	for club in game.career.clubs.slice(0, 16):
		if MatchAudio.find_sound("fans/" + club.team_id) == null:
			missing += 1
	check(missing == 0 and MatchAudio.find_sound("fans/klatschen") != null, "Every club has a chant, missing %d" % missing)
	check(game.audio.chant_club == game.home_team_data.team_id, "The home fans sing")
	game.audio._chant_wait = 0.1
	await wait(30)
	check(game.audio.is_chant_playing(), "They start during play")
	game.audio.play_cheer(2, true)
	await wait(110)
	check(not game.audio.is_chant_playing(), "and stop for a goal")
	check(MatchAudio.find_sound("menuemusik") != null, "Own menu music is there")
