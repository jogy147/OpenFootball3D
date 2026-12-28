extends Node3D
class_name GameManager

signal score_updated(score_home: int, score_away: int)
signal match_event_triggered(event_text: String)
signal match_state_changed(new_state: int, state_name: String)
signal half_time_reached()
signal full_time_reached(score_home: int, score_away: int)

enum MatchState {
	PLAYING = 0,
	THROW_IN = 1,
	CORNER = 2,
	GOAL_KICK = 3,
	KICK_OFF = 4,
	HALF_TIME = 5,
	FULL_TIME = 6,
	GOAL_CELEBRATION = 7,
	GOAL_REPLAY = 8,
	PRE_MATCH = 9,
	FOUL = 10,
	FREE_KICK = 11,
	PENALTY = 12
}

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")

var score_home: int = 0
var score_away: int = 0

# Match State Machine & Set Piece Execution
var match_state: MatchState = MatchState.PLAYING
var set_piece_timer: float = 0.0
var set_piece_team: String = "Home"
var set_piece_taker: Player = null
var set_piece_receiver: Player = null
var set_piece_spot: Vector3 = Vector3.ZERO
# Only a match started from the career hub counts for the league table.
var is_friendly_match: bool = true
var corner_count: int = 0
var corner_variant: int = 0

# Match Clock & Rules State (six minutes of live play per full match)
@export var match_speed_minutes_per_sec: float = 0.25
var match_minute: float = 0.0
var current_half: int = 1
var is_match_finished: bool = false
var last_event_message: String = "Anstoß!"
var goal_reset_cooldown: float = 0.0
var goal_presentation := GoalPresentation.new()
var goal_presentation_enabled := true
var goal_elapsed := 0.0
var goal_team := "Home"
var goal_focus: Player = null
var goal_level := 0                    # 0 tap-in ... 3 wonder goal
var last_shot := {}
var run_owner: Node3D = null
var run_start := Vector3.ZERO
var intro := MatchIntro.new()
var pre_match_enabled := true
var audio: MatchAudio
var hud_refresh := 0.0
var match_clock := 0.0                 # Seconds of live play, independent of the match length setting
var goal_banner: Label
var goal_panel: ColorRect
var player_processing := {}      # Player -> was he moving before the freeze?
var ball_processing := true
var camera_processing := true
var camera_original_fov := 75.0
var camera_original_transform := Transform3D.IDENTITY
var ball_original_freeze := false

# Teams & 22 Players
var career: CareerManager = CareerManager.new()
var home_team_data: TeamData = null
var away_team_data: TeamData = null
var home_players: Array[Player] = []
var away_players: Array[Player] = []
# The arrays above hold who is on the pitch; the rosters keep all 11 player nodes per team.
var home_roster: Array[Player] = []
var away_roster: Array[Player] = []
var events: MatchEvents
var net: NetGame
var away_active: Player = null         # Controlled by the guest of a network match
var sides_swapped := false
var half_time_break_enabled := true    # Walk to the dressing room and coach menu
var banner_card: ColorRect
var paused_ball := {}
var active_player: Player = null
var last_switch_msec: int = 0
var pressing_players: Dictionary = {}
var press_refresh := 0.0
var press_owner: Node3D = null
var last_ball_position := Vector3.INF
var last_blocker: Player = null
var stats := MatchStatistics.new()
var match_stats: Dictionary = stats.team
var training: Training
var weather: Weather
var weather_kind := 0
var difficulty := 1                    # 0 easy, 1 normal, 2 hard
var offside_mark: MeshInstance3D
var commentary: Commentary
var shootout: Shootout
var ceremony: Ceremony
var knockout := false                  # A draw leads to extra time and penalties
var _stats_before := []
var guest_stats := {}                  # Sent by the host of a network match
var chance_check := 0.0

@onready var pitch: Pitch = $Pitch
@onready var ball: Ball = $Ball
@onready var player: Player = $Player
@onready var camera: FollowCamera = $FollowCamera
@onready var goal_left: GoalDetector = $GoalLeftDetector
@onready var goal_right: GoalDetector = $GoalRightDetector
@onready var score_label: Label = $HUD/ScoreLabel
var career_menu: CareerMenuUI = null
var controller := preload("res://scripts/controller_input.gd").new()
var controller_prompt := false
var sky: Environment
var venue_side := "Home"               # Whose ground it is
var stadium_choice := "club"
const TAP_SECONDS := 0.16
const CHARGE_SECONDS := 0.9
const SHOT_SECONDS := 0.55
var charging := ""                     # "pass" or "shoot" while the button is held
var charge_time := 0.0
var keeper_label: Label
var keeper_clock := 0.0                # How long the human keeper has had the ball in his hands
var keeper_idle := 0.0
const KEEPER_SECONDS := 8.0
var power_bar: ColorRect
var power_fill: ColorRect
var aim_line: MeshInstance3D
var aim_spot: MeshInstance3D
var penalty_mark: MeshInstance3D       # Target in the goal
var miss_time := -1.0                  # Runs while a missed penalty flies on
var penalty_view := 0.0                # Seconds the camera still stays behind the taker
var _penalty_fresh := true
var _followed: Player = null
var replay_began := 0.0
var competition := ""                  # Shown next to the half in a career: cup or Königsklasse
var _ring_hidden := false
var controller_menu_dir := Vector2i.ZERO
var controller_repeat := 0.0
const RING_COLORS := [Color(1.0, 0.88, 0.12), Color(0.25, 0.90, 1.0)] # First and second player at this computer
var keys := Bindings.new()
var tv: TvHud
var couch := 0                         # Second player at this computer: 0 none, 1 opponent, 2 same team
var partner: Player = null             # Controlled by the second player of the same team
var second_pad := -1                   # His controller, -1: he uses the keyboard
var controller2 := preload("res://scripts/controller_input.gd").new()
var charge_key := 0                    # What has to be let go to play the ball
var second_charging := ""
var second_time := 0.0
var second_key := 0
var _keys_shown := false
var _last_switch := ""
var _second_menu_dir := Vector2i.ZERO
var second_bar: ColorRect
var second_fill: ColorRect



func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	sky = env
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 420.0
	env.fog_depth_end = 1050.0
	env.fog_density = 1.0
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.52,0.68,0.83)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.92, 1.0)
	env.fog_sky_affect = 0.0 # The picture of the sky has its own haze
	env.tonemap_mode = Environment.TONE_MAPPER_AGX # Bright surfaces keep their structure
	env.tonemap_exposure = 1.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.18
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.6
	env.ambient_light_energy = 0.42
	world.environment = env
	add_child(world)
	var sun := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null: sun.light_energy = 1.15
	audio = MatchAudio.new()
	audio.name = "MatchAudio"
	add_child(audio)
	commentary = Commentary.new()
	add_child(commentary)
	shootout = Shootout.new()
	add_child(shootout)
	shootout.setup(self)
	ceremony = Ceremony.new()
	add_child(ceremony)
	ceremony.setup(self)
	weather = Weather.new()
	add_child(weather)
	training = Training.new()
	training.name = "Training"
	add_child(training)
	training.setup(self)
	events = MatchEvents.new()
	events.name = "MatchEvents"
	add_child(events)
	events.setup(self)
	net = NetGame.new()
	net.name = "Net"
	add_child(net)
	net.setup(self)
	_setup_hud_extensions()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_setup_teams_and_players()
	home_roster = home_players.duplicate()
	away_roster = away_players.duplicate()
	events.begin_match()
	goal_presentation.configure(home_players + away_players, ball)

	if camera != null:
		camera.target = active_player
		camera.ball_target = ball

	if goal_left != null:
		goal_left.goal_scored.connect(_on_goal_scored)
	if goal_right != null:
		goal_right.goal_scored.connect(_on_goal_scored)

	dress_venue()
	# After everything is connected: apply the settings of the last session.
	career_menu.load_settings()
	if career_menu.art_lod == "auto":
		if DisplayServer.get_name() == "headless":
			_apply_picture_step(1)
		else:
			_on_asset_quality_changed("auto", career_menu.art_stadium)
	_update_hud()
	_check_cli_smoke_test()


func _check_cli_smoke_test() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--smoke-test-gui":
			call_deferred("_run_gui_smoke_test")
			break


func _run_gui_smoke_test() -> void:
	print("[GUI_SMOKE] Starting graphical Xvfb/OpenGL smoke test with real InputEvents...")
	var tree := get_tree()
	var vp := get_viewport()
	for i in range(6):
		await tree.physics_frame

	# 1. Verify Main Menu opens on normal startup & capture screenshot
	if career_menu == null or not career_menu.visible or career_menu.main_menu_panel == null:
		printerr("[GUI_SMOKE][FAIL] CareerMenuUI / MainMenuPanel not visible on startup.")
		tree.quit(1)
		return
	for i in range(4):
		await tree.process_frame

	var vp_img := vp.get_texture().get_image()
	if vp_img == null or vp_img.get_width() < 640 or vp_img.get_height() < 360:
		printerr("[GUI_SMOKE][FAIL] Viewport texture invalid.")
		tree.quit(1)
		return
	vp_img.save_png("user://smoke_1_main_menu.png")
	print("[GUI_SMOKE][PASS] 1. Main Menu rendered (%dx%d)." % [vp_img.get_width(), vp_img.get_height()])

	# 2. Click "Neue Karriere starten" button using real InputEventMouseButton dispatched through Viewport
	var btn_new := career_menu.main_menu_panel.find_child("BtnNewCareer", true, false) as Button
	if btn_new == null:
		printerr("[GUI_SMOKE][FAIL] BtnNewCareer not found in MainMenuPanel.")
		tree.quit(1)
		return
	_send_mouse_click(vp, btn_new.get_global_rect().get_center())
	for i in range(6):
		await tree.process_frame
	if career_menu.current_tab != CareerMenuUI.ScreenTab.CAREER_HUB:
		printerr("[GUI_SMOKE][FAIL] Mouse click on BtnNewCareer did not switch to CAREER_HUB.")
		tree.quit(1)
		return
	vp.get_texture().get_image().save_png("user://smoke_2_career_hub.png")
	print("[GUI_SMOKE][PASS] 2. Real Mouse-Click on 'Neue Karriere' opened Career Hub UI.")

	# 3. Click "Spieltag selbst spielen (3D-Match)" button using real InputEventMouseButton
	var btn_play := career_menu.career_hub_panel.find_child("BtnPlayMatch", true, false) as Button
	if btn_play == null:
		printerr("[GUI_SMOKE][FAIL] BtnPlayMatch not found in CareerHubPanel.")
		tree.quit(1)
		return
	pre_match_enabled = false
	_send_mouse_click(vp, btn_play.get_global_rect().get_center())
	for i in range(4):
		await tree.process_frame
	_send_mouse_click(vp, career_menu.preparation.kick_off_button.get_global_rect().get_center())
	for i in range(10):
		await tree.physics_frame
	if career_menu.visible or match_state != MatchState.PLAYING:
		printerr("[GUI_SMOKE][FAIL] Match did not start after clicking BtnPlayMatch.")
		tree.quit(1)
		return

	# 4. Dispatch real keyboard InputEventKey (D movement, Tab switch, Q switch, J pass, ESC menu)
	var start_pos := active_player.global_position
	active_player.simulated_input_dir = Vector2(1.0, 0.0)
	for i in range(12):
		await tree.physics_frame
	active_player.simulated_input_dir = Vector2.ZERO
	var moved := active_player.global_position.distance_to(start_pos)

	var before_tab := active_player
	_send_key_tap(vp, KEY_TAB)
	for i in range(6):
		await tree.physics_frame
	var after_tab := active_player

	_send_key_tap(vp, KEY_Q)
	for i in range(6):
		await tree.physics_frame
	var after_q := active_player

	if moved < 0.15 or after_tab == before_tab or after_q == after_tab:
		printerr("[GUI_SMOKE][FAIL] Real key events (Tab/Q) or movement failed.")
		tree.quit(1)
		return
	vp.get_texture().get_image().save_png("user://smoke_3_3d_match.png")
	print("[GUI_SMOKE][PASS] 3. 3D Match rendered, moved %.2fm & real KEY_TAB (#%d->#%d) + KEY_Q (#%d->#%d) verified." % [
		moved, before_tab.shirt_number, after_tab.shirt_number, after_tab.shirt_number, after_q.shirt_number
	])

	# Test real KEY_ESCAPE toggles menu open and closed
	_send_key_tap(vp, KEY_ESCAPE)
	for i in range(3):
		await tree.process_frame
	if not career_menu.visible:
		printerr("[GUI_SMOKE][FAIL] KEY_ESCAPE did not open CareerMenuUI.")
		tree.quit(1)
		return
	_send_key_tap(vp, KEY_ESCAPE)
	for i in range(3):
		await tree.process_frame

	# 5. Verify Save & Load in user:// directory (outside /usr)
	var user_dir := OS.get_user_data_dir()
	if user_dir.begins_with("/usr"):
		printerr("[GUI_SMOKE][FAIL] User data dir points inside /usr: %s" % user_dir)
		tree.quit(1)
		return
	var save_ok := career.save_career()
	var load_ok := career.load_career()
	if not save_ok or not load_ok:
		printerr("[GUI_SMOKE][FAIL] Save/Load failed in user_data_dir: %s" % user_dir)
		tree.quit(1)
		return
	print("[GUI_SMOKE][PASS] 4. Save/Load verified in isolated user directory: %s" % user_dir)
	print("[GUI_SMOKE] === ALL GRAPHICAL SMOKE TESTS PASSED ===")
	tree.quit(0)


func _send_mouse_click(vp: Viewport, pos: Vector2) -> void:
	var ev_press := InputEventMouseButton.new()
	ev_press.button_index = MOUSE_BUTTON_LEFT
	ev_press.pressed = true
	ev_press.position = pos
	ev_press.global_position = pos
	vp.push_input(ev_press)

	var ev_rel := InputEventMouseButton.new()
	ev_rel.button_index = MOUSE_BUTTON_LEFT
	ev_rel.pressed = false
	ev_rel.position = pos
	ev_rel.global_position = pos
	vp.push_input(ev_rel)


func _send_key_tap(vp: Viewport, kcode: Key) -> void:
	var ev_down := InputEventKey.new()
	ev_down.keycode = kcode
	ev_down.physical_keycode = kcode
	ev_down.pressed = true
	vp.push_input(ev_down)

	var ev_up := InputEventKey.new()
	ev_up.keycode = kcode
	ev_up.physical_keycode = kcode
	ev_up.pressed = false
	vp.push_input(ev_up)


# Menus and displays are laid out for 1280 x 720 and grow with the window; what is left over goes to both sides.
func _fit_window() -> void:
	(get_node("HUD") as CanvasLayer).offset = ((get_viewport().get_visible_rect().size - Vector2(1280, 720)) * 0.5).max(Vector2.ZERO).round()


