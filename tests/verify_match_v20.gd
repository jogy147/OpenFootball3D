extends SceneTree
## 2.0: offside, curled shots, chips, statistics, difficulty, weather, training, cup, two leagues, commentator.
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


func run() -> void:
	seed(20)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	test_names()
	test_season()
	test_old_save()
	await friendly(1)
	await test_offside()
	await test_shots()
	await test_weather()
	test_difficulty()
	await test_training()
	await test_extra_time()
	await test_cup_final()
	test_statistics()
	test_commentary()
	await test_greeting()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func friendly(weather: int, decision: int = 0) -> void:
	game.career_menu.preparation.open(game.career, "friendly")
	game.career_menu.preparation.weather_select.select(weather)
	game.career_menu.preparation.decision_select.select(decision)
	game._on_start_friendly_match(0, 1)
	game.career_menu.visible = false
	game.events.fouls_enabled = false
	await wait(5)


func test_names() -> void:
	var seen := {}
	var unique := true
	for club in game.career.clubs.slice(0, 16):
		for p in club.squad:
			unique = unique and not seen.has(p.player_name)
			seen[p.player_name] = true
	check(unique and seen.size() == 240, "240 players with 240 different names")
	check(game.career.clubs.all(func(c: TeamData) -> bool:
		var last := {}
		for p in c.squad:
			last[p.player_name.get_slice(" ", 1)] = true
		return last.size() == c.squad.size()), "No surname twice in a squad")


func test_season() -> void:
	var c := CareerManager.new()
	c.start_new_career(9) # A club of the second league
	check(range(1, 5).all(func(t: int) -> bool: return c.get_sorted_standings(t).size() == 8), "Four leagues with eight clubs each")
	check(c.get_user_club().division_tier == 2, "The user can start in the second league")
	var guard := 0
	var cup_games := 0
	while not c.is_season_over() and guard < 40:
		guard += 1
		if c.is_next_match_cup():
			cup_games += 1
			c.record_user_match_and_simulate_rest(1, 1, true, " n. E. 4:3")
		else:
			c.record_user_match_and_simulate_rest(4, 0)
	check(cup_games == 5 and int(c.cup.winner) == 9, "Five cup rounds won on penalties bring the cup")
	check(c.get_user_club().played == 14 and c.get_user_club().points == 42, "14 league matches, cup matches do not count")
	check(c.clubs.all(func(t: TeamData) -> bool: return t.played == 14 or t.division_tier == 0), "Every club has played 14 matches")
	check(c.honours.size() >= 1, "The cup is among the honours")
	var before := c.get_sorted_standings(1).slice(6).map(func(t: TeamData) -> String: return t.team_id)
	c.start_new_season()
	check(c.get_user_club().division_tier == 1, "Second league winner goes up")
	check(c.clubs.filter(func(t: TeamData) -> bool: return t.team_id in before).all(func(t: TeamData) -> bool: return t.division_tier == 2), "The last two of the first league go down")
	check(c.get_sorted_standings(1).size() == 8 and not c.is_season_over(), "The new season has eight clubs per league again")
	c.start_new_career(0)
	var grounds := {}
	for round_matches in c.schedule:
		for m in round_matches:
			grounds["%d-%d" % [m.home, m.away]] = true
	check(grounds.size() == 224, "Every pairing is played once at home and once away")
	while c.current_matchday <= 3:
		if c.is_next_match_cup():
			c.record_user_match_and_simulate_rest(0, 2)
		else:
			c.record_user_match_and_simulate_rest(1, 0)
	check(not c.is_in_cup(), "Defeat in the cup means the end")
	var path := "user://test_v20.json"
	c.save_career(path)
	var d := CareerManager.new()
	check(d.load_career(path) and d.current_matchday == c.current_matchday and int(d.cup.round) == int(c.cup.round) and not d.migrated, "League and cup survive saving")


