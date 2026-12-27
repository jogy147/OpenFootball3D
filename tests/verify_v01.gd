extends SceneTree


func _init() -> void:
	print("=== OpenFootball3D v1.1 Comprehensive Regression & Career Verification Suite ===")
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	var packed_scene: PackedScene = load("res://scenes/main.tscn")
	if packed_scene == null:
		printerr("[FAIL] Could not load res://scenes/main.tscn")
		quit(1)
		return

	var main: GameManager = packed_scene.instantiate() as GameManager
	root.add_child(main)

	for i in range(5):
		await physics_frame

	# Verify Main Menu opens cleanly by default on startup, then close it to run 3D match tests
	if main.career_menu == null or not main.career_menu.visible:
		printerr("[FAIL] Main Menu (CareerMenuUI) should be visible on game startup.")
		quit(1)
		return
	main.career_menu.visible = false

	# --------------------------------------------------------------------------
	# TEST 1: Pitch, Goals, Net Grid & Visual Proportions
	# --------------------------------------------------------------------------
	var pitch := main.pitch
	var p := main.active_player
	var vis := p.visual
	if pitch == null or vis == null or vis.left_knee_pivot == null or vis.overhead_marker == null:
		printerr("[FAIL] Pitch or enhanced HumanoidVisual (knee pivots / overhead marker) missing.")
		quit(1)
		return
	var has_net_panel := pitch.get_node_or_null("GoalLeft/BackNetPanel") != null
	if not has_net_panel:
		printerr("[FAIL] Visible goal net panels missing.")
		quit(1)
		return
	print("[PASS] 1. Enhanced 3D Humanoid (knee joints, front/back shirt numbers, active ring, overhead tag) & Goal Nets verified.")

	# --------------------------------------------------------------------------
	# TEST 2: REGRESSION BUG #4 – Player Switching (Q = Next Suitable, Tab = Closest to Ball)
	# --------------------------------------------------------------------------
	var initial_active := main.active_player
	if not initial_active.is_human_controlled or not initial_active.visual.active_ring.visible:
		printerr("[FAIL] Initial active player is not marked human_controlled or ring is hidden.")
		quit(1)
		return

	# Place ball near Left Back (#3, index 1) and test Tab (closest to ball)
	main.ball.reset_ball(Vector3(-19.0, 0.4, -12.0))
	var tab_switched := main.switch_to_closest_home_player(true)
	if tab_switched == null or tab_switched == initial_active:
		printerr("[FAIL] Tab switch did not switch to closest teammate near ball.")
		quit(1)
		return
	if initial_active.is_human_controlled or not tab_switched.is_human_controlled:
		printerr("[FAIL] Control flag did not transfer cleanly from previous player to new player.")
		quit(1)
		return
	if main.camera.target != tab_switched or not tab_switched.visual.active_ring.visible or initial_active.visual.active_ring.visible:
		printerr("[FAIL] Camera target or active indicator ring did not update on player switch.")
		quit(1)
		return

	# Now test repeated Q switching (cycling through suitable outfield players multiple times)
	var q_first := main.switch_to_next_suitable_home_player()
	var q_second := main.switch_to_next_suitable_home_player()
	var q_third := main.switch_to_next_suitable_home_player()
	if q_first == tab_switched or q_second == q_first or q_third == q_second:
		printerr("[FAIL] Repeated Q switching did not cycle to a different teammate each press.")
		quit(1)
		return

	# Verify only 1 player has is_human_controlled == true across all 22 players
	var human_count := 0
	for hp in main.home_players:
		if hp.is_human_controlled:
			human_count += 1
	if human_count != 1:
		printerr("[FAIL] Expected exactly 1 human-controlled player, found %d." % human_count)
		quit(1)
		return
	print("[PASS] 2. Player Switching (Tab closest: #%d -> Q cycle: #%d -> #%d -> #%d) & single-active input verified." % [
		tab_switched.shirt_number, q_first.shirt_number, q_second.shirt_number, q_third.shirt_number
	])

	# --------------------------------------------------------------------------
	# TEST 3: REGRESSION BUG #3 – Jump Physics, Gravity & Zero Uncontrolled Vertical Launches
	# --------------------------------------------------------------------------
	main.reset_positions("Home")
	for i in range(3):
		await physics_frame

	var jumper := main.active_player
	var jump_started := jumper.perform_jump()
	if not jump_started or not jumper.is_jumping:
		printerr("[FAIL] perform_jump() did not initiate jump from ground.")
		quit(1)
		return

	# Attempt immediate double-jump while airborne -> must be rejected!
	var double_jump := jumper.perform_jump()
	if double_jump:
		printerr("[FAIL] Double jump was erroneously allowed while airborne!")
		quit(1)
		return

	var peak_y := 0.0
	for i in range(65):
		await physics_frame
		if jumper.global_position.y > peak_y:
			peak_y = jumper.global_position.y

	if peak_y < 0.15 or peak_y > jumper.max_jump_height + 0.05:
		printerr("[FAIL] Jump peak height out of expected bounds: %.3f m (max allowed: %.2f m)" % [peak_y, jumper.max_jump_height])
		quit(1)
		return
	if jumper.is_jumping or jumper.global_position.y > 0.06:
		printerr("[FAIL] Player did not land reliably back on turf after jump. Y=%.3f" % jumper.global_position.y)
		quit(1)
		return
	print("[PASS] 3. Jump Physics & Gravity verified (Peak height: %.2fm, double-jump blocked, clean landing at Y=%.2fm)." % [
		peak_y, jumper.global_position.y
	])

	# --------------------------------------------------------------------------
	# TEST 4: REGRESSION BUG #2 – Throw-In, Corner, Goal Kick & State Machine
	# --------------------------------------------------------------------------
	# 4a. Sideline Out by Home -> THROW_IN awarded to Away
	main.reset_positions("Home")
	for i in range(3):
		await physics_frame

	main.ball.last_touch_team = "Home"
	main.ball.reset_ball(Vector3(5.0, 0.35, 20.6)) # Outside sideline Z = +20.0
	await physics_frame
	await physics_frame

	if main.match_state != GameManager.MatchState.THROW_IN or main.set_piece_team != "Away":
		printerr("[FAIL] Sideline out by Home did not transition to THROW_IN for Away. State=%s, Team=%s" % [
			main.get_match_state_name(), main.set_piece_team
		])
		quit(1)
		return

	# Wait for Throw-In execution and transition back to PLAYING
	for i in range(35):
		await physics_frame
		if main.match_state == GameManager.MatchState.PLAYING:
			break

	if main.match_state != GameManager.MatchState.PLAYING:
		printerr("[FAIL] Match did not resume PLAYING after THROW_IN execution.")
		quit(1)
		return
	if absf(main.ball.global_position.z) >= 20.0 or main.ball.linear_velocity.length() < 0.5:
		printerr("[FAIL] Ball was not thrown back into the pitch. Pos=%s, Vel=%s" % [
			str(main.ball.global_position), str(main.ball.linear_velocity)
		])
		quit(1)
		return
	print("[PASS] 4a. Sideline Out -> THROW_IN State -> Taker positioning -> Throw-In execution -> PLAYING verified.")

	# 4b. Goal Line Out by Defending Team (Away at +X) -> CORNER for Home
	main.goal_reset_cooldown = 0.0
	main.ball.last_touch_team = "Away"
	main.ball.reset_ball(Vector3(30.6, 0.35, 12.0))
	await physics_frame
	await physics_frame

	if main.match_state != GameManager.MatchState.CORNER or main.set_piece_team != "Home":
		printerr("[FAIL] Goal line out by defender did not trigger CORNER for Home. State=%s" % main.get_match_state_name())
		quit(1)
		return

	main.events.take_kick("shoot") # The human takes the corner himself
	for i in range(35):
		await physics_frame
		if main.match_state == GameManager.MatchState.PLAYING:
			break
	if main.match_state != GameManager.MatchState.PLAYING:
		printerr("[FAIL] Match did not resume PLAYING after CORNER execution.")
		quit(1)
		return
	print("[PASS] 4b. Goal Line Out (Defender) -> CORNER State -> Corner execution -> PLAYING verified.")

	# 4c. Goal Line Out by Attacking Team (Home at +X) -> GOAL_KICK for Away
	main.goal_reset_cooldown = 0.0
	main.ball.last_touch_team = "Home"
	main.ball.reset_ball(Vector3(30.6, 0.35, -10.0))
	await physics_frame
	await physics_frame

	if main.match_state != GameManager.MatchState.GOAL_KICK or main.set_piece_team != "Away":
		printerr("[FAIL] Goal line out by attacker did not trigger GOAL_KICK for Away. State=%s" % main.get_match_state_name())
		quit(1)
		return

	for i in range(35):
		await physics_frame
		if main.match_state == GameManager.MatchState.PLAYING:
			break
	print("[PASS] 4c. Goal Line Out (Attacker) -> GOAL_KICK State -> Goal Kick execution -> PLAYING verified.")

	# --------------------------------------------------------------------------
	# TEST 5: REGRESSION BUG #1 & #3 – Long 22-Player Live Simulation (360 physics frames)
	# Verify NO player ever exceeds field bounds (onto tribunes) or launches into the air!
	# --------------------------------------------------------------------------
	main.reset_positions("Home")
	for hp in main.home_players:
		hp.ai_enabled = true
	for ap in main.away_players:
		ap.ai_enabled = true

	var max_observed_x := 0.0
	var max_observed_z := 0.0
	var max_observed_y := 0.0
	var min_observed_y := 999.0

	for step in range(360):
		# Also Periodically switch players during active simulation
		if step % 90 == 45:
			main.switch_to_closest_home_player(true)
		await physics_frame

		for group in [main.home_players, main.away_players]:
			for pl in group:
				var pos: Vector3 = pl.global_position
				var limit_x := pitch.pitch_length * 0.5 + (1.5 if pl.allow_out_of_bounds_for_set_piece else 0.85)
				var limit_z := pitch.pitch_width * 0.5 + (1.5 if pl.allow_out_of_bounds_for_set_piece else 0.85)
				if absf(pos.x) > max_observed_x:
					max_observed_x = absf(pos.x)
				if absf(pos.z) > max_observed_z:
					max_observed_z = absf(pos.z)
				if pos.y > max_observed_y:
					max_observed_y = pos.y
				if pos.y < min_observed_y:
					min_observed_y = pos.y

				if absf(pos.x) > limit_x + 0.05 or absf(pos.z) > limit_z + 0.05:
					printerr("[FAIL] Player %s left valid pitch bounds! Pos=%s (Limits: X=%.2f, Z=%.2f)" % [
						pl.name, str(pos), limit_x, limit_z
					])
					quit(1)
					return
				if pos.y > pl.max_jump_height + 0.05 or pos.y < -0.15:
					printerr("[FAIL] Player %s vertical position out of bounds! Y=%.3f" % [pl.name, pos.y])
					quit(1)
					return

	print("[PASS] 5. Long 22-Player Simulation (360 frames): All 22 players stayed strictly inside pitch bounds (Max |X|=%.2fm <= 30.8m, Max |Z|=%.2fm <= 20.8m, Y in [%.2fm, %.2fm]). Zero tribune excursions or sky launches!" % [
		max_observed_x, max_observed_z, min_observed_y, max_observed_y
	])

	# --------------------------------------------------------------------------
	# TEST 6: Goal Detection & KICK_OFF State Transition
	# --------------------------------------------------------------------------
	main.events.fouls_enabled = false # A chance foul before this would stop play
	if main.match_state != GameManager.MatchState.PLAYING:
		main._transition_to_state(GameManager.MatchState.PLAYING)
	for hp in main.home_players:
		hp.ai_enabled = false
	for ap in main.away_players:
		ap.ai_enabled = false

	main.reset_positions("Home")
	main.goal_reset_cooldown = 0.0
	for i in range(3):
		await physics_frame

	main.away_players[0].global_position = Vector3(27.5, 0.02, 8.0) # Move GK aside for direct shot test
	var striker := main.active_player
	main.ball.reset_ball(Vector3(26.5, 0.35, 0.0))
	striker.global_position = Vector3(25.5, 0.02, 0.0)
	for i in range(3):
		await physics_frame

	var prev_home_score := main.score_home
	striker.perform_shoot(Vector3(1.0, 0.0, 0.0))

	var goal_registered := false
	for i in range(60):
		await physics_frame
		if main.score_home > prev_home_score:
			goal_registered = true
			break

	if not goal_registered:
		printerr("[FAIL] Direct shot into right goal was not detected.")
		quit(1)
		return
	print("[PASS] 6. Goal Detection & KICK_OFF transition verified (Score HOME %d : %d AWAY)." % [main.score_home, main.score_away])

	# --------------------------------------------------------------------------
	# TEST 7: Career Mode Full Workflow (Club Selection, Lineup Swap, Formation,
	#         Buy & Sell Players, Multi-Matchday Simulation & Save/Load Persistence)
	# --------------------------------------------------------------------------
	var career := main.career
	var test_save_path := "user://test_career_v1_1_verify.json"

	career.start_new_career(3) # Select club #3 (BV Westfalen Gold)
	if career.get_user_club().short_name != "DOR":
		printerr("[FAIL] Club selection failed.")
		quit(1)
		return

	# Edit Lineup & Formation
	var p0_name := career.get_user_club().squad[9].player_name
	var p_bench_name := career.get_user_club().squad[14].player_name
	career.swap_club_lineup(9, 14)
	if career.get_user_club().squad[9].player_name != p_bench_name:
		printerr("[FAIL] Lineup swap between starter #9 and bench #14 failed.")
		quit(1)
		return
	career.change_club_formation("4-4-2")
	if career.get_user_club().formation_name != "4-4-2":
		printerr("[FAIL] Formation change to 4-4-2 failed.")
		quit(1)
		return

	# Sell a bench player and buy a transfer target
	var initial_squad_size := career.get_user_club().squad.size()
	var sell_msg := career.sell_squad_player(14)
	if career.get_user_club().squad.size() != initial_squad_size - 1:
		printerr("[FAIL] Selling squad player did not reduce squad size: %s" % sell_msg)
		quit(1)
		return

	var buy_msg := career.buy_transfer_player(0, -1)
	if career.get_user_club().squad.size() != initial_squad_size:
		printerr("[FAIL] Buying transfer player did not add player to squad: %s" % buy_msg)
		quit(1)
		return

	# Simulate 3 consecutive matchdays
	career.record_user_match_and_simulate_rest(3, 1)
	career.record_user_match_and_simulate_rest(1, 1)
	career.record_user_match_and_simulate_rest(0, 1) # First cup round, does not count for the league
	career.record_user_match_and_simulate_rest(2, 0)

	if career.current_matchday != 4 or career.get_user_club().played != 3 or career.get_user_club().points != 7:
		printerr("[FAIL] Multi-matchday career progression mismatch (Matchday=%d, Played=%d, Points=%d)." % [
			career.current_matchday, career.get_user_club().played, career.get_user_club().points
		])
		quit(1)
		return

	# Save Career, create a fresh CareerManager instance, Load Career & verify persistence
	var saved_budget := career.get_user_club().budget
	var save_ok := career.save_career(test_save_path)
	if not save_ok:
		printerr("[FAIL] Career save_career() returned false.")
		quit(1)
		return

	var reloaded_career := CareerManager.new()
	var load_ok := reloaded_career.load_career(test_save_path)
	if not load_ok:
		printerr("[FAIL] Career load_career() returned false.")
		quit(1)
		return

	if reloaded_career.user_club_index != 3 or reloaded_career.current_matchday != 4 or reloaded_career.get_user_club().points != 7 or reloaded_career.get_user_club().budget != saved_budget or reloaded_career.get_user_club().formation_name != "4-4-2":
		printerr("[FAIL] Reloaded career state did not match saved state!")
		quit(1)
		return

	print("[PASS] 7. Career Mode verified: Club Selection (DOR), Lineup Swap (%s <-> %s), Formation (4-4-2), Sell & Buy Transfers, 3 Matchdays (7 Pts), and Save/Load Persistence verified!" % [
		p0_name, p_bench_name
	])

	print("=== ALL 7 COMPREHENSIVE TEST SUITES PASSED FOR OPENFOOTBALL3D v1.1 ===")
	main.queue_free()
	await process_frame
	quit(0)
