extends Node3D
## Standalone Graphics Showcase & Benchmark Scene for OpenFootball3D Blender Assets.
## Does not modify or depend on any v1.1/v1.2 gameplay scripts.
##
## Controls:
##   1 / 2 / 3       - Switch Detail Level (LOW / MEDIUM / HIGH)
##   F1 / F2 / F3    - Switch Stadium Size (Small / Medium / Large)
##   C               - Cycle Camera Presets (Broadcast TV, Player Close-Up, Goal & Ball, Stadium Aerial, Dugout & Tunnel, GK Dive)
##   N / P / Space   - Next / Previous Animation or Play/Pause
##   L               - Toggle Night Floodlight / Late-Afternoon Broadcast Lighting
##   R               - Toggle Showcase Squad Auto-Turntable (Close-Up mode)

const LOD_NAMES := ["low", "medium", "high"]
const STADIUM_SIZES := ["small", "medium", "large"]

const ANIM_LIST := [
	"idle", "walk", "jog", "sprint", "turn_left", "turn_right",
	"pass_short", "shoot_power", "cross_corner", "throw_in",
	"tackle_slide", "header_jump",
	"gk_save_dive_left", "gk_save_dive_right", "gk_catch_high",
	"celebrate_knee_slide", "celebrate_fist_pump", "disappointment",
]

const LOOP_ANIMS := {
	"idle": true,
	"walk": true,
	"jog": true,
	"sprint": true,
}

var current_lod_idx: int = 1  # Start on MEDIUM (balanced Intel HD 620)
var current_stadium_idx: int = 1  # Start on MEDIUM stadium
var current_cam_idx: int = 0
var current_anim_idx: int = 3  # Start on sprint
var night_mode: bool = false
var anim_paused: bool = false
var turntable_enabled: bool = false

var world_root: Node3D
var stadium_container: Node3D
var pitch_container: Node3D
var players_container: Node3D
var camera: Camera3D
var sun_light: DirectionalLight3D
var env_node: WorldEnvironment
var hud_label: Label
var controls_label: Label

var shared_anim_library: AnimationLibrary = null
var active_anim_players: Array[AnimationPlayer] = []
var active_player_nodes: Array[Node3D] = []

# Capture mode for automated visual verification (--capture-dir=/path)
var capture_dir: String = ""
var capture_queue: Array[Dictionary] = []
var capture_wait_frames: int = 0

var camera_presets := [
	{"name": "TV Broadcast Cam",     "pos": Vector3(0.0, 21.5, 31.5),  "look": Vector3(0.0, 0.8, -2.0),   "fov": 44.0},
	{"name": "Player Lineup Close",  "pos": Vector3(0.0, 1.45, 5.2),   "look": Vector3(0.0, 0.98, -1.2),  "fov": 38.0},
	{"name": "Player Back Numbers",  "pos": Vector3(0.0, 1.55, -6.8),  "look": Vector3(0.0, 0.98, -1.2),  "fov": 38.0},
	{"name": "Goal, Net & Ball",     "pos": Vector3(-22.5, 2.3, 6.2),  "look": Vector3(-30.0, 1.15, 0.0), "fov": 45.0},
	{"name": "Stadium Aerial Bowl",  "pos": Vector3(-72.0, 58.0, 66.0),"look": Vector3(0.0, 4.0, 0.0),    "fov": 46.0},
	{"name": "Tunnel & Team Benches","pos": Vector3(11.5, 4.2, -13.0), "look": Vector3(0.0, 1.6, -24.5),  "fov": 46.0},
	{"name": "Match Ball Macro",     "pos": Vector3(0.55, 0.32, 0.55), "look": Vector3(0.0, 0.11, 0.0),   "fov": 35.0},
]


func _ready() -> void:
	_parse_cmdline()
	_setup_environment()
	_setup_containers()
	_setup_camera()
	_setup_hud()
	_load_shared_animation_library()
	_rebuild_world()
	_apply_camera_preset(0)

	if capture_dir != "":
		_init_capture_queue()


func _parse_cmdline() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.substr("--capture-dir=".length())


func _setup_environment() -> void:
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.62, 0.76, 0.90)
	sky_mat.ground_bottom_color = Color(0.12, 0.18, 0.12)
	sky_mat.ground_horizon_color = Color(0.32, 0.42, 0.35)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.04
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "BroadcastSun"
	sun_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	sun_light.light_energy = 1.15
	sun_light.light_color = Color(1.0, 0.97, 0.93)
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 130.0
	add_child(sun_light)

	# Subtle fill light so player faces & stadium underside stay crisp in broadcast lighting
	var fill := DirectionalLight3D.new()
	fill.name = "StadiumFill"
	fill.rotation_degrees = Vector3(-28.0, -145.0, 0.0)
	fill.light_energy = 0.25
	fill.light_color = Color(0.84, 0.91, 1.0)
	fill.shadow_enabled = false
	add_child(fill)