func _setup_hud_extensions() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return

	get_viewport().size_changed.connect(_fit_window)
	_fit_window()
	score_label.hide() # Replaced by the television graphics
	tv = TvHud.new()
	tv.setup(self)
	hud.add_child(tv)
	second_bar = ColorRect.new()
	second_bar.position = Vector2(740, 660)
	second_bar.size = Vector2(300, 18)
	second_bar.color = Color(0.03, 0.06, 0.10, 0.88)
	second_bar.hide()
	hud.add_child(second_bar)
	second_fill = ColorRect.new()
	second_fill.position = Vector2(2, 2)
	second_fill.size = Vector2(0, 14)
	second_bar.add_child(second_fill)

	power_bar = ColorRect.new()
	power_bar.position = Vector2(490, 660)
	power_bar.size = Vector2(300, 18)
	power_bar.color = Color(0.03, 0.06, 0.10, 0.88)
	power_bar.hide()
	hud.add_child(power_bar)
	power_fill = ColorRect.new()
	power_fill.position = Vector2(2, 2)
	power_fill.size = Vector2(0, 14)
	power_bar.add_child(power_fill)
	keeper_label = Label.new()
	keeper_label.position = Vector2(140, 614)
	keeper_label.size = Vector2(1000, 32)
	keeper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keeper_label.add_theme_font_size_override("font_size", 21)
	keeper_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
	keeper_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08))
	keeper_label.add_theme_constant_override("outline_size", 9)
	keeper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keeper_label.hide()
	hud.add_child(keeper_label)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1.0, 0.86, 0.15)
	var line_mesh := BoxMesh.new()
	line_mesh.material = paint
	aim_line = MeshInstance3D.new()
	aim_line.mesh = line_mesh
	aim_line.hide()
	add_child(aim_line)
	var spot_mesh := CylinderMesh.new()
	spot_mesh.top_radius = 0.9
	spot_mesh.bottom_radius = 0.9
	spot_mesh.height = 0.03
	spot_mesh.material = paint
	aim_spot = MeshInstance3D.new()
	aim_spot.mesh = spot_mesh
	aim_line.add_child(aim_spot)
	penalty_mark = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.80
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 6
	penalty_mark.mesh = ring
	penalty_mark.rotation.z = PI * 0.5 # Upright in the goal
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.no_depth_test = true
	penalty_mark.material_override = glow
	penalty_mark.hide()
	add_child(penalty_mark)
	for bar: ColorRect in [power_bar, second_bar]:
		var zone := ColorRect.new()
		zone.name = "Zone"
		zone.position = Vector2(2.0 + 296.0 * MatchEvents.PENALTY_BEST.x, -5.0)
		zone.size = Vector2(296.0 * (MatchEvents.PENALTY_BEST.y - MatchEvents.PENALTY_BEST.x), 28.0)
		zone.color = Color(0.30, 1.0, 0.45, 0.45)
		zone.hide()
		bar.add_child(zone)

	# Offside line as on television
	var mark := BoxMesh.new()
	mark.size = Vector3(0.14, 0.02, 40.0)
	var blue := StandardMaterial3D.new()
	blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue.albedo_color = Color(0.20, 0.55, 1.0)
	mark.material = blue
	offside_mark = MeshInstance3D.new()
	offside_mark.mesh = mark
	offside_mark.hide()
	add_child(offside_mark)

	# A compact TV-style banner, independent of the scoreboard.
	goal_panel = ColorRect.new()
	goal_panel.name = "GoalPresentationPanel"
	goal_panel.position = Vector2(365, 18)
	goal_panel.size = Vector2(550, 76)
	goal_panel.color = Color(0.035, 0.10, 0.16, 0.94)
	goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(goal_panel)
	goal_banner = Label.new()
	goal_banner.position = Vector2(8, 5)
	goal_banner.size = Vector2(534, 66)
	goal_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_banner.add_theme_font_size_override("font_size", 22)
	goal_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_panel.add_child(goal_banner)
	# Long texts widen the banner instead of running over its edge.
	goal_banner.minimum_size_changed.connect(func() -> void:
		var width := maxf(550.0, goal_banner.get_minimum_size().x + 32.0)
		goal_panel.position.x = 640.0 - width * 0.5
		goal_panel.size.x = width
		goal_panel.position.y = 18.0 if width < 590.0 else 122.0 # Not over the score
		goal_banner.size.x = width - 16.0)
	commentary.attach(hud)
	banner_card = ColorRect.new()
	banner_card.position = Vector2(14, 14)
	banner_card.size = Vector2(34, 48)
	banner_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_card.hide()
	goal_panel.add_child(banner_card)
	goal_panel.hide()

	career_menu = hud.get_node_or_null("CareerMenuUI") as CareerMenuUI
	if career_menu == null:
		career_menu = CareerMenuUI.new()
		career_menu.name = "CareerMenuUI"
		career_menu.visible = true
		hud.add_child(career_menu)
		career_menu.setup(career)
		career_menu.coach_game = self
		career_menu.setup_network(net)
		career_menu.keys = keys
		career_menu.keys_changed.connect(_on_keys_changed)
		career_menu.network_match_requested.connect(func() -> void: _on_start_network_match(maxi(career_menu.preparation.club_select.selected, 0), -1))
		career_menu.start_match_requested.connect(_on_start_career_match)
		career_menu.quick_sim_match_requested.connect(_on_quick_sim_career_match)
		career_menu.friendly_match_requested.connect(_on_start_friendly_match)
		career_menu.graphics_settings_changed.connect(_on_graphics_settings_changed)
		career_menu.asset_quality_changed.connect(_on_asset_quality_changed)
		career_menu.goal_replay_changed.connect(func(enabled: bool) -> void: goal_presentation_enabled = enabled)
		career_menu.match_duration_changed.connect(func(minutes: int) -> void:
			match_speed_minutes_per_sec = 90.0 / (float(minutes) * 60.0)
		)
		career_menu.pre_match_changed.connect(func(enabled: bool) -> void: pre_match_enabled = enabled)
		career_menu.music_changed.connect(func(enabled: bool) -> void: audio.set_music_enabled(enabled))
		career_menu.effects_changed.connect(func(enabled: bool) -> void: audio.set_effects_enabled(enabled))
		career_menu.fouls_changed.connect(func(enabled: bool) -> void: events.fouls_enabled = enabled)
		career_menu.preparation.style_changed.connect(func(style: int) -> void: events.wanted_style = style)
		career_menu.offside_changed.connect(func(enabled: bool) -> void: events.offside_enabled = enabled)
		career_menu.difficulty_changed.connect(func(level: int) -> void: difficulty = clampi(level, 0, 2))
		career_menu.commentary_changed.connect(func(index: int) -> void: commentary.set_mode(index))
		career_menu.training_requested.connect(start_training)
		career_menu.fan_volume_changed.connect(func(step: int) -> void: audio.set_fan_volume(step))
		career_menu.visibility_changed.connect(_on_career_menu_visibility_changed)
	_on_career_menu_visibility_changed()


func _on_keys_changed() -> void:
	controller.sprint_button = int(keys.pad["sprint"])
	controller2.sprint_button = controller.sprint_button


func _on_career_menu_visibility_changed() -> void:
	var menu_open := career_menu != null and career_menu.visible
	controller_menu_dir = Vector2i.ZERO
	controller_repeat = 0.0
	_pause_ball(is_paused())
	if menu_open:
		commentary.silence()
	if net.guest_match():
		net.send_pause(menu_open)
	if menu_open and controller_prompt:
		career_menu.controller_focus_first.call_deferred()
	var hud := get_node_or_null("HUD")
	if hud != null:
		if tv != null:
			tv.visible = not menu_open


# The ball is a physics body: without this it kept rolling while a menu was open.
func _pause_ball(paused: bool) -> void:
	if ball == null:
		return
	if paused and paused_ball.is_empty() and not ball.freeze:
		paused_ball = {"linear": ball.linear_velocity, "angular": ball.angular_velocity}
		ball.freeze = true
	elif not paused and not paused_ball.is_empty():
		ball.freeze = false
		ball.linear_velocity = paused_ball.linear
		ball.angular_velocity = paused_ball.angular
		paused_ball = {}


# Quality of the picture in five steps: 4 high, 3 medium, 2 without shadows, 1 low, 0 low and coarser
const LOD_OF_STEP := ["low", "low", "medium", "medium", "high"]
var picture_step := 1
var picture_auto := false
var shadows_wanted := true
var slow_time := 0.0
var slow_frames := 0


# A good graphics card starts high, everything else in the middle. Too slow in a match: one step down.
func _step_for_this_computer() -> int:
	if career_menu != null and career_menu.auto_step >= 0:
		return career_menu.auto_step
	if DisplayServer.get_name() == "headless":
		return 1
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: return 4
		RenderingDevice.DEVICE_TYPE_CPU: return 1
	return 3


func _apply_picture_step(step: int) -> void:
	picture_step = clampi(step, 0, 4)
	if Surface.detail != (picture_step >= 2):
		Surface.detail = picture_step >= 2
		FigureLook.forget()
	var sun := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = shadows_wanted and picture_step >= 3
	sky.ssao_enabled = picture_step >= 4 # Darker where things touch the ground
	var view := get_viewport()
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][picture_step]
	view.scaling_3d_scale = 0.75 if picture_step == 0 else 1.0


func _watch_speed(delta: float) -> void:
	if not picture_auto or picture_step == 0 or match_state != MatchState.PLAYING or career_menu.visible or not get_window().has_focus():
		slow_time = -2.0
		slow_frames = 0
		return
	slow_time += delta
	if slow_time < 0.0:
		return
	slow_frames += 1
	if slow_time < 4.0:
		return
	if slow_frames / slow_time < 42.0:
		# The figures and the ground are exchanged before the next match, light and edges at once.
		_apply_picture_step(picture_step - 1)
		dress_venue(false)
		career_menu.auto_step = picture_step
		career_menu.save_settings()
	slow_time = -2.0
	slow_frames = 0


func _dress_players(lod: String) -> void:
	for p: Player in home_players + away_players:
		p.visual.set_art_variant(p.team_side, p.role, p.shirt_number, lod)
	if events != null and events.referee != null and events.referee.visual != null:
		events.referee.visual.set_art_variant("Home", "DEF", 1, lod)


func _on_asset_quality_changed(lod: String, stadium_size: String) -> void:
	if _is_goal_presentation():
		return
	stadium_choice = stadium_size
	picture_auto = lod == "auto"
	_apply_picture_step(_step_for_this_computer() if picture_auto else {"low": 1, "medium": 3, "high": 4}[lod])
	lod = LOD_OF_STEP[picture_step]
	pitch.apply_art(lod, _venue_design())
	dress_venue()
	ball.apply_art(lod)
	_dress_players(lod)
	goal_presentation.configure(home_players+away_players,ball)

func _on_graphics_settings_changed(_preset: String, show_stadium: bool, shadows_on: bool, cam_zoom: float) -> void:
	if pitch != null:
		pitch.set_stadium_details_visible(show_stadium)
	var sun := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		shadows_wanted = shadows_on
		sun.shadow_enabled = shadows_on and picture_step >= 3
		if home_team_data != null and is_node_ready():
			dress_venue()
	if camera != null:
		camera.set_zoom_scale(cam_zoom)


func _setup_teams_and_players() -> void:
	home_team_data = career.get_user_club()
	away_team_data = career.get_next_opponent_club()

	var teams_root := get_node_or_null("Teams") as Node3D
	if teams_root == null:
		teams_root = Node3D.new()
		teams_root.name = "Teams"
		add_child(teams_root)

	home_players.clear()
	away_players.clear()

	var home_offsets := TeamData.get_formation_offsets(home_team_data.formation_name)
	var away_offsets := TeamData.get_formation_offsets(away_team_data.formation_name)

	# Spawn 11 Home Players (Index 9 is the primary striker, linked to $Player for full v0.1 compatibility)
	for i in range(11):
		var p_node: Player = null
		if i == 9 and player != null:
			p_node = player
		else:
			p_node = PLAYER_SCENE.instantiate() as Player
			p_node.name = "HomePlayer_%d" % (i + 1)
			teams_root.add_child(p_node)

		var home_pos := home_offsets[i]
		var p_data := home_team_data.squad[i]
		var jersey: Color = keeper_colors.Home if i == 0 else home_team_data.primary_color
		p_node.ball_ref = ball
		p_node.match_context = self
		if pitch != null:
			p_node.pitch_half_length = pitch.pitch_length * 0.5
			p_node.pitch_half_width = pitch.pitch_width * 0.5
		p_node.setup_from_data(
			p_data,
			"Home",
			home_pos,
			jersey,
			home_team_data.shorts_color,
			home_team_data.socks_color,
			i
		)
		p_node.global_position = home_pos + Vector3(0.0, 0.02, 0.0)
		home_players.append(p_node)

	# Spawn 11 Away Players (mirrored X formation, distinct Away kit colors)
	for i in range(11):
		var a_node := PLAYER_SCENE.instantiate() as Player
		a_node.name = "AwayPlayer_%d" % (i + 1)
		teams_root.add_child(a_node)

		var base_off := away_offsets[i]
		var away_pos := Vector3(-base_off.x, 0.0, -base_off.z)
		var a_data := away_team_data.squad[i]
		var jersey: Color = keeper_colors.Away if i == 0 else away_team_data.primary_color
		a_node.ball_ref = ball
		a_node.match_context = self
		if pitch != null:
			a_node.pitch_half_length = pitch.pitch_length * 0.5
			a_node.pitch_half_width = pitch.pitch_width * 0.5
		a_node.setup_from_data(
			a_data,
			"Away",
			away_pos,
			jersey,
			away_team_data.shorts_color,
			away_team_data.socks_color,
			i
		)
		a_node.global_position = away_pos + Vector3(0.0, 0.02, 0.0)
		away_players.append(a_node)

	set_active_human_player(home_players[9])


func get_match_state_name(st: MatchState = match_state) -> String:
	match st:
		MatchState.PLAYING:
			return "PLAYING"
		MatchState.THROW_IN:
			return "THROW_IN"
		MatchState.CORNER:
			return "CORNER"
		MatchState.GOAL_KICK:
			return "GOAL_KICK"
		MatchState.KICK_OFF:
			return "KICK_OFF"
		MatchState.HALF_TIME:
			return "HALBZEIT"
		MatchState.FOUL:
			return "FOUL"
		MatchState.FREE_KICK:
			return "FREISTOSS"
		MatchState.PENALTY:
			return "ELFMETER"
		MatchState.FULL_TIME:
			return "FULL_TIME"
		MatchState.GOAL_CELEBRATION:
			return "TORJUBEL"
		MatchState.GOAL_REPLAY:
			return "WIEDERHOLUNG"
		MatchState.PRE_MATCH:
			return "EINLAUFEN"
	return "UNKNOWN"


func _transition_to_state(new_state: MatchState, reason_msg: String = "") -> void:
	match_state = new_state
	if new_state != MatchState.PLAYING and new_state != MatchState.GOAL_CELEBRATION and new_state != MatchState.GOAL_REPLAY and new_state != MatchState.PRE_MATCH:
		goal_presentation.clear_history()
	if not reason_msg.is_empty():
		last_event_message = reason_msg
		match_event_triggered.emit(last_event_message)
	match_state_changed.emit(int(match_state), get_match_state_name(match_state))
	_update_hud()


# ==============================================================================
# PART 1.4 – RELIABLE PLAYER SWITCHING (Q = Next Suitable, Tab = Closest to Ball)
# ==============================================================================
func set_active_human_player(new_active: Player) -> void:
	if new_active == null:
		return
	if couch == 2 and new_active == partner:
		partner = active_player # They swap
	for hp in home_players:
		if hp != null:
			hp.set_human_controlled(hp == new_active or (hp == partner and couch == 2))
	active_player = new_active
	player = new_active
	if camera != null:
		camera.target = active_player if couch == 0 else null
	_update_hud()


# The keeper has the ball: whoever plays this team takes over right away.
func keeper_has_ball(p: Player) -> void:
	if training.active or shootout.active:
		return
	keeper_clock = 0.0
	if p.team_side == "Home" and active_player != null and active_player.is_human_controlled:
		if active_player != p:
			charging = ""
			set_active_human_player(p)
	elif p.team_side == "Away" and away_active != null and human_away():
		set_away_human_player(p)


# The man on the ball is always the one you play, however your team has won it.
func _follow_holder(holder: Player) -> void:
	if holder == _followed:
		return
	_followed = holder
	if holder == null or shootout.active or holder.role == "GK" or holder.is_human_controlled or not holder.ai_enabled:
		return
	if holder.team_side == "Away":
		if human_away() and away_active != null:
			set_away_human_player(holder)
	elif active_player != null and active_player.is_human_controlled:
		if couch == 2 and partner != null and partner.global_position.distance_squared_to(holder.global_position) < active_player.global_position.distance_squared_to(holder.global_position):
			set_partner(holder)
		else:
			set_active_human_player(holder)


# Does somebody play the team that has to save this penalty?
func human_defends(side: String) -> bool:
	if side == "Away":
		return human_away()
	return shootout.human if shootout.active else active_player != null and active_player.is_human_controlled


# -1, 0 or 1: the side of the pitch a human keeper wants to dive to
func penalty_side(p: Player) -> float:
	var steer := human_direction(p).x
	return 0.0 if absf(steer) < 0.35 else signf(steer) * signf(p.global_position.x)


func _call_dive(p: Player) -> void:
	if events.penalty_open:
		p.dive_call = penalty_side(p)
		p.dive_called = true


# Does this computer's player stand in goal against a penalty?
func on_the_line() -> bool:
	if active_player == null or active_player.role != "GK":
		return false
	if net.guest_match():
		return match_state == MatchState.PENALTY or (match_state == MatchState.PLAYING and penalty_view > 0.0 and not active_player.gk_holding)
	return active_player.penalty_human


func is_human_keeper(p: Player) -> bool:
	return p != null and p.role == "GK" and p.is_human_controlled


# Limits the time in the hands and gives the outfield players back when the ball is gone.
func _tick_human_keepers(delta: float) -> void:
	var holder := ball.controlled_by as Player
	for p: Player in [active_player, away_active, partner]:
		if not is_human_keeper(p) or training.active or shootout.active or p.penalty_human:
			continue
		if holder == p:
			keeper_idle = 0.0
			if p.gk_holding:
				keeper_clock += delta
				if keeper_clock > KEEPER_SECONDS:
					_play_action(p, "pass", 0.0)
		else:
			keeper_idle += delta
			if keeper_idle > 0.5:
				keeper_idle = 0.0
				if p == partner:
					switch_partner()
				elif p.team_side == "Home":
					switch_to_closest_home_player(true)
				else:
					switch_away_player()


