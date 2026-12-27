extends SceneTree
## Automated Headless Godot 4 Verification Suite for OpenFootball3D Blender Assets.
## Run with: godot --headless --path /home/jogy/projekte/fussball-spiel -s res://tests/verify_blender_assets.gd

const EXPECTED_BONES := [
	"Root", "Hips", "Spine", "Spine1", "Chest", "Neck", "Head",
	"Shoulder_L", "UpperArm_L", "ForeArm_L", "Hand_L",
	"Shoulder_R", "UpperArm_R", "ForeArm_R", "Hand_R",
	"UpperLeg_L", "LowerLeg_L", "Foot_L", "Toe_L",
	"UpperLeg_R", "LowerLeg_R", "Foot_R", "Toe_R",
]

const EXPECTED_ANIMS := [
	"idle", "walk", "jog", "sprint", "turn_left", "turn_right",
	"pass_short", "shoot_power", "cross_corner", "throw_in",
	"tackle_slide", "header_jump",
	"gk_save_dive_left", "gk_save_dive_right", "gk_catch_high",
	"celebrate_knee_slide", "celebrate_fist_pump", "disappointment",
]

var failures: Array[String] = []
var passes: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("[PASS] ", msg)
	else:
		failures.append(msg)
		push_error("[FAIL] " + msg)
		print("[FAIL] ", msg)


func _compute_hierarchy_aabb(node: Node, parent_xform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var result := AABB()
	var has_any := false
	var cur_xform := parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var local_aabb := mi.mesh.get_aabb()
			var world_aabb := cur_xform * local_aabb
			result = world_aabb
			has_any = true
	for child in node.get_children():
		var ca := _compute_hierarchy_aabb(child, cur_xform)
		if ca.size.length_squared() > 1e-8:
			if has_any:
				result = result.merge(ca)
			else:
				result = ca
				has_any = true
	return result


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c, out)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var ap := _find_anim_player(c)
		if ap:
			return ap
	return null


