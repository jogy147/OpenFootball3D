extends Node3D
class_name HumanoidVisual

enum AnimState { IDLE, RUN, PASS, SHOOT }

var current_state: AnimState = AnimState.IDLE
var anim_time: float = 0.0
var action_timer: float = 0.0
var action_duration: float = 0.28

# Pivots for hierarchical limb animation (improved realistic proportions)
var torso_pivot: Node3D
var head_pivot: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_knee_pivot: Node3D
var right_knee_pivot: Node3D

var active_ring: MeshInstance3D
var overhead_marker: Label3D
var number_label_back: Label3D
var number_label_front: Label3D

# Materials so we can dynamically recolor kits (Home / Away / GK)
var mat_skin: StandardMaterial3D
var mat_hair: StandardMaterial3D
var mat_jersey: StandardMaterial3D
var mat_shorts: StandardMaterial3D
var mat_socks: StandardMaterial3D
var mat_boots: StandardMaterial3D
var mat_ring: StandardMaterial3D
const Art = preload("res://scripts/football_art.gd")
# Ground speed (m/s) each clip was animated for. Playback follows the real speed, so feet do not slide.
const CLIP_SPEED := {"walk": 0.77, "jog": 4.63, "sprint": 6.77, "run_back": 0.85, "strafe_left": 0.72, "strafe_right": 0.62}
const BIG_JOY := ["celebrate_knee_slide", "celebrate_backflip", "celebrate_victory"]
const JOY := ["celebrate_fist_pump", "celebrate_pump", "celebrate_cheer", "celebrate_victory", "celebrate_dance", "celebrate_charleston"]
var art_model: Node3D
var art_animation: AnimationPlayer
var art_rig: Skeleton3D
var art_variant := ""
var art_lod := "low"
var art_clip := ""
var art_action_remaining := 0.0
var kit_jersey := Color.WHITE
var kit_shorts := Color.WHITE
var kit_socks := Color.WHITE
var kit_number := 9
var kit_person := ""
var figure := 0

func set_art_variant(team: String, role: String, number: int, lod: String = "") -> void:
	if not lod.is_empty():
		art_lod = lod
	figure = FigureLook.figure_for(kit_person if not kit_person.is_empty() else team + str(number), role == "GK")
	var variant := "figur_%d" % figure
	if is_instance_valid(art_model) and art_variant == variant + "_" + art_lod:
		return
	var model := Art.instantiate(FigureLook.path(figure, art_lod))
	if model == null:
		return
	if is_instance_valid(art_model):
		remove_child(art_model)
		art_model.queue_free()
	art_model = model
	art_model.name = "BlenderPlayer"
	# Model looks along +Z, gameplay forward is -Z.
	art_model.rotation.y = PI
	add_child(art_model)
	art_variant = variant + "_" + art_lod
	var rigs := model.find_children("*","Skeleton3D",true,false)
	art_rig = rigs[0] as Skeleton3D if not rigs.is_empty() else null
	art_animation = Art.bind_animation(model)
	art_clip = ""
	art_action_remaining = 0.0
	torso_pivot.hide()
	_apply_art_kit()
	_play_art("idle")
	if art_animation != null:
		art_animation.advance(0.0)