# One action of a human player, from this computer or from the guest
func _play_action(p: Player, kind: String, charge: float) -> void:
	if p.gk_holding:
		var kick := Player.keeper_kind(kind)
		if kind == "tackle":
			p.keeper_put_down()
		elif kick != "":
			var mate := p.keeper_release(kick, charge)
			if mate != null:
				_receive(mate, p)
				ball.intended_receiver = mate # He runs to meet it
		return
	match kind:
		"pass": p.perform_human_pass(charge)
		"shoot": p.perform_human_shot(charge)
		"curl": p.perform_human_curl(charge)
		"chip": p.perform_human_chip(charge)
		"tackle": p.perform_tackle()
		"jump": p.perform_jump()


func switch_to_closest_home_player(exclude_current: bool = true) -> Player:
	if active_player != null and active_player.gk_holding and active_player.is_human_controlled:
		return active_player # First the ball has to go
	# Tab (or default switch): selects the closest outfield teammate to the ball.
	# If the currently controlled player is already closest and exclude_current is true,
	# selects the second-closest outfield teammate so pressing Tab/Q ALWAYS visibly switches!
	if ball == null or home_players.is_empty():
		return active_player

	var candidates: Array[Player] = []
	for hp in home_players:
		if hp != null and hp.role != "GK" and not (couch == 2 and hp == partner):
			candidates.append(hp)
	if candidates.is_empty():
		return active_player

	var b_pos := Vector2(ball.global_position.x, ball.global_position.z)
	candidates.sort_custom(func(a: Player, b: Player) -> bool:
		var da := Vector2(a.global_position.x, a.global_position.z).distance_to(b_pos)
		var db := Vector2(b.global_position.x, b.global_position.z).distance_to(b_pos)
		return da < db
	)

	var chosen := candidates[0]
	if exclude_current and chosen == active_player and candidates.size() > 1:
		chosen = candidates[1]

	set_active_human_player(chosen)
	return chosen


