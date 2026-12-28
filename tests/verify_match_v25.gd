extends SceneTree
## 2.5: choose your club, four leagues, cup with 32 clubs, Königsklasse, tired legs, old saves.

var passed := 0
var failed := 0


func _init() -> void:
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	passed += 1 if ok else 0
	failed += 0 if ok else 1
	print("[%s] %s" % ["PASS" if ok else "FAIL", text])


func run() -> void:
	seed(25)
	test_start()
	test_ladder()
	test_euro()
	test_tired()
	test_old_season()
	test_clubs()
	await test_match()
	await test_away()
	await test_styles()
	await test_goal_kick()
	test_cup_form()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func sizes(c: CareerManager) -> Array:
	return range(5).map(func(t: int) -> int: return c.clubs.filter(func(k: TeamData) -> bool: return k.division_tier == t).size())


func test_start() -> void:
	for i in 32:
		var c := CareerManager.new()
		c.start_new_career(i, true)
		if c.get_user_club() != c.clubs[i] or c.get_user_club().division_tier != 4 or sizes(c) != [14, 8, 8, 8, 8] or c.get_user_club().get_team_rating() > 62:
			check(false, "%s cannot start at the bottom" % c.clubs[i].team_name)
	check(true, "Every one of the 32 clubs can start in the regional league")
	var c := CareerManager.new()
	c.start_new_career(1, false)
	check(c.get_user_club().team_name == "SC München Rot" and c.get_user_club().division_tier == 1 and c.get_user_club().get_team_rating() >= 79, "or in its own league")
	check(c.transfer_market[0].get_overall_rating() > 80, "with players on the market to match")
	c.start_new_career(1, true)
	check(c.transfer_market.any(func(p: PlayerData) -> bool: return p.market_value < c.get_user_club().budget), "At the bottom there are players you can pay")


func test_ladder() -> void:
	var c := CareerManager.new()
	c.start_new_career(1, true)
	var tiers := []
	for season in 5:
		tiers.append(c.get_user_club().division_tier)
		var euro := 0
		var cup := 0
		while not c.is_season_over():
			euro += int(c.is_next_match_euro())
			cup += int(c.is_next_match_cup())
			c.record_user_match_and_simulate_rest(3, 0)
		check(cup == 5 and int(c.cup.winner) == 1, "Season %d: five rounds to the cup" % (season + 1))
		check(euro == (6 if season == 4 else 0), "%d matches in the Königsklasse" % euro)
		check(not c.season_report.is_empty() and c.season_report.size() >= 5, "Report: %s" % " | ".join(c.season_report))
		c.start_new_season()
		check(sizes(c) == [14, 8, 8, 8, 8], "Eight clubs in every league")
	check(tiers == [4, 3, 2, 1, 1], "Up from the regional league to the first: %s" % str(tiers))
	check(c.honours.has("Königsklasse 2030/31") and c.honours.has("Meister Regionalliga 2026/27") and c.honours.has("Meister 2029/30"), "Titles: %s" % ", ".join(c.honours))
	# and down again
	for season in 4:
		while not c.is_season_over():
			c.record_user_match_and_simulate_rest(0, 3)
		c.start_new_season()
	check(c.get_user_club().division_tier == 4, "Nobody falls lower than the regional league")
	c.save_career("user://v25.json")
	var d := CareerManager.new()
	check(d.load_career("user://v25.json") and d.get_user_club().division_tier == 4 and d.levels.has("muenchen_rot") and sizes(d) == sizes(c) and d.euro.groups.size() == 4, "Saved and loaded")
	while not d.is_season_over():
		d.record_user_match_and_simulate_rest(1, 1)
	check(int(d.euro.winner) >= 0, "and played on")


