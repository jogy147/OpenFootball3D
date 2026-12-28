extends SceneTree
## Version 1.8: half-time, change of ends, coach, fouls, cards, free kicks, penalties, injuries.
## godot --headless --fixed-fps 60 --path . -s res://tests/verify_match_v18.gd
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


func ticks(count: int) -> void:
	for i in range(count):
		await physics_frame


func wait_for(state: int, limit: int) -> bool:
	for i in range(limit):
		if game.match_state == state:
			return true
		await physics_frame
	return game.match_state == state


func fresh_match() -> void:
	game.career_menu.visible = false
	if game._is_goal_presentation():
		game._finish_goal_presentation()
	game._on_start_friendly_match(0, 1)
	await ticks(2)


func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)


func run() -> void:
	seed(18)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	game.goal_presentation_enabled = false
	await test_half_time()
	await test_second_half_rules()
	await test_coach()
	await test_cards()
	await test_free_kick_and_penalty()
	await test_injury()
	test_career()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_half_time() -> void:
	await fresh_match()
	var home_x := game.home_players[2].home_position.x
	game.match_minute = 44.99
	check(await wait_for(S.HALF_TIME, 120), "Half-time is whistled")
	await ticks(60)
	check(not game.career_menu.visible, "Players walk off first")
	for i in range(900):
		if game.career_menu.visible:
			break
		await physics_frame
	check(game.career_menu.visible and game.career_menu.current_tab == CareerMenuUI.ScreenTab.COACH, "Coach menu opens in the break")
	await ticks(120)
	check(game.match_state == S.HALF_TIME, "The break lasts until the coach continues")
	game.career_menu.coach_continue.pressed.emit()
	check(await wait_for(S.PLAYING, 10), "Second half starts")
	check(game.sides_swapped and is_equal_approx(game.home_players[2].home_position.x, -home_x) and game.home_players[2].global_position.x > 0.0, "Teams changed ends")
	check(game.home_players[0].visible and game.ball.visible, "Everybody is back on the pitch")
	await fresh_match()
	check(not game.sides_swapped, "A new match starts with the original ends")
	game.match_minute = 44.99
	await wait_for(S.HALF_TIME, 120)
	press(KEY_SPACE)
	check(game.career_menu.visible, "The walk to the dressing room can be skipped")
	game.career_menu.visible = false
	await wait_for(S.PLAYING, 10)


func test_second_half_rules() -> void:
	for p in game.home_players + game.away_players:
		p.ai_enabled = false
		p.global_position = Vector3(10.0, 0.02, p.home_position.z)
	var before := game.score_home
	game.ball.reset_ball(Vector3(-29.0, 0.4, 1.0))
	game.ball.linear_velocity = Vector3(-12.0, 1.0, 0.0)
	await ticks(60)
	check(game.score_home == before + 1, "After the break the home team scores on the other side")
	await wait_for(S.PLAYING, 600)
	for p in game.home_players + game.away_players:
		p.ai_enabled = false
		p.global_position = Vector3(10.0, 0.02, p.home_position.z)
	game.ball.reset_ball(Vector3(-29.5, 0.3, 8.0))
	game.ball.last_touch_team = "Away"
	game.ball.linear_velocity = Vector3(-9.0, 0.0, 0.0)
	await wait_for(S.CORNER, 60)
	check(game.match_state == S.CORNER and game.set_piece_team == "Home", "Corner goes to the right team after changing ends")


func test_coach() -> void:
	await fresh_match()
	game.ball.linear_velocity = Vector3(6.0, 0.0, 0.0)
	press(KEY_T)
	check(game.career_menu.visible and game.career_menu.current_tab == CareerMenuUI.ScreenTab.COACH, "T opens the coach menu during play")
	var spot := game.ball.global_position
	await ticks(40)
	check(game.ball.global_position.distance_to(spot) < 0.05, "The ball rests while the menu is open")
	var out := game.home_players[8]
	out.fatigue = 30.0
	var incoming: PlayerData = game.events.bench.Home.filter(func(d: PlayerData) -> bool: return d.role == "ST")[0]
	var old_name := out.player_data.player_name
	game.events.substitute(out, incoming)
	check(out.player_data == incoming and out.fatigue == 0.0 and game.events.substitutions_left.Home == 4 and out.player_data.player_name != old_name, "Substitution brings fresh legs")
	check(not incoming in game.events.bench.Home and game.career.clubs[0].squad[8] != incoming, "The career line-up stays untouched")
	var keeper_data: PlayerData = game.events.bench.Home.filter(func(d: PlayerData) -> bool: return d.role == "GK")[0]
	game.events.substitute(game.home_players[5], keeper_data)
	check(game.home_players[5].player_data != keeper_data and game.events.substitutions_left.Home == 4, "A goalkeeper cannot replace a field player")
	game.events.set_formation("Home", "3-5-2")
	check(game.home_players[4].home_position.is_equal_approx(TeamData.get_formation_offsets("3-5-2")[4]), "Formation change moves the players")
	game.career_menu.visible = false
	await ticks(5)
	check(game.ball.linear_velocity.length() > 3.0, "The ball rolls on afterwards")