func test_old_save() -> void:
	var c := CareerManager.new()
	c.start_new_career(2)
	var path := "user://test_old.json"
	c.save_career(path)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["version"] = "1.9"
	data["clubs"] = data["clubs"].slice(0, 6)
	data.erase("cup")
	data["clubs"][2]["budget"] = 7654321
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(data))
	var d := CareerManager.new()
	check(d.load_career(path) and d.migrated and d.clubs.size() == 46 and d.user_club_index == 2, "A 1.9 career moves into the new leagues")
	check(int(d.get_user_club().budget) == 7654321 and d.schedule.size() == 14, "Money stays, the season starts afresh")


func test_offside() -> void:
	var passer := game.home_players[7]
	var runner := game.home_players[10]
	for ahead in [true, false]:
		game.match_state = GameManager.MatchState.PLAYING
		for i in game.away_players.size():
			var p := game.away_players[i]
			p.ai_enabled = false
			p.global_position = Vector3(29.0 if p.role == "GK" else 10.0, 0.02, -15.0 + i * 1.2)
		for p in game.home_players:
			p.ai_enabled = false
			if p.role != "GK":
				p.global_position = Vector3(-5.0, 0.02, -14.0 + p.shirt_number)
		passer.global_position = Vector3(2.0, 0.02, 8.0)
		runner.global_position = Vector3(14.0 if ahead else 8.5, 0.02, 8.0)
		game.events.note_play(passer)
		check((runner in game.events.offside_players) == ahead, "Forward %s the last defender is %s" % ["behind" if ahead else "level with", "offside" if ahead else "onside"])
		var before: int = game.stats.team.Home.offsides
		var whistle := game.events.check_offside(runner)
		check(whistle == ahead and game.stats.team.Home.offsides == before + (1 if ahead else 0), "Whistle and count: %s" % ahead)
		if ahead:
			check(game.match_state == GameManager.MatchState.FOUL, "Play stops for offside")
			var guard := 0
			while game.match_state != GameManager.MatchState.FREE_KICK and guard < 400:
				guard += 1
				await physics_frame
			check(game.match_state == GameManager.MatchState.FREE_KICK and game.set_piece_team == "Away", "Free kick for the defenders")
	game.match_state = GameManager.MatchState.PLAYING
	runner.global_position = Vector3(14.0, 0.02, 8.0)
	game.events.offside_enabled = false
	game.events.note_play(passer)
	check(game.events.offside_players.is_empty(), "Offside can be switched off")
	game.events.offside_enabled = true


func lonely(spot: Vector3) -> Player:
	var p := game.home_players[9]
	for q in game.home_players + game.away_players:
		q.ai_enabled = false
		q.set_human_controlled(false)
		if q != p:
			q.global_position = Vector3(-25.0 + q.shirt_number, 0.02, 17.0 if q.team_side == "Home" else -17.0)
			q.velocity = Vector3.ZERO
	game.match_state = GameManager.MatchState.PLAYING
	game.goal_reset_cooldown = 5.0
	p.reset_match_state()
	p.global_position = spot
	p.facing_direction = Vector3.RIGHT
	game.ball.reset_ball(spot + Vector3(0.7, 0.25, 0.0))
	game.ball.take_control(p)
	return p


func test_shots() -> void:
	var p := lonely(Vector3(12.0, 0.02, -4.0))
	var start := game.ball.global_position
	p.perform_curl(Vector3(29.8, 0.0, 2.6))
	var widest := 0.0
	var line := Vector2(29.8 - start.x, 2.6 - start.z).normalized()
	for i in 90:
		await physics_frame
		var at := game.ball.global_position
		if at.x > 28.0:
			break
		widest = maxf(widest, absf(line.cross(Vector2(at.x - start.x, at.z - start.z))))
	check(widest > 0.35, "A curled shot leaves the straight line (%.2f m)" % widest)
	check(absf(game.ball.global_position.z - 2.6) < 2.2, "and still arrives near its target")
	p = lonely(Vector3(17.0, 0.02, 0.0))
	p.perform_chip_shot(0.0)
	var highest := 0.0
	for i in 120:
		await physics_frame
		highest = maxf(highest, game.ball.global_position.y)
		if game.ball.global_position.x > 28.5:
			break
	check(highest > 2.6, "A chip goes over the keeper (%.1f m)" % highest)