func test_euro() -> void:
	for n in 20:
		var c := CareerManager.new()
		c.start_new_career(1, false)
		var german := 0
		for group: Array in c.euro.groups:
			var here := group.filter(func(i: int) -> bool: return c.clubs[i].division_tier == 1).size()
			german = maxi(german, here)
			if group.size() != 4:
				check(false, "group size")
		if german != 1:
			check(false, "two German clubs in one group")
	var c := CareerManager.new()
	c.start_new_career(1, false)
	check(c.is_in_euro(), "The best of the first league are in it")
	var opponents := {}
	while int(c.euro.round) < 3:
		if c.is_next_match_euro():
			opponents[c.get_next_opponent_club()] = c.is_user_home_in_next_match()
			check(not c.is_next_match_knockout(), "%s: a draw is possible" % c.next_match_title())
			c.record_user_match_and_simulate_rest(1, 1)
		else:
			c.record_user_match_and_simulate_rest(2, 0, true)
	check(opponents.size() == 3, "Three different opponents in the group")
	var rows := 0
	for g in 4:
		for row: Array in c.euro_table(g):
			rows += int(row[1] == 3)
	check(rows == 16 and c.euro.fixtures.size() == 4, "Everybody has played three matches, then the quarter-finals")
	while not c.is_season_over():
		c.record_user_match_and_simulate_rest(1, 1, true)
	check(true, "The season ends")


func test_tired() -> void:
	var c := CareerManager.new()
	c.start_new_career(20, true)
	var most := 0.0
	while not c.is_season_over():
		c.record_user_match_and_simulate_rest(0, 1)
		most = maxf(most, c.get_user_club().tiredness())
	check(most < 9.0, "League only: they recover (%.1f)" % most)
	c.start_new_career(1, false)
	most = 0.0
	while not c.is_season_over():
		c.record_user_match_and_simulate_rest(3, 0)
		most = maxf(most, c.get_user_club().tiredness())
	check(most > 12.0, "League, cup and Königsklasse wear them out (%.1f)" % most)
	check(c.get_user_club().squad[12].tired < 1.0, "The bench is fresh")
	c.start_new_season()
	check(c.get_user_club().tiredness() == 0.0, "After the summer everybody is fresh")


# A season of 2.4 goes on: same club, table and money, two more leagues below.
func test_old_season() -> void:
	var c := CareerManager.new()
	c.start_new_career(9)
	for i in 4:
		c.record_user_match_and_simulate_rest(2, 1)
	c.save_career("user://v24.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://v24.json"))
	data.version = "2.0"
	for word in ["euro", "euro_seeds", "levels"]:
		data.erase(word)
	data.clubs = data.clubs.slice(0, 16)
	for number in data.schedule.size():
		data.schedule[number] = data.schedule[number].filter(func(f: Dictionary) -> bool: return int(f.home) < 16)
	var sixteen := range(16)
	var fixtures := []
	for i in 8:
		fixtures.append({"home": i, "away": i + 8, "played": false, "home_goals": 0, "away_goals": 0, "note": "", "winner": -1, "cup": true})
	data.cup = {"round": 0, "fixtures": fixtures, "winner": -1, "results": []}
	FileAccess.open("user://v24.json", FileAccess.WRITE).store_string(JSON.stringify(data))
	var d := CareerManager.new()
	check(d.load_career("user://v24.json") and not d.migrated and d.user_club_index == 9 and d.current_matchday == c.current_matchday, "A running season is kept")
	check(d.get_user_club().points == c.get_user_club().points and d.get_user_club().budget == c.get_user_club().budget, "with points and money")
	check(sizes(d) == [14, 8, 8, 8, 8] and d.clubs[20].played == d.current_matchday - 1, "The new leagues are just as far")
	check(d.cup_round_name() == "Achtelfinale", "The cup goes on with the last sixteen")
	while not d.is_season_over():
		d.record_user_match_and_simulate_rest(3, 0)
	d.start_new_season()
	check(d.get_user_club().division_tier == 1 and not d.euro.is_empty(), "and the next season has everything")


func test_clubs() -> void:
	var c := CareerManager.new()
	var shorts := {}
	var problems := []
	for club in c.clubs:
		shorts[club.short_name] = true
		if not StadiumBuilder.has(club.team_id) or StadiumLook.of(club.team_id).name == "Spree-Arena" and club.team_id != "berlin_blau":
			problems.append("no ground: " + club.team_id)
		for word in ["heim_", "gast_", "name_"]:
			if Commentary.entry(word + club.team_id).is_empty():
				problems.append("no words: " + club.team_id)
		var names := {}
		for p in club.squad:
			names[NameCalls.surname(p)] = true
		if names.size() != 15:
			problems.append("namesakes: " + club.team_id)
	check(shorts.size() == 46 and problems.is_empty(), "46 clubs with short name, ground, words and names %s" % str(problems))


