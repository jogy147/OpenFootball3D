extends SceneTree
## 2.4.1: penalties from behind the taker, with a target in the goal and the right power.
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


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func hold(code: Key, frames: int) -> void:
	key(code, true)
	await wait(frames)
	key(code, false)
	await wait(2)


func fresh(couch: int = 0) -> void:
	game.career_menu.preparation.weather_select.select(1)
	game.career_menu.couch_mode = couch
	game._on_start_friendly_match(0, 1)
	game.career_menu.visible = false
	game.events.fouls_enabled = false
	await wait(4)


func run() -> void:
	seed(241)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.pre_match_enabled = false
	game.goal_presentation_enabled = false
	await test_controls()
	await test_couch()
	await test_quotas()
	await test_shootout()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_controls() -> void:
	for swapped in [false, true]:
		await fresh()
		if swapped:
			game.swap_sides()
		game.events._setup_penalty("Home")
		await wait(3)
		var side := game.attack_sign("Home")
		var taker := game.set_piece_taker.global_position
		var eye := game.camera.global_position
		check(eye.x * side < taker.x * side - 3.0 and absf(eye.z) < 1.0 and -game.camera.global_basis.z.x * side > 0.9, "Camera stands behind the taker, end %d" % side)
		var middle := game.camera.unproject_position(game.penalty_mark.global_position)
		check(game.penalty_mark.visible and game.power_bar.visible and game.power_bar.get_node("Zone").visible, "Target, power bar and green zone are shown")
		await hold(KEY_D, 30)
		await hold(KEY_W, 20)
		var moved := game.camera.unproject_position(game.penalty_mark.global_position)
		check(moved.x > middle.x + 5.0 and moved.y < middle.y - 2.0, "Right goes right, up goes up on the screen %s %s" % [middle, moved])
		var clear := true
		for p in game.home_players + game.away_players:
			if p != game.set_piece_taker and p.role != "GK" and p.global_position.x * side > eye.x * side + 0.4:
				clear = false
		check(clear, "Nobody stands in the picture")
		await hold(KEY_D, 200)
		check(is_equal_approx(game.events.penalty_aim.x, 3.6), "The target stays at the goal")
		check(game.match_state == S.PENALTY, "He waits for the player")
	await fresh()
	game.events._setup_penalty("Home")
	await wait(3)
	await hold(KEY_A, 36)
	key(KEY_R, true)
	await wait(20)
	check(game.match_state == S.PENALTY and game.current_charge() > 0.05, "Holding loads the power")
	var small := game.penalty_mark.scale.x
	await wait(50)
	check(game.penalty_mark.scale.x > small * 1.2, "Too much power makes the ring grow")
	key(KEY_R, false)
	await wait(3)
	check(game.match_state == S.PLAYING and game.ball.linear_velocity.x * game.attack_sign("Home") > 12.0 and game.ball.linear_velocity.z * game.attack_sign("Home") < 0.0, "The shot goes to the chosen side")
	check(game.camera.goal_view != 0.0, "The camera stays for the shot")
	check(game.active_player.visual.active_ring.visible, "His ring is back")
	await wait(150)
	check(game.camera.goal_view == 0.0, "and then returns to the match")


func test_couch() -> void:
	await fresh(1)
	game.events._setup_penalty("Away")
	await wait(3)
	check(game.penalty_mark.visible and game.second_bar.visible and "[.]" in game.goal_banner.text, "The second player aims with his own keys")
	await hold(KEY_D, 20)
	check(game.events.penalty_aim.x == 0.0, "The first cannot move his target")
	await hold(KEY_RIGHT, 20)
	check(game.events.penalty_aim.x > 0.5, "He can")
	await hold(KEY_PERIOD, 45)
	check(game.match_state == S.PLAYING and game.ball.last_touch_team == "Away", "and shoots")
	await fresh()


func quota(aim: Vector2, power: float, count: int = 70) -> float:
	var goals := 0
	for i in count:
		for p in game.home_players + game.away_players:
			p.reset_match_state()
			p.velocity = Vector3.ZERO
		game.match_minute = 5.0
		game.goal_reset_cooldown = 0.0
		game._transition_to_state(S.PLAYING)
		game.set_active_human_player(game.home_players[9])
		game.events._setup_penalty("Home")
		await wait(4)
		var before := game.score_home
		game.events.penalty_aim = Vector2(aim.x * (1.0 if i % 2 == 0 else -1.0), aim.y)
		game.events.take_kick("shoot", power)
		for k in 80:
			await physics_frame
			if game.score_home > before:
				goals += 1
				break
		if game._is_goal_presentation():
			game._finish_goal_presentation()
	return goals / float(count)


func test_quotas() -> void:
	await fresh()
	var right := await quota(Vector2(2.9, 0.6), 0.66)
	var weak := await quota(Vector2(2.9, 0.6), 0.2)
	var wild := await quota(Vector2(2.9, 0.6), 1.0)
	var middle := await quota(Vector2(0.0, 1.0), 0.66)
	print("       corner %.2f, weak %.2f, full power %.2f, middle %.2f" % [right, weak, wild, middle])
	check(right > 0.6 and right < 0.92, "The right power into the corner is usually a goal")
	check(weak < 0.35 and wild < right - 0.2 and middle < right - 0.15, "Too weak, too hard and straight at him are not")


func test_shootout() -> void:
	await fresh()
	game.knockout = true
	game.current_half = 4
	game.match_minute = 119.999
	var guard := 0
	var kept := true
	while not game.is_match_finished and guard < 12000:
		guard += 1
		await physics_frame
		if game.shootout.active and game.match_state in [S.PENALTY, S.PLAYING] and guard % 7 == 0:
			kept = kept and game.camera.goal_view != 0.0
		if game.match_state == S.PENALTY and game.events.awaiting_kick:
			await hold(KEY_D if randf() < 0.5 else KEY_A, 40)
			await hold(KEY_R, 45)
	check(game.is_match_finished and game.shootout.goals("Home") != game.shootout.goals("Away"), "Shoot-out to the end %s" % game.shootout.score_text())
	check(kept, "The camera stays behind the takers all the time")
	await wait(5)
	check(game.camera.goal_view == 0.0 and not game.penalty_mark.visible, "Afterwards everything is normal")