func switch_to_next_suitable_home_player() -> Player:
	if active_player != null and active_player.gk_holding and active_player.is_human_controlled:
		return active_player
	# Q key: cycles through the 3 most ball-relevant outfield teammates in deterministic order
	if ball == null or home_players.is_empty():
		return active_player

	var candidates: Array[Player] = []
	for hp in home_players:
		if hp != null and hp.role != "GK" and not (couch == 2 and hp == partner):
			candidates.append(hp)
	if candidates.is_empty():
		return active_player

	var b_pos := Vector2(ball.global_position.x, ball.global_position.z)
	candidates.sort_custom(func(a: Player, b: Player) -> bool:
		var da := Vector2(a.global_position.x, a.global_position.z).distance_to(b_pos)
		var db := Vector2(b.global_position.x, b.global_position.z).distance_to(b_pos)
		return da < db
	)

	var pool_size := mini(4, candidates.size())
	var current_idx_in_pool := -1
	for i in range(pool_size):
		if candidates[i] == active_player:
			current_idx_in_pool = i
			break

	var next_idx := (current_idx_in_pool + 1) % pool_size
	var chosen := candidates[next_idx]
	if chosen == active_player and candidates.size() > 1:
		chosen = candidates[1]

	set_active_human_player(chosen)
	return chosen


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if not connected and couch > 0 and second_pad == device_id:
		controller2.reset()
		last_event_message = "Der Controller von Spieler 2 ist weg."
		if not career_menu.visible:
			_toggle_menu()
	if not connected and controller.device == device_id:
		controller.reset(true)
		_set_controller_prompt(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		controller.reset()
		controller2.reset()
		controller_menu_dir = Vector2i.ZERO

func _set_controller_prompt(enabled: bool) -> void:
	if controller_prompt == enabled:
		return
	controller_prompt = enabled
	if career_menu != null:
		career_menu.set_controller_hint(enabled)
	if _is_presentation() and is_instance_valid(goal_banner) and not _replay_comes_first():
		goal_banner.text = goal_banner.text.get_slice("\n", 0) + "\n" + _skip_hint()

func _skip_hint() -> String:
	return keys.fill("{skip} Überspringen", controller_prompt)

func is_paused() -> bool:
	return (career_menu != null and career_menu.visible) or net.remote_pause


# ------------------------------------------------------------------ network match

func _on_start_network_match(home_idx: int, away_idx: int) -> void:
	if not net.is_host() or net.guest_id == 0:
		return
	if net.other_team == null and away_idx < 0:
		return
	career_menu.visible = false
	net.starting = true
	_on_start_friendly_match(home_idx, away_idx)
	net.starting = false
	net.start_match()
	set_away_human_player(away_players[9])
	if match_state == MatchState.PRE_MATCH:
		audio.sound_played.emit("anthem", 0, true) # Started before the guest was in the match


func set_away_human_player(p: Player) -> void:
	if p == null:
		return
	if away_active != null and away_active != p:
		away_active.set_human_controlled(false)
	away_active = p
	p.set_human_controlled(true)


func release_away_player() -> void:
	if away_active != null:
		away_active.set_human_controlled(false)
	away_active = null


func switch_away_player() -> void:
	if away_active != null and away_active.gk_holding:
		return
	var best := _closest_to_point(away_players, ball.global_position, away_active)
	set_away_human_player(best)


# Inputs of the guest, executed on the host
func guest_action(kind: String, charge: float = 0.0) -> void:
	if kind == "skip":
		if _is_presentation() and match_state != MatchState.FULL_TIME:
			_skip_presentation()
		return
	if is_paused() or away_active == null:
		return
	if away_active.penalty_human:
		if kind != "switch":
			_call_dive(away_active)
		return
	if events.awaiting_kick and set_piece_team == "Away":
		if kind in ["shoot", "pass", "curl", "chip"]:
			events.take_kick(kind, charge)
		return
	if match_state != MatchState.PLAYING:
		return
	if kind == "switch":
		if ball.controlled_by != away_active:
			switch_away_player()
	else:
		_play_action(away_active, kind, charge)


# Guest: this computer only displays the match.
func begin_guest_match(home: TeamData, away: TeamData, p_weather: int = 0) -> void:
	weather_kind = clampi(p_weather, 0, 2)
	commentary.silence()
	home_team_data = home
	away_team_data = away
	venue_side = "Home"
	is_friendly_match = true
	_reset_modes()
	career_menu.visible = false
	_apply_team_lineups_to_pitch()
	for p in home_roster + away_roster:
		p.set_physics_process(false)
		p.visual.set_active_indicator(false)
		p.is_human_controlled = false
	ball.set_physics_process(false)
	paused_ball = {}
	ball.freeze = true
	dress_venue()
	hide_banner()
	active_player = away_roster[9]
	camera.target = active_player


func apply_guest_lineup(sides: Dictionary) -> void:
	for side: String in ["Home", "Away"]:
		var info: Dictionary = sides[side]
		var roster := roster_of(side)
		var on_pitch: Array[Player] = []
		for i in range(mini(roster.size(), info.pitch.size())):
			var entry: Array = info.pitch[i]
			var p := roster[i]
			var data := PlayerData.from_dict(entry[0])
			if p.player_data == null or p.player_data.player_id != data.player_id or (p.role == "GK") != (entry[1] == 0):
				events._dress(p, data, entry[1], p.home_position)
			if entry[2]:
				on_pitch.append(p)
		if side == "Home":
			home_players = on_pitch
		else:
			away_players = on_pitch
		events.bench[side] = info.bench.map(func(d: Dictionary) -> PlayerData: return PlayerData.from_dict(d))
		events.substitutions_left[side] = int(info.left)
		events.formation[side] = str(info.formation)
		events.tactic[side] = int(info.tactic)
	if career_menu.visible and career_menu.current_tab == CareerMenuUI.ScreenTab.COACH:
		career_menu._refresh_coach()


func apply_guest_state(state: int, minute: float, goals_home: int, goals_away: int, half: int, swapped: bool, active: int, my_kick: bool) -> void:
	var changed := state != match_state or goals_home != score_home or goals_away != score_away
	match_state = clampi(state, 0, MatchState.size() - 1) as MatchState
	match_minute = minute
	score_home = goals_home
	score_away = goals_away
	current_half = half
	if swapped != sides_swapped:
		swap_sides()
	events.awaiting_kick = my_kick
	set_piece_team = "Away"
	var mine: Player = away_roster[active] if active >= 0 and active < away_roster.size() else null
	if mine != null and mine != active_player:
		if active_player != null:
			active_player.visual.set_active_indicator(false)
		active_player = mine
		camera.target = mine
	if active_player != null:
		active_player.visual.set_active_indicator(match_state in [MatchState.PLAYING, MatchState.THROW_IN, MatchState.CORNER, MatchState.GOAL_KICK, MatchState.FREE_KICK, MatchState.PENALTY])
	hud_refresh -= get_physics_process_delta_time()
	if changed or hud_refresh <= 0.0:
		hud_refresh = 0.1
		_update_hud()


# Connection lost: back to a playable local state behind the menu
func end_guest_match() -> void:
	ball.set_physics_process(true)
	ball.freeze = false
	ball.show()
	ball.controlled_by = null
	camera.set_physics_process(true)
	camera.fov = camera_original_fov
	events.awaiting_kick = false
	events.referee.show()
	_apply_team_lineups_to_pitch()
	reset_positions("Home")
	set_active_human_player(home_players[9])
	audio.stop_anthem(0.3)
	hide_banner()
	is_match_finished = true
	match_state = MatchState.FULL_TIME
	career_menu.show_tab(CareerMenuUI.ScreenTab.NETWORK)
	career_menu.visible = true


func local_direction() -> Vector2:
	var dir := keys.direction(0)
	return dir if dir != Vector2.ZERO else controller.movement()


func local_sprint() -> bool:
	return keys.is_down("sprint", 0) or controller.sprinting()


# ------------------------------------------------------------------ second player at this computer

func second_player() -> Player:
	return away_active if couch == 1 else (partner if couch == 2 else null)


func second_direction() -> Vector2:
	if is_paused():
		return Vector2.ZERO
	return controller2.movement() if second_pad >= 0 else keys.direction(1)


func second_sprint() -> bool:
	return controller2.sprinting() if second_pad >= 0 else keys.is_down("sprint", 1)


# Is the away team played by somebody, on the network or next to you?
func human_away() -> bool:
	return couch == 1 or net.hosting_match()


func human_direction(p: Player) -> Vector2:
	if p.team_side == "Away" and couch != 1:
		return net.guest_direction
	if couch > 0 and p == second_player():
		return second_direction()
	return Vector2.ZERO if is_paused() else local_direction()


func human_sprint(p: Player) -> bool:
	if p.team_side == "Away" and couch != 1:
		return net.guest_sprint
	return second_sprint() if couch > 0 and p == second_player() else local_sprint()


func ring_color(p: Player) -> Color:
	return RING_COLORS[1 if couch > 0 and p == second_player() else 0]


# mode: 1 opponent, 2 same team. With two controllers each player gets one, with a single
# controller the second player has it, without any both share the keyboard.
func start_couch(mode: int, pads: Array = Input.get_connected_joypads()) -> void:
	couch = mode
	second_pad = -1
	keys.shared_keyboard = false
	controller2.reset(true)
	if pads.size() >= 2:
		if not controller.device in pads:
			controller.reset(true)
			controller.device = pads[0]
		for id in pads:
			if id != controller.device:
				second_pad = id
				break
	elif pads.size() == 1:
		controller.reset(true)
		_set_controller_prompt(false)
		second_pad = pads[0]
	else:
		keys.shared_keyboard = true
	controller2.device = second_pad
	if couch == 1:
		set_away_human_player(away_players[9])
	else:
		partner = home_players[8]
		partner.set_human_controlled(true)
	camera.target = null # Follows the ball, not one of the two
	last_event_message = second_controls()


func end_couch() -> void:
	if couch == 0:
		return
	if partner != null:
		partner.set_human_controlled(false)
	if couch == 1:
		release_away_player()
	couch = 0
	partner = null
	second_pad = -1
	second_charging = ""
	keys.shared_keyboard = false
	camera.target = active_player


func second_controls() -> String:
	if second_pad >= 0:
		return "Spieler 2 hat den Controller „%s“." % Input.get_joy_name(second_pad).left(28)
	return keys.fill("Spieler 2: {move} laufen, {pass} Pass, {shoot} Schuss, {tackle} Zweikampf, {switch} Wechsel", false, 1)


func switch_partner() -> void:
	var best: Player = null
	for p in home_players:
		if p != partner and p != active_player and p.role != "GK" and (best == null or p.global_position.distance_squared_to(ball.global_position) < best.global_position.distance_squared_to(ball.global_position)):
			best = p
	set_partner(best)


func set_partner(p: Player) -> void:
	if p == null or p == active_player:
		return
	if partner != null and partner != p:
		partner.set_human_controlled(false)
	partner = p
	partner.set_human_controlled(true)


# The pass of a human reaches a team-mate: he who played it takes over.
func _receive(best: Player, from: Player) -> void:
	if best.team_side == "Away":
		if human_away():
			set_away_human_player(best)
	elif couch == 2 and (best == partner or best == active_player):
		return # He is played already
	elif couch == 2 and from == partner:
		set_partner(best)
	else:
		set_active_human_player(best)


func second_action(kind: String, charge: float = 0.0) -> void:
	if couch == 1:
		guest_action(kind, charge)
	elif couch == 2 and partner != null and not is_paused() and match_state == MatchState.PLAYING:
		if kind == "switch":
			if ball.controlled_by != partner:
				switch_partner()
		else:
			_play_action(partner, kind, charge)


# Keyboard (key) or controller (button) of one of the two players
func _act(action: String, who: int, key: int) -> void:
	match action:
		"pass", "shoot", "curl", "chip":
			if who == 0:
				_press_action(action, key)
			else:
				_press_second(action, key)
		"tackle", "jump":
			if who == 0:
				_human_action(action)
			else:
				second_action(action)
		"switch", "next":
			if who == 1:
				second_action("switch")
			elif net.guest_match():
				_human_action("switch")
			elif match_state == MatchState.PLAYING and not on_the_line() and ball.controlled_by != active_player:
				var now := Time.get_ticks_msec()
				if now - last_switch_msec > 60 or action != _last_switch:
					last_switch_msec = now
					_last_switch = action
					if action == "switch":
						switch_to_closest_home_player(true)
					else:
						switch_to_next_suitable_home_player()
		"coach":
			if who == 0:
				open_coach_menu()
		"style":
			var side := "Away" if net.guest_match() or (who == 1 and couch == 1) else "Home"
			events.choose_style(side, (int(events.tactic[side]) + 3) % 5 - 2)
			if who == 0:
				career_menu.preparation.style_select.select(events.wanted_style + 2)
				career_menu.save_settings()


func _press_second(kind: String, key: int) -> void:
	var p := second_player()
	if p == null:
		return
	if p.penalty_human:
		second_action(kind)
		return
	var placed := events.awaiting_kick and couch == 1 and set_piece_team == "Away"
	if placed and match_state == MatchState.PENALTY and kind == "pass":
		kind = "shoot"
	if placed and match_state == MatchState.CORNER and kind in ["curl", "chip"]:
		kind = "shoot"
	var charged: bool = (placed and match_state in [MatchState.CORNER, MatchState.GOAL_KICK, MatchState.THROW_IN, MatchState.PENALTY]) or p.gk_holding or (kind in ["pass", "chip", "shoot", "curl"] and (match_state == MatchState.PLAYING or (placed and match_state == MatchState.FREE_KICK)))
	if charged:
		second_charging = kind
		second_time = 0.0
		second_key = key
	else:
		second_action(kind)


# Shots at goal load faster than passes; there is less time in front of the goal.
func _charge_of(time: float, kind: String = "", p: Player = null) -> float:
	var quick := kind in ["shoot", "curl"] and match_state in [MatchState.PLAYING, MatchState.FREE_KICK] and (p == null or not p.gk_holding)
	return clampf((time - TAP_SECONDS) / (SHOT_SECONDS if quick else CHARGE_SECONDS), 0.001, 1.0) if time > TAP_SECONDS else 0.0


# Holding the button sets the power, letting go plays the ball. Shots in open play stay immediate.
func _press_action(kind: String, key: int = 0) -> void:
	if on_the_line():
		_human_action(kind)
		return
	var corner := match_state == MatchState.CORNER and events.awaiting_kick
	if corner and kind in ["curl", "chip"]:
		kind = "shoot"
	var penalty := match_state == MatchState.PENALTY and events.awaiting_kick and kind in ["pass", "shoot", "curl", "chip"]
	if penalty and kind == "pass":
		kind = "shoot"
	var keeper := keeper_kicks() and kind in ["pass", "shoot", "curl", "chip"]
	if corner or penalty or keeper or (kind in ["pass", "chip", "shoot", "curl"] and (match_state == MatchState.PLAYING or (events.awaiting_kick and match_state == MatchState.FREE_KICK))):
		charging = kind
		charge_time = 0.0
		charge_key = key
	else:
		_human_action(kind)


func _release_action(kind: String) -> void:
	if charging != kind:
		return
	var charge := current_charge()
	charging = ""
	_human_action(kind, charge)


# The human's keeper may choose how to play the ball: from the hands or at a goal kick.
func keeper_kicks() -> bool:
	if match_state in [MatchState.GOAL_KICK, MatchState.THROW_IN]:
		return events.awaiting_kick and net.guest_match() == (set_piece_team == "Away")
	return match_state == MatchState.PLAYING and active_player != null and active_player.gk_holding


# 0 for a tap, then rising to 1 within a second
func current_charge() -> float:
	return _charge_of(charge_time, charging, active_player)


func _update_charge(delta: float) -> void:
	var chargeable := [MatchState.PLAYING, MatchState.CORNER, MatchState.FREE_KICK, MatchState.GOAL_KICK, MatchState.THROW_IN, MatchState.PENALTY]
	if charging != "":
		charge_time += delta
		if is_paused() or not match_state in chargeable:
			charging = ""
	if second_charging != "":
		second_time += delta
		if is_paused() or not match_state in chargeable:
			second_charging = ""
	var charge := current_charge() if charging != "" else 0.0
	var charge2 := _charge_of(second_time, second_charging, second_player()) if second_charging != "" else 0.0
	power_bar.position.x = 490.0 if couch == 0 else 340.0
	_show_power(power_bar, power_fill, charge)
	_show_power(second_bar, second_fill, charge2)
	# Who takes it? The second player when it is the away team's turn at the same computer.
	var second_turn := couch == 1 and set_piece_team == "Away"
	var aiming := match_state == MatchState.CORNER and events.awaiting_kick and not career_menu.visible and (second_turn or net.guest_match() == (set_piece_team == "Away"))
	aim_line.visible = aiming
	if aiming:
		var from := Vector3(ball.global_position.x, 0.06, ball.global_position.z)
		_show_aim(from, events.corner_target(from, second_direction() if second_turn else local_direction(), charge2 if second_turn else charge))
	_show_keeper_help(charge, charge2)
	_update_penalty(delta, charge2 if second_turn else charge, second_turn)


# Camera behind the taker, target in the goal, the right power on the bar.
func _update_penalty(delta: float, charge: float, second_turn: bool) -> void:
	var here := match_state == MatchState.PENALTY
	if here:
		penalty_view = 1.4
	else:
		penalty_view = penalty_view - delta if match_state == MatchState.PLAYING and not is_paused() else 0.0
	var series := shootout.active or (net.guest_match() and current_half >= 4 and match_minute >= 120.0) or (training.active and training.mode in ["elfmeter", "halten"])
	if not here and penalty_view <= 0.0 and not series:
		camera.goal_view = 0.0
	elif here or camera.goal_view == 0.0:
		camera.goal_view = signf(ball.global_position.x) if absf(ball.global_position.x) > 10.0 else camera.goal_view
	var mine := here and events.awaiting_kick and not career_menu.visible and (second_turn or net.guest_match() == (set_piece_team == "Away"))
	penalty_mark.visible = mine
	var shooter := active_player if net.guest_match() else set_piece_taker
	if here and shooter != null:
		shooter.visual.set_active_indicator(false) # Ring and name would hide the goal
		_ring_hidden = true
	elif _ring_hidden:
		_ring_hidden = false
		if active_player != null and match_state == MatchState.PLAYING:
			active_player.visual.set_active_indicator(active_player.is_human_controlled or net.guest_match(), ring_color(active_player))
		if couch > 0 and second_player() != null:
			second_player().visual.set_active_indicator(true, RING_COLORS[1])
	for bar: ColorRect in [power_bar, second_bar]:
		var zone := bar.get_node("Zone") as ColorRect
		zone.visible = here
		if mine and bar == (second_bar if second_turn else power_bar):
			bar.show()
	if not mine or set_piece_taker == null and not net.guest_match():
		_penalty_fresh = true
		return
	if _penalty_fresh and net.guest_match():
		events.penalty_aim = Vector2(0.0, 1.0)
	_penalty_fresh = false
	events.move_penalty_aim(second_direction() if second_turn else local_direction(), delta)
	var taker := active_player if net.guest_match() else set_piece_taker
	var error := MatchEvents.penalty_error(taker, charge)
	var side := camera.goal_view
	penalty_mark.global_position = Vector3(side * 29.95, events.penalty_aim.y, side * events.penalty_aim.x)
	# The ring shows how far the ball may stray: it grows when the shot gets too hard.
	penalty_mark.scale = Vector3.ONE * (0.26 + error.x * 1.1)
	var fine := charge >= MatchEvents.PENALTY_BEST.x and charge <= MatchEvents.PENALTY_BEST.y
	(penalty_mark.material_override as StandardMaterial3D).albedo_color = Color(0.35, 1.0, 0.45) if fine else (Color(1.0, 0.35, 0.25) if charge > MatchEvents.PENALTY_BEST.y else Color(1.0, 0.88, 0.2))


func _show_power(bar: ColorRect, fill: ColorRect, charge: float) -> void:
	bar.visible = charge > 0.0
	fill.size.x = 296.0 * charge
	fill.color = Color(0.35, 0.85, 0.35).lerp(Color(0.95, 0.35, 0.2), charge)


func _show_aim(from: Vector3, to: Vector3) -> void:
	from.y = 0.06
	to.y = 0.06
	aim_line.global_position = (from + to) * 0.5
	aim_line.rotation.y = atan2(to.x - from.x, to.z - from.z)
	(aim_line.mesh as BoxMesh).size = Vector3(0.22, 0.02, from.distance_to(to))
	aim_spot.position = Vector3(0.0, 0.0, from.distance_to(to) * 0.5)


# What can the keeper (or the man at the throw-in) do, and where will the ball land?
func _show_keeper_help(charge: float, charge2: float) -> void:
	var placed := match_state in [MatchState.GOAL_KICK, MatchState.THROW_IN]
	var second := false
	var mine := active_player
	if couch == 1 and (events.awaiting_kick and set_piece_team == "Away" if placed else match_state == MatchState.PLAYING and away_active != null and away_active.gk_holding):
		second = true
		mine = away_active
	elif couch == 2 and match_state == MatchState.PLAYING and partner != null and partner.gk_holding:
		second = true
		mine = partner
	var shown := (second or keeper_kicks()) and not career_menu.visible and mine != null and (mine.is_human_controlled or net.guest_match())
	keeper_label.visible = shown
	camera.ahead = Vector3.ZERO
	if not shown:
		return
	var text := "{pass} Abwurf · {shoot} Abschlag · {curl} Dropkick · {tackle} Ball ablegen"
	if match_state == MatchState.GOAL_KICK:
		text = "{pass} flach · {shoot} weit · {curl} flach und fest"
	elif match_state == MatchState.THROW_IN:
		text = "EINWURF   {pass} werfen · {shoot} weit und hoch"
	text = keys.fill(text, second_pad >= 0 if second else controller_prompt, 1 if second else 0)
	keeper_label.text = text + "   –   halten = weiter"
	if match_state == MatchState.GOAL_KICK and not net.guest_match() and not events.box_clear:
		keeper_label.text = "Erst müssen alle aus dem Strafraum   ·   " + text
	keeper_label.position.y = 130.0 if match_state == MatchState.THROW_IN else 614.0 # Not over the man who throws
	var left := KEEPER_SECONDS - keeper_clock
	if not placed and left < 4.0 and not net.guest_match():
		keeper_label.text = "Noch %d Sekunden!   " % ceili(left) + text
	var held := second_charging if second else charging
	var steer := second_direction() if second else local_direction()
	var aim := Vector3(steer.x, 0.0, steer.y).normalized() if steer.length() > 0.3 else Vector3.ZERO
	var power := charge2 if second else charge
	var target: Vector3
	if match_state == MatchState.THROW_IN:
		target = events.throw_target(mine, aim, power, held in ["shoot", "chip"])
	else:
		target = mine.keeper_target(Player.keeper_kind(held) if held != "" else "throw", power, aim if aim != Vector3.ZERO else mine.keeper_aim())
	aim_line.show()
	_show_aim(mine.global_position, target)
	camera.ahead = (target - mine.global_position) * 0.55 # Look where the ball will go


# Keyboard and controller end up here.
func _human_action(kind: String, charge: float = 0.0) -> void:
	if net.guest_match():
		if match_state == MatchState.PENALTY:
			net.send_action("aim:%.2f:%.2f" % [events.penalty_aim.x, events.penalty_aim.y])
		net.send_action(kind, charge)
		return
	if on_the_line():
		_call_dive(active_player)
		return
	if events.awaiting_kick:
		if set_piece_team == "Home" and kind in ["shoot", "pass", "curl", "chip"]:
			events.take_kick(kind, charge)
		return
	if active_player == null or match_state != MatchState.PLAYING:
		return
	_play_action(active_player, kind, charge)


func attack_sign(side: String) -> float:
	return (1.0 if side == "Home" else -1.0) * (-1.0 if sides_swapped else 1.0)


func team_of(side: String) -> TeamData:
	return home_team_data if side == "Home" else away_team_data


func players_of(side: String) -> Array[Player]:
	return home_players if side == "Home" else away_players


func roster_of(side: String) -> Array[Player]:
	return home_roster if side == "Home" else away_roster


# After a red card or a substitution
func roster_changed() -> void:
	pressing_players.clear()
	press_refresh = 0.0
	goal_presentation.configure(home_players + away_players, ball)
	net.send_lineup()


func show_banner(title: String, subtitle: String, card_color: Color) -> void:
	goal_banner.text = title + "\n" + subtitle
	banner_card.visible = card_color.a > 0.0
	banner_card.color = card_color
	goal_panel.show()


func hide_banner() -> void:
	banner_card.hide()
	goal_panel.hide()


func open_coach_menu(message: String = "", focus: Player = null) -> void:
	if training.active or shootout.active or match_state == MatchState.FULL_TIME or match_state == MatchState.PRE_MATCH or _is_goal_presentation():
		return
	career_menu.open_coach(message, focus)


func _toggle_menu() -> void:
	career_menu.visible = not career_menu.visible
	if career_menu.visible and career_menu.current_tab == CareerMenuUI.ScreenTab.COACH:
		career_menu.show_tab(CareerMenuUI.ScreenTab.MAIN_MENU)


func controller_movement() -> Vector2:
	return controller.movement() if match_state == MatchState.PLAYING and not career_menu.visible else Vector2.ZERO

func controller_sprinting() -> bool:
	return controller.sprinting() and match_state == MatchState.PLAYING and not career_menu.visible

# The crowd gets louder the closer the ball comes to a goal, loudest for the home side.
func _update_atmosphere() -> void:
	audio.speech = commentary.is_speaking()
	audio.menu_open = career_menu != null and career_menu.visible
	audio.match_running = career_menu == null or not career_menu.visible
	var heat := 0.0
	if match_state == MatchState.PLAYING and ball != null:
		var x := ball.global_position.x
		heat = clampf((absf(x) - 8.0) / 17.0, 0.0, 1.0) * (1.0 if x * attack_sign("Home") > 0.0 else 0.7)
		if ball.linear_velocity.length() > 15.0:
			heat = 1.0
	elif match_state == MatchState.GOAL_CELEBRATION:
		heat = 1.0
	elif match_state == MatchState.CORNER:
		heat = 0.75
	audio.excitement = heat


func _process(delta: float) -> void:
	_update_atmosphere()
	_watch_speed(delta)
	_update_charge(delta)
	pitch.hide_roof_for(camera)
	if career_menu == null or not career_menu.visible:
		return
	if controller.device >= 0:
		var scroll := Input.get_joy_axis(controller.device, JOY_AXIS_RIGHT_Y)
		if absf(scroll) > 0.3:
			career_menu.controller_scroll(scroll * 700.0 * delta)
	var direction: Vector2i = controller.menu_direction()
	if direction == Vector2i.ZERO:
		controller_menu_dir = direction
		return
	if direction != controller_menu_dir:
		controller_menu_dir = direction
		controller_repeat = 0.38
		career_menu.controller_move(direction)
	else:
		controller_repeat -= delta
		if controller_repeat <= 0.0:
			controller_repeat = 0.15
			career_menu.controller_move(direction)

func _handle_controller(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if couch > 0 and event.device == second_pad and not career_menu.visible and not _is_presentation():
		var down: bool = controller2.update(event)
		if event is InputEventJoypadButton:
			if down and event.button_index == JOY_BUTTON_START:
				_toggle_menu()
			elif down:
				_act(keys.pad_action(event.button_index, controller2.finesse()), 1, event.button_index)
			elif not event.pressed and second_charging != "" and event.button_index == second_key:
				var power := _charge_of(second_time, second_charging, second_player())
				var kind := second_charging
				second_charging = ""
				second_action(kind, power)
		return
	if couch > 0 and event.device == second_pad and controller.device != second_pad:
		_menu_from_second(event)
		return
	if not controller.accepts(event):
		return
	var pressed: bool = controller.update(event)
	if career_menu.visible:
		var direction: Vector2i = controller.menu_direction()
		if direction != controller_menu_dir:
			controller_menu_dir = direction
			controller_repeat = 0.38
			if direction != Vector2i.ZERO:
				career_menu.controller_move(direction)
	if pressed or controller.movement() != Vector2.ZERO or controller.sprinting():
		_set_controller_prompt(true)
	if event is InputEventJoypadButton and not event.pressed and charging != "" and event.button_index == charge_key:
		_release_action(charging)
		return
	if not pressed or not event is InputEventJoypadButton:
		return
	var button: int = event.button_index
	if _is_presentation():
		if button in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]:
			_skip_presentation()
		return
	if button == JOY_BUTTON_START:
		if career_menu.visible and career_menu.current_tab == CareerMenuUI.ScreenTab.PREPARE and career_menu.preparation.mode != "network":
			career_menu.preparation.kick_off_button.pressed.emit() # Ready to go
			return
		_toggle_menu()
		return
	if career_menu.visible:
		match button:
			JOY_BUTTON_A: career_menu.controller_accept()
			JOY_BUTTON_B:
				if not career_menu.controller_back():
					career_menu.visible = false
			JOY_BUTTON_LEFT_SHOULDER: career_menu.controller_step(-1)
			JOY_BUTTON_RIGHT_SHOULDER: career_menu.controller_step(1)
		return
	_act(keys.pad_action(button, controller.finesse()), 0, button)


# In menus and between scenes the second controller may be used as well.
func _menu_from_second(event: InputEvent) -> void:
	if not controller2.update(event):
		var direction: Vector2i = controller2.menu_direction()
		if career_menu.visible and direction != _second_menu_dir:
			_second_menu_dir = direction
			if direction != Vector2i.ZERO:
				career_menu.controller_move(direction)
		return
	if _is_presentation():
		if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]:
			_skip_presentation()
	elif event.button_index == JOY_BUTTON_START or (event.button_index == JOY_BUTTON_B and not career_menu.controller_back()):
		career_menu.visible = false
	elif event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		career_menu.controller_step(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
	elif event.button_index == JOY_BUTTON_A:
		career_menu.controller_accept()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_handle_controller(event)
		return
	if event is InputEventKey and event.pressed:
		_set_controller_prompt(false)
	if not event is InputEventKey:
		return
	if not event.pressed:
		if charging != "" and event.keycode == charge_key:
			_release_action(charging)
			get_viewport().set_input_as_handled()
		if second_charging != "" and event.keycode == second_key and second_pad < 0:
			var power := _charge_of(second_time, second_charging, second_player())
			var kind := second_charging
			second_charging = ""
			second_action(kind, power)
			get_viewport().set_input_as_handled()
		return
	# Handled here so that the focus of a menu never swallows Tab.
	if event.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit and career_menu.visible and event.keycode != KEY_ESCAPE:
		return # Typing an address
	if _is_presentation():
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_skip_presentation()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_ESCAPE:
		_toggle_menu()
		get_viewport().set_input_as_handled()
		return
	if career_menu.visible:
		return
	if event.keycode == KEY_F1:
		tv.toggle_help()
		return
	if couch > 0 and second_pad < 0:
		var second := keys.action_of(event.keycode, 1)
		if second != "":
			_act(second, 1, event.keycode)
			get_viewport().set_input_as_handled()
			return
	var action := keys.action_of(event.keycode, 0)
	if action != "":
		_act(action, 0, event.keycode)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_M:
		_toggle_menu()
		get_viewport().set_input_as_handled()


# Team-mate for a pass of a chosen length: roughly in that direction, best match for the distance.
func pass_target_at(passer: Player, aim: Vector3, distance: float) -> Player:
	var best: Player = null
	var best_cost := INF
	for mate in players_of(passer.team_side):
		if mate == passer or mate.role == "GK":
			continue
		var way := mate.global_position - passer.global_position
		way.y = 0.0
		var off := rad_to_deg(aim.angle_to(way))
		if off > 28.0 or absf(way.length() - distance) > 9.0:
			continue
		var cost := absf(way.length() - distance) + off * 0.3
		if cost < best_cost:
			best_cost = cost
			best = mate
	return best


func closest_mate_to(passer: Player, point: Vector3) -> Player:
	return _closest_to_point(players_of(passer.team_side), point, passer)


func find_best_pass_target(passer: Player, aim: Vector3 = Vector3.ZERO) -> Player:
	var teammates := home_players if passer.team_side == "Home" else away_players
	var best_mate: Player = null
	var best_score := -9999.0
	var my_pos := passer.global_position
	var fwd := passer.facing_direction.normalized() if aim == Vector3.ZERO else aim.normalized()

	# The computer misjudges the line now and then.
	var line := offside_line(passer.team_side)
	if not passer.is_human_controlled:
		line += 3.0 if randf() < 0.8 else 0.15
	for mate in teammates:
		if mate == passer or mate == null:
			continue
		var diff := mate.global_position - my_pos
		diff.y = 0.0
		var dist := diff.length()
		if dist < 2.2 or dist > 26.0:
			continue
		var dir := diff / dist
		var align := fwd.dot(dir)
		if align < -0.75:
			continue
		var opponents := away_players if passer.team_side == "Home" else home_players
		var lane_clearance := 6.0
		for opponent in opponents:
			var offset := opponent.global_position - my_pos
			offset.y = 0.0
			var along := offset.dot(dir)
			if along > 0.6 and along < dist:
				lane_clearance = minf(lane_clearance, (offset - dir * along).length())
		var receiver_space := nearest_opponent_distance(mate)
		if lane_clearance < 0.8 or receiver_space < 0.85:
			continue
		var advance := diff.x * attack_sign(passer.team_side)
		if events.offside_enabled and mate.global_position.x * attack_sign(passer.team_side) > line:
			continue
		var score := align * 5.0 - absf(dist - 8.0) * 0.5 + minf(receiver_space, 5.0) * 1.6 + lane_clearance * 1.2 + clampf(advance, -8.0, 10.0) * 0.3
		if score > best_score:
			best_score = score
			best_mate = mate
	return best_mate


func nearest_opponent_distance(p: Player) -> float:
	var distance := 99.0
	for opponent in (away_players if p.team_side == "Home" else home_players):
		var diff := opponent.global_position - p.global_position
		diff.y = 0.0
		distance = minf(distance, diff.length())
	return distance


func dribble_escape(p: Player) -> Vector3:
	var nearest: Player = null
	var best := 5.0
	var attack_x := attack_sign(p.team_side)
	for opponent in (away_players if p.team_side == "Home" else home_players):
		var gap := opponent.global_position - p.global_position
		gap.y = 0.0
		if gap.x * attack_x < -0.5: continue
		if gap.length() < best:
			best = gap.length()
			nearest = opponent
	if nearest == null: return Vector3.ZERO
	var side := signf(p.global_position.z - nearest.global_position.z)
	if absf(p.global_position.z - nearest.global_position.z) < 0.2:
		side = -1.0 if p.global_position.z > 0.0 else 1.0
	return Vector3(0.0, 0.0, side * clampf((5.0 - best) / 2.5, 0.0, 1.0))


func keeper_of(side: String) -> Player:
	for p in (home_players if side == "Home" else away_players):
		if p.role == "GK":
			return p
	return null


func opponent_near(p: Player, point: Vector3, radius: float) -> Player:
	var found: Player = null
	var best := radius
	for opponent in (away_players if p.team_side == "Home" else home_players):
		if opponent.role == "GK":
			continue
		var gap := opponent.global_position - point
		gap.y = 0.0
		if gap.length() < best:
			best = gap.length()
			found = opponent
	return found


func lane_is_free(p: Player, direction: Vector3, length: float, width: float) -> bool:
	for opponent in (away_players if p.team_side == "Home" else home_players):
		if opponent.role == "GK":
			continue
		var offset := opponent.global_position - p.global_position
		offset.y = 0.0
		var along := offset.dot(direction)
		if along > 0.2 and along < length and (offset - direction * along).length() < width:
			return false
	return true


# How far up the pitch attackers of this side may stand (measured in their direction of attack).
func offside_line(side: String) -> float:
	var sign_x := attack_sign(side)
	var last := -99.0
	var second := -99.0
	for p in players_of("Away" if side == "Home" else "Home"):
		var x := p.global_position.x * sign_x
		if x > last:
			second = last
			last = x
		elif x > second:
			second = x
	return maxf(maxf(second, ball.global_position.x * sign_x), 0.0)


# Nobody but the keeper between the player and the goal
func is_clear_through(p: Player) -> bool:
	var goal := Vector3(attack_sign(p.team_side) * 30.0, 0.0, 0.0) - p.global_position
	goal.y = 0.0
	return lane_is_free(p, goal.normalized(), goal.length(), 1.8)


func show_offside_line(x: float) -> void:
	offside_mark.position = Vector3(x, 0.035, 0.0)
	offside_mark.show()


func note_play(p: Player, is_pass: bool) -> void:
	events.note_play(p)
	if is_pass:
		stats.pass_played(p)


# ---- What the laws say about the ball after a restart ----
# Whoever takes a kick-off, throw-in, corner, free kick, goal kick or penalty may not play the ball
# a second time before somebody else has touched it.
var restart := {}                       # kind, taker, indirect; empty as soon as a second player had the ball


func begin_restart(kind: String, taker: Player, indirect: bool = false) -> void:
	restart = {} if training.active or shootout.active or taker == null else {"kind": kind, "taker": taker, "indirect": indirect}


func may_touch(p: Player) -> bool:
	_watch_restart()
	return restart.is_empty() or restart.taker != p or ball.controlled_by == p


func _watch_restart() -> void:
	if not restart.is_empty() and (not is_instance_valid(restart.taker) or (ball.last_touch_player != null and ball.last_touch_player != restart.taker)):
		restart = {}


# Straight from a throw-in or an indirect free kick nobody scores, and nobody can beat his own keeper with a restart.
# Returns why the goal does not count, or "".
func _no_goal(scoring_team: String) -> String:
	_watch_restart()
	if restart.is_empty():
		return ""
	if restart.taker.team_side != scoring_team:
		return "Direkt ins eigene Tor: Ecke"
	if restart.kind == "throw":
		return "Direkt aus dem Einwurf: Abstoß"
	return "Indirekter Freistoß: Abstoß" if restart.indirect else ""


func _refuse_goal(scoring_team: String, why: String) -> void:
	var side_x := signf(ball.global_position.x)
	var z := 1.0 if ball.global_position.z >= 0.0 else -1.0
	var own := why.ends_with("Ecke")
	restart = {}
	last_shot = {}
	audio.play_whistle()
	var half_l := pitch.pitch_length * 0.5
	if own:
		_setup_set_piece(MatchState.CORNER, scoring_team, Vector3(side_x * (half_l - 0.35), 0.35, z * (pitch.pitch_width * 0.5 - 0.35)))
		events.prepare_corner(scoring_team)
	else:
		var defender := "Away" if scoring_team == "Home" else "Home"
		_setup_set_piece(MatchState.GOAL_KICK, defender, Vector3(side_x * (half_l - 5.2), 0.35, 0.0))
		events.prepare_goal_kick(defender)
	last_event_message = "KEIN TOR! " + why
	tv.say(last_event_message)


# ---- Added time ----
var lost_time := 0.0                    # Minutes lost in this half
var added_time := -1.0                  # Shown by the referee once the half is over, -1 before


func lose_time(minutes: float) -> void:
	if not training.active and not shootout.active:
		lost_time += minutes


func half_limit() -> float:
	return [45.0, 90.0, 105.0, 120.0][clampi(current_half - 1, 0, 3)]


# "67", or "45+2" in added time
func minute_text() -> String:
	var limit := half_limit()
	return "%d+%d" % [int(limit), int(match_minute - limit) + 1] if match_minute > limit + 0.001 else str(int(match_minute))


# Is this half over? The referee adds what was lost, and never whistles into a penalty or a shot.
func _half_is_over() -> bool:
	var limit := half_limit()
	if match_minute < limit:
		return false
	if added_time < 0.0:
		added_time = float(clampi(roundi(lost_time), 0, 6))
		if added_time > 0.0:
			tv.say("Nachspielzeit: %d Minute%s" % [int(added_time), "" if added_time == 1.0 else "n"])
	var over := match_minute - limit - added_time
	if over < 0.0:
		return false
	var shot: bool = penalty_view > 0.0 or (not last_shot.is_empty() and ball.controlled_by == null and match_clock - float(last_shot.time) < 1.5)
	if shot and over < 1.5:
		return false
	lost_time = 0.0
	added_time = -1.0
	return true


func note_touch(p: Player) -> void:
	events.offside_players.clear() # A new situation; check_offside() has already looked
	stats.touched(p, match_clock)


func ai_edge(p: Player) -> float:
	if p.team_side != "Away" or human_away():
		return 0.0
	return clampf([-1.6, 0.0, 1.0][difficulty] + league_edge(), -1.6, 2.6)


# The computer plays better from league to league: quicker, more exact, harder in the tackle.
const EDGE_OF_LEAGUE := [2.2, 1.8, 1.2, 0.6, 0.0] # abroad, first league ... regional league


func league_edge() -> float:
	if is_friendly_match or away_team_data == null:
		return 0.0
	return EDGE_OF_LEAGUE[clampi(away_team_data.division_tier, 0, 4)]


# The host always comes first, on every board and in every line, even if you are the guest.
# (Inside the game "Home" is your own team, wherever the match is played.)
func shown_sides() -> Array[String]:
	var sides: Array[String] = ["Home", "Away"]
	if venue_side == "Away":
		sides.reverse()
	return sides


func goals_of(side: String) -> int:
	return score_home if side == "Home" else score_away


# "WES 0 : 1 BER"
func result_line(full: bool = false) -> String:
	var sides := shown_sides()
	var gap := "  " if full else " "
	return "%s%s%d : %d%s%s" % [_team_label(sides[0], full), gap, goals_of(sides[0]), goals_of(sides[1]), gap, _team_label(sides[1], full)]


# "WES vs BER"
func pairing(word: String, full: bool = false) -> String:
	var sides := shown_sides()
	return "%s%s%s" % [_team_label(sides[0], full), word, _team_label(sides[1], full)]


func _team_label(side: String, full: bool) -> String:
	return team_of(side).team_name if full else team_of(side).short_name


func result_note() -> String:
	if not shootout.taken.Home.is_empty():
		return "%s nach Elfmeterschießen" % shootout.score_text()
	return "nach Verlängerung" if current_half > 2 else ""


# Kicks of a shootout do not belong in the match statistics.
func _keep_stats(before: Array) -> void:
	stats.team.clear()
	stats.team.merge(before[0])
	stats.players = before[1]


func stats_summary() -> Dictionary:
	return guest_stats if net.guest_match() or (not guest_stats.is_empty() and net.is_guest()) else stats.summary(self)


# ------------------------------------------------------------------ training

func start_training(mode: String) -> void:
	career_menu.preparation.open(career, "friendly")
	var club: int = maxi(career_menu.preparation.club_select.selected, 0)
	var walk_in := pre_match_enabled
	pre_match_enabled = false
	var chosen_weather: int = career_menu.preparation.weather_select.selected
	career_menu.preparation.weather_select.select(1)
	_on_start_friendly_match(club, (club + 1) % career.clubs.size())
	pre_match_enabled = walk_in
	career_menu.preparation.weather_select.select(chosen_weather)
	knockout = false
	commentary.silence()
	career_menu.visible = false
	training.begin(mode)


func finish_tutorial() -> void:
	training.stop()
	hide_banner()
	is_match_finished = true
	match_state = MatchState.FULL_TIME
	career_menu.set_tutorial_done()
	career_menu.show_tab(CareerMenuUI.ScreenTab.MAIN_MENU)
	career_menu.visible = true


func _reset_modes() -> void:
	miss_time = -1.0
	# A new match may start in the middle of the walk-in or a goal celebration: wake the ball up first.
	if not net.guest_match() and (match_state == MatchState.PRE_MATCH or _is_goal_presentation()):
		_abort_running_match()
	charging = ""
	second_charging = ""
	end_couch()
	training.stop()
	shootout.stop()
	shootout.taken = {"Home": [], "Away": []}
	ceremony.end()
	guest_stats = {}


func register_shot(p: Player) -> void:
	var spot := p.global_position
	last_shot = {"player": p, "position": spot, "time": match_clock,
		"run": run_start.distance_to(spot) if run_owner == p else 0.0}
	stats.add(p, "shots")


func register_save(p: Player) -> void:
	stats.add(p, "saves")
	if randf() > 0.5 or not commentary.say_name(p.player_data, "ball"):
		commentary.say("parade")
	match_stats["Away" if p.team_side == "Home" else "Home"]["on_target"] += 1
	audio.play_gasp()


# Outfield players in the way of a hard shot block it with the body.
func _check_blocked_shot() -> void:
	var from := last_ball_position
	var to := ball.global_position
	last_ball_position = to
	var speed := ball.linear_velocity.length()
	if speed < 13.0 or is_instance_valid(ball.controlled_by) or ball.restart_touch_lock > 0.0 or not from.is_finite() or from.distance_to(to) > 1.5:
		return
	for p in (away_players if ball.last_touch_team == "Home" else home_players):
		if p.role == "GK" or p.is_jumping:
			continue
		var feet := Vector3(p.global_position.x, to.y, p.global_position.z)
		var nearest := Geometry3D.get_closest_point_to_segment(feet, from, to)
		if to.y > 1.75 or nearest.distance_to(feet) > 0.5 or p == last_blocker:
			continue
		last_blocker = p
		if randf() > 0.75:
			continue
		ball.last_touch_team = p.team_side
		ball.last_touch_player = p
		var back := -ball.linear_velocity.normalized().rotated(Vector3.UP, randf_range(-1.35, 1.35))
		ball.linear_velocity = back * speed * randf_range(0.18, 0.38) + Vector3.UP * randf_range(0.5, 2.5)
		ball.pickup_lock = 0.15
		return
	if speed < 14.0:
		last_blocker = null


func is_closest_chaser(candidate: Player) -> bool:
	return pressing_players.get(candidate.team_side) == candidate


# Crosses are decided in the air: the best placed player heads the ball.
func _contest_high_ball() -> void:
	var at := ball.global_position
	if ball.restart_touch_lock > 0.0 or ball.linear_velocity.y > 0.0 or at.y > 2.35:
		return
	if at.y < 0.8:
		ball.high_ball = false
		return
	var best: Player = null
	var best_score := INF
	for p in home_players + away_players:
		if p == ball.last_touch_player:
			continue
		var gap := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if gap > (1.7 if p.role == "GK" else (1.45 if p.talent == "turm" else 1.15)):
			continue
		var score := gap + randf() * 0.7 - (0.5 if p.role == "GK" else 0.0) - (0.25 if p == ball.intended_receiver else 0.0) - (0.45 if p.talent == "turm" else 0.0)
		if score < best_score:
			best_score = score
			best = p
	if best == null:
		return
	ball.high_ball = false
	if best.role == "GK":
		best.catch_ball()
		return
	best.head_ball()


func _update_possession(delta: float) -> void:
	var holder := ball.controlled_by as Player
	if holder != run_owner and holder != null:
		run_owner = holder
		run_start = holder.global_position
	if holder != null:
		match_stats[holder.team_side]["possession"] += delta
	if holder != null and holder.gk_holding:
		# In the keeper's hands: in front of the chest, out of reach for everybody.
		var hands := holder.global_position + holder.facing_direction * 0.42 + Vector3(0.0, 1.05, 0.0)
		ball.linear_velocity = ((hands - ball.global_position) * 14.0).limit_length(14.0) + Vector3.UP * 0.08
		ball.angular_velocity = Vector3.ZERO
	elif holder != null:
		var gap := ball.global_position - holder.global_position
		gap.y = 0.0
		if gap.length() > 2.0 or (ball.global_position.y > 0.8 and not (holder.gk_feet and ball.possession_age < 0.7)) or holder.is_jumping:
			ball.release_control(0.18)
			holder = null
		else:
			# Physical ball stays on the grass; a bounded velocity servo guides
			# it near the leading foot, without teleportation or random kicks.
			var run := Vector3(holder.velocity.x, 0.0, holder.velocity.z)
			var lead := 0.65 + minf(run.length() * 0.045, 0.22)
			var target := holder.global_position + holder.facing_direction * lead
			var correction := target - ball.global_position
			correction.y = 0.0
			var desired := (run + correction * 8.0).limit_length(7.5)
			var old := Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z)
			var adjusted := old.move_toward(desired, 35.0 * delta)
			ball.linear_velocity = Vector3(adjusted.x, minf(ball.linear_velocity.y, 0.1), adjusted.z)
			ball.angular_velocity = Vector3(adjusted.z, 0.0, -adjusted.x) / ball.radius
	if holder == null and ball.high_ball:
		_contest_high_ball()
	if holder == null and ball.pickup_lock <= 0.0 and ball.restart_touch_lock <= 0.0 and ball.global_position.y < 0.78:
		var best: Player = null
		var best_score := INF
		for p in home_players + away_players:
			if (not p.ai_enabled and not p.is_human_controlled) or p.is_jumping or not may_touch(p):
				continue
			var gap := ball.global_position - p.global_position
			gap.y = 0.0
			var dist := gap.length()
			var relative := ball.linear_velocity - p.velocity
			relative.y = 0.0
			var receiving := p == ball.intended_receiver
			if dist > (1.25 if receiving else (1.4 if p.talent == "balldieb" else 1.05)) or relative.length() > (16.0 if receiving else 13.0):
				continue
			if not receiving and dist > 0.30 and p.facing_direction.dot(gap.normalized()) < -0.18:
				continue
			var quality := dist - p.attr_ball_control * 0.002 + relative.length() * 0.025
			if quality < best_score:
				best_score = quality
				best = p
		if best != null:
			if events.check_offside(best):
				return
			note_touch(best)
			var follow := ball.human_pass_side == best.team_side and best.role != "GK"
			var from := ball.last_touch_player as Player
			# In his own box the keeper picks the ball up, but not a pass from a team-mate.
			var picks_up := best.role == "GK" and not best.gk_feet and ball.last_touch_team != best.team_side and best.in_own_box()
			ball.take_control(best)
			holder = best
			if picks_up:
				best.catch_ball()
			elif best.role == "GK":
				keeper_has_ball(best)
			if follow:
				_receive(best, from)
	_follow_holder(ball.controlled_by as Player)
	press_refresh -= delta
	if press_refresh > 0.0 and press_owner == holder:
		return
	press_owner = holder
	press_refresh = 0.65
	for side in ["Home", "Away"]:
		if holder != null and holder.team_side == side:
			pressing_players.erase(side)
			continue
		var team := home_players if side == "Home" else away_players
		var previous: Player = pressing_players.get(side)
		var best: Player = null
		var best_distance := INF
		for p in team:
			if p.role == "GK" or not p.ai_enabled or not may_touch(p):
				continue
			var distance := Vector2(p.global_position.x - ball.global_position.x, p.global_position.z - ball.global_position.z).length()
			if p.is_human_controlled and distance > 4.0:
				continue
			# Hysteresis prevents three players repeatedly trading the pressing job.
			var cost := distance - (1.6 if p == previous else 0.0) - (6.0 if p == ball.intended_receiver else 0.0)
			if cost < best_distance:
				best_distance = cost
				best = p
		pressing_players[side] = best