func _apply_lighting_mode() -> void:
	var env := env_node.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	if night_mode:
		sky_mat.sky_top_color = Color(0.02, 0.04, 0.09)
		sky_mat.sky_horizon_color = Color(0.06, 0.10, 0.18)
		env.ambient_light_energy = 0.34
		sun_light.light_energy = 1.00
		sun_light.light_color = Color(0.92, 0.96, 1.0)
	else:
		sky_mat.sky_top_color = Color(0.18, 0.42, 0.78)
		sky_mat.sky_horizon_color = Color(0.62, 0.76, 0.90)
		env.ambient_light_energy = 0.42
		sun_light.light_energy = 1.15
		sun_light.light_color = Color(1.0, 0.97, 0.93)


func _setup_containers() -> void:
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)

	stadium_container = Node3D.new()
	stadium_container.name = "StadiumContainer"
	world_root.add_child(stadium_container)

	pitch_container = Node3D.new()
	pitch_container.name = "PitchContainer"
	world_root.add_child(pitch_container)

	players_container = Node3D.new()
	players_container.name = "PlayersContainer"
	world_root.add_child(players_container)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "ShowcaseCamera"
	camera.far = 400.0
	camera.near = 0.05
	add_child(camera)
	camera.current = true


func _setup_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.78)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	canvas.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 15)
	hud_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(hud_label)

	controls_label = Label.new()
	controls_label.add_theme_font_size_override("font_size", 12)
	controls_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	controls_label.text = "[1/2/3] LOD  |  [F1/F2/F3] Stadium Size  |  [C] Camera  |  [N/P/Space] Anim  |  [L] Day/Night"
	vbox.add_child(controls_label)


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _instantiate_glb(res_path: String) -> Node3D:
	if not ResourceLoader.exists(res_path):
		push_warning("Missing GLB asset: " + res_path)
		return null
	var packed := ResourceLoader.load(res_path) as PackedScene
	if packed == null:
		push_warning("Failed to load PackedScene: " + res_path)
		return null
	return packed.instantiate() as Node3D


func _find_first_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_first_animation_player(c)
		if found:
			return found
	return null


func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_first_skeleton(c)
		if found:
			return found
	return null


func _load_shared_animation_library() -> void:
	var anim_scene := _instantiate_glb("res://assets/animations/football_animations_library.glb")
	if anim_scene == null:
		return
	var src_ap := _find_first_animation_player(anim_scene)
	if src_ap == null:
		anim_scene.queue_free()
		return

	shared_anim_library = AnimationLibrary.new()
	for lib_name in src_ap.get_animation_library_list():
		var lib := src_ap.get_animation_library(lib_name)
		for anim_name in lib.get_animation_list():
			var anim := lib.get_animation(anim_name).duplicate(true) as Animation
			if LOOP_ANIMS.has(String(anim_name)):
				anim.loop_mode = Animation.LOOP_LINEAR
			else:
				anim.loop_mode = Animation.LOOP_LINEAR  # Loop in showcase for easy visual inspection
			shared_anim_library.add_animation(anim_name, anim)
	anim_scene.queue_free()


func _attach_shared_animations(player_root: Node3D) -> AnimationPlayer:
	if shared_anim_library == null or player_root == null:
		return null
	var ap := _find_first_animation_player(player_root)
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "SharedFootballAnimPlayer"
		player_root.add_child(ap)
		ap.root_node = NodePath("..")
	if not ap.has_animation_library(""):
		ap.add_animation_library("", shared_anim_library.duplicate(true))
	return ap