func _apply_art_kit() -> void:
	if not is_instance_valid(art_model):
		return
	var kit := {"shirt": kit_jersey, "shorts": kit_shorts, "socks": kit_socks, "number": kit_number, "person": kit_person}
	for node in art_model.find_children("*","MeshInstance3D",true,false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for i in range(mesh.mesh.get_surface_count()):
			var mat := mesh.mesh.surface_get_material(i)
			if mat != null:
				mesh.set_surface_override_material(i, FigureLook.dress(String(mat.resource_name).trim_prefix("Figur_"), figure, kit))

func _play_art(clip: String, force: bool = false) -> void:
	if art_animation == null or not art_animation.has_animation(clip):
		return
	if art_clip == clip and not force:
		return
	art_clip = clip
	art_animation.play(clip,0.12 if not force else 0.0)

func trigger_art_action(clip: String) -> void:
	if art_animation != null and art_animation.has_animation(clip):
		art_action_remaining = art_animation.get_animation(clip).length
		_play_art(clip,true)
		art_animation.advance(0.0)

func _update_art(delta: float, speed: float) -> void:
	if art_animation == null:
		return
	if art_action_remaining > 0.0:
		art_action_remaining = maxf(0.0, art_action_remaining-delta)
	else:
		_play_art(_locomotion_clip(speed))
	var rate := 1.0
	if CLIP_SPEED.has(art_clip):
		rate = _step_rate(art_clip, speed)
	art_animation.advance(delta * rate)


func _step_rate(clip: String, speed: float) -> float:
	return clampf(speed / float(CLIP_SPEED[clip]), 0.5, 2.6)


# Different limits up and down, so players near a limit do not flicker between two clips.
func _locomotion_clip(speed: float) -> String:
	var order := ["idle", "walk", "jog", "sprint"]
	var limits := [0.25, 1.75, 5.5]
	var body := get_parent() as CharacterBody3D
	if body != null and speed >= 0.25 and speed < 2.4:
		# Sideways and backwards, eyes on the ball
		var way := (body.global_basis.inverse() * body.velocity).normalized()
		if absf(way.x) > 0.8:
			return "strafe_left" if way.x > 0.0 else "strafe_right" # The clips are named as seen from the front
		if way.z > 0.8:
			return "run_back"
	var current := order.find(art_clip)
	var next := 0
	for i in range(limits.size()):
		var limit: float = limits[i] * (0.88 if current > i else 1.0)
		if speed >= limit:
			next = i + 1
	return order[next]



func _ready() -> void:
	_init_materials()
	_build_humanoid()


func _init_materials() -> void:
	mat_skin = StandardMaterial3D.new()
	mat_skin.albedo_color = Color(0.91, 0.74, 0.60)
	mat_skin.roughness = 0.85

	mat_hair = StandardMaterial3D.new()
	mat_hair.albedo_color = Color(0.16, 0.11, 0.08)
	mat_hair.roughness = 0.9

	mat_jersey = StandardMaterial3D.new()
	mat_jersey.albedo_color = Color(0.12, 0.38, 0.85)
	mat_jersey.roughness = 0.72

	mat_shorts = StandardMaterial3D.new()
	mat_shorts.albedo_color = Color(0.95, 0.95, 0.97)
	mat_shorts.roughness = 0.78

	mat_socks = StandardMaterial3D.new()
	mat_socks.albedo_color = Color(0.12, 0.38, 0.85)
	mat_socks.roughness = 0.8

	mat_boots = StandardMaterial3D.new()
	mat_boots.albedo_color = Color(0.09, 0.09, 0.11)
	mat_boots.roughness = 0.45

	mat_ring = StandardMaterial3D.new()
	mat_ring.albedo_color = Color(1.0, 0.88, 0.12)
	mat_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _build_humanoid() -> void:
	# 1. Torso & Pelvis root pivot (pelvis height ~0.88m for athletic 1.80m silhouette)
	torso_pivot = Node3D.new()
	torso_pivot.name = "TorsoPivot"
	torso_pivot.position = Vector3(0.0, 0.88, 0.0)
	add_child(torso_pivot)

	# Pelvis / Shorts hip block
	var pelvis_mesh := _make_box(Vector3(0.35, 0.18, 0.22), mat_shorts)
	pelvis_mesh.name = "PelvisShorts"
	pelvis_mesh.position = Vector3(0.0, 0.03, 0.0)
	torso_pivot.add_child(pelvis_mesh)

	# Lower Waist & Upper Chest (athletic V-taper)
	var waist_mesh := _make_box(Vector3(0.36, 0.22, 0.22), mat_jersey)
	waist_mesh.name = "JerseyWaist"
	waist_mesh.position = Vector3(0.0, 0.22, 0.0)
	torso_pivot.add_child(waist_mesh)

	var chest_mesh := _make_box(Vector3(0.42, 0.30, 0.24), mat_jersey)
	chest_mesh.name = "JerseyTorso"
	chest_mesh.position = Vector3(0.0, 0.45, 0.0)
	torso_pivot.add_child(chest_mesh)

	# Collar & Neck
	var collar_mesh := _make_box(Vector3(0.19, 0.05, 0.25), mat_shorts)
	collar_mesh.name = "Collar"
	collar_mesh.position = Vector3(0.0, 0.61, 0.0)
	torso_pivot.add_child(collar_mesh)

	var neck_mesh := _make_box(Vector3(0.12, 0.09, 0.12), mat_skin)
	neck_mesh.name = "Neck"
	neck_mesh.position = Vector3(0.0, 0.65, 0.0)
	torso_pivot.add_child(neck_mesh)

	# Shirt Number on Back (+Z in local space) and Front (-Z in local space)
	number_label_back = Label3D.new()
	number_label_back.name = "ShirtNumberLabel"
	number_label_back.text = "9"
	number_label_back.font_size = 48
	number_label_back.pixel_size = 0.0052
	number_label_back.modulate = Color(0.98, 0.98, 0.98)
	number_label_back.outline_size = 8
	number_label_back.outline_modulate = Color(0.06, 0.06, 0.08)
	number_label_back.position = Vector3(0.0, 0.42, 0.13)
	torso_pivot.add_child(number_label_back)

	number_label_front = Label3D.new()
	number_label_front.name = "ShirtNumberFront"
	number_label_front.text = "9"
	number_label_front.font_size = 28
	number_label_front.pixel_size = 0.0045
	number_label_front.modulate = Color(0.98, 0.98, 0.98)
	number_label_front.outline_size = 6
	number_label_front.outline_modulate = Color(0.06, 0.06, 0.08)
	number_label_front.rotation.y = PI
	number_label_front.position = Vector3(0.10, 0.48, -0.13)
	torso_pivot.add_child(number_label_front)

	# 2. Head & Hair
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.68, 0.0)
	torso_pivot.add_child(head_pivot)

	var head_mesh := MeshInstance3D.new()
	head_mesh.name = "HeadMesh"
	var sphere := SphereMesh.new()
	sphere.radius = 0.135
	sphere.height = 0.28
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = mat_skin
	head_mesh.mesh = sphere
	head_mesh.position = Vector3(0.0, 0.14, 0.0)
	head_pivot.add_child(head_mesh)

	var hair_mesh := _make_box(Vector3(0.25, 0.10, 0.26), mat_hair)
	hair_mesh.name = "HairCap"
	hair_mesh.position = Vector3(0.0, 0.24, 0.015)
	head_pivot.add_child(hair_mesh)

	# 3. Left & Right Arms (Shoulder Sleeve + Forearm + Hand)
	left_arm_pivot = _build_arm("LeftArmPivot", Vector3(-0.27, 0.56, 0.0))
	torso_pivot.add_child(left_arm_pivot)

	right_arm_pivot = _build_arm("RightArmPivot", Vector3(0.27, 0.56, 0.0))
	torso_pivot.add_child(right_arm_pivot)

	# 4. Left & Right Legs with articulated Knee joints
	left_leg_pivot = _build_leg("LeftLegPivot", Vector3(-0.115, 0.0, 0.0), true)
	torso_pivot.add_child(left_leg_pivot)

	right_leg_pivot = _build_leg("RightLegPivot", Vector3(0.115, 0.0, 0.0), false)
	torso_pivot.add_child(right_leg_pivot)

	# 5. Active player selection indicator ring on ground + overhead billboard tag
	active_ring = MeshInstance3D.new()
	active_ring.name = "ActiveIndicatorRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.48
	torus.outer_radius = 0.62
	torus.rings = 16
	torus.ring_segments = 12
	torus.material = mat_ring
	active_ring.mesh = torus
	active_ring.position = Vector3(0.0, 0.03, 0.0)
	active_ring.visible = false
	add_child(active_ring)

	overhead_marker = Label3D.new()
	overhead_marker.name = "OverheadPlayerTag"
	overhead_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	overhead_marker.no_depth_test = true
	overhead_marker.font_size = 38
	overhead_marker.pixel_size = 0.0055
	overhead_marker.modulate = Color(1.0, 0.92, 0.20)
	overhead_marker.outline_size = 8
	overhead_marker.outline_modulate = Color(0.05, 0.05, 0.08)
	overhead_marker.position = Vector3(0.0, 2.15, 0.0)
	overhead_marker.text = "▼ #9"
	overhead_marker.visible = false
	add_child(overhead_marker)