func _load_scene(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		_check(false, "Resource missing: " + path)
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		_check(false, "Failed to load PackedScene: " + path)
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		_check(false, "Failed to instantiate: " + path)
		return null
	return inst


func _verify_mesh_materials(label: String, root: Node3D) -> int:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	_check(meshes.size() > 0, "%s has >= 1 MeshInstance3D (found %d)" % [label, meshes.size()])
	var total_surfaces := 0
	var mats_with_data := 0
	for mi in meshes:
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				total_surfaces += 1
				var mat := mi.mesh.surface_get_material(s)
				if mat != null:
					mats_with_data += 1
	_check(total_surfaces > 0 and mats_with_data == total_surfaces,
		"%s all %d surfaces have valid materials" % [label, total_surfaces])
	return meshes.size()


func _initialize() -> void:
	print("=== OpenFootball3D Godot Asset Verification Suite ===")

	# 1. Verify Pitch, Goals, Corner Flags, Football across all 3 LODs
	for lod in ["low", "medium", "high"]:
		var pitch := _load_scene("res://assets/pitch/pitch_60x40_%s.glb" % lod)
		if pitch:
			_verify_mesh_materials("pitch_%s" % lod, pitch)
			var aabb := _compute_hierarchy_aabb(pitch)
			_check(aabb.size.x >= 59.5 and aabb.size.z >= 39.5 and abs(aabb.position.y) < 0.5,
				"pitch_%s dimensions compatible with 60x40m (size=%s, min_y=%.3f)" % [lod, str(aabb.size), aabb.position.y])
			pitch.free()

		var goal := _load_scene("res://assets/pitch/goal_%s.glb" % lod)
		if goal:
			_verify_mesh_materials("goal_%s" % lod, goal)
			var aabb := _compute_hierarchy_aabb(goal)
			_check(aabb.size.z >= 7.0 and aabb.size.z <= 8.0 and aabb.size.y >= 2.35 and aabb.size.y <= 2.75,
				"goal_%s realistic 7.32x2.44m size (size=%s)" % [lod, str(aabb.size)])
			goal.free()

		var flag := _load_scene("res://assets/pitch/corner_flag_%s.glb" % lod)
		if flag:
			_verify_mesh_materials("corner_flag_%s" % lod, flag)
			var aabb := _compute_hierarchy_aabb(flag)
			_check(aabb.size.y >= 1.2 and aabb.size.y <= 2.0,
				"corner_flag_%s realistic height (size=%s)" % [lod, str(aabb.size)])
			flag.free()

		var ball := _load_scene("res://assets/pitch/football_%s.glb" % lod)
		if ball:
			_verify_mesh_materials("football_%s" % lod, ball)
			var aabb := _compute_hierarchy_aabb(ball)
			_check(abs(aabb.size.x - 0.22) < 0.03 and abs(aabb.size.y - 0.22) < 0.03 and abs(aabb.size.z - 0.22) < 0.03,
				"football_%s FIFA size-5 diameter ~0.22m (size=%s)" % [lod, str(aabb.size)])
			ball.free()

	# 2. Verify Stadiums (small/medium/large x low/medium/high) + modular props
	for st_size in ["small", "medium", "large"]:
		for lod in ["low", "medium", "high"]:
			var st := _load_scene("res://assets/stadium/stadium_%s_%s.glb" % [st_size, lod])
			if st:
				_verify_mesh_materials("stadium_%s_%s" % [st_size, lod], st)
				var aabb := _compute_hierarchy_aabb(st)
				_check(aabb.size.x >= 72.0 and aabb.size.z >= 52.0 and aabb.size.y >= 14.0,
					"stadium_%s_%s surrounds 60x40m pitch cleanly (size=%s)" % [st_size, lod, str(aabb.size)])
				st.free()

	for prop in ["team_bench", "player_tunnel", "floodlight_tower", "scoreboard", "ad_boards_ring"]:
		var p_inst := _load_scene("res://assets/stadium/%s_medium.glb" % prop)
		if p_inst:
			_verify_mesh_materials("%s_medium" % prop, p_inst)
			p_inst.free()

	# 3. Verify All Player Variants & Unified Skeleton
	var variants := [
		"player_base",
		"player_home_striker",
		"player_home_midfielder",
		"player_away_defender",
		"player_away_winger",
		"player_goalkeeper",
	]
	for vname in variants:
		for lod in ["low", "medium", "high"]:
			var p := _load_scene("res://assets/players/%s_%s.glb" % [vname, lod])
			if p:
				_verify_mesh_materials("%s_%s" % [vname, lod], p)
				var aabb := _compute_hierarchy_aabb(p)
				_check(aabb.size.y >= 1.65 and aabb.size.y <= 2.02 and aabb.position.y >= -0.08 and aabb.position.y <= 0.10,
					"%s_%s realistic ~1.80m grounded height (size_y=%.3f, min_y=%.3f)" % [vname, lod, aabb.size.y, aabb.position.y])
				var skel := _find_skeleton(p)
				_check(skel != null, "%s_%s has Skeleton3D" % [vname, lod])
				if skel:
					var bone_names: Array[String] = []
					for i in range(skel.get_bone_count()):
						bone_names.append(skel.get_bone_name(i))
					var all_present := true
					for req_b in EXPECTED_BONES:
						if not bone_names.has(req_b):
							all_present = false
							break
					_check(all_present and bone_names.size() == EXPECTED_BONES.size(),
						"%s_%s exact unified 23-bone skeleton (count=%d)" % [vname, lod, bone_names.size()])
				p.free()

	# 4. Verify Animation Library (all 18 named animations) + Cross-Player Reuse Test
	var anim_scene := _load_scene("res://assets/animations/football_animations_library.glb")
	if anim_scene:
		var anim_skel := _find_skeleton(anim_scene)
		_check(anim_skel != null and anim_skel.get_bone_count() == EXPECTED_BONES.size(),
			"animation library has unified 23-bone Skeleton3D")
		var ap := _find_anim_player(anim_scene)
		_check(ap != null, "animation library has AnimationPlayer")
		if ap:
			var found_anims := {}
			var shared_lib := AnimationLibrary.new()
			for lib_name in ap.get_animation_library_list():
				var lib := ap.get_animation_library(lib_name)
				for aname in lib.get_animation_list():
					var anim := lib.get_animation(aname)
					found_anims[String(aname)] = anim
					shared_lib.add_animation(aname, anim.duplicate(true))

			for req_a in EXPECTED_ANIMS:
				var ok: bool = found_anims.has(req_a) and found_anims[req_a].length > 0.1 and found_anims[req_a].get_track_count() > 0
				_check(ok, "animation '%s' present (len=%.2fs, tracks=%d)" % [
					req_a,
					found_anims[req_a].length if found_anims.has(req_a) else 0.0,
					found_anims[req_a].get_track_count() if found_anims.has(req_a) else 0,
				])

			# Live Reuse Test on 3 different player variants (Striker, Defender, Goalkeeper)!
			var reuse_targets := [
				{"path": "res://assets/players/player_home_striker_medium.glb", "anim": "shoot_power"},
				{"path": "res://assets/players/player_away_defender_medium.glb", "anim": "sprint"},
				{"path": "res://assets/players/player_goalkeeper_medium.glb", "anim": "gk_save_dive_left"},
			]
			for target in reuse_targets:
				var p := _load_scene(target["path"])
				if p:
					root.add_child(p)
					var skel := _find_skeleton(p)
					var test_ap := AnimationPlayer.new()
					p.add_child(test_ap)
					test_ap.root_node = NodePath("..")
					test_ap.add_animation_library("", shared_lib.duplicate(true))
					var leg_idx := skel.find_bone("UpperLeg_R")
					var arm_idx := skel.find_bone("UpperArm_L")
					var rest_leg := skel.get_bone_pose_rotation(leg_idx)
					var rest_arm := skel.get_bone_pose_rotation(arm_idx)
					test_ap.play(target["anim"])
					test_ap.seek(test_ap.get_animation(target["anim"]).length * 0.45, true)
					var posed_leg := skel.get_bone_pose_rotation(leg_idx)
					var posed_arm := skel.get_bone_pose_rotation(arm_idx)
					var moved := (rest_leg.angle_to(posed_leg) > 0.05) or (rest_arm.angle_to(posed_arm) > 0.05)
					_check(moved, "cross-player animation reuse '%s' drives bones on %s" % [target["anim"], target["path"].get_file()])
					root.remove_child(p)
					p.free()
		anim_scene.free()

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [passes, failures.size()])
	if failures.size() > 0:
		for f in failures:
			print("  FAILED: ", f)
		quit(1)
	else:
		quit(0)