func _rebuild_world() -> void:
	_clear_children(stadium_container)
	_clear_children(pitch_container)
	_clear_children(players_container)
	active_anim_players.clear()
	active_player_nodes.clear()

	var lod: String = LOD_NAMES[current_lod_idx]
	var st_size: String = STADIUM_SIZES[current_stadium_idx]

	# 1. Stadium
	var stadium := _instantiate_glb("res://assets/stadium/stadium_%s_%s.glb" % [st_size, lod])
	if stadium:
		stadium_container.add_child(stadium)

	# 2. Pitch (60x40m)
	var pitch := _instantiate_glb("res://assets/pitch/pitch_60x40_%s.glb" % lod)
	if pitch:
		pitch_container.add_child(pitch)

	# 3. Left & Right Goals at X = -30.0 and X = +30.0
	var goal_left := _instantiate_glb("res://assets/pitch/goal_%s.glb" % lod)
	if goal_left:
		goal_left.position = Vector3(-30.0, 0.0, 0.0)
		pitch_container.add_child(goal_left)

	var goal_right := _instantiate_glb("res://assets/pitch/goal_%s.glb" % lod)
	if goal_right:
		goal_right.position = Vector3(30.0, 0.0, 0.0)
		goal_right.rotation.y = PI
		pitch_container.add_child(goal_right)

	# 4. Four Corner Flags at (+-30, +-20)
	for cx in [-30.0, 30.0]:
		for cz in [-20.0, 20.0]:
			var flag := _instantiate_glb("res://assets/pitch/corner_flag_%s.glb" % lod)
			if flag:
				flag.position = Vector3(cx, 0.0, cz)
				pitch_container.add_child(flag)

	# 5. Match Balls (center spot + near left goal for close-up inspection)
	var ball_center := _instantiate_glb("res://assets/pitch/football_%s.glb" % lod)
	if ball_center:
		ball_center.position = Vector3(0.0, 0.11, 0.0)
		pitch_container.add_child(ball_center)

	var ball_goal := _instantiate_glb("res://assets/pitch/football_%s.glb" % lod)
	if ball_goal:
		ball_goal.position = Vector3(-26.5, 0.11, 1.1)
		pitch_container.add_child(ball_goal)

	# 6. Showcase Player Lineup near center circle + Goalkeeper in left goal
	var lineup := [
		{"path": "res://assets/players/player_home_striker_%s.glb" % lod,    "pos": Vector3(-3.0, 0.0, -1.2), "rot": 0.0,  "anim": "shoot_power"},
		{"path": "res://assets/players/player_home_midfielder_%s.glb" % lod, "pos": Vector3(-1.8, 0.0, -1.2), "rot": 0.0,  "anim": "sprint"},
		{"path": "res://assets/players/player_base_%s.glb" % lod,            "pos": Vector3(-0.6, 0.0, -1.2), "rot": 0.0,  "anim": "idle"},
		{"path": "res://assets/players/player_away_defender_%s.glb" % lod,   "pos": Vector3(0.6, 0.0, -1.2),  "rot": 0.0,  "anim": "tackle_slide"},
		{"path": "res://assets/players/player_away_winger_%s.glb" % lod,     "pos": Vector3(1.8, 0.0, -1.2),  "rot": 0.0,  "anim": "celebrate_fist_pump"},
		{"path": "res://assets/players/player_goalkeeper_%s.glb" % lod,      "pos": Vector3(3.0, 0.0, -1.2),  "rot": 0.0,  "anim": "gk_save_dive_left"},
		# Active Goalkeeper inside left goal for the Goal & Net camera!
		{"path": "res://assets/players/player_goalkeeper_%s.glb" % lod,      "pos": Vector3(-29.2, 0.0, 0.0),"rot": PI * 0.5, "anim": "idle"},
	]

	for item in lineup:
		var p := _instantiate_glb(item["path"])
		if p:
			p.position = item["pos"]
			p.rotation.y = item["rot"]
			players_container.add_child(p)
			active_player_nodes.append(p)
			var ap := _attach_shared_animations(p)
			if ap:
				active_anim_players.append(ap)

	_play_current_animation_all()


func _play_current_animation_all(seek_ratio: float = -1.0) -> void:
	var anim_name: String = ANIM_LIST[current_anim_idx]
	for ap in active_anim_players:
		if ap.has_animation(anim_name):
			ap.play(anim_name)
			if seek_ratio >= 0.0:
				var length := ap.get_animation(anim_name).length
				ap.seek(length * seek_ratio, true)
				ap.pause()
			elif anim_paused:
				ap.pause()


