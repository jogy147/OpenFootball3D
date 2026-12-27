extends SceneTree
## 1.9: specialities, preparation screen, home grounds, table, flight over the stadium.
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
	seed(19)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	test_talents()
	await test_effects()
	test_preparation()
	await test_grounds()
	await test_flight()
	await test_table()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_talents() -> void:
	var all_different := true
	for club in game.career.clubs:
		var seen := {}
		for p in club.squad:
			all_different = all_different and Talents.ALL.has(p.talent) and not seen.has(p.talent) and p.talent in Talents.BY_ROLE[p.role]
			seen[p.talent] = true
	check(all_different, "All 15 players of every squad have different specialities")
	check(PlayerData.from_dict(game.career.clubs[1].squad[4].to_dict()).talent == game.career.clubs[1].squad[4].talent, "Speciality is saved")
	var old := game.career.clubs[0].to_dict()
	for d in old.squad:
		d.erase("talent")
	var club := TeamData.new()
	club.load_from_dict(old)
	check(club.squad.all(func(p: PlayerData) -> bool: return Talents.ALL.has(p.talent)), "Old careers get specialities too")


func with(talent: String, role: String) -> Player:
	var p := game.home_players[9]
	var data := PlayerData.new("Test", 9, role, 78, 78, 78, 78, 78)
	data.talent = talent
	p.setup_from_data(data, "Home", p.home_position, Color.BLUE, Color.WHITE, Color.BLUE, 9)
	game.goal_presentation.configure(game.home_players + game.away_players, game.ball)
	return p


func test_effects() -> void:
	game.pre_match_enabled = false
	game.career_menu.visible = false
	game._on_start_friendly_match(0, 1)
	await physics_frame
	var normal := with("fair", "ST").sprint_speed
	check(with("sprinter", "ST").sprint_speed > normal * 1.05, "Sprinter is faster")
	var spread := {}
	for talent in ["fair", "spielmacher"]:
		var p := with(talent, "MID")
		var sum := 0.0
		for i in range(300):
			p.global_position = Vector3(0, 0.02, 0)
			game.ball.reset_ball(Vector3(0.6, 0.25, 0))
			game.ball.take_control(p)
			p.perform_pass(Vector3.RIGHT, 15.0)
			await physics_frame
			sum += absf(atan2(game.ball.linear_velocity.z, game.ball.linear_velocity.x))
		spread[talent] = sum
	print("       pass spread ", spread)
	check(spread.spielmacher < spread.fair * 0.7, "Playmaker passes more accurately")
	var iron := with("eisern", "DEF")
	game.events.injure(iron)
	check(not iron.injured, "Iron man does not get injured")


func test_preparation() -> void:
	var menu := game.career_menu
	menu.visible = true
	menu.open_preparation("friendly")
	var prepare := menu.preparation
	prepare.club_select.select(3)
	prepare._on_club_changed()
	prepare.opponent_select.select(3)
	prepare._on_club_changed()
	check(prepare.opponent_select.selected != 3, "Nobody plays against himself")
	prepare.opponent_select.select(1)
	prepare.venue_select.select(1)
	prepare.starters.select(8)
	prepare.bench.select(3)
	var coming := prepare.my_team().squad[14]
	prepare._on_swap()
	check(prepare.my_team().squad[8] == coming and game.career.clubs[3].squad[8] != coming, "Swap before kick-off, the career squad stays")
	prepare.starters.select(0)
	prepare._on_swap()
	check(prepare.my_team().squad[0].role == "GK", "No field player in goal")
	prepare.formation_select.select(1)
	prepare._on_formation(1)
	prepare._on_kick_off()
	check(not menu.visible and game.home_team_data.team_id == "dortmund_gold" and game.home_players[8].player_data == coming, "Chosen team starts with the chosen line-up")
	check(game.home_players[5].home_position.is_equal_approx(TeamData.get_formation_offsets("4-4-2")[5]), "Chosen formation is used")
	check(game.venue_side == "Away" and game.pitch.surroundings_place == "Alpenblick-Arena", "Away match in the opponent's ground")


func test_grounds() -> void:
	var seen := {}
	for i in range(6):
		game.career_menu.visible = false
		game._on_start_friendly_match(i, (i + 1) % 6)
		await physics_frame
		seen["%s %s %s" % [game.pitch.surroundings_place, game.pitch.art_size, game.sky.background_color]] = true
	check(seen.size() == 6, "Six clubs, six different grounds")
	check(game.pitch.find_children("Surroundings*", "Node3D", false, false).size() == 1, "Old surroundings are removed")
	game._on_asset_quality_changed("low", "small")
	check(game.pitch.art_size == "small", "Stadium size can still be fixed in the settings")
	game._on_asset_quality_changed("low", "club")


func test_flight() -> void:
	game.pre_match_enabled = true
	game._on_start_friendly_match(1, 2)
	check(game.match_state == GameManager.MatchState.PRE_MATCH and game.camera.global_position.y > 90.0, "Flight starts high above the stadium")
	var lowest := INF
	var biggest_step := 0.0
	var last := game.camera.global_position
	while game.match_state == GameManager.MatchState.PRE_MATCH:
		await physics_frame
		if game.match_state == GameManager.MatchState.PRE_MATCH:
			lowest = minf(lowest, game.camera.global_position.y)
			biggest_step = maxf(biggest_step, last.distance_to(game.camera.global_position))
			last = game.camera.global_position
	check(lowest > 13.0 and biggest_step < 1.2, "Always from above (lowest %.0f m) and without jumps" % lowest)
	check(game.match_state == GameManager.MatchState.PLAYING, "Kick-off follows")


func test_table() -> void:
	game.career.start_new_career(2)
	game.career_menu.league_table.show_career(game.career)
	game.is_friendly_match = false
	game._on_start_career_match()
	game._finish_pre_match()
	check(game.venue_side == ("Home" if game.career.is_user_home_in_next_match() else "Away"), "Career fixture decides the ground")
	game.score_home = 2
	game.score_away = 0
	game.current_half = 2
	game.match_minute = 89.99
	for i in range(60):
		await physics_frame
	game._skip_presentation()
	var menu := game.career_menu
	check(menu.current_tab == CareerMenuUI.ScreenTab.STATS, "Statistics come first")
	(menu.find_child("BtnStatsNext", true, false) as Button).pressed.emit()
	check(menu.current_tab == CareerMenuUI.ScreenTab.TABLE and menu.table_panel.visible, "Table is shown after a league match")
	check(game.career.clubs[2].points == 3 and "2 : 0" in menu.league_table._fixtures.text or "0 : 2" in menu.league_table._fixtures.text, "Result is in the table and the list")
	check(menu.league_table._grid.get_child_count() == 9 * 9, "Table has all eight clubs")
