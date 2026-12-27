extends SceneTree

func _init() -> void:
	call_deferred("_run")

func require_ok(condition: bool, message: String) -> bool:
	if not condition:
		printerr("[FAIL] ", message)
		quit(1)
	return condition

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(main)
	await physics_frame
	main.career_menu.visible = false
	main.is_friendly_match = true
	main.match_speed_minutes_per_sec = 0.25
	for p in main.home_players + main.away_players:
		p.ai_enabled = false
	main.reset_positions()
	main.away_players[0].global_position = Vector3(27.5, 0.02, 8)
	var scorer := main.active_player
	var future_rig := Skeleton3D.new()
	future_rig.name = "FootballPlayerRigTest"
	scorer.visual.add_child(future_rig)
	for i in range(23):
		future_rig.add_bone("Bone%d" % i)
		if i > 0:
			future_rig.set_bone_parent(i, i - 1)
	main.goal_presentation.configure(main.home_players + main.away_players, main.ball)
	future_rig.set_bone_pose_rotation(12, Quaternion(Vector3.RIGHT, 0.3))
	scorer.global_position = Vector3(25.5, 0.02, 0)
	main.ball.reset_ball(Vector3(26.5, 0.35, 0))
	for f in range(90):
		await physics_frame
	future_rig.set_bone_pose_rotation(12, Quaternion(Vector3.RIGHT, 1.1))
	if not require_ok(scorer.perform_shoot(Vector3.RIGHT), "Actual shot accepted"): return
	for f in range(90):
		await physics_frame
		if main.match_state == GameManager.MatchState.GOAL_CELEBRATION: break
	if not require_ok(main.match_state == GameManager.MatchState.GOAL_CELEBRATION and main.score_home == 1, "Real goal starts celebration"): return
	if not require_ok(main.goal_focus == scorer and main.goal_banner.text.contains(str(scorer.shirt_number)), "Correct credited player"): return
	var clock := main.match_minute
	var live_position := scorer.global_position
	main._on_goal_scored("Home", "duplicate callback")
	if not require_ok(main.score_home == 1, "Duplicate goal event ignored"): return
	for f in range(50):
		await physics_frame
	if not require_ok(absf(scorer.visual.left_arm_pivot.rotation.z) > 1.8, "Actual raised-arm celebration"): return
	if not require_ok(main.ball.freeze and not scorer.is_physics_processing(), "Live physics frozen"): return
	for f in range(180):
		await physics_frame
		if main.match_state == GameManager.MatchState.GOAL_REPLAY: break
	if not require_ok(main.match_state == GameManager.MatchState.GOAL_REPLAY, "Replay starts automatically"): return
	var replay := main.goal_presentation
	if not require_ok(replay.frames.size() > 5 and replay.duration() <= 8.001, "Recorded, bounded history"): return
	if not require_ok(replay.replay_root.get_child_count() == 23 and replay.replay_root.find_children("*", "PhysicsBody3D", true, false).is_empty(), "22 visual proxies and ball, no physics bodies"): return
	if not require_ok(not scorer.visual.visible and not replay.ball_source.visible, "Live visuals hidden"): return
	var first: Vector3 = replay.frames[0].ball.origin
	replay.apply_frame(0.0)
	if not require_ok(replay.ball_proxy.global_position.is_equal_approx(first), "Replay exactly reconstructs first recorded ball position"): return
	var last: Vector3 = replay.frames[-1].ball.origin
	replay.apply_frame(replay.duration())
	if not require_ok(replay.ball_proxy.global_position.is_equal_approx(last) and first.distance_to(last) > 1.0, "Replay reconstructs actual goal scene, not synthetic shot"): return
	var scorer_track := main.home_players.find(scorer)
	var proxy_rig: Skeleton3D = replay.tracks[scorer_track].proxy.get_node("FootballPlayerRigTest") as Skeleton3D
	if not require_ok(proxy_rig.get_bone_count() == 23 and proxy_rig.get_bone_pose_rotation(12).is_equal_approx(Quaternion(Vector3.RIGHT, 1.1)), "23-bone skeleton pose captured at goal"): return
	replay.apply_frame(0.0)
	if not require_ok(proxy_rig.get_bone_pose_rotation(12).is_equal_approx(Quaternion(Vector3.RIGHT, 0.3)), "23-bone skeleton pose reconstructed at start"): return
	var first_player: Transform3D = replay.frames[0].players[0].world
	if not require_ok(replay.tracks[0].proxy.global_transform.is_equal_approx(first_player), "Replay reconstructs player transforms"): return
	for f in range(30):
		await physics_frame
	if not require_ok(scorer.global_position.is_equal_approx(live_position) and is_equal_approx(main.match_minute, clock) and main.score_home == 1, "Clock, score and live body unchanged during replay"): return
	# Key skip via actual viewport input.
	main._send_key_tap(root, KEY_SPACE)
	await physics_frame
	await physics_frame
	if not require_ok(main.match_state == GameManager.MatchState.KICK_OFF and main.set_piece_team == "Away", "Skip restarts for conceding team"): return
	if not require_ok(scorer.visible and scorer.visual.visible and replay.replay_root == null and replay.ball_source.visible and not main.ball.freeze, "Live world and visibility restored"): return
	if not require_ok(main.set_piece_taker.team_side == "Away" and main.set_piece_receiver.team_side == "Away", "Fresh kickoff taker and receiver"): return
	for f in range(60):
		await physics_frame
		if main.match_state == GameManager.MatchState.PLAYING: break
	if not require_ok(main.match_state == GameManager.MatchState.PLAYING and main.ball.linear_velocity.length() > 0.1, "Kickoff resumes live gameplay"): return
	print("[PASS] Real shot, correct scorer, animated celebration, 23 render-only proxies, exact recorded poses, frozen live match, duplicate rejection and keyboard skip.")

	# Second goal: complete replay naturally, including own-goal label.
	main.reset_positions()
	main.goal_reset_cooldown = 0
	main.ball.reset_ball(Vector3(-25, 0.35, 0))
	for f in range(45):
		await physics_frame
	main.ball.last_touch_player = scorer
	main.ball.reset_ball(Vector3(-30.8, 0.35, 0))
	for f in range(20):
		await physics_frame
		if main.match_state == GameManager.MatchState.GOAL_CELEBRATION: break
	if not require_ok(main.score_away == 1 and main.last_event_message.contains("Eigentor"), "Own-goal attribution"): return
	var saw_replay := false
	for f in range(800):
		await physics_frame
		if main.match_state == GameManager.MatchState.GOAL_REPLAY:
			saw_replay = true
		if main.match_state == GameManager.MatchState.PLAYING: break
	if not require_ok(saw_replay and main.match_state == GameManager.MatchState.PLAYING and main.score_home == 1 and main.score_away == 1, "Automatic replay completion returns to match once"): return
	print("[PASS] Away goal and own-goal attribution; replay completes automatically with correct score.")

	# Replay disabled: celebration still shown, then automatic kickoff.
	main.goal_presentation_enabled = false
	main.reset_positions()
	main.goal_reset_cooldown = 0.0
	for f in range(30):
		await physics_frame
	main._on_goal_scored("Home", "test")
	var disabled_saw_replay := false
	for f in range(250):
		await physics_frame
		if main.match_state == GameManager.MatchState.GOAL_REPLAY:
			disabled_saw_replay = true
		if main.match_state == GameManager.MatchState.PLAYING: break
	if not require_ok(not disabled_saw_replay and main.match_state == GameManager.MatchState.PLAYING and main.score_home == 2, "Disabled replay still restarts correctly"): return
	print("[PASS] User can disable replay without affecting scoring or kickoff.")

	# Long sample history never grows beyond eight seconds.
	replay.clear_history()
	for f in range(500):
		replay.record(0.05)
	if not require_ok(replay.duration() <= 8.0001 and replay.frames.size() <= 162, "Bounded replay history"): return
	print("[PASS] Eight-second rolling history remains bounded at 20 samples/s.")
	print("[PASS] Generic 23-bone Skeleton3D pose capture and reconstruction using a synthetic fixture (not AGY assets).")
	quit(0)