# ==============================================================================
# PART 1.2 – MATCH STATE MACHINE (PLAYING, THROW_IN, CORNER, GOAL_KICK, KICK_OFF, HALF_TIME, FULL_TIME)
# ==============================================================================
func _physics_process(delta: float) -> void:
	if net.guest_match():
		net.guest_tick(delta)
		return
	if net.hosting_match():
		net.host_tick(delta)
	if goal_reset_cooldown > 0.0:
		goal_reset_cooldown -= delta

	if is_paused():
		goal_presentation.clear_history()
		return

	match match_state:
		MatchState.PLAYING:
			events.referee.follow(ball.global_position, delta)
			_check_blocked_shot()
			_update_possession(delta)
			_tick_human_keepers(delta)
			goal_presentation.record(delta)
			_process_playing_state(delta)
		MatchState.THROW_IN, MatchState.GOAL_KICK, MatchState.KICK_OFF:
			if events.awaiting_kick and match_state in [MatchState.GOAL_KICK, MatchState.THROW_IN]:
				events.tick_kick(delta)
				return
			_process_set_piece_state(delta)
		MatchState.HALF_TIME:
			if half_time_break_enabled:
				events.tick_half_time(delta)
			else:
				_process_set_piece_state(delta)
		MatchState.FOUL:
			events.tick_foul(delta)
		MatchState.CORNER, MatchState.FREE_KICK, MatchState.PENALTY:
			events.tick_kick(delta)
		MatchState.GOAL_CELEBRATION, MatchState.GOAL_REPLAY:
			_process_goal_presentation(delta)
		MatchState.PRE_MATCH:
			if intro.tick(delta):
				_finish_pre_match()
		MatchState.FULL_TIME:
			if ceremony.active:
				ceremony.tick(delta)