func test_match() -> void:
	var game: GameManager = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = true
	var menu := game.career_menu
	menu.show_tab(CareerMenuUI.ScreenTab.NEW_CAREER)
	menu.new_clubs.select(1)
	menu._describe_new_career()
	check("München" in menu.new_text.text, "München can be chosen")
	menu._start_new_career()
	check(menu.current_tab == CareerMenuUI.ScreenTab.CAREER_HUB and game.career.get_user_club().team_name == "SC München Rot" and game.career.get_user_club().division_tier == 4, "and starts in the regional league")
	for view in range(1, 9):
		menu.league_table.view = view
		menu.league_table.show_career(game.career)
	check(true, "All eight tables can be shown")
	game.career.start_new_career(1, false)
	while not game.career.is_next_match_euro():
		game.career.record_user_match_and_simulate_rest(1, 0, true)
	game.career.get_user_club().squad[5].tired = 20.0
	menu.open_preparation("career")
	check("KÖNIGSKLASSE" in menu.preparation.title.text, menu.preparation.title.text)
	game._on_start_career_match()
	await physics_frame
	check(not game.knockout and absf(game.home_players[5].fatigue - 20.0) < 0.5, "A group match, and tired legs count on the pitch")
	check(IntroTexts.program(game)[0] == "gruss_koenigsklasse", "The commentator knows what is at stake")


# Played away: the host stands first everywhere.
func test_away() -> void:
	var game: GameManager = root.get_children().filter(func(n: Node) -> bool: return n is GameManager)[0]
	var c := game.career
	c.start_new_career(0, false)
	while c.is_user_home_in_next_match() or c.is_next_match_cup() or c.is_next_match_euro():
		c.record_user_match_and_simulate_rest(1, 0, true)
	var host := c.get_next_opponent_club()
	game.career_menu.open_preparation("career")
	check(game.career_menu.preparation.title.text.find(host.team_name) < game.career_menu.preparation.title.text.find("Berlin"), game.career_menu.preparation.title.text)
	game.pre_match_enabled = true
	game._on_start_career_match()
	await physics_frame
	check(game.goal_banner.text.begins_with(host.team_name + "  –  FC Berlin Blau"), game.goal_banner.text.replace("\n", " / "))
	game.score_home = 2
	game.score_away = 1
	check(game.result_line() == "%s 1 : 2 BER" % host.short_name, game.result_line())
	game.stats.team.Home.corners = 7
	game.stats.goals = [{"side": "Home", "text": "x"}]
	var data := game.stats_summary()
	var corners: Array = data.rows.filter(func(row: Array) -> bool: return row[0] == "Ecken")[0]
	check(data.home == host.team_name and data.score == "1 : 2" and corners[2] == "7" and data.goals[0].side == "Away" and game.stats.goals[0].side == "Home", "Statistics: %s %s %s" % [data.home, data.score, data.away])
	game.shootout.taken = {"Home": [true, true], "Away": [false, true]}
	check(game.shootout.score_text() == "1:2", "Shoot-out as well")
	game.shootout.taken = {"Home": [], "Away": []}
	c.start_new_career(0, false)
	while not c.is_user_home_in_next_match() or c.is_next_match_cup() or c.is_next_match_euro():
		c.record_user_match_and_simulate_rest(1, 0, true)
	game._on_start_career_match()
	await physics_frame
	check(game.goal_banner.text.begins_with("FC Berlin Blau  –  "), "At home your own team comes first")