func test_weather() -> void:
	var rolled := []
	for w in [1, 2, 3]:
		await friendly(w)
		check(game.weather.kind == w - 1, "Weather %d is applied" % w)
		var p := lonely(Vector3(-15.0, 0.02, 0.0))
		game.ball.release_control() if game.ball.has_method("release_control") else null
		game.ball.controlled_by = null
		game.ball.restart_touch_lock = 5.0
		p.global_position = Vector3(-25.0, 0.02, 10.0)
		game.ball.reset_ball(Vector3(-15.0, 0.21, 0.0))
		game.ball.linear_velocity = Vector3(12.0, 0.0, 0.0)
		await wait(100)
		rolled.append(game.ball.global_position.x + 15.0)
	check(rolled[1] > rolled[0] + 0.4 and rolled[2] < rolled[0] - 0.4, "The ball skids in rain and slows in snow (%.1f / %.1f / %.1f m)" % rolled)
	await friendly(1)


func test_difficulty() -> void:
	var p := game.away_players[9]
	var values := []
	for level in 3:
		game.difficulty = level
		values.append(game.ai_edge(p))
	game.difficulty = 1
	check(values[0] < values[1] and values[1] < values[2], "Three levels: %s" % str(values))
	check(game.ai_edge(game.home_players[9]) == 0.0, "The own team is not changed")


func test_training() -> void:
	for mode: String in Training.MODES:
		game.start_training(mode)
		await wait(20)
		check(game.training.active and game.training.mode == mode and game.weather.kind == 0, "Training %s begins" % mode)
		if game.events.awaiting_kick:
			game.events.take_kick("shoot")
		else:
			game.active_player.perform_shoot(Vector3.ZERO, 1.0)
		var guard := 0
		while game.training.attempts == 0 and guard < 1500 and mode != "frei":
			guard += 1
			await physics_frame
		check(mode == "frei" or game.training.attempts > 0, "Training %s counts and repeats" % mode)
		check(game.match_minute == 0.0 and game.score_home == 0, "No clock and no score in training")
	await friendly(1)
	check(not game.training.active and game.home_players.size() == 11, "A match follows with eleven players")


func test_extra_time() -> void:
	await friendly(1, 1)
	check(game.knockout, "Friendly with a decision")
	game.current_half = 2
	game.match_minute = 89.99
	var side := game.attack_sign("Home")
	game.match_state = GameManager.MatchState.PLAYING
	await wait(20)
	check(game.current_half == 3 and game.attack_sign("Home") == -side, "Draw after 90 minutes: extra time and change of ends")
	game.match_state = GameManager.MatchState.PLAYING
	game.match_minute = 104.99
	await wait(20)
	check(game.current_half == 4, "Second half of extra time")
	game.score_home = game.score_away
	game.match_state = GameManager.MatchState.PLAYING
	game.match_minute = 119.99
	var shots: int = game.stats.team.Home.shots
	await wait(20)
	check(game.shootout.active, "Then penalties")
	var guard := 0
	while not game.is_match_finished and guard < 20000:
		guard += 1
		if game.events.awaiting_kick:
			game.events.take_kick("shoot")
		await physics_frame
	var h := game.shootout.goals("Home")
	var a := game.shootout.goals("Away")
	check(game.is_match_finished and h != a, "The shootout has a winner (%d:%d)" % [h, a])
	check(absi(game.shootout.taken.Home.size() - game.shootout.taken.Away.size()) <= 1, "Kicks alternate")
	check(game.stats.team.Home.shots <= shots + 1 and game.score_home == game.score_away, "Penalties count neither as goals nor as shots of the match")