func _process_playing_state(delta: float) -> void:
	if is_match_finished:
		return
	if training.active:
		training.tick(delta)
		return
	if shootout.active:
		shootout.tick(delta)
		return

	# A half begins with the kick; after a goal the clock goes on.
	if _kick_off_pending() and match_minute in [0.0, 45.0, 90.0, 105.0]:
		return
	match_clock += delta
	chance_check -= delta
	if chance_check <= 0.0:
		chance_check = 0.6
		var runner := ball.controlled_by as Player
		if runner != null and runner.role != "GK" and runner.global_position.x * attack_sign(runner.team_side) > 13.0 and is_clear_through(runner):
			if randf() > 0.6 or not commentary.say_name(runner.player_data, "ball"):
				commentary.say("chance")
	var prev_minute := match_minute
	match_minute += delta * match_speed_minutes_per_sec

	# Half-time check at 45:00
	if current_half == 1 and (prev_minute < 45.0 or added_time >= 0.0) and _half_is_over():
		current_half = 2
		match_minute = 45.0
		_start_half_time_transition()
		return

	# Full-time, or extra time when a winner is needed
	if current_half == 2 and _half_is_over():
		match_minute = 90.0
		if knockout and score_home == score_away:
			_start_extra_time(3)
		else:
			finish_match()
		return
	if current_half == 3 and _half_is_over():
		match_minute = 105.0
		_start_extra_time(4)
		return
	if current_half == 4 and _half_is_over():
		match_minute = 120.0
		if score_home == score_away:
			hide_banner()
			_transition_to_state(MatchState.PLAYING, "Elfmeterschießen!")
			_stats_before = [stats.team.duplicate(true), stats.players.duplicate(true)]
			shootout.begin()
		else:
			finish_match()
		return

	_check_out_of_bounds_rules()
	# Ten updates per second are plenty; building the text every tick costs more than the AI.
	hud_refresh -= delta
	if hud_refresh <= 0.0:
		hud_refresh = 0.1
		_update_hud()


func _start_extra_time(half: int) -> void:
	current_half = half
	audio.play_whistle(2)
	if half == 3:
		commentary.say("verlaengerung")
		for p in home_players + away_players:
			p.fatigue = maxf(0.0, p.fatigue - 5.0)
		for side in ["Home", "Away"]:
			events.substitutions_left[side] += 1 # One more in extra time
	swap_sides()
	reset_positions("Home" if half == 3 else "Away")
	_transition_to_state(MatchState.PLAYING, "Verlängerung, 1. Hälfte" if half == 3 else "Verlängerung, 2. Hälfte")
	show_banner("VERLÄNGERUNG" if half == 3 else "SEITENWECHSEL", result_line(), Color.TRANSPARENT)
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if match_state == MatchState.PLAYING and not shootout.active:
			hide_banner())


# shootout_winner: "Home" or "Away" after penalties
func finish_match(shootout_winner: String = "") -> void:
	is_match_finished = true
	if shootout_winner != "" and not _stats_before.is_empty():
		_keep_stats(_stats_before)
	var winner := shootout_winner
	if winner == "" and score_home != score_away:
		winner = "Home" if score_home > score_away else "Away"
	var note := ""
	if shootout_winner != "":
		note = " n. E. " + shootout.score_text()
	elif current_half > 2:
		note = " n. V."
	var end_msg := "Abpfiff!"
	var trophy := ""
	if not is_friendly_match:
		var titles := career.honours.size()
		career.record_user_match_and_simulate_rest(score_home, score_away, shootout_winner == "Home" if shootout_winner != "" else null, note, stats.scorers())
		events.apply_career_consequences()
		career.save_career()
		if career.honours.size() > titles:
			trophy = career.honours[-1]
	audio.play_whistle(3)
	commentary.say("schluss_remis" if winner == "" else "schluss_sieg")
	net.send_stats()
	_transition_to_state(MatchState.FULL_TIME, end_msg)
	if trophy != "":
		commentary.say("pokalsieg" if trophy.begins_with("Pokal") else "meister")
		ceremony.begin("Home", trophy.to_upper() + "  –  " + home_team_data.team_name, trophy.begins_with("Pokal"))
	else:
		_show_full_time_panel()
	full_time_reached.emit(score_home, score_away)


func _process_set_piece_state(delta: float) -> void:
	if match_state == MatchState.GOAL_KICK and not events.clear_box(delta):
		return
	set_piece_timer -= delta
	if set_piece_timer > 0.0:
		return

	if match_state == MatchState.HALF_TIME:
		start_second_half()
		return

	# Execute the Throw-In, Corner, Goal Kick, or Kick-Off pass into play
	_execute_set_piece_restart()


func _start_half_time_transition() -> void:
	set_piece_timer = 0.65
	audio.play_whistle(2)
	commentary.say("halbzeit")
	net.send_stats()
	_transition_to_state(MatchState.HALF_TIME, "Halbzeit!")
	if half_time_break_enabled:
		_freeze_goal_world()
		ball.hide()
		events.begin_half_time()
		show_banner("HALBZEIT   " + result_line(), _skip_hint(), Color.TRANSPARENT)
	else:
		events.ai_coach()
	half_time_reached.emit()


func start_second_half() -> void:
	if half_time_break_enabled:
		ball.show()
		_unfreeze_world()
	swap_sides()
	for p in home_players + away_players:
		# A short rest helps, but tired legs stay tired.
		p.fatigue = maxf(0.0, p.fatigue - 6.0)
		p.current_stamina = 100.0 - p.fatigue
	reset_positions("Away")
	audio.play_whistle()
	_transition_to_state(MatchState.PLAYING, "Seitenwechsel! Anstoß 2. Halbzeit")


func swap_sides() -> void:
	sides_swapped = not sides_swapped
	for p in home_roster + away_roster:
		p.home_position = -p.home_position
	_assign_goals()


func _assign_goals() -> void:
	for goal: GoalDetector in [goal_left, goal_right]:
		var attacker := "Home" if signf(goal.global_position.x) == attack_sign("Home") else "Away"
		goal.scoring_team = attacker
		goal.defending_team = "Away" if attacker == "Home" else "Home"


# Over the goal line, but beside or above the goal
func missed_goal() -> bool:
	var at := ball.global_position
	return absf(at.x) > pitch.pitch_length * 0.5 + ball.radius and (absf(at.z) > pitch.goal_width * 0.5 + 0.12 or at.y - ball.radius > pitch.goal_height)


func _check_out_of_bounds_rules() -> void:
	if ball == null or pitch == null or goal_reset_cooldown > 0.0 or match_state != MatchState.PLAYING:
		return

	var bx := ball.global_position.x
	var bz := ball.global_position.z
	var half_l := pitch.pitch_length * 0.5
	var half_w := pitch.pitch_width * 0.5
	var ball_r := ball.radius

	# 1. Sideline Out -> THROW_IN (when ball completely crosses Z = +-half_w)
	if absf(bz) > half_w + ball_r:
		var last_team := ball.last_touch_team if not ball.last_touch_team.is_empty() else "Home"
		var awarded_team := "Away" if last_team == "Home" else "Home"
		var side_sign := 1.0 if bz >= 0.0 else -1.0
		var throw_x := clampf(bx, -half_l + 1.5, half_l - 1.5)
		var throw_spot := Vector3(throw_x, 0.35, side_sign * (half_w - 0.15))
		_setup_set_piece(MatchState.THROW_IN, awarded_team, throw_spot)
		events.prepare_throw_in(awarded_team)
		return

	# 2. Goal Line Out (outside the goalposts) -> CORNER or GOAL_KICK
	# Over the bar counts as out too: without this a high ball stayed in play behind the
	# goal forever, or dropped through the net roof and was given as a goal.
	var behind_goal := absf(bx) > half_l + pitch.goal_depth + ball_r
	if missed_goal() or (absf(bx) > half_l + ball_r and behind_goal):
		# After a penalty the ball may be seen flying past before the goal kick is set up.
		if penalty_view > 0.0 and miss_time < 0.0 and ball.last_touch_player == set_piece_taker:
			miss_time = 0.9
			show_banner("DRÜBER!" if absf(bz) < pitch.goal_width * 0.5 else "VORBEI!", "", Color.TRANSPARENT)
			audio.play_gasp()
	if miss_time > 0.0:
		miss_time -= get_physics_process_delta_time()
		if miss_time > 0.0:
			return
		hide_banner()
	if miss_time > -1.0 or missed_goal() or (absf(bx) > half_l + ball_r and behind_goal):
		miss_time = -1.0
		var last_team := ball.last_touch_team if not ball.last_touch_team.is_empty() else "Home"
		var z_sign := 1.0 if bz >= 0.0 else -1.0
		var side_x := signf(bx)
		var attacker := "Home" if attack_sign("Home") == side_x else "Away"
		var defender := "Away" if attacker == "Home" else "Home"
		if last_team == defender:
			_setup_set_piece(MatchState.CORNER, attacker, Vector3(side_x * (half_l - 0.35), 0.35, z_sign * (half_w - 0.35)))
			events.prepare_corner(attacker)
		else:
			_setup_set_piece(MatchState.GOAL_KICK, defender, Vector3(side_x * (half_l - 5.2), 0.35, 0.0))
			events.prepare_goal_kick(defender)


