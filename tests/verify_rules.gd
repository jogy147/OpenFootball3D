extends SceneTree
## The laws of the game: restarts, second touches, direct goals, keeper, added time, substitutions, cards, colours.
const S := GameManager.MatchState
var game: GameManager
var passed := 0
var failed := 0


func check(ok: bool, text: String) -> void:
	passed += 1 if ok else 0
	failed += 0 if ok else 1
	print("[%s] %s" % ["PASS" if ok else "FAIL", text])


func _init() -> void:
	run.call_deferred()


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


# A running match, everybody stands still, nobody at the ball
func fresh(home: int = 0, away: int = 2) -> void:
	game._on_start_friendly_match(home, away)
	game.career_menu.visible = false
	game.kick_off_side = ""
	for p: Player in game.home_players + game.away_players:
		p.ai_enabled = false
		p.set_human_controlled(false)
		p.global_position = Vector3(p.home_position.x, 0.02, p.home_position.z)
	await wait(2)


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func run() -> void:
	seed(77)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	game.goal_presentation_enabled = false
	game.half_time_break_enabled = false
	await test_kick_off()
	await test_second_touch()
	await test_direct_goals()
	await test_back_pass()
	await test_free_kicks()
	await test_offside_memory()
	await test_added_time()
	await test_substitution()
	test_yellow()
	await test_colors()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func test_kick_off() -> void:
	game._on_start_friendly_match(0, 2)
	game.career_menu.visible = false
	var me := game.active_player
	me.global_position = Vector3(-0.7 * game.attack_sign("Home"), 0.02, 0.0)
	game.ball.take_control(me)
	var push := InputEventKey.new()
	push.keycode = KEY_D
	push.physical_keycode = KEY_D
	push.pressed = true
	Input.parse_input_event(push)
	await wait(3)
	check(me._get_movement_input().length() > 0.5, "The stick is really pushed")
	await wait(90)
	push = push.duplicate()
	push.pressed = false
	Input.parse_input_event(push)
	check(flat(me.global_position).length() < 1.5 and game.kick_off_side == "Home", "Nobody runs off with the kick-off")
	check(me.perform_human_pass(0.0), "He can pass it")
	await wait(12)
	check(not game.may_touch(me), "and may not touch it twice")
	# The computer passes by itself
	game.reset_positions("Away")
	var first: Player = null
	var second: Player = null
	for i in 600:
		await physics_frame
		var holder := game.ball.controlled_by as Player
		if holder != null:
			if first == null:
				first = holder
			elif holder != first:
				second = holder
				break
	check(first != null and second != null and first.team_side == "Away", "The computer plays its kick-off to somebody else")


func test_second_touch() -> void:
	await fresh()
	for kind in ["corner", "throw", "freekick", "penalty", "goalkick", "kickoff"]:
		var taker := game.home_players[5]
		var mate := game.home_players[6]
		taker.global_position = Vector3(3.0, 0.02, 3.0)
		mate.global_position = Vector3(12.0, 0.02, 3.0)
		game.ball.reset_ball(Vector3(3.5, 0.22, 3.0))
		game.ball.last_touch_player = taker
		game.ball.last_touch_team = "Home"
		taker.ai_enabled = true
		taker.facing_direction = Vector3.RIGHT
		game.begin_restart(kind, taker)
		var had := false
		for i in 40:
			taker.global_position = Vector3(3.0, 0.02, 3.0)
			await physics_frame
			had = had or game.ball.controlled_by == taker
		check(not had and not taker.can_interact_with_ball(), "No second touch after: " + kind)
		game.ball.last_touch_player = mate
		check(game.may_touch(taker), "Free again when a second player had it")
		taker.ai_enabled = false


func into_goal(taker: Player, kind: String, indirect: bool, x: float) -> void:
	game.ball.reset_ball(Vector3(x * 28.6, 0.4, 0.4))
	game.ball.last_touch_player = taker
	game.ball.last_touch_team = taker.team_side
	game.goal_reset_cooldown = 0.0
	game.begin_restart(kind, taker, indirect)
	for p in game.home_players + game.away_players:
		if p.role == "GK":
			p.global_position.z = 15.0
	game.ball.linear_velocity = Vector3(x * 14.0, 1.0, 0.0)
	await wait(35)


func test_direct_goals() -> void:
	var cases := [["throw", false, 1, false, S.GOAL_KICK], ["freekick", true, 1, false, S.GOAL_KICK], ["freekick", false, 1, true, 0], ["corner", false, 1, true, 0],
		["kickoff", false, 1, true, 0], ["throw", false, -1, false, S.CORNER], ["freekick", false, -1, false, S.CORNER]]
	for c in cases:
		await fresh()
		await into_goal(game.home_players[5], c[0], c[1], c[2] * game.attack_sign("Home"))
		var goals := game.score_home + game.score_away
		check(goals == (1 if c[3] else 0) and (c[3] or game.match_state == c[4]), "%s%s into the %s goal: %s" % [c[0], " (indirect)" if c[1] else "", "other" if c[2] == 1 else "own", "counts" if c[3] else "does not count, " + GameManager.MatchState.keys()[game.match_state]])
	await fresh()
	game.ball.last_touch_player = game.away_players[3]
	game.begin_restart("throw", game.home_players[5])
	check(game._no_goal("Home") == "", "Deflected by an opponent it counts")


