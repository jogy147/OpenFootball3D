extends SceneTree

func _init() -> void:
	call_deferred("_run")

func require_ok(condition: bool, message: String) -> bool:
	if not condition:
		printerr("[FAIL] ", message)
		quit(1)
	return condition

func button(index: JoyButton, down: bool, device_id: int = 0) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device_id
	event.button_index = index
	event.pressed = down
	root.push_input(event)

func tap(index: JoyButton, device_id: int = 0) -> void:
	button(index, true, device_id)
	button(index, false, device_id)

func axis(index: JoyAxis, value: float, device_id: int = 0) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device_id
	event.axis = index
	event.axis_value = value
	root.push_input(event)

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(main)
	await physics_frame
	# All menu operations via the viewport, including team selection.
	tap(JOY_BUTTON_DPAD_DOWN)
	if not require_ok(root.gui_get_focus_owner().name == "BtnFriendlyMatch", "Initial gamepad focus"): return
	tap(JOY_BUTTON_A)
	var prepare := main.career_menu.preparation
	if not require_ok(prepare.visible and root.gui_get_focus_owner() == prepare.club_select, "A opens the team selection"): return
	var first := prepare.club_select.selected
	tap(JOY_BUTTON_DPAD_RIGHT)
	if not require_ok(prepare.club_select.selected != first, "Team selection with D-pad"): return
	for i in range(16):
		if root.gui_get_focus_owner().name == "BtnKickOff":
			break
		tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not require_ok(root.gui_get_focus_owner().name == "BtnKickOff", "Focus kick-off"): return
	main.pre_match_enabled = false # The walk-out (1.7) has its own test
	tap(JOY_BUTTON_A)
	if not require_ok(not main.career_menu.visible and main.is_friendly_match, "A starts friendly match"): return
	for p in main.home_players + main.away_players:
		p.ai_enabled = false
	main.match_speed_minutes_per_sec = 0.0
	axis(JOY_AXIS_LEFT_X, 0.12)
	if not require_ok(main.controller_movement() == Vector2.ZERO, "Stick drift suppressed"): return
	axis(JOY_AXIS_LEFT_X, 0.6)
	var direction := main.controller_movement()
	if not require_ok(direction.x > 0.4 and direction.x < 0.6 and is_zero_approx(direction.y), "Proportional analog speed"): return
	var before := main.active_player.global_position
	for i in range(20):
		await physics_frame
	if not require_ok(main.active_player.global_position.x > before.x + 0.2, "Real player moves with stick"): return
	axis(JOY_AXIS_LEFT_Y, 1.0)
	axis(JOY_AXIS_LEFT_X, 1.0)
	if not require_ok(main.controller_movement().length() <= 1.001, "Diagonal speed capped"): return
	axis(JOY_AXIS_LEFT_X, 0)
	axis(JOY_AXIS_LEFT_Y, 0)
	button(JOY_BUTTON_DPAD_LEFT, true)
	if not require_ok(main.controller_movement() == Vector2.LEFT, "D-pad movement"): return
	button(JOY_BUTTON_RIGHT_SHOULDER, true)
	if not require_ok(main.controller_sprinting(), "RB sprint held"): return
	var stamina := main.active_player.current_stamina
	for i in range(25):
		await physics_frame
	if not require_ok(main.active_player.current_stamina < stamina, "Sprint consumes player stamina"): return
	button(JOY_BUTTON_RIGHT_SHOULDER, false)
	if not require_ok(not main.controller_sprinting(), "RB sprint release"): return
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.8)
	if not require_ok(main.controller_sprinting(), "RT alternative sprint"): return
	axis(JOY_AXIS_TRIGGER_RIGHT, 0)
	button(JOY_BUTTON_DPAD_LEFT, false)
	if not require_ok(main.controller_movement() == Vector2.ZERO and not main.controller_sprinting(), "Controls neutral after release"): return
	print("[PASS] Menu start, team selection, radial deadzone, proportional player movement, D-pad, sprint and release.")

	for action in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X]:
		main.reset_positions()
		main.match_state = GameManager.MatchState.PLAYING
		main.active_player.tackle_cooldown = 0.0
		main.active_player.global_position = Vector3(-1, 0.02, 0)
		main.ball.reset_ball(Vector3(0, 0.35, 0))
		main.ball.last_touch_player = null
		tap(action)
		if not require_ok(main.ball.last_touch_player == main.active_player, "Pass/shoot/tackle button %s" % action): return
	main.active_player.is_jumping = false
	main.active_player.jump_cooldown = 0.0
	tap(JOY_BUTTON_Y)
	if not require_ok(main.active_player.is_jumping, "Y jumps"): return
	main.ball.reset_ball(Vector3(0, 0.35, 0)) # Since 2.4.3 nobody switches away from his own ball
	var previous := main.active_player
	tap(JOY_BUTTON_LEFT_SHOULDER)
	if not require_ok(main.active_player != previous, "LB closest player"): return
	previous = main.active_player
	tap(JOY_BUTTON_BACK)
	if not require_ok(main.active_player != previous, "Back cycles player"): return
	main.match_state = GameManager.MatchState.CORNER
	main.ball.last_touch_player = null
	tap(JOY_BUTTON_B)
	if not require_ok(main.ball.last_touch_player == null, "Shot blocked during corner"): return
	main.match_state = GameManager.MatchState.PLAYING
	tap(JOY_BUTTON_START)
	await process_frame
	if not require_ok(main.career_menu.visible, "Start opens menu"): return
	main.career_menu.show_tab(CareerMenuUI.ScreenTab.SETTINGS)
	main.career_menu.controller_focus_first()
	var replay_toggle := main.career_menu.settings_panel.find_child("GoalReplayToggle", true, false) as CheckButton
	# Navigate by gamepad focus, not mouse click.
	for i in range(40):
		if root.gui_get_focus_owner() != replay_toggle:
			tap(JOY_BUTTON_RIGHT_SHOULDER)
	if not require_ok(root.gui_get_focus_owner() == replay_toggle, "Settings focus reached"): return
	tap(JOY_BUTTON_A)
	if not require_ok(not main.goal_presentation_enabled, "A toggles replay setting"): return
	tap(JOY_BUTTON_A)
	if not require_ok(main.goal_presentation_enabled, "A enables replay setting"): return
	axis(JOY_AXIS_LEFT_X, 1)
	if not require_ok(main.controller_movement() == Vector2.ZERO, "Movement blocked with menu open"): return
	axis(JOY_AXIS_LEFT_X, 0)
	tap(JOY_BUTTON_B)
	if not require_ok(main.career_menu.current_tab == CareerMenuUI.ScreenTab.MAIN_MENU, "B goes back"): return
	tap(JOY_BUTTON_START)
	if not require_ok(not main.career_menu.visible, "Start closes menu"): return
	print("[PASS] A/B/X/Y gameplay, LB/Back switching, corner guard, settings and menu pause.")

	main.reset_positions()
	main.goal_reset_cooldown = 0.0
	for i in range(50):
		await physics_frame
	main._on_goal_scored("Home", "test")
	tap(JOY_BUTTON_A)
	if not require_ok(main.match_state == GameManager.MatchState.GOAL_CELEBRATION, "The replay comes first, whatever is pressed"): return
	for i in range(200):
		await physics_frame
		if main.match_state == GameManager.MatchState.GOAL_REPLAY: break
	if not require_ok(main.match_state == GameManager.MatchState.GOAL_REPLAY, "Replay entered"): return
	if not require_ok(main.goal_banner.text.contains("Start"), "Controller replay hint"): return
	for i in range(25):
		await physics_frame
	tap(JOY_BUTTON_A)
	if not require_ok(main.match_state == GameManager.MatchState.KICK_OFF and main.score_home == 1, "A skips replay exactly once"): return
	main.match_state = GameManager.MatchState.PLAYING
	axis(JOY_AXIS_LEFT_X, 1)
	button(JOY_BUTTON_RIGHT_SHOULDER, true)
	axis(JOY_AXIS_LEFT_Y, 1, 1)
	if not require_ok(main.controller_movement() == Vector2.RIGHT, "Second controller does not steal focus"): return
	main._on_joy_connection_changed(0, false)
	if not require_ok(main.controller_movement() == Vector2.ZERO and not main.controller_sprinting() and not main.controller_prompt, "Disconnect clears all held input"): return
	axis(JOY_AXIS_LEFT_X, -1, 1)
	if not require_ok(main.controller_movement() == Vector2.LEFT and main.controller_prompt, "New controller accepted"): return
	main._send_key_tap(root, KEY_E)
	if not require_ok(not main.controller_prompt, "Keyboard restores keyboard HUD"): return
	print("[PASS] Replay skip, controller ownership, disconnect/reconnect, dynamic HUD and keyboard fallback.")
	quit(0)