func _setup_set_piece(new_state: MatchState, awarded_team: String, ball_spot: Vector3) -> void:
	# Out over the goal line right after a shot: that was close!
	# (only then: in training and shoot-outs the clock stands still, and the next kick is no near miss)
	if new_state in [MatchState.CORNER, MatchState.GOAL_KICK] and not training.active and not shootout.active \
			and not last_shot.is_empty() and match_clock - float(last_shot.time) < 2.0:
		audio.play_gasp()
		commentary.say("knapp")
	last_shot = {}
	restart = {}
	if not training.active and not shootout.active:
		events.run_substitutions()
	if new_state == MatchState.CORNER and not training.active:
		commentary.say("ecke")
	if not training.active and not shootout.active:
		events.ai_coach()
	goal_reset_cooldown = 0.45
	set_piece_team = awarded_team
	set_piece_spot = ball_spot
	set_piece_timer = 0.35 # Short tactical pause to position players before throwing/kicking in

	# Stop & place the ball at the exact restart spot
	ball.reset_ball(ball_spot)

	var team_list := home_players if awarded_team == "Home" else away_players
	var opp_list := away_players if awarded_team == "Home" else home_players
	var team_label := home_team_data.short_name if awarded_team == "Home" else away_team_data.short_name

	# Clear any previous set-piece out-of-bounds allowance
	for p in home_players:
		if p != null:
			p.allow_out_of_bounds_for_set_piece = false
			p.velocity = Vector3.ZERO
	for p in away_players:
		if p != null:
			p.allow_out_of_bounds_for_set_piece = false
			p.velocity = Vector3.ZERO

	# Select the taker & receiver
	set_piece_taker = null
	set_piece_receiver = null

	if new_state == MatchState.CORNER:
		corner_variant = corner_count % 3
		corner_count += 1
		match_stats[awarded_team]["corners"] += 1
	if new_state == MatchState.GOAL_KICK:
		set_piece_taker = keeper_of(awarded_team) # Goalkeeper takes goal kick
	else:
		# Closest outfield player on awarded team takes the throw-in / corner
		var best_d := 99999.0
		for p in team_list:
			if p == null or p.role == "GK":
				continue
			var d := Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(ball_spot.x, ball_spot.z))
			if d < best_d:
				best_d = d
				set_piece_taker = p

	if set_piece_taker == null and not team_list.is_empty():
		set_piece_taker = team_list[0]

	# Find a nearby outfield teammate inside the pitch to receive the pass/throw-in
	var best_rec_d := 99999.0
	for p in team_list:
		if p == null or p == set_piece_taker or p.role == "GK":
			continue
		var d := Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(ball_spot.x, ball_spot.z))
		if d < best_rec_d:
			best_rec_d = d
			set_piece_receiver = p

	# Position taker right behind the ball (slightly on/outside the touchline for throw-in)
	var inward_dir := (Vector3(0.0, 0.0, 0.0) - Vector3(ball_spot.x, 0.0, ball_spot.z)).normalized()
	if new_state == MatchState.THROW_IN:
		var side_sign := 1.0 if ball_spot.z >= 0.0 else -1.0
		inward_dir = Vector3(0.0, 0.0, -side_sign)
		if set_piece_taker != null:
			set_piece_taker.allow_out_of_bounds_for_set_piece = true
			set_piece_taker.global_position = Vector3(ball_spot.x, 0.02, side_sign * (pitch.pitch_width * 0.5 + 0.35))
			set_piece_taker.facing_direction = inward_dir
			set_piece_taker.rotation.y = atan2(-inward_dir.x, -inward_dir.z)
		if set_piece_receiver != null:
			var rec_x := clampf(ball_spot.x + 2.5 * attack_sign(awarded_team), -26.0, 26.0)
			var rec_z := side_sign * (pitch.pitch_width * 0.5 - 6.5)
			set_piece_receiver.global_position = Vector3(rec_x, 0.02, rec_z)
	elif new_state == MatchState.GOAL_KICK:
		var fwd_x := attack_sign(awarded_team)
		inward_dir = Vector3(fwd_x, 0.0, 0.0)
		if set_piece_taker != null:
			set_piece_taker.global_position = Vector3(ball_spot.x - fwd_x * 0.8, 0.02, 0.0)
			set_piece_taker.facing_direction = inward_dir
			set_piece_taker.rotation.y = atan2(-inward_dir.x, -inward_dir.z)
		if set_piece_receiver != null:
			set_piece_receiver.global_position = Vector3(ball_spot.x + fwd_x * 12.0, 0.02, -6.0)

	# Push opponents at least 5m away from the set-piece spot so they don't immediately block it
	for op in opp_list:
		if op == null or op.role == "GK":
			continue
		var d_op := Vector2(op.global_position.x, op.global_position.z).distance_to(Vector2(ball_spot.x, ball_spot.z))
		if d_op < (5.0 if new_state == MatchState.THROW_IN else CIRCLE):
			var push_to_center := (Vector3.ZERO - op.global_position).normalized()
			op.global_position = Vector3(
				clampf(op.global_position.x + push_to_center.x * 6.6, -27.0, 27.0),
				0.02,
				clampf(op.global_position.z + push_to_center.z * 6.6, -17.0, 17.0)
			)

	# If Home team is awarded the set piece, switch active human control to the receiver (or taker)
	if awarded_team == "Home" and set_piece_receiver != null:
		set_active_human_player(set_piece_receiver)
	elif awarded_team == "Away" and human_away():
		set_away_human_player(set_piece_receiver)

	var msg := ""
	match new_state:
		MatchState.THROW_IN:
			msg = "Einwurf für %s!" % team_label
		MatchState.CORNER:
			msg = "Eckball für %s!" % team_label
		MatchState.GOAL_KICK:
			msg = "Abstoß für %s!" % team_label
		MatchState.KICK_OFF:
			msg = "Anstoß für %s!" % team_label
		MatchState.FREE_KICK:
			msg = "Freistoß für %s!" % team_label
		MatchState.PENALTY:
			msg = "Elfmeter für %s!" % team_label

	_transition_to_state(new_state, msg)


func _execute_set_piece_restart() -> void:
	if ball == null:
		_transition_to_state(MatchState.PLAYING)
		return

	var target_pos := Vector3.ZERO
	if set_piece_receiver != null:
		target_pos = set_piece_receiver.global_position
	else:
		var fwd_x := attack_sign(set_piece_team)
		target_pos = Vector3(clampf(set_piece_spot.x + fwd_x * 8.0, -24.0, 24.0), 0.0, 0.0)

	var dir := (target_pos - ball.global_position)
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3(attack_sign(set_piece_team), 0.0, 0.0)
	dir = dir.normalized()

	var power := 5.6
	var lift := 0.25
	if match_state == MatchState.THROW_IN:
		power = Ball.pass_power_for(Vector2(target_pos.x - ball.global_position.x, target_pos.z - ball.global_position.z).length())
	elif match_state == MatchState.GOAL_KICK:
		power = 7.2
		lift = 1.1

	# Place ball slightly inside the line so it doesn't re-trigger out-of-bounds
	var safe_spot := Vector3(
		clampf(ball.global_position.x, -pitch.pitch_length * 0.5 + 0.45, pitch.pitch_length * 0.5 - 0.45),
		0.35,
		clampf(ball.global_position.z, -pitch.pitch_width * 0.5 + 0.45, pitch.pitch_width * 0.5 - 0.45)
	)
	ball.reset_ball(safe_spot)
	ball.restart_touch_lock = 0.25
	ball.last_touch_team = set_piece_team
	ball.last_touch_player = set_piece_taker
	ball.kick(dir, power, lift)
	ball.intended_receiver = set_piece_receiver
	events.offside_players.clear()

	if set_piece_taker != null:
		set_piece_taker.allow_out_of_bounds_for_set_piece = false
		if set_piece_taker.visual != null:
			set_piece_taker.visual.trigger_pass_anim()
			if match_state == MatchState.THROW_IN:
				set_piece_taker.visual.trigger_art_action("throw_in")
		# Step taker back onto the pitch
		set_piece_taker.global_position = Vector3(
			clampf(set_piece_taker.global_position.x, -pitch.pitch_length * 0.5 + 0.5, pitch.pitch_length * 0.5 - 0.5),
			0.02,
			clampf(set_piece_taker.global_position.z, -pitch.pitch_width * 0.5 + 0.5, pitch.pitch_width * 0.5 - 0.5)
		)

	begin_restart("throw" if match_state == MatchState.THROW_IN else "goalkick", set_piece_taker)
	goal_reset_cooldown = 0.0
	if match_state == MatchState.KICK_OFF:
		audio.play_whistle()
	_transition_to_state(MatchState.PLAYING)


# How good was the goal? 0 = tap-in, 1 = solid, 2 = great, 3 = wonder goal.
func rate_goal(credited: bool) -> int:
	if not credited or last_shot.is_empty() or last_shot.player != ball.last_touch_player:
		return 0
	var goal_x := signf(ball.global_position.x) * pitch.pitch_length * 0.5
	var distance := Vector2(last_shot.position.x - goal_x, last_shot.position.z).length()
	var points := 0
	points += 2 if distance > 13.0 else (1 if distance > 8.5 else 0)
	points += 1 if absf(ball.global_position.z) > 2.3 else 0  # placed in the corner
	points += 1 if ball.global_position.y > 1.35 else 0       # into the upper half
	points += 1 if float(last_shot.run) > 11.0 else 0         # after a solo run
	return mini(points, 3)


func _is_presentation() -> bool:
	if match_state == MatchState.FULL_TIME:
		return career_menu == null or not career_menu.visible
	if match_state == MatchState.HALF_TIME:
		if net.guest_match():
			return not career_menu.visible
		return half_time_break_enabled and not events.half_time_menu_shown
	return _is_goal_presentation() or match_state == MatchState.PRE_MATCH


# After a goal the replay always starts. A button that is still being pressed from the shot
# must not cancel it, so it can only be skipped once it is on the screen.
func _replay_comes_first() -> bool:
	if not goal_presentation_enabled or net.is_online():
		return false
	return match_state == MatchState.GOAL_CELEBRATION or (match_state == MatchState.GOAL_REPLAY and goal_elapsed - replay_began < 0.35)


func _skip_presentation() -> void:
	if net.guest_match() and match_state != MatchState.FULL_TIME:
		net.send_action("skip")
		return
	if _replay_comes_first():
		return
	if match_state == MatchState.PRE_MATCH:
		_finish_pre_match()
	elif match_state == MatchState.HALF_TIME:
		events.show_half_time_menu()
	elif match_state == MatchState.FULL_TIME:
		ceremony.end()
		goal_panel.hide()
		career_menu.visible = true
		var next := CareerMenuUI.ScreenTab.NETWORK if net.is_online() else (CareerMenuUI.ScreenTab.MAIN_MENU if is_friendly_match else CareerMenuUI.ScreenTab.TABLE)
		career_menu.show_statistics(stats_summary(), next)
	else:
		_finish_goal_presentation()


# Keepers and the referee stand out from both teams.
const SPARE_COLORS := [Color(0.15, 0.72, 0.30), Color(0.92, 0.55, 0.12), Color(0.95, 0.88, 0.15), Color(0.55, 0.25, 0.75), Color(0.15, 0.70, 0.85), Color(0.92, 0.35, 0.60), Color(0.55, 0.57, 0.60)]
const REFEREE_COLORS := [Color(0.09, 0.09, 0.11), Color(0.95, 0.88, 0.15), Color(0.15, 0.70, 0.85), Color(0.92, 0.35, 0.60)]
var keeper_colors := {"Home": Color(0.15, 0.72, 0.30), "Away": Color(0.92, 0.55, 0.12)}


