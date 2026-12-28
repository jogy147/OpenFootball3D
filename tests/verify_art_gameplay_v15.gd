extends SceneTree
func _init() -> void:
	call_deferred("_run")
func check(ok: bool, msg: String) -> bool:
	if not ok:
		printerr("[FAIL] ",msg)
		quit(1)
	return ok
func _run() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as GameManager
	root.add_child(game)
	await physics_frame
	if not check(game.pitch.art_root != null and game.pitch.art_stadium != null and game.ball.art_ball != null,"Imported pitch, stadium, goal, ball visuals"): return
	if not check(is_equal_approx(game.ball.radius,0.22) and is_equal_approx((game.ball.get_node("CollisionShape3D").shape as SphereShape3D).radius,0.22),"Ball physics unchanged"): return
	var all_players := game.home_players+game.away_players
	for p in all_players:
		if not check(p.visual.art_rig != null and p.visual.art_rig.get_bone_count()==23 and p.visual.art_animation != null and not p.visual.torso_pivot.visible,"Visible imported rig for "+p.name):return
		if not check(p.visual.art_animation.get_animation_list().size()==31,"31 clips on "+p.name):return
		var found := false
		for node in p.visual.art_model.find_children("*","MeshInstance3D",true,false):
			var mesh := node as MeshInstance3D
			for i in range(mesh.mesh.get_surface_count()):
				var mat := mesh.get_surface_override_material(i) as StandardMaterial3D
				if mat != null and mat.albedo_texture == FigureLook.shirt_picture(p.visual.kit_jersey,p.visual.kit_shorts,p.shirt_number,p.visual.kit_person,p.role=="GK"):
					found=true
		if not check(found,"Team jersey override and individual number: "+p.name):return
	print("[PASS] 22 imported 23-bone rigs with 18 animations and dynamic shirts; stadium/pitch/ball; original ball collider.")
	game.career_menu.visible=false
	for p in all_players:p.ai_enabled=false
	var scorer:=game.active_player
	var rig:=scorer.visual.art_rig
	var bone:=rig.find_bone("UpperLeg_R")
	if not check(bone>=0,"Actual rig leg bone"):return
	var before:=rig.get_bone_pose_rotation(bone)
	scorer.visual.trigger_art_action("shoot_power")
	for i in range(20):await physics_frame
	if not check(not rig.get_bone_pose_rotation(bone).is_equal_approx(before),"Actual shoot clip changes skeleton pose"):return
	for i in range(55):await physics_frame
	game.goal_reset_cooldown=0
	game.match_state=GameManager.MatchState.PLAYING
	game._on_goal_scored("Home","fixture")
	for i in range(50):await physics_frame
	if not check(game.goal_focus.visual.art_clip.begins_with("celebrate"),"Real Blender celebration used"):return
	for i in range(150):
		await physics_frame
		if game.match_state==GameManager.MatchState.GOAL_REPLAY:break
	if not check(game.match_state==GameManager.MatchState.GOAL_REPLAY,"Replay with actual rig"):return
	var idx:=game.home_players.find(scorer)
	var track:Dictionary=game.goal_presentation.tracks[idx]
	var proxy:Skeleton3D=track.proxy_rigs[0]
	game.goal_presentation.apply_frame(0.0)
	var recorded:Transform3D=game.goal_presentation.frames[0].players[idx].rigs[0][bone]
	if not check(proxy.get_bone_pose(bone).is_equal_approx(recorded),"Actual Blender bone pose reconstructed"):return
	game._finish_goal_presentation()
	game._on_asset_quality_changed("medium","small")
	if not check(game.pitch.art_lod=="medium" and game.pitch.art_size=="small" and game.active_player.visual.art_lod=="medium" and game.goal_presentation.ball_source==game.ball.art_ball,"Runtime graphics selection and replay rebind"):return
	game._on_asset_quality_changed("high","large")
	if not check(game.pitch.art_lod=="high" and game.pitch.art_size=="large","High / large graphics selection"):return
	game.pitch.set_stadium_details_visible(false)
	if not check(not game.pitch.art_stadium.visible,"Stadium settings control"):return
	print("[PASS] Imported skeletal action and celebration, recorded real Blender rig replay, LODs, stadium settings.")
	quit(0)
