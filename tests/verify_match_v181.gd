extends SceneTree
## 1.8.1: weighted passes, receivers that run to the ball, corners taken by the human.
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


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	game._input(event)


func run() -> void:
	seed(181)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	game.goal_presentation_enabled = false
	await test_tapped_passes()
	await test_dosing()
	await test_corner()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


# Empty pitch except passer and one mate
func scene(gap: Vector3) -> Array:
	game.career_menu.visible = false
	game._on_start_friendly_match(0, 1)
	game.events.offside_enabled = false # Nobody defends on the empty pitch
	await ticks(1)
	for p in game.home_players + game.away_players:
		p.set_physics_process(false)
		p.global_position = Vector3(-29.0 + randf(), 0.02, -19.0)
	var passer := game.home_players[6]
	var mate := game.home_players[9]
	for p: Player in [passer, mate]:
		p.set_physics_process(true)
	passer.global_position = Vector3(-14.0, 0.02, 0.0)
	mate.global_position = passer.global_position + gap
	passer.velocity = Vector3.ZERO
	mate.velocity = Vector3.ZERO
	passer.facing_direction = Vector3.RIGHT
	game.set_active_human_player(passer)
	game.ball.reset_ball(passer.global_position + Vector3(0.7, 0.23, 0.0))
	game.ball.take_control(passer)
	await ticks(3)
	return [passer, mate]


func test_tapped_passes() -> void:
	for gap: float in [5.0, 9.0, 14.0, 20.0, 25.0]:
		var pair: Array = await scene(Vector3(gap, 0.0, gap * 0.2))
		var start: Vector3 = pair[1].global_position
		key(KEY_E, true)
		key(KEY_E, false)
		var frames := 0
		while game.ball.controlled_by != pair[1] and frames < 300:
			frames += 1
			await physics_frame
		var ran := Vector2(pair[1].global_position.x - start.x, pair[1].global_position.z - start.z).length()
		check(game.ball.controlled_by == pair[1] and frames < 60 + int(gap * 5.0), "Pass over %d m arrives after %.1f s, receiver ran %.1f m" % [int(gap), frames / 60.0, ran])
		check(ran > 0.3, "Receiver comes towards the ball")
		check(game.active_player == pair[1], "Control goes to the receiver")


func test_dosing() -> void:
	var lengths := []
	for hold: float in [0.25, 0.6, 1.1]:
		await scene(Vector3(0.0, 0.0, -18.0))
		game.home_players[9].set_physics_process(false)
		var from := game.ball.global_position
		key(KEY_E, true)
		game._update_charge(hold)
		check(game.power_bar.visible, "Power bar is shown")
		key(KEY_E, false)
		var far := 0.0
		for i in range(420):
			await physics_frame
			if game.match_state != S.PLAYING:
				break
			far = maxf(far, game.ball.global_position.distance_to(from))
		lengths.append(far)
	print("       lengths ", lengths)
	check(lengths[0] + 5.0 < lengths[1] and lengths[1] + 5.0 < lengths[2], "Holding longer plays further")


func corner(attacker: String) -> void:
	game.career_menu.visible = false
	if game._is_goal_presentation():
		game._finish_goal_presentation()
	game._on_start_friendly_match(0, 1)
	game.events.fouls_enabled = false
	await ticks(2)
	game.goal_reset_cooldown = 0.0
	game.ball.last_touch_team = "Away" if attacker == "Home" else "Home"
	game.ball.reset_ball(Vector3(30.7 * game.attack_sign(attacker), 0.3, 9.0))
	await ticks(3)


func test_corner() -> void:
	await corner("Home")
	check(game.match_state == S.CORNER and game.active_player == game.set_piece_taker, "The controlled player takes the corner")
	await ticks(480)
	check(game.match_state == S.CORNER, "The corner waits (8 seconds later nothing has happened)")
	await process_frame
	check(game.aim_line.visible, "Aiming line is shown")
	var near := game.home_players.filter(func(p: Player) -> bool: return p.global_position.x > 19.0 and absf(p.global_position.z) < 7.0).size()
	check(near >= 4, "%d attackers wait in the box" % near)
	key(KEY_R, true)
	key(KEY_R, false)
	check(game.match_state == S.PLAYING, "Shot key takes it")
	var top := 0.0
	var spot := Vector3.ZERO
	for i in range(150):
		await physics_frame
		top = maxf(top, game.ball.global_position.y)
		if i > 20 and not game.ball.high_ball and spot == Vector3.ZERO:
			spot = game.ball.global_position # Somebody got to it, or it came down
	check(top > 2.0 and spot.x > 17.0 and absf(spot.z) < 9.0, "Cross is contested in the box at %s, highest %.1f m" % [spot, top])
	await corner("Home")
	game.set_piece_taker.simulated_input_dir = Vector2(-1.0, 0.0)
	key(KEY_E, true)
	game._update_charge(0.5)
	var taker := game.set_piece_taker
	key(KEY_E, false)
	taker.simulated_input_dir = Vector2.ZERO
	await ticks(20)
	check(game.ball.linear_velocity.x < -4.0 and absf(game.ball.linear_velocity.z) < 5.0, "Corner goes where the player aims")
	var home := 0
	for i in range(20):
		await corner("Away")
		if i == 0:
			check(game.match_state == S.CORNER, "Corner for the computer")
		var waited := 0
		while game.match_state == S.CORNER and waited < 400:
			waited += 1
			await physics_frame
		if i == 0:
			check(waited > 120 and waited < 220, "Computer takes it after %.1f s" % (waited / 60.0))
		await ticks(200)
		home += game.score_away
	print("       computer scored from %d of 20 corners" % home)
	check(home <= 9, "Corners are a chance, not a certain goal")