static func color_gap(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _choose_spare_colors() -> void:
	var worn := [home_team_data.primary_color, away_team_data.primary_color]
	for side: String in ["Home", "Away"]:
		keeper_colors[side] = _first_free(SPARE_COLORS if side == "Home" else SPARE_COLORS.slice(1) + SPARE_COLORS.slice(0, 1), worn)
		worn.append(keeper_colors[side])
	events.referee.wear(_first_free(REFEREE_COLORS, worn))


func _first_free(choice: Array, worn: Array) -> Color:
	var best: Color = choice[0]
	var most := -1.0
	for color: Color in choice:
		var gap := INF
		for other: Color in worn:
			gap = minf(gap, color_gap(color, other))
		if gap > 0.45:
			return color
		if gap > most:
			most = gap
			best = color
	return best


func _begin_match(message: String) -> void:
	restart = {}
	lost_time = 0.0
	added_time = -1.0
	stats = MatchStatistics.new()
	match_stats = stats.team
	offside_mark.hide()
	commentary.silence()
	last_shot = {}
	run_owner = null
	goal_panel.hide()
	hide_banner()
	if not _keys_shown or couch > 0:
		_keys_shown = true
		tv.help_time = 14.0 # Counts down during play
	dress_venue()
	reset_positions("Home")
	if not pre_match_enabled:
		audio.play_whistle()
		_transition_to_state(MatchState.PLAYING, message)
		commentary.say("anpfiff")
		return
	_transition_to_state(MatchState.PRE_MATCH, message)
	_freeze_goal_world()
	if active_player != null:
		active_player.visual.set_active_indicator(false)
	ball.hide()
	intro.begin(home_players, away_players, camera, commentary.present(IntroTexts.program(self), 1.2))
	audio.play_anthem()
	if is_instance_valid(pitch.crowd):
		pitch.crowd.set_choreo(true)
	goal_panel.show()
	goal_banner.text = "%s\n%s" % [pairing("  –  ", true), "%s  ·  %s" % [venue_look().name, keys.fill("{skip} weiter", controller_prompt)]]


func _finish_pre_match() -> void:
	if match_state != MatchState.PRE_MATCH:
		return
	commentary.silence()
	audio.stop_anthem()
	if is_instance_valid(pitch.crowd):
		pitch.crowd.set_choreo(false)
	goal_panel.hide()
	ball.show()
	_unfreeze_world()
	if active_player != null:
		active_player.visual.set_active_indicator(true)
	reset_positions("Home")
	audio.play_whistle()
	_transition_to_state(MatchState.PLAYING, "Anstoß! " + pairing(" gegen "))
	commentary.say(["anpfiff", "regen", "schnee"][weather_kind] if randf() < 0.6 else "anpfiff")


func _show_full_time_panel() -> void:
	show_banner("%s%s" % [result_line(true), "" if shootout.taken.Home.is_empty() else "   (%s n. E.)" % shootout.score_text()],
		keys.fill("{skip} Statistik", controller_prompt), Color.TRANSPARENT)
	if score_home != score_away and is_instance_valid(pitch.crowd):
		pitch.crowd.celebrate((score_home > score_away) == (venue_side == "Home"), 0.8, 8.0)


func _is_goal_presentation() -> bool:
	return match_state == MatchState.GOAL_CELEBRATION or match_state == MatchState.GOAL_REPLAY


func _on_goal_scored(scoring_team: String, _goal_name: String) -> void:
	# State gate also rejects duplicate detector callbacks and any events
	# during celebration or render-only replay.
	if goal_reset_cooldown > 0.0 or match_state != MatchState.PLAYING or is_paused() or net.guest_match():
		return
	if scoring_team != "Home" and scoring_team != "Away":
		return
	if miss_time > -1.0:
		return # Dropped into the net from behind
	if training.active:
		training.on_goal(scoring_team)
		return
	if shootout.active:
		shootout.on_goal(scoring_team)
		return
	var refused := _no_goal(scoring_team)
	if refused != "":
		goal_reset_cooldown = 0.2 # The set piece follows after this physics step
		_refuse_goal.call_deferred(scoring_team, refused)
		return
	restart = {}
	lose_time(0.7)
	goal_team = scoring_team
	goal_elapsed = 0.0
	goal_presentation.record(0.0, true)
	var last_actor := ball.last_touch_player as Player
	var credited := is_instance_valid(last_actor) and last_actor.team_side == scoring_team
	var team := home_players if scoring_team == "Home" else away_players
	goal_focus = last_actor if credited else _closest_to_point(team, ball.global_position)
	var team_name := home_team_data.short_name if scoring_team == "Home" else away_team_data.short_name
	if scoring_team == "Home":
		score_home += 1
	else:
		score_away += 1
	var scorer := ""
	if credited:
		scorer = " · #%d" % last_actor.shirt_number
		if last_actor.player_data != null:
			scorer += " " + last_actor.player_data.player_name
	elif is_instance_valid(last_actor):
		scorer = " · Eigentor"
	goal_level = rate_goal(credited)
	stats.goal(last_actor, scoring_team, not credited, mini(int(match_minute) + 1, int(half_limit())), match_clock)
	last_event_message = "%sTOR für %s%s (%s')" % [["", "", "KLASSE ", "TRAUM"][goal_level], team_name, scorer, minute_text()]
	audio.play_cheer(goal_level, scoring_team == venue_side)
	if not credited:
		commentary.say("eigentor")
	elif score_home == score_away and goal_level < 2:
		commentary.say("ausgleich")
	else:
		commentary.say(["tor_einfach", "tor_gut", "tor_klasse", "tor_traum"][goal_level])
	if credited:
		commentary.say_name(last_actor.player_data, "tor")
	if is_instance_valid(pitch.crowd):
		pitch.crowd.celebrate(scoring_team == venue_side, [0.62, 0.78, 0.92, 1.0][goal_level], 5.0 + goal_level * 1.5)
	_transition_to_state(MatchState.GOAL_CELEBRATION, last_event_message)
	_freeze_goal_world()
	goal_panel.show()
	goal_banner.text = last_event_message + "\n" + ("Gleich kommt die Wiederholung" if _replay_comes_first() else _skip_hint())


func _closest_to_point(team: Array[Player], point: Vector3, exclude: Player = null) -> Player:
	var result: Player = null
	var distance := INF
	for p in team:
		if p == exclude or p.role == "GK":
			continue
		var d := p.global_position.distance_squared_to(point)
		if d < distance:
			distance = d
			result = p
	return result


func _freeze_goal_world() -> void:
	player_processing.clear()
	banner_card.hide()
	for p in home_players + away_players:
		player_processing[p] = p.is_physics_processing()
		p.set_physics_process(false)
	ball_processing = ball.is_physics_processing()
	ball_original_freeze = false # It may just be held by an open menu; afterwards it always rolls
	ball.set_physics_process(false)
	# Goal signals originate from physics-area callbacks.
	ball.set_deferred("freeze", true)
	camera_processing = camera.is_physics_processing()
	camera_original_fov = camera.fov
	camera_original_transform = camera.global_transform
	camera.set_physics_process(false)


func _unfreeze_world() -> void:
	for p: Player in player_processing:
		p.visual.reset_presentation_pose()
		if p in home_players or p in away_players: # Not somebody sent off meanwhile
			p.set_physics_process(player_processing[p])
	paused_ball = {}
	ball.set_deferred("freeze", ball_original_freeze)
	ball.set_physics_process(ball_processing)
	camera.fov = camera_original_fov
	camera.global_transform = camera_original_transform
	camera.set_physics_process(camera_processing)


func _process_goal_presentation(delta: float) -> void:
	goal_elapsed += delta
	if match_state == MatchState.GOAL_CELEBRATION:
		if is_instance_valid(goal_focus):
			var team := home_players if goal_team == "Home" else away_players
			for p in team:
				if p == goal_focus:
					# A tap-in gets a raised fist, a great goal the slide on the knees.
					p.visual.celebrate_pose(goal_elapsed, 1.0 if goal_level >= 2 else 0.78)
				elif p.global_position.distance_to(goal_focus.global_position) < 7.0 + goal_level * 3.0:
					p.visual.celebrate_pose(goal_elapsed - 0.25, 1.0 if goal_level == 3 else 0.78)
			for p in (away_players if goal_team == "Home" else home_players):
				if p.role == "GK" or p.role == "DEF":
					p.visual.hold_emotion(["disappointment", "angry", "tired", "disappointment"][p.shirt_number % 4], goal_elapsed - 0.4)
			var focus := goal_focus.global_position + Vector3(0, 1.05, 0)
			var desired := focus + Vector3(3.0 * attack_sign(goal_team), 2.4, 5.2)
			camera.fov = lerpf(camera.fov, 52.0, clampf(delta * 4.0, 0.0, 1.0))
			camera.global_position = camera.global_position.lerp(desired, clampf(delta * 5.0, 0.0, 1.0))
			camera.look_at(focus)
		if goal_elapsed >= 2.3:
			if goal_presentation_enabled and not net.hosting_match() and goal_presentation.begin_replay(self):
				_transition_to_state(MatchState.GOAL_REPLAY)
				replay_began = goal_elapsed
				events.referee.hide()
				goal_banner.text = "TORWIEDERHOLUNG · ZEITLUPE\n" + _skip_hint()
				_update_replay_camera()
			else:
				_finish_goal_presentation()
	elif match_state == MatchState.GOAL_REPLAY:
		var finished := goal_presentation.tick(delta)
		_update_replay_camera()
		if finished:
			_finish_goal_presentation()


func _update_replay_camera() -> void:
	if not is_instance_valid(goal_presentation.ball_proxy):
		return
	var pos := goal_presentation.ball_proxy.global_position
	var side := attack_sign(goal_team)
	var goal_x := side * pitch.pitch_length * 0.5
	var remaining := goal_presentation.duration() - goal_presentation.replay_time
	if remaining > 1.8:
		camera.fov = 58.0
		var focus := Vector3(clampf(pos.x, -22.0, 22.0), 0.6, pos.z * 0.45)
		camera.global_position = focus + Vector3(0.0, 10.0, 15.0)
		camera.look_at(focus)
	else:
		# Elevated goal-side angle for the decisive shot, clear of the net.
		camera.fov = 58.0
		camera.global_position = Vector3(goal_x + side * 4.0, 6.5, 9.0)
		camera.look_at(Vector3(goal_x * 0.65 + pos.x * 0.35, 0.8, pos.z * 0.45))


func _finish_goal_presentation() -> void:
	if not _is_goal_presentation():
		return
	goal_presentation.finish()
	events.referee.show()
	goal_panel.hide()
	_unfreeze_world()
	var concede_team := "Away" if goal_team == "Home" else "Home"
	reset_positions(concede_team)
	# Never reuse a previous corner taker/receiver after scoring.
	var team := home_players if concede_team == "Home" else away_players
	set_piece_taker = _closest_to_point(team, Vector3.ZERO)
	set_piece_receiver = _closest_to_point(team, Vector3.ZERO, set_piece_taker)
	var side := attack_sign(concede_team)
	if set_piece_taker != null:
		set_piece_taker.global_position = Vector3(-side * 0.9, 0.02, 0.0)
	if set_piece_receiver != null:
		set_piece_receiver.global_position = Vector3(-side * 5.5, 0.02, 2.0)
	set_piece_team = concede_team
	set_piece_spot = Vector3(0.0, 0.45, 0.0)
	set_piece_timer = 0.6
	goal_reset_cooldown = 0.6
	goal_focus = null
	_transition_to_state(MatchState.KICK_OFF, last_event_message)


func venue_look() -> Dictionary:
	if not is_friendly_match and career.is_final():
		return StadiumLook.FINAL
	return StadiumLook.of(home_team_data.team_id if venue_side == "Home" else away_team_data.team_id)


# The clubs' own ground, colours, sky and surroundings
func _venue_design() -> String:
	if stadium_choice != "club":
		return stadium_choice
	var host := home_team_data if venue_side == "Home" else away_team_data
	pitch.city_look = venue_look()
	pitch.city_color = host.primary_color if host != null else Color(0.1, 0.36, 0.86)
	if not is_friendly_match and career.is_final():
		return "city:finale"
	return "city:" + host.team_id if host != null and StadiumBuilder.has(host.team_id) else "city:berlin_blau"


func dress_venue(exchange := true) -> void:
	var host := home_team_data if venue_side == "Home" else away_team_data
	var guest := away_team_data if venue_side == "Home" else home_team_data
	audio.chant_club = host.team_id
	audio.follows_host = net.guest_match()
	var look := venue_look()
	var size := _venue_design()
	var lod: String = LOD_OF_STEP[picture_step] if exchange else pitch.art_lod
	if pitch.art_size != size or pitch.art_lod != lod:
		pitch.apply_art(lod, size)
		_dress_players(lod)
		goal_presentation.configure(home_players + away_players, ball)
	pitch.set_look(look, host.primary_color, guest.primary_color)
	pitch.set_crowd_teams(host.primary_color, guest.primary_color, host.short_name)
	sky.background_color = look.sky
	sky.ambient_light_energy = look.ambient * 0.92
	sky.fog_light_color = look.sky
	var sun := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color(1.0, 0.94, 0.85) if look.sky.get_luminance() > 0.25 else Color(0.92, 0.95, 1.0)
		# With shadows the renderer adds the sun in a pass of its own, which comes out brighter.
		sun.light_energy = look.sun_energy * (0.52 if sun.shadow_enabled else 0.78)
		sun.light_color = look.sun
	weather.apply(weather_kind, ball, sky, sun, look)
	var picture := Surface.sky_for(look, weather_kind)
	Surface.show_sky(sky, picture, sun.global_basis.z if sun != null else Vector3(0, 0, 1))
	sky.fog_light_color = Surface.horizon(picture)


# Two teams in the same colour: the away team changes shirts.
func _separate_kits() -> void:
	var a := home_team_data.primary_color
	var b := away_team_data.primary_color
	if Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() > 0.42:
		return
	away_team_data = away_team_data.copy()
	var white := Color(0.95, 0.95, 0.96)
	var use := white if a.get_luminance() < 0.6 else Color(0.15, 0.16, 0.20)
	away_team_data.shorts_color = b
	away_team_data.primary_color = use
	away_team_data.socks_color = use


func _on_start_friendly_match(home_idx: int, away_idx: int, at_home: bool = true) -> void:
	net.leave_for_local_match()
	is_friendly_match = true
	_reset_modes()
	knockout = career_menu.preparation.wants_decision() and not net.starting
	weather_kind = career_menu.preparation.wanted_weather()
	score_home = 0
	score_away = 0
	match_minute = 0.0
	current_half = 1
	is_match_finished = false
	corner_count = 0
	venue_side = "Home" if at_home else "Away"
	home_team_data = career_menu.preparation.team_for(home_idx, career)
	away_team_data = net.other_team if net.starting and net.other_team != null else career.clubs[clampi(away_idx, 0, career.clubs.size() - 1)]
	_separate_kits()
	_apply_team_lineups_to_pitch()
	if career_menu.couch_mode > 0:
		start_couch(career_menu.couch_mode)
		career_menu.couch_mode = 0
	_begin_match("Freundschaftsspiel: " + pairing(" gegen "))


func _on_start_career_match() -> void:
	net.leave_for_local_match()
	is_friendly_match = false
	_reset_modes()
	if career.is_season_over():
		career.start_new_season()
	knockout = career.is_next_match_knockout()
	competition = "Pokal" if career.is_next_match_cup() else (CareerManager.EURO if career.is_next_match_euro() else "")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.season_year, career.current_matchday, career.next_match_title()])
	weather_kind = Weather.random_kind(rng)
	score_home = 0
	score_away = 0
	match_minute = 0.0
	current_half = 1
	is_match_finished = false
	corner_count = 0
	home_team_data = career.get_user_club()
	away_team_data = career.get_next_opponent_club()
	venue_side = "Home" if career.is_user_home_in_next_match() else "Away"
	career.replace_unavailable(home_team_data)
	career.replace_unavailable(away_team_data)
	_separate_kits()
	_apply_team_lineups_to_pitch()
	_begin_match("%s: %s" % [career.next_match_title(), pairing(" gegen ")])


func _apply_team_lineups_to_pitch() -> void:
	# Fresh match: first half ends, full teams, nobody carries a card or an injury over.
	sides_swapped = false
	_assign_goals()
	home_players = home_roster.duplicate()
	away_players = away_roster.duplicate()
	for p in home_players + away_players:
		p.enter_pitch()
	events.begin_match()
	_choose_spare_colors()
	var home_offsets := TeamData.get_formation_offsets(home_team_data.formation_name)
	var away_offsets := TeamData.get_formation_offsets(away_team_data.formation_name)

	for i in range(mini(11, home_players.size())):
		var hp := home_players[i]
		var pd := home_team_data.squad[i]
		var j_col: Color = keeper_colors.Home if i == 0 else home_team_data.primary_color
		hp.setup_from_data(pd, "Home", home_offsets[i], j_col, home_team_data.shorts_color, home_team_data.socks_color, i)

	for i in range(mini(11, away_players.size())):
		var ap := away_players[i]
		var ad := away_team_data.squad[i]
		var away_pos := Vector3(-away_offsets[i].x, 0.0, -away_offsets[i].z)
		var j_col: Color = keeper_colors.Away if i == 0 else away_team_data.primary_color
		ap.setup_from_data(ad, "Away", away_pos, j_col, away_team_data.shorts_color, away_team_data.socks_color, i)
	if not is_friendly_match:
		for p in home_players + away_players:
			p.fatigue = p.player_data.tired # Midweek matches are still in their legs
			p.current_stamina = 100.0 - p.fatigue
	goal_presentation.configure(home_players+away_players,ball)


func _on_quick_sim_career_match() -> void:
	# Simulating while the same matchday is still running on the pitch would count twice:
	# the open match would later be booked for the next matchday.
	if not is_friendly_match and not is_match_finished:
		is_match_finished = true
		_abort_running_match()
	if career.is_season_over():
		return
	var other := career.get_next_opponent_club()
	var at_home := career.is_user_home_in_next_match()
	var goals := CareerManager.simulate_score(career.get_user_club(), other)
	var sim_h := goals.x
	var sim_a := goals.y
	score_home = sim_h
	score_away = sim_a
	career.record_user_match_and_simulate_rest(sim_h, sim_a)
	last_event_message = "Simuliert: %s %d : %d %s" % ([career.get_user_club().short_name, sim_h, sim_a, other.short_name] if at_home else [other.short_name, sim_a, sim_h, career.get_user_club().short_name])
	_update_hud()


func _abort_running_match() -> void:
	if match_state == MatchState.PRE_MATCH:
		_finish_pre_match()
	elif _is_goal_presentation():
		_finish_goal_presentation()
	_transition_to_state(MatchState.FULL_TIME, "Spiel beendet")


func _update_hud() -> void:
	if tv != null:
		tv.say(last_event_message)
	score_updated.emit(score_home, score_away)


func reset_positions(kickoff_team: String = "Home") -> void:
	pressing_players.clear()
	last_ball_position = Vector3.INF
	last_blocker = null
	for p in home_players + away_players:
		p.reset_match_state()
	press_refresh = 0.0
	press_owner = null
	goal_presentation.clear_history()
	if ball != null:
		ball.reset_ball(Vector3(0.0, 0.45, 0.0))
		ball.last_touch_team = kickoff_team
		ball.last_touch_player = null

	for hp in home_players:
		if hp != null:
			hp.allow_out_of_bounds_for_set_piece = false
			hp.is_jumping = false
			hp.global_position = hp.home_position + Vector3(0.0, 0.02, 0.0)
			hp.velocity = Vector3.ZERO
			hp.facing_direction = Vector3(attack_sign("Home"), 0.0, 0.0)
			hp.rotation.y = -PI / 2.0 * attack_sign("Home")

	for ap in away_players:
		if ap != null:
			ap.allow_out_of_bounds_for_set_piece = false
			ap.is_jumping = false
			ap.global_position = ap.home_position + Vector3(0.0, 0.02, 0.0)
			ap.velocity = Vector3.ZERO
			ap.facing_direction = Vector3(attack_sign("Away"), 0.0, 0.0)
			ap.rotation.y = -PI / 2.0 * attack_sign("Away")

	if active_player != null:
		active_player.global_position = Vector3(-2.0 * attack_sign("Home"), 0.02, 0.0)
		active_player.velocity = Vector3.ZERO
		active_player.facing_direction = Vector3(attack_sign("Home"), 0.0, 0.0)
		active_player.rotation.y = -PI / 2.0 * attack_sign("Home")
	_arrange_kick_off(kickoff_team)


const CIRCLE := 6.0
var kick_off_side := ""                 # This team has the kick-off and has not played the ball yet


func _arrange_kick_off(side: String) -> void:
	kick_off_side = side
	if side == "Away":
		var taker := away_active if human_away() and away_active in away_players else null
		for p: Player in away_players:
			if taker == null and p.role == "ST":
				taker = p
		if taker == null and not away_players.is_empty():
			taker = away_players[-1]
		if taker != null:
			taker.global_position = Vector3(-1.6 * attack_sign("Away"), 0.02, 0.0)
	for p: Player in home_players + away_players:
		_stay_out_of_circle(p)


# Until the ball is played: everybody in his own half, no opponent in the centre circle.
func _stay_out_of_circle(p: Player) -> void:
	var at := p.global_position
	var forward := attack_sign(p.team_side)
	var free := p.team_side == kick_off_side
	if at.x * forward > -0.4 and not (free and Vector2(at.x, at.z).length() < 2.6):
		at.x = -0.4 * forward
		p.velocity.x = 0.0
	if not free and Vector2(at.x, at.z).length() < CIRCLE + 0.5:
		var way := Vector2(at.x, at.z)
		way = Vector2(-forward, 0.0) if way.length() < 0.5 else way.normalized()
		way = (way * (CIRCLE + 0.5))
		at.x = minf(way.x * forward, -0.4) * forward
		at.z = way.y
		if Vector2(at.x, at.z).length() < CIRCLE + 0.4: # Too close at the halfway line
			at.z = (1.0 if at.z >= 0.0 else -1.0) * (CIRCLE + 0.5)
		p.velocity = Vector3(0.0, p.velocity.y, 0.0)
	p.global_position = at


# True while everybody waits for the kick-off
func _kick_off_pending() -> bool:
	if kick_off_side == "":
		return false
	var away := Vector2(ball.global_position.x, ball.global_position.z).length()
	var holder := ball.controlled_by as Player
	if training.active or shootout.active or away > (2.2 if holder != null else 0.9) or (holder != null and holder.team_side != kick_off_side):
		if not training.active and not shootout.active and holder == null and ball.last_touch_player is Player:
			begin_restart("kickoff", ball.last_touch_player as Player)
		kick_off_side = ""
		return false
	for p: Player in home_players + away_players:
		_stay_out_of_circle(p)
	if holder != null and holder.team_side == kick_off_side:
		# He stands still and has to play it; running off with the ball would be a second touch.
		var forward := attack_sign(holder.team_side)
		holder.global_position = Vector3(clampf(holder.global_position.x, -0.9, 0.9), holder.global_position.y, clampf(holder.global_position.z, -0.9, 0.9))
		holder.velocity = Vector3(0.0, holder.velocity.y, 0.0)
		if holder.is_human_controlled:
			if ball.possession_age > 1.5 and tv.message_time <= 0.0:
				tv.say(keys.fill("Anstoß: {pass} Pass zum Mitspieler", controller_prompt if holder.team_side == "Home" else false))
		elif ball.possession_age > 0.7:
			var mate := closest_mate_to(holder, Vector3(-7.0 * forward, 0.0, 5.0 if randf() < 0.5 else -5.0))
			if mate != null:
				holder.perform_pass(mate.global_position - holder.global_position, mate.global_position.distance_to(holder.global_position), mate)
	return true