func test_styles() -> void:
	var game: GameManager = root.get_children().filter(func(n: Node) -> bool: return n is GameManager)[0]
	var menu := game.career_menu
	game.pre_match_enabled = false
	var ahead := []
	for style in 5:
		menu.preparation.style_select.select(style)
		menu.preparation.style_select.item_selected.emit(style)
		seed(8)
		game._on_start_friendly_match(0, 9)
		menu.visible = false
		game.events.fouls_enabled = false
		game._transition_to_state(GameManager.MatchState.PLAYING)
		check(int(game.events.tactic.Home) == style - 2 and int(game.events.tactic.Away) == 0, "%s from the first minute" % MatchEvents.STYLES[style])
		var me := game.home_players[6]
		me.global_position = Vector3(0.0, 0.02, 0.0)
		game.set_active_human_player(me)
		game.ball.reset_ball(Vector3(0.7, 0.22, 0.0))
		game.ball.take_control(me)
		game.kick_off_side = "" # As if the kick-off had been taken
		var sum := 0.0
		for i in 300:
			game.ball.possession_lock = 9.0
			if game.ball.controlled_by != me:
				game.ball.take_control(me)
			await physics_frame
			if i >= 200:
				for p in game.home_players:
					sum += 0.01 if p != me and p.global_position.x > me.global_position.x + 1.0 else 0.0
		ahead.append(snappedf(sum, 0.1))
	check(ahead[0] < ahead[2] and ahead[2] < ahead[4] and ahead[4] >= 4.0, "The braver, the more men in front of the ball: %s" % str(ahead))
	game._act("style", 0, 0)
	check(int(game.events.tactic.Home) == -2 and "Mauern" in game.tv.message, "By button it goes round: %s" % game.tv.message)
	game._act("style", 0, 0)
	menu.open_coach("Test", null)
	check(menu.coach_tactic.get_item_text(menu.coach_tactic.selected) == "Kontern", "The coach shows the same")
	menu.coach_tactic.item_selected.emit(3)
	check(int(game.events.tactic.Home) == 1 and menu.preparation.style_select.selected == 3, "and changes it for the next match too")
	menu.visible = false


func in_box(game: GameManager) -> int:
	var side := signf(game.ball.global_position.x)
	var count := 0
	for p in game.home_players + game.away_players:
		if p != game.set_piece_taker and p.global_position.x * side > 17.5 and absf(p.global_position.z) < 12.5:
			count += 1
	return count


func test_goal_kick() -> void:
	var game: GameManager = root.get_children().filter(func(n: Node) -> bool: return n is GameManager)[0]
	for team in ["Home", "Away"]:
		game._on_start_friendly_match(0, 9)
		game.career_menu.visible = false
		game._transition_to_state(GameManager.MatchState.PLAYING)
		var side := -game.attack_sign(team)
		for i in range(1, 11):
			game.home_players[i].global_position = Vector3(side * (19.0 + i % 4), 0.02, -9.0 + i * 1.7)
			game.away_players[i].global_position = Vector3(side * (20.0 + i % 5), 0.02, 9.0 - i * 1.7)
		game.ball.last_touch_team = "Away" if team == "Home" else "Home"
		game.ball.reset_ball(Vector3(side * 31.0, 0.3, 9.0))
		for i in 30:
			await physics_frame
			if game.match_state == GameManager.MatchState.GOAL_KICK:
				break
		check(game.match_state == GameManager.MatchState.GOAL_KICK and in_box(game) > 5, "Goal kick for %s, %d men still in the area" % [team, in_box(game)])
		if team == "Home":
			game.events.take_kick("shoot", 0.6)
			check(game.match_state == GameManager.MatchState.GOAL_KICK, "The keeper has to wait")
		var frames := 0
		while game.match_state == GameManager.MatchState.GOAL_KICK and frames < 600:
			frames += 1
			await physics_frame
		check(game.match_state == GameManager.MatchState.PLAYING and in_box(game) == 0, "Everybody has left when he kicks (after %.1f s)" % (frames / 60.0))
		var from := game.ball.global_position
		for i in 30:
			await physics_frame
		check(game.ball.global_position.distance_to(from) > 1.5, "and the ball is on its way (%s to %s, %d, paused %s frozen %s)" % [from, game.ball.global_position, game.match_state, game.is_paused(), game.ball.freeze])


# Whoever goes down does not win the cup as well.
func test_cup_form() -> void:
	seed(77)
	var down := 0
	for i in 12:
		var c := CareerManager.new()
		c.start_new_career(24 + i % 8)
		while not c.is_season_over():
			c.record_user_match_and_simulate_rest(0, 1)
		var winner := c.clubs[int(c.cup.winner)]
		if winner.division_tier < 4 and c.get_sorted_standings(winner.division_tier).find(winner) >= 6:
			down += 1
	check(down == 0, "Twelve seasons: %d cup winners went down" % down)