func _build_arm(node_name: String, pivot_pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_pos

	# Jersey Sleeve
	var sleeve := _make_box(Vector3(0.125, 0.20, 0.125), mat_jersey)
	sleeve.name = "Sleeve"
	sleeve.position = Vector3(0.0, -0.09, 0.0)
	pivot.add_child(sleeve)

	# Forearm & Hand (Skin)
	var forearm := _make_box(Vector3(0.095, 0.29, 0.095), mat_skin)
	forearm.name = "Forearm"
	forearm.position = Vector3(0.0, -0.32, 0.0)
	pivot.add_child(forearm)

	return pivot


func _build_leg(node_name: String, pivot_pos: Vector3, is_left: bool) -> Node3D:
	var hip_pivot := Node3D.new()
	hip_pivot.name = node_name
	hip_pivot.position = pivot_pos

	# Shorts thigh
	var shorts_leg := _make_box(Vector3(0.155, 0.26, 0.165), mat_shorts)
	shorts_leg.name = "ShortsThigh"
	shorts_leg.position = Vector3(0.0, -0.13, 0.0)
	hip_pivot.add_child(shorts_leg)

	# Bare knee (Skin)
	var knee_mesh := _make_box(Vector3(0.125, 0.14, 0.125), mat_skin)
	knee_mesh.name = "KneeSkin"
	knee_mesh.position = Vector3(0.0, -0.32, 0.0)
	hip_pivot.add_child(knee_mesh)

	# Knee Pivot for realistic lower-leg flexion during running & shooting
	var knee_pivot := Node3D.new()
	knee_pivot.name = "KneePivot"
	knee_pivot.position = Vector3(0.0, -0.36, 0.0)
	hip_pivot.add_child(knee_pivot)
	if is_left:
		left_knee_pivot = knee_pivot
	else:
		right_knee_pivot = knee_pivot

	# Football Socks (Stutzen) - also attach directly readable alias on hip_pivot for test checks
	var sock := _make_box(Vector3(0.125, 0.32, 0.125), mat_socks)
	sock.name = "SockCalf"
	sock.position = Vector3(0.0, -0.18, 0.0)
	knee_pivot.add_child(sock)

	# Football Boot (Fußballschuh, forward is -Z in local player space)
	var boot := _make_box(Vector3(0.135, 0.10, 0.26), mat_boots)
	boot.name = "FootballBoot"
	boot.position = Vector3(0.0, -0.38, -0.045)
	knee_pivot.add_child(boot)

	return hip_pivot


func _make_box(box_size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	bm.material = mat
	mi.mesh = bm
	return mi


func apply_kit(
	jersey_col: Color,
	shorts_col: Color,
	socks_col: Color,
	shirt_num: int = 9,
	player_display_name: String = "",
	boot_col: Color = Color(0.09, 0.09, 0.11)
) -> void:
	if mat_jersey == null:
		_init_materials()
	kit_jersey = jersey_col
	kit_shorts = shorts_col
	kit_socks = socks_col
	kit_number = shirt_num
	kit_person = player_display_name
	_apply_art_kit()
	mat_jersey.albedo_color = jersey_col
	mat_shorts.albedo_color = shorts_col
	mat_socks.albedo_color = socks_col
	mat_boots.albedo_color = boot_col
	if number_label_back != null:
		number_label_back.text = str(shirt_num)
	if number_label_front != null:
		number_label_front.text = str(shirt_num)
	if overhead_marker != null:
		var short_n := player_display_name.split(" ")[-1] if not player_display_name.is_empty() else ""
		overhead_marker.text = "▼ #%d %s" % [shirt_num, short_n]


func set_active_indicator(is_active: bool, ring_color: Color = Color(1.0, 0.88, 0.12)) -> void:
	if active_ring != null:
		active_ring.visible = is_active
		mat_ring.albedo_color = ring_color
	if overhead_marker != null:
		overhead_marker.visible = is_active


func trigger_pass_anim() -> void:
	trigger_art_action("pass_short")
	current_state = AnimState.PASS
	action_timer = 0.0
	action_duration = 0.26


func trigger_shoot_anim() -> void:
	trigger_art_action("shoot_power")
	current_state = AnimState.SHOOT
	action_timer = 0.0
	action_duration = 0.38


func update_animation(delta: float, horizontal_speed: float) -> void:
	_update_art(delta, horizontal_speed)
	# The old block figure is only the fallback. Do not animate it while it is hidden.
	if torso_pivot == null or art_animation != null:
		return

	anim_time += delta

	# 1. One-shot Pass / Shoot animations with backswing & follow-through
	if current_state == AnimState.PASS or current_state == AnimState.SHOOT:
		action_timer += delta
		var progress := clampf(action_timer / action_duration, 0.0, 1.0)
		var is_shoot := (current_state == AnimState.SHOOT)
		# Backswing (0..0.3) then forward strike (0.3..1.0)
		var strike_phase := sin(progress * PI)
		var kick_amp := 1.38 if is_shoot else 0.88

		right_leg_pivot.rotation.x = lerp(-0.55, kick_amp, strike_phase)
		if right_knee_pivot != null:
			right_knee_pivot.rotation.x = -0.65 * (1.0 - progress)
		left_leg_pivot.rotation.x = -0.28 * strike_phase
		left_arm_pivot.rotation.x = 0.75 * strike_phase
		left_arm_pivot.rotation.z = -0.25 * strike_phase
		right_arm_pivot.rotation.x = -0.60 * strike_phase
		torso_pivot.rotation.x = 0.18 * strike_phase
		torso_pivot.position.y = 0.88

		if action_timer >= action_duration:
			if right_knee_pivot != null:
				right_knee_pivot.rotation.x = 0.0
			left_arm_pivot.rotation.z = 0.0
			current_state = AnimState.IDLE if horizontal_speed < 0.25 else AnimState.RUN
		return

	# 2. Locomotion (RUN vs IDLE) with knee articulation
	if horizontal_speed > 0.25:
		current_state = AnimState.RUN
		var speed_ratio := clampf(horizontal_speed / 8.2, 0.35, 1.45)
		var cycle := anim_time * 11.0 * speed_ratio
		var leg_swing := sin(cycle) * 0.76 * speed_ratio
		var arm_swing := sin(cycle) * 0.64 * speed_ratio

		left_leg_pivot.rotation.x = leg_swing
		right_leg_pivot.rotation.x = -leg_swing
		if left_knee_pivot != null:
			left_knee_pivot.rotation.x = -maxf(0.0, -cos(cycle)) * 0.65 * speed_ratio
		if right_knee_pivot != null:
			right_knee_pivot.rotation.x = -maxf(0.0, cos(cycle)) * 0.65 * speed_ratio

		left_arm_pivot.rotation.x = -arm_swing
		right_arm_pivot.rotation.x = arm_swing

		torso_pivot.position.y = 0.88 + absf(cos(cycle)) * 0.04
		torso_pivot.rotation.x = -0.10 * speed_ratio
	else:
		current_state = AnimState.IDLE
		var breathe := sin(anim_time * 2.6) * 0.04
		left_leg_pivot.rotation.x = move_toward(left_leg_pivot.rotation.x, 0.0, delta * 7.0)
		right_leg_pivot.rotation.x = move_toward(right_leg_pivot.rotation.x, 0.0, delta * 7.0)
		if left_knee_pivot != null:
			left_knee_pivot.rotation.x = move_toward(left_knee_pivot.rotation.x, 0.0, delta * 7.0)
		if right_knee_pivot != null:
			right_knee_pivot.rotation.x = move_toward(right_knee_pivot.rotation.x, 0.0, delta * 7.0)
		left_arm_pivot.rotation.x = move_toward(left_arm_pivot.rotation.x, breathe, delta * 6.0)
		right_arm_pivot.rotation.x = move_toward(right_arm_pivot.rotation.x, -breathe, delta * 6.0)
		torso_pivot.position.y = move_toward(torso_pivot.position.y, 0.88, delta * 5.0)
		torso_pivot.rotation.x = move_toward(torso_pivot.rotation.x, 0.0, delta * 6.0)


# Lightweight fallback celebration; imported rigs can replace the visual
# implementation without changing the match state machine.
func celebrate_pose(time: float, intensity: float = 1.0) -> void:
	# Everybody has his own way to be happy.
	var ways: Array = BIG_JOY if intensity >= 0.95 else JOY
	hold_emotion(ways[absi(hash(kit_person)) / 3 % ways.size()], time)
	var raise_amount := clampf(time * 4.0, 0.0, 1.0) * intensity
	var wave := sin(time * 8.0) * 0.14
	left_arm_pivot.rotation = Vector3(-0.2, 0.0, -(2.35 + wave) * raise_amount)
	right_arm_pivot.rotation = Vector3(-0.2, 0.0, (2.35 - wave) * raise_amount)
	torso_pivot.rotation = Vector3(-0.05, 0.0, sin(time * 6.0) * 0.035)
	torso_pivot.position.y = 0.88 + absf(sin(time * 7.0)) * 0.075 * raise_amount
	left_leg_pivot.rotation.x = 0.0
	right_leg_pivot.rotation.x = 0.0
	left_knee_pivot.rotation.x = 0.0
	right_knee_pivot.rotation.x = 0.0


# Guest in a network match: same clip and time as on the host's screen.
func show_network_pose(clip: String, position: float, speed: float, delta: float) -> void:
	if art_animation == null or not art_animation.has_animation(clip):
		return
	_play_art(clip)
	var rate := 1.0
	if CLIP_SPEED.has(clip):
		rate = _step_rate(clip, speed)
	var length := art_animation.get_animation(clip).length
	var target := minf(position, length - 0.01)
	var gap := target - art_animation.current_animation_position
	if CLIP_SPEED.has(clip):
		gap = wrapf(gap, -length * 0.5, length * 0.5) # Steps repeat: catch up the short way round
	if absf(gap) > 0.25:
		art_animation.seek(target, true)
	else:
		art_animation.advance(delta * maxf(0.0, rate + gap * 4.0))


# Plays an emotion clip at an exact time; stays in the last pose when the clip is over.
func hold_emotion(clip: String, time: float) -> void:
	if art_animation == null or not art_animation.has_animation(clip):
		return
	# No cross-fade here: seek() alone never advances a blend, the old clip would stay visible.
	_play_art(clip, art_clip != clip)
	var animation := art_animation.get_animation(clip)
	art_animation.seek(fmod(maxf(time, 0.0), animation.length) if animation.loop_mode == Animation.LOOP_LINEAR else clampf(time, 0.0, animation.length - 0.01), true)


func reset_presentation_pose() -> void:
	art_action_remaining = 0.0
	if art_animation != null:
		_play_art("idle",true)
		art_animation.advance(0.0)
	current_state = AnimState.IDLE
	for pivot in [torso_pivot, head_pivot, left_arm_pivot, right_arm_pivot,
			left_leg_pivot, right_leg_pivot, left_knee_pivot, right_knee_pivot]:
		if pivot != null:
			pivot.rotation = Vector3.ZERO
	if torso_pivot != null:
		torso_pivot.position.y = 0.88
