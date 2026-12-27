extends SceneTree

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	game.career_menu.visible = false
	game.is_friendly_match = true
	game.match_speed_minutes_per_sec = 0.0
	game.goal_presentation_enabled = false
	game.active_player.set_human_controlled(false)
	var owned_frames := 0
	var acquisitions := 0
	var team_changes := 0
	var last_owner: Node3D = null
	var last_team := ""
	var longest := 0.0
	var streak := 0.0
	var live_frames := 0
	var max_speed := 0.0
	for i in range(3600):
		await physics_frame
		if game.match_state != GameManager.MatchState.PLAYING: continue
		live_frames += 1
		var owner := game.ball.controlled_by as Player
		if owner != null:
			owned_frames += 1
			if owner != last_owner:
				acquisitions += 1
				if last_team != "" and last_team != owner.team_side: team_changes += 1
				last_team = owner.team_side
				streak = 0.0
			streak += 1.0 / 60.0
			longest = maxf(longest, streak)
		else: streak = 0.0
		last_owner = owner
		for p in game.home_players + game.away_players:
			max_speed = maxf(max_speed, Vector2(p.velocity.x, p.velocity.z).length())
	print("[FLOW] seconds=60 live_frames=",live_frames," possession_pct=",roundf(100.0*owned_frames/maxf(live_frames,1))," acquisitions=",acquisitions," team_changes=",team_changes," longest_possession_s=",longest," max_speed=",max_speed," goals=",game.score_home,":",game.score_away)
	if owned_frames < live_frames * 0.20 or acquisitions < 3 or longest < 0.85 or team_changes < 1:
		printerr("[FAIL] AI flow: insufficient sustained possession, acquisitions or team changes")
		quit(1)
		return
	print("[PASS] Autonomous match has sustained possession, deliberate releases and changes of possession.")
	quit(0)