func _apply_camera_preset(idx: int) -> void:
	current_cam_idx = idx % camera_presets.size()
	var preset: Dictionary = camera_presets[current_cam_idx]
	camera.fov = preset["fov"]
	camera.look_at_from_position(preset["pos"], preset["look"], Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			current_lod_idx = 0
			_rebuild_world()
		KEY_2:
			current_lod_idx = 1
			_rebuild_world()
		KEY_3:
			current_lod_idx = 2
			_rebuild_world()
		KEY_F1:
			current_stadium_idx = 0
			_rebuild_world()
		KEY_F2:
			current_stadium_idx = 1
			_rebuild_world()
		KEY_F3:
			current_stadium_idx = 2
			_rebuild_world()
		KEY_C:
			_apply_camera_preset((current_cam_idx + 1) % camera_presets.size())
		KEY_N:
			current_anim_idx = (current_anim_idx + 1) % ANIM_LIST.size()
			anim_paused = false
			_play_current_animation_all()
		KEY_P:
			current_anim_idx = (current_anim_idx - 1 + ANIM_LIST.size()) % ANIM_LIST.size()
			anim_paused = false
			_play_current_animation_all()
		KEY_SPACE:
			anim_paused = not anim_paused
			for ap in active_anim_players:
				if anim_paused:
					ap.pause()
				else:
					ap.play()
		KEY_L:
			night_mode = not night_mode
			_apply_lighting_mode()
		KEY_R:
			turntable_enabled = not turntable_enabled


func _init_capture_queue() -> void:
	DirAccess.make_dir_recursive_absolute(capture_dir)
	capture_queue = [
		{"file": "01_broadcast_medium_stadium.png", "lod": 1, "stadium": 1, "cam": 0, "anim": 3,  "seek": 0.35, "night": false},
		{"file": "02_aerial_large_stadium.png",     "lod": 2, "stadium": 2, "cam": 4, "anim": 0,  "seek": 0.20, "night": false},
		{"file": "03_small_stadium_night.png",      "lod": 1, "stadium": 0, "cam": 0, "anim": 0,  "seek": 0.20, "night": true},
		{"file": "04_players_front_high.png",       "lod": 2, "stadium": 1, "cam": 1, "anim": 0,  "seek": 0.25, "night": false},
		{"file": "05_players_back_numbers.png",     "lod": 2, "stadium": 1, "cam": 2, "anim": 0,  "seek": 0.25, "night": false},
		{"file": "06_players_action_shoot.png",     "lod": 2, "stadium": 1, "cam": 1, "anim": 7,  "seek": 0.50, "night": false},
		{"file": "07_players_gk_dive_left.png",     "lod": 2, "stadium": 1, "cam": 1, "anim": 12, "seek": 0.42, "night": false},
		{"file": "08_goal_net_ball_high.png",       "lod": 2, "stadium": 1, "cam": 3, "anim": 0,  "seek": 0.10, "night": false},
		{"file": "09_tunnel_and_benches.png",       "lod": 2, "stadium": 1, "cam": 5, "anim": 0,  "seek": 0.10, "night": false},
		{"file": "10_ball_macro_high.png",          "lod": 2, "stadium": 1, "cam": 6, "anim": 0,  "seek": 0.10, "night": false},
		{"file": "11_low_lod_intel620.png",         "lod": 0, "stadium": 1, "cam": 0, "anim": 3,  "seek": 0.35, "night": false},
	]
	_setup_next_capture()


func _setup_next_capture() -> void:
	if capture_queue.is_empty():
		print("[SHOWCASE] All captures complete.")
		get_tree().quit(0)
		return
	var job: Dictionary = capture_queue[0]
	var need_rebuild: bool = (int(job["lod"]) != current_lod_idx) or (int(job["stadium"]) != current_stadium_idx)
	current_lod_idx = int(job["lod"])
	current_stadium_idx = int(job["stadium"])
	current_anim_idx = int(job["anim"])
	night_mode = bool(job["night"])
	_apply_lighting_mode()
	if need_rebuild:
		_rebuild_world()
	_apply_camera_preset(int(job["cam"]))
	_play_current_animation_all(float(job["seek"]))
	capture_wait_frames = 5


func _process(delta: float) -> void:
	if turntable_enabled:
		for p in active_player_nodes:
			p.rotation.y += delta * 0.6

	var fps := Engine.get_frames_per_second()
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var vmem_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	hud_label.text = "OpenFootball3D Showcase | LOD: %s | Stadium: %s | Cam: %s | Anim: %s | FPS: %d | Tris: %d | Calls: %d | VRAM: %.1f MB" % [
		LOD_NAMES[current_lod_idx].to_upper(),
		STADIUM_SIZES[current_stadium_idx].to_upper(),
		camera_presets[current_cam_idx]["name"],
		ANIM_LIST[current_anim_idx],
		fps,
		int(prims),
		int(calls),
		vmem_mb,
	]

	if capture_dir != "" and not capture_queue.is_empty():
		capture_wait_frames -= 1
		if capture_wait_frames <= 0:
			var job: Dictionary = capture_queue.pop_front()
			RenderingServer.force_draw(true)
			var img := get_viewport().get_texture().get_image()
			var out_path := capture_dir.path_join(job["file"])
			var err := img.save_png(out_path)
			var p2 := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			var c2 := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var vm2 := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
			print("[CAPTURE] %s (err=%d, tris=%d, calls=%d, vram=%.1fMB, fps=%d)" % [out_path, err, int(p2), int(c2), vm2, fps])
			_setup_next_capture()
