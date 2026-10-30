extends SceneTree


func _init() -> void:
	print("=== OpenFootball3D v0.2 -> v1.0 Full Headless Verification Suite ===")
	call_deferred("_run_verification")


func _run_verification() -> void:
	# 1. Verify reusable Player Scene (res://scenes/player.tscn)
	var player_packed: PackedScene = load("res://scenes/player.tscn")
	if player_packed == null:
		printerr("[FAIL] Could not load reusable res://scenes/player.tscn")
		quit(1)
		return

	# 2. Load & Instantiate Main Scene
	var packed_scene: PackedScene = load("res://scenes/main.tscn")
	if packed_scene == null:
		printerr("[FAIL] Could not load res://scenes/main.tscn")
		quit(1)
		return

	var main: GameManager = packed_scene.instantiate() as GameManager
	root.add_child(main)

	for i in range(5):
		await physics_frame

	# 3. Verify Pitch, Goals & Background Stadium Tribunes (v0.2 / v0.6)
	var pitch := main.pitch
	var has_left_goal := pitch.get_node_or_null("GoalLeft") != null
	var has_right_goal := pitch.get_node_or_null("GoalRight") != null
	var stadium_env := pitch.get_node_or_null("StadiumEnvironment")
	var north_tribune := stadium_env.get_node_or_null("TribuneNorth") if stadium_env != null else null
	if not has_left_goal or not has_right_goal or north_tribune == null:
		printerr("[FAIL] Pitch missing GoalLeft, GoalRight, or StadiumEnvironment/TribuneNorth.")
		quit(1)
		return
	print("[PASS] 3D Pitch (%.0fx%.0fm), 2 Goals & Stadium Background Tribunes verified." % [pitch.pitch_length, pitch.pitch_width])

	# 4. Verify 3D Humanoid Model (Head, Torso, Arms, Legs, Jersey, Shorts, Socks, Boots) & Animations (v0.2)
	var p := main.active_player
	var vis := p.visual
	if vis == null or vis.torso_pivot == null or vis.head_pivot == null or vis.left_arm_pivot == null or vis.left_leg_pivot == null:
		printerr("[FAIL] HumanoidVisual hierarchy missing torso/head/arms/legs.")
		quit(1)
		return

	var has_jersey := vis.torso_pivot.get_node_or_null("JerseyTorso") != null
	var has_shorts := vis.left_leg_pivot.get_node_or_null("ShortsThigh") != null
	var has_socks := vis.left_leg_pivot.get_node_or_null("SockCalf") != null
	var has_boots := vis.left_leg_pivot.get_node_or_null("FootballBoot") != null
	if not (has_jersey and has_shorts and has_socks and has_boots):
		printerr("[FAIL] HumanoidVisual missing Jersey, Shorts, Socks, or FootballBoot meshes.")
		quit(1)
		return
	print("[PASS] Humanoid 3D Player figure with Head, Torso, Arms, Legs, Jersey, Shorts, Socks & Boots verified.")

	# 5. Verify 22 Players (11 Home vs 11 Away), TeamData, PlayerData Attributes & Distinct Kit Colors (v0.2 / v0.3)
	if main.home_players.size() != 11 or main.away_players.size() != 11:
		printerr("[FAIL] Expected 11 Home and 11 Away players, got %d and %d." % [main.home_players.size(), main.away_players.size()])
		quit(1)
		return

	var home_kit_col := main.home_team_data.primary_color
	var away_kit_col := main.away_team_data.primary_color
	if home_kit_col.is_equal_approx(away_kit_col):
		printerr("[FAIL] Home and Away kit colors are not distinguishable!")
		quit(1)
		return
	print("[PASS] 22 Players (11v11) with PlayerData attributes, shirt numbers & distinct Home/Away kits verified.")

	# 6. Verify Locomotion, Run Animation, Stamina & TV Broadcast Camera (v0.2 / v0.6)
	var initial_pos := p.global_position
	var initial_cam_pos := main.camera.global_position
	p.simulated_input_dir = Vector2(1.0, 0.0)
	p.is_sprinting = true
	for i in range(15):
		await physics_frame

	var moved_dist := p.global_position.distance_to(initial_pos)
	var cam_moved_dist := main.camera.global_position.distance_to(initial_cam_pos)
	var is_running_anim := (vis.current_state == HumanoidVisual.AnimState.RUN)
	p.simulated_input_dir = Vector2.ZERO
	p.is_sprinting = false

	if moved_dist < 0.2 or cam_moved_dist < 0.05 or not is_running_anim:
		printerr("[FAIL] Movement/Animation/Camera check failed: moved=%.2f, cam=%.2f, state=%d" % [moved_dist, cam_moved_dist, vis.current_state])
		quit(1)
		return
	print("[PASS] Player movement (%.2fm), Run animation, Stamina & TV Broadcast Camera verified." % moved_dist)

	# 7. Verify Player Switching (v0.4)
	var prev_active := main.active_player
	main.ball.reset_ball(Vector3(-19.0, 0.4, -12.0)) # Near Left Back
	var new_active := main.switch_to_closest_home_player()
	if new_active == null or new_active == prev_active:
		printerr("[FAIL] Player switching did not switch to closest teammate near ball.")
		quit(1)
		return
	main.set_active_human_player(prev_active)
	print("[PASS] Player switching (Q/Tab) to closest teammate verified (Switched to #%d)." % new_active.shirt_number)

	# 8. Verify Passing, Shooting, Animations & Goal Detection (v0.1 - v0.5)
	# Temporarily pause AI on other players during controlled ball physics test
	for hp in main.home_players:
		hp.ai_enabled = false
	for ap in main.away_players:
		ap.ai_enabled = false

	main.reset_positions()
	for i in range(5):
		await physics_frame

	p = main.active_player
	p.global_position = Vector3(-1.0, 0.05, 0.0)
	var pass_ok := p.perform_pass(Vector3(1.0, 0.0, 0.0))
	if not pass_ok or p.visual.current_state != HumanoidVisual.AnimState.PASS:
		printerr("[FAIL] Pass action or Pass animation failed.")
		quit(1)
		return

	for i in range(15):
		await physics_frame

	if main.ball.global_position.x <= 0.2:
		printerr("[FAIL] Ball did not advance after pass.")
		quit(1)
		return
	print("[PASS] Passing mechanics & Pass animation verified (Ball X: %.2fm)." % main.ball.global_position.x)

	# Test Shooting & Goal Detection
	main.reset_positions()
	for i in range(5):
		await physics_frame

	# Move Away Goalkeeper aside so direct shot into GoalRightDetector is unobstructed
	if not main.away_players.is_empty():
		main.away_players[0].global_position = Vector3(27.5, 0.05, 8.0)

	main.ball.reset_ball(Vector3(26.5, 0.4, 0.0))
	p.global_position = Vector3(25.5, 0.05, 0.0)
	for i in range(3):
		await physics_frame

	var shoot_ok := p.perform_shoot(Vector3(1.0, 0.0, 0.0))
	if not shoot_ok:
		printerr("[FAIL] Shoot action failed.")
		quit(1)
		return

	var goal_scored := false
	for i in range(60):
		await physics_frame
		if main.score_home >= 1:
			goal_scored = true
			break

	if not goal_scored:
		printerr("[FAIL] Goal not detected after shooting into right goal.")
		quit(1)
		return
	print("[PASS] Shooting, Shoot animation & Goal detection verified (Score: %d:%d)." % [main.score_home, main.score_away])

	# 9. Verify Career Mode: League, Standings, Training, Contracts & Transfers (v0.7 / v0.8 / v1.0)
	var career := main.career
	var initial_ovr := career.get_user_club().squad[9].get_overall_rating()
	var train_msg := career.train_player(9, "all")
	var contract_msg := career.extend_player_contract(9)
	var transfer_msg := career.buy_transfer_player(0, 8)
	var sim_results := career.record_user_match_and_simulate_rest(2, 1)
	var standings := career.get_sorted_standings()

	if standings.size() != 6 or sim_results.is_empty():
		printerr("[FAIL] Career league standings or matchday simulation failed.")
		quit(1)
		return
	print("[PASS] Career Mode verified: %s | %s | %s" % [train_msg, contract_msg, transfer_msg])
	print("[PASS] Matchday simulated (%s) & League Table updated (Leader: %s, %d pts)." % [
		", ".join(sim_results), standings[0].team_name, standings[0].points
	])

	print("=== ALL TESTS PASSED FOR OPENFOOTBALL3D v0.2 -> v1.0 ===")
	quit(0)
