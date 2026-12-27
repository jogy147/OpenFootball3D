extends SceneTree
## 2.4: players grow, age and retire, talents come up, surnames are used again.
var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		printerr("[FAIL] ", label)


func _init() -> void:
	call_deferred("run")


func play_season(c: CareerManager) -> void:
	while not c.is_season_over():
		c.record_user_match_and_simulate_rest(1, 1)


func average(c: CareerManager, tier: int) -> float:
	var sum := 0.0
	for club in c.clubs:
		if club.division_tier == tier:
			sum += club.get_team_rating() / 8.0
	return sum


func run() -> void:
	seed(24)
	test_growth()
	test_career()
	test_old_save()
	await test_screens()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func yearly(age: int, role: String, appearances: int, rest: float = 15.0) -> float:
	var sum := 0.0
	for i in 200:
		var p := PlayerData.new("T. Test", 9, role, 70, 70, 70, 70, 70, age)
		p.potential = 70.0 + rest
		p.appearances = appearances
		Generations.grow(p)
		sum += (p.strength() - 70.0) / 200.0
	return sum


func test_growth() -> void:
	check(yearly(18, "ST", 14) > 2.0, "The young improve: %.1f a year" % yearly(18, "ST", 14))
	check(yearly(18, "ST", 14) > yearly(18, "ST", 0) + 0.8, "More with matches than on the bench")
	check(absf(yearly(18, "ST", 14, 0.0)) < 0.4, "Nobody grows beyond his potential")
	check(absf(yearly(27, "MID", 14, 0.0)) < 0.4, "Stable at 27")
	check(yearly(34, "DEF", 14) < -1.0 and yearly(34, "GK", 14) > -0.6, "Field players slow down at 34, keepers later")
	var old := PlayerData.new("T. Test", 9, "MID", 80, 80, 80, 80, 80, 34)
	Generations.grow(old)
	check(old.speed < old.pass_accuracy - 0.5, "The legs go before the pass")
	var stopped := 0
	for i in 300:
		old.age = 25
		stopped += int(Generations.stops(old))
	old.age = 37
	check(stopped == 0 and Generations.stops(old), "Nobody stops young, everybody at 37")


func test_career() -> void:
	var c := CareerManager.new()
	c.start_new_career(0)
	var ages := []
	for club in c.clubs:
		for p in club.squad:
			ages.append(p.age)
	check(ages.min() <= 19 and ages.max() >= 33, "Clubs start with young and old: %d to %d" % [ages.min(), ages.max()])
	var start := [average(c, 1), average(c, 2)]
	var last_name := {}   # surname -> [full name, season it was last seen]
	var problems := []
	var pauses := []
	var retired := 0
	for season in 20:
		var here := {}
		for club in c.clubs:
			if club.squad.size() < 15 or club.squad.size() > 18:
				problems.append("%s has %d" % [club.short_name, club.squad.size()])
			for i in 11:
				var need: String = ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "ST", "ST", "ST"][i]
				if club.squad[i].role != need:
					problems.append("%s place %d is %s" % [club.short_name, i, club.squad[i].role])
			for p in club.squad:
				var surname := NameCalls.surname(p)
				if here.has(surname):
					problems.append("twice " + surname)
				here[surname] = true
				if NameCalls.number_of(surname) == 9999 or NameCalls.is_keeper(surname) != (p.role == "GK"):
					problems.append("no recording for %s %s" % [p.role, p.player_name])
				if last_name.has(surname) and last_name[surname][0] != p.player_name:
					pauses.append(season - int(last_name[surname][1]))
				last_name[surname] = [p.player_name, season]
				if Talents.title(p.talent) == "":
					problems.append("no speciality")
		play_season(c)
		check(c.clubs[3].squad[0].appearances == 14, "Appearances are counted") if season == 0 else null
		c.start_new_season()
		retired += c.season_news.retired.size()
	check(problems.is_empty(), "20 seasons: squads, positions, names and recordings fit %s" % str(problems.slice(0, 4)))
	check(absf(average(c, 1) - start[0]) < 3.0 and absf(average(c, 2) - start[1]) < 4.0, "Leagues keep their strength: %.1f/%.1f, then %.1f/%.1f" % [start[0], start[1], average(c, 1), average(c, 2)])
	check(retired >= 8, "Own players retire: %d in 20 seasons" % retired)
	var sum := 0.0
	for pause in pauses:
		sum += pause
	check(pauses.min() >= 2 and sum / pauses.size() >= 3.0, "A surname rests: at least %d, on average %.1f seasons" % [pauses.min(), sum / pauses.size()])
	check(c.transfer_market.size() >= 10 and c.transfer_market.size() <= 14, "The transfer market is renewed")
	c.save_career("user://gen.json")
	var again := CareerManager.new()
	again.load_career("user://gen.json")
	check(again.resting_names.size() == c.resting_names.size() and again.season_news.youth == c.season_news.youth and again.clubs[2].squad[3].age == c.clubs[2].squad[3].age
		and absf(again.clubs[2].squad[3].potential - c.clubs[2].squad[3].potential) < 0.01, "Saved and loaded")
	play_season(again)
	again.start_new_season()
	check(again.season_news.year == again.season_year, "and goes on after loading")


func test_old_save() -> void:
	var c := CareerManager.new()
	c.start_new_career(3)
	c.record_user_match_and_simulate_rest(2, 0)
	c.save_career("user://old.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://old.json"))
	data.erase("generations")
	data.erase("resting_names")
	data.erase("season_news")
	for club: Dictionary in data.clubs:
		for p: Dictionary in club.squad:
			for field in ["potential", "appearances", "trend"]:
				p.erase(field)
			p.age = 25
	var file := FileAccess.open("user://old.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	var again := CareerManager.new()
	again.load_career("user://old.json")
	var mine := again.get_user_club()
	check(again.current_matchday == 2 and mine.squad[9].player_name == c.get_user_club().squad[9].player_name and mine.squad[9].get_overall_rating() == c.get_user_club().squad[9].get_overall_rating(), "A career from 2.3 goes on with the same players")
	check(mine.squad.any(func(p: PlayerData) -> bool: return p.age >= 30) and mine.squad.all(func(p: PlayerData) -> bool: return p.potential > 0.0), "and gets ages and potential")
	play_season(again)
	again.start_new_season()
	check(again.season_news.changes.size() > 3, "and its first summer")


func test_screens() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	var menu := game.career_menu
	game.career.start_new_career(0)
	play_season(game.career)
	menu.show_tab(CareerMenuUI.ScreenTab.CAREER_HUB)
	(menu.career_hub_panel.find_child("BtnPlayMatch", true, false) as Button).pressed.emit()
	check(menu.current_tab == CareerMenuUI.ScreenTab.TABLE and "ENTWICKLUNG" in menu.league_table._fixtures.text and "JUGEND" in menu.league_table._fixtures.text, "The new season begins with the news about the squad")
	check(" J. ·" in menu.squad_list.get_item_text(0) and menu.market_list.get_item_text(0).ends_with(" Mio"), "Lists show age and price")
	menu.market_list.item_selected.emit(0)
	check("Tempo" in menu.status_label.text and "Gehalt" in menu.status_label.text, "Details of the chosen player")
	check(game.net.relay_server == NetGame.RELAY_DEFAULT and NetGame.RELAY_DEFAULT != "", "Relay server is built in")
	game.pre_match_enabled = false
	game._on_start_career_match()
	await physics_frame
	check(game.home_players[9].player_data == game.career.get_user_club().squad[9], "The renewed squad plays")
