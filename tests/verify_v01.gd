extends SceneTree


func _init() -> void:
	print("=== OpenFootball3D v0.1 Headless Verification Suite ===")
	call_deferred("_run_verification")


func _run_verification() -> void:
	var packed_scene: PackedScene = load("res://scenes/main.tscn")
	if packed_scene == null:
		printerr("[FAIL] Could not load res://scenes/main.tscn")
		quit(1)
		return

	var main: GameManager = packed_scene.instantiate() as GameManager
	root.add_child(main)

	# Allow _ready() and initial physics setup
	for i in range(5):
		await physics_frame

	print("[INFO] Scene instantiated successfully.")

	# 1. Verify Pitch & Goals
	var pitch := main.pitch
	var has_left_goal := pitch.get_node_or_null("GoalLeft") != null
	var has_right_goal := pitch.get_node_or_null("GoalRight") != null
	if not has_left_goal or not has_right_goal:
		printerr("[FAIL] Pitch is missing GoalLeft or GoalRight nodes.")
		quit(1)
		return
	print("[PASS] 3D Pitch & two Goals verified (Length: %.1fm, Width: %.1fm)." % [pitch.pitch_length, pitch.pitch_width])

	# 2. Verify Player Movement & Camera Tracking
	var player := main.player
	var cam := main.camera
	var initial_player_pos := player.global_position
	var initial_cam_pos := cam.global_position

	player.simulated_input_dir = Vector2(1.0, 0.0)
	for i in range(15):
		await physics_frame
	player.simulated_input_dir = Vector2.ZERO

	var moved_distance := player.global_position.distance_to(initial_player_pos)
	var cam_moved_distance := cam.global_position.distance_to(initial_cam_pos)
	if moved_distance < 0.2:
		printerr("[FAIL] Player did not move as expected. Distance: ", moved_distance)
		quit(1)
		return
	if cam_moved_distance < 0.1:
		printerr("[FAIL] FollowCamera did not track player movement. Distance: ", cam_moved_distance)
		quit(1)
		return
	print("[PASS] Player movement (%.2fm) & FollowCamera tracking (%.2fm) verified." % [moved_distance, cam_moved_distance])

	# 3. Verify Passing Mechanics & Ball Physics
	var ball := main.ball
	main.reset_positions()
	for i in range(5):
		await physics_frame

	player.global_position = Vector3(-1.0, 0.1, 0.0)
	var pass_ok := player.perform_pass(Vector3(1.0, 0.0, 0.0))
	if not pass_ok:
		printerr("[FAIL] perform_pass() returned false when within interaction distance.")
		quit(1)
		return

	for i in range(15):
		await physics_frame

	if ball.global_position.x <= 0.2:
		printerr("[FAIL] Ball did not move forward after pass. Pos: ", ball.global_position)
		quit(1)
		return
	print("[PASS] Ball physics & Passing verified (Ball X after pass: %.2fm, Speed: %.2fm/s)." % [ball.global_position.x, ball.linear_velocity.length()])

	# 4. Verify Shooting & Goal Detection (Home scores in Right Goal)
	main.reset_positions()
	for i in range(5):
		await physics_frame

	# Place ball and player in front of the right goal (x = 30.0 is goal line)
	ball.reset_ball(Vector3(26.5, 0.4, 0.0))
	player.global_position = Vector3(25.5, 0.1, 0.0)
	for i in range(3):
		await physics_frame

	var shoot_ok := player.perform_shoot(Vector3(1.0, 0.0, 0.0))
	if not shoot_ok:
		printerr("[FAIL] perform_shoot() returned false.")
		quit(1)
		return

	var goal_detected := false
	for i in range(60):
		await physics_frame
		if main.score_home >= 1:
			goal_detected = true
			break

	if not goal_detected:
		printerr("[FAIL] Goal was not detected after shooting into GoalRightDetector. Ball pos: ", ball.global_position)
		quit(1)
		return

	print("[PASS] Shooting & Goal detection verified! Score updated to HOME %d : %d AWAY." % [main.score_home, main.score_away])
	print("=== ALL TESTS PASSED FOR OPENFOOTBALL3D v0.1 ===")
	main.queue_free()
	await process_frame
	quit(0)