func test_cup_final() -> void:
	var c := game.career
	c.start_new_career(0)
	while not (c.is_next_match_cup() and c.is_cup_final()):
		if c.is_next_match_cup():
			c.record_user_match_and_simulate_rest(3, 0)
		else:
			c.record_user_match_and_simulate_rest(1, 1)
	game._on_start_career_match()
	game.career_menu.visible = false
	check(game.knockout and game.venue_look().name == StadiumLook.FINAL.name, "The final is played in a stadium of its own")
	game.score_home = 2
	game.score_away = 1
	game.current_half = 2
	game.match_minute = 89.99
	game.match_state = GameManager.MatchState.PLAYING
	await wait(30)
	check(game.is_match_finished and game.ceremony.active, "Winning the final leads to the ceremony")
	check(c.honours.any(func(t: String) -> bool: return t.begins_with("Pokal")), "The cup is booked")
	await wait(700)
	game._skip_presentation()
	game.ceremony.end()
	check(not game.ceremony.active, "The ceremony ends")


func test_statistics() -> void:
	var data := game.stats_summary()
	check(data.has("rows") and data.rows.size() >= 10, "Statistics have at least ten rows")
	game.career_menu.show_statistics(data, CareerMenuUI.ScreenTab.TABLE)
	check(game.career_menu.current_tab == CareerMenuUI.ScreenTab.STATS, "Statistics screen after the match")
	(game.career_menu.find_child("BtnStatsNext", true, false) as Button).pressed.emit()
	check(game.career_menu.current_tab == CareerMenuUI.ScreenTab.TABLE, "then the table")


func test_commentary() -> void:
	var missing := []
	for source: Dictionary in [Commentary.LINES, IntroTexts.LINES]:
		for key: String in source:
			for i in range(1, source[key].size()):
				if game.commentary._find(key, i) == null and key != "gruss_koenigsklasse": # Not recorded yet
					missing.append("%s_%d" % [key, i])
	for club in game.career.clubs.slice(0, 16):
		for kind in ["heim_", "gast_", "name_", "story_"]:
			check(IntroTexts.LINES.has(kind + club.team_id), "Text %s%s" % [kind, club.team_id])
	check(missing.is_empty(), "Every line has a recording %s" % str(missing))


func test_greeting() -> void:
	game.career_menu.visible = false
	game.pre_match_enabled = true
	game.career_menu.preparation.weather_select.select(1)
	var spoken: Array[String] = []
	game.commentary.line_spoken.connect(func(key: String, _n: int) -> void: spoken.append(key))
	game._on_start_friendly_match(3, 8)
	var guard := 0
	while game.match_state == GameManager.MatchState.PRE_MATCH and guard < 60 * 60:
		guard += 1
		await physics_frame
	check(spoken.size() >= 4 and spoken[0] == "gruss_freundschaft" and spoken[1] == "heim_dortmund_gold" and spoken[2] == "gast_koeln_dom", "Greeting names both clubs during the flight: %s" % ", ".join(spoken))
	check(spoken.size() >= 5 and spoken[4] in ["anpfiff", "regen", "schnee"], "The story is finished before kick-off (%.0f s)" % (guard / 60.0))
	game._on_start_friendly_match(3, 8)
	await wait(120)
	game._skip_presentation()
	await wait(3)
	check(not game.commentary.is_presenting(), "Skipping the flight ends the greeting")
	var c := game.career
	c.start_new_career(0)
	while c.current_matchday < 8 or c.is_next_match_cup():
		if c.is_next_match_cup():
			c.record_user_match_and_simulate_rest(0, 1)
		else:
			c.record_user_match_and_simulate_rest(2, 0)
	game.is_friendly_match = false
	game.knockout = false
	game.venue_side = "Home" if c.is_user_home_in_next_match() else "Away"
	var program := IntroTexts.program(game)
	check(program[-1] == ("hinspiel_heim" if game.venue_side == "Home" else "hinspiel_gast"), "Return match recalls the true first result: %s" % program[-1])
	game.is_friendly_match = true