func test_back_pass() -> void:
	await fresh()
	var keeper := game.keeper_of("Home")
	var way := game.attack_sign("Home")
	keeper.ai_enabled = true
	for speed in [8.0, 12.0]:
		keeper.global_position = Vector3(-28.0 * way, 0.02, 0.0)
		keeper.gk_holding = false
		game.ball.reset_ball(Vector3(-20.0 * way, 0.25, 0.0))
		game.ball.last_touch_player = game.home_players[3]
		game.ball.last_touch_team = "Home"
		game.ball.linear_velocity = Vector3(-speed * way, 0.0, 0.0)
		var hands := false
		for i in 70:
			await physics_frame
			hands = hands or keeper.gk_holding
		check(not hands and game.score_away == 0, "Pass back at %d m/s: no hands, no own goal" % speed)
	keeper.global_position = Vector3(-10.0 * way, 0.02, 0.0)
	game.ball.reset_ball(Vector3(-2.0 * way, 0.6, 0.0))
	game.ball.last_touch_player = game.away_players[9]
	game.ball.last_touch_team = "Away"
	game.ball.linear_velocity = Vector3(-14.0 * way, 1.0, 0.0)
	var outside := false
	for i in 40:
		keeper.global_position = Vector3(-10.0 * way, 0.02, 0.0)
		await physics_frame
		outside = outside or keeper.gk_holding
	check(not outside, "No hands outside the penalty area")


func test_free_kicks() -> void:
	for spot: Vector3 in [Vector3(8, 0.25, 3), Vector3(14, 0.25, -18.5), Vector3(-25, 0.25, 4), Vector3(0, 0.25, 0), Vector3(-20, 0.25, 18.8)]:
		await fresh()
		var way := game.attack_sign("Home")
		var at := Vector3(spot.x * way, spot.y, spot.z)
		for i in 5:
			game.away_players[i + 3].global_position = at + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
		game.events._setup_free_kick("Home", at)
		var nearest := INF
		var inside := 0
		for p: Player in game.away_players:
			if p.role != "GK":
				nearest = minf(nearest, flat(p.global_position - at).length())
				if game.events._in_own_box(game.home_players[4], at) and game.events._in_own_box(game.home_players[4], p.global_position):
					inside += 1
		check(nearest >= GameManager.CIRCLE - 0.05 and inside == 0, "Free kick at %s: nearest opponent %.1f m, in the area %d" % [str(flat(spot)), nearest, inside])


func test_offside_memory() -> void:
	await fresh()
	var late := game.home_players[9]
	game.events.offside_players = [late] as Array[Player]
	game.note_touch(game.away_players[4])
	check(not game.events.check_offside(late), "Offside is forgotten when an opponent has had the ball")


func test_added_time() -> void:
	await fresh()
	game.match_minute = 44.99
	game.lost_time = 2.2
	game.ball.reset_ball(Vector3(5, 0.22, 5))
	for i in 400:
		await physics_frame
		if game.match_minute > 45.3:
			break
	check(game.match_state == S.PLAYING and game.minute_text().begins_with("45+"), "Added time: %s" % game.minute_text())
	game.match_minute = 47.0
	await wait(20)
	check(game.current_half == 2, "Two minutes later it is half-time")
	await fresh()
	game.match_minute = 44.99
	await wait(60)
	check(game.current_half == 2, "Nothing lost, nothing added")
	await fresh()
	game.current_half = 2
	game.match_minute = 89.99
	game.penalty_view = 1.0
	game.last_shot = {"time": game.match_clock, "player": game.home_players[9], "position": Vector3.ZERO, "run": 0.0}
	await wait(20)
	check(game.match_state == S.PLAYING, "A shot on its way is allowed to land")


func test_substitution() -> void:
	await fresh()
	game.ball.reset_ball(Vector3(4, 0.22, 4))
	var out := game.home_players[4]
	var old := out.player_data
	var into: PlayerData = game.events.bench.Home.filter(func(d: PlayerData) -> bool: return d.role != "GK")[0]
	var answer := game.events.request_substitution(out, into)
	check(out.player_data == old and "Unterbrechung" in answer, "During play he has to wait: " + answer)
	game._setup_set_piece(S.THROW_IN, "Home", Vector3(3, 0.35, 19.85))
	check(out.player_data == into and game.events.substitutions_left.Home == 4, "Next stop: he is on")
	check("Bank" in game.events.request_substitution(game.home_players[5], old), "Whoever left may not come back")


func test_yellow() -> void:
	var data := game.home_players[3].player_data
	data.yellows = 4
	data.matches_out = 0
	game.events.yellow_cards = {data: 1} as Dictionary
	game.events.sent_off.clear()
	game.events.injured.clear()
	game.events.apply_career_consequences()
	check(data.matches_out == 1 and data.yellows == 5, "Fifth yellow card: one match off")
	check(PlayerData.from_dict(data.to_dict()).yellows == 5, "Yellow cards are saved")
	data.yellows = 0
	data.matches_out = 0


func test_colors() -> void:
	var worst := INF
	var least := ""
	for i in game.career.clubs.size():
		for j in [1, 4, 9, 14, 20, 27]:
			var a: TeamData = game.career.clubs[i]
			var b: TeamData = game.career.clubs[(i + j) % game.career.clubs.size()]
			game.home_team_data = a
			game.away_team_data = b
			game._separate_kits()
			game._choose_spare_colors()
			var all: Array = [game.home_team_data.primary_color, game.away_team_data.primary_color, game.keeper_colors.Home, game.keeper_colors.Away, game.events.referee.visual.kit_jersey]
			for m in 5:
				for n in range(m + 1, 5):
					var gap := GameManager.color_gap(all[m], all[n])
					if gap < worst:
						worst = gap
						least = "%s - %s (%d, %d)" % [a.team_name, b.team_name, m, n]
	check(worst > 0.33, "Teams, keepers and referee never look alike: smallest gap %.2f, %s" % [worst, least])
	var c: TeamData = game.career.clubs[0].copy()
	c.division_tier = 3
	check(c.copy().division_tier == 3, "A team in its second kit keeps its league")
	await physics_frame