func test_cards() -> void:
	await fresh_match()
	var offender := game.away_players[5]
	var victim := game.home_players[6]
	victim.global_position = Vector3(2.0, 0.02, 3.0)
	offender.global_position = Vector3(1.0, 0.02, 3.0)
	game.events.commit_foul(offender, victim, false, "yellow")
	check(game.match_state == S.FOUL and game.banner_card.visible, "Foul stops play and shows the card")
	game.events._foul.hurt = false
	check(await wait_for(S.FREE_KICK, 300) and game.set_piece_team == "Home", "Free kick for the fouled team")
	check(game.away_players.size() == 11 and int(game.events.yellow_cards[offender.player_data]) == 1, "One yellow card, still eleven players")
	game.events.take_kick("pass")
	await ticks(5)
	game.events.commit_foul(offender, victim, false, "yellow")
	game.events._foul.hurt = false
	await wait_for(S.FREE_KICK, 300)
	check(game.away_players.size() == 10 and not offender.visible, "Second yellow card sends the player off")
	game.events.take_kick("pass")
	await ticks(5)
	var keeper := game.keeper_of("Away")
	game.events.commit_foul(keeper, victim, false, "red")
	game.events._foul.hurt = false
	await wait_for(S.FREE_KICK, 300)
	var stand_in := game.keeper_of("Away")
	check(game.away_players.size() == 9 and stand_in != null and stand_in != keeper, "A field player goes in goal when the keeper is sent off")
	await fresh_match()
	check(game.away_players.size() == 11 and offender.visible and offender.is_physics_processing(), "Next match starts with eleven again")


func test_free_kick_and_penalty() -> void:
	await fresh_match()
	var victim := game.home_players[9]
	var offender := game.away_players[2]
	victim.global_position = Vector3(12.0, 0.02, 2.0)
	game.events.commit_foul(offender, victim, false, "")
	game.events._foul.hurt = false
	await wait_for(S.FREE_KICK, 300)
	var near := 0
	var too_close := 0
	for p in game.away_players:
		var gap := p.global_position.distance_to(game.set_piece_spot)
		near += 1 if gap < 6.0 else 0
		too_close += 1 if gap < 4.6 else 0
	check(near >= 3 and too_close == 0, "Wall stands at the right distance")
	check(game.events.awaiting_kick and game.active_player == game.set_piece_taker, "The human takes his own free kick")
	press(KEY_R)
	game._release_action("shoot")
	check(game.match_state == S.PLAYING and game.ball.linear_velocity.length() > 0.0 or game.match_state == S.PLAYING, "Shot key takes the free kick")
	await ticks(3)
	check(game.ball.linear_velocity.x > 8.0, "Free kick flies towards goal")

	var goals := 0
	for i in range(30):
		await fresh_match()
		var by := "Home" if i % 2 == 0 else "Away"
		var fouled := game.players_of(by)[9]
		fouled.global_position = Vector3(23.0 * game.attack_sign(by), 0.02, 3.0)
		game.events.commit_foul(game.players_of("Away" if by == "Home" else "Home")[2], fouled, false, "")
		game.events._foul.hurt = false
		if i == 0:
			check(game.events._foul.penalty, "Foul in the box is a penalty")
		await wait_for(S.PENALTY, 300)
		if i == 0:
			var outside := true
			for p in game.home_players + game.away_players:
				if p.role != "GK" and p != game.set_piece_taker:
					outside = outside and p.global_position.x < 17.5
			check(outside, "Everybody else waits outside the box")
		if game.events.awaiting_kick:
			game.events.penalty_aim = Vector2(2.8 if i % 4 == 0 else -2.8, 0.7)
			game._human_action("shoot", 0.66)
		await wait_for(S.PLAYING, 500) # The human keeper dances first
		await ticks(50)
		goals += game.score_home + game.score_away
	print("       %d of 30 penalties scored" % goals)
	check(goals >= 15 and goals <= 29, "Penalties are a big chance, but not a certain goal")


func test_injury() -> void:
	await fresh_match()
	var hurt := game.home_players[7]
	game.events.injure(hurt)
	check(game.career_menu.visible and hurt.injured, "Injury calls the coach")
	game.career_menu._on_coach_substitute()
	check(not hurt.injured and game.events.substitutions_left.Home == 4, "Suggested change replaces the injured player")
	game.career_menu.visible = false
	var other := game.away_players[7]
	game.events.injure(other)
	check(not other.injured and game.events.substitutions_left.Away == 4, "The opponent changes by himself")


func test_career() -> void:
	var career := CareerManager.new()
	var club := career.get_user_club()
	var starter := club.squad[9]
	starter.matches_out = 1
	starter.out_reason = "Gesperrt"
	check(PlayerData.from_dict(starter.to_dict()).matches_out == 1, "Suspension is saved")
	career.replace_unavailable(club)
	check(club.squad[9] != starter and club.squad[9].role == "ST", "Suspended starter is replaced before the match")
	career.record_user_match_and_simulate_rest(1, 0)
	check(starter.matches_out == 0, "Suspension ends after one matchday")
