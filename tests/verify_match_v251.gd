extends SceneTree
## 2.5.1: free centre circle at the kick-off, the computer gets better from league to league.
var game: GameManager
var passed := 0
var failed := 0


func check(ok: bool, text: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", text)


func _init() -> void:
	call_deferred("_run")


func in_circle(side: String) -> int:
	var count := 0
	for p: Player in game.home_players if side == "Home" else game.away_players:
		if Vector2(p.global_position.x, p.global_position.z).length() < 6.0:
			count += 1
	return count


func _run() -> void:
	seed(251)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	game.goal_presentation_enabled = false
	game._on_start_friendly_match(0, 2)
	game.career_menu.visible = false
	# The human waits with the kick-off
	var most := 0
	var wrong_half := 0
	for i in 300:
		await physics_frame
		most = maxi(most, in_circle("Away"))
		for p: Player in game.away_players:
			if p.global_position.x * game.attack_sign("Away") > 0.0:
				wrong_half += 1
	check(game.kick_off_side == "Home" and most == 0, "No opponent in the circle while the kick-off waits (%d)" % most)
	check(wrong_half == 0, "They stay in their own half")
	check(game.match_minute == 0.0, "The clock waits for the kick")
	game.ball.kick(Vector3(-game.attack_sign("Home"), 0.0, 0.3).normalized(), 9.0, 0.0)
	await create_timer(1.5).timeout
	check(game.kick_off_side == "" and game.match_minute > 0.0, "Then the match runs")
	# Kick-off of the computer
	game.reset_positions("Away")
	most = in_circle("Home")
	var taker := in_circle("Away")
	var waited := 0
	while game.kick_off_side != "" and waited < 600:
		await physics_frame
		waited += 1
		if game.kick_off_side != "":
			most = maxi(most, in_circle("Home"))
	check(most == 0 and taker > 0, "The own team stays out when the computer kicks off")
	check(waited < 600, "The computer kicks off itself (%.1f s)" % (waited / 60.0))
	# League by league
	game.is_friendly_match = false
	for level in 3:
		game.difficulty = level
		var values := []
		for tier in [4, 3, 2, 1, 0]:
			game.away_team_data.division_tier = tier
			values.append(game.ai_edge(game.away_players[5]))
		var rising := true
		for i in 4:
			rising = rising and (values[i + 1] > values[i] or values[i] >= 2.6)
		check(rising, "Harder from league to league: %s" % str(values))
		check(game.ai_edge(game.home_players[5]) == 0.0, "The own team stays as it is")
	game.difficulty = 1
	game.away_team_data.division_tier = 4
	check(game.ai_edge(game.away_players[5]) == 0.0, "The regional league stays as it was")
	game.is_friendly_match = true
	game.away_team_data.division_tier = 1
	check(game.ai_edge(game.away_players[5]) == 0.0, "Friendlies follow the setting alone")
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
