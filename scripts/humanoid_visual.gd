extends Node3D
class_name HumanoidVisual

enum AnimState { IDLE, RUN, PASS, SHOOT }

var current_state: AnimState = AnimState.IDLE
var anim_time: float = 0.0
var action_timer: float = 0.0
var action_duration: float = 0.28

# Pivots for hierarchical limb animation
var torso_pivot: Node3D
var head_pivot: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var active_ring: MeshInstance3D
var number_label: Label3D

# Materials so we can dynamically recolor kits (Home / Away / GK)
var mat_skin: StandardMaterial3D
var mat_hair: StandardMaterial3D
var mat_jersey: StandardMaterial3D
var mat_shorts: StandardMaterial3D
var mat_socks: StandardMaterial3D
var mat_boots: StandardMaterial3D
var mat_ring: StandardMaterial3D


func _ready() -> void:
	_init_materials()
	_build_humanoid()


func _init_materials() -> void:
	mat_skin = StandardMaterial3D.new()
	mat_skin.albedo_color = Color(0.91, 0.74, 0.60)
	mat_skin.roughness = 0.85

	mat_hair = StandardMaterial3D.new()
	mat_hair.albedo_color = Color(0.18, 0.13, 0.09)
	mat_hair.roughness = 0.9

	mat_jersey = StandardMaterial3D.new()
	mat_jersey.albedo_color = Color(0.12, 0.38, 0.85)
	mat_jersey.roughness = 0.75

	mat_shorts = StandardMaterial3D.new()
	mat_shorts.albedo_color = Color(0.95, 0.95, 0.97)
	mat_shorts.roughness = 0.8

	mat_socks = StandardMaterial3D.new()
	mat_socks.albedo_color = Color(0.12, 0.38, 0.85)
	mat_socks.roughness = 0.8

	mat_boots = StandardMaterial3D.new()
	mat_boots.albedo_color = Color(0.10, 0.10, 0.12)
	mat_boots.roughness = 0.5

	mat_ring = StandardMaterial3D.new()
	mat_ring.albedo_color = Color(1.0, 0.88, 0.15)
	mat_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _build_humanoid() -> void:
	# 1. Torso & Shorts root pivot (pelvis height ~0.82m)
	torso_pivot = Node3D.new()
	torso_pivot.name = "TorsoPivot"
	torso_pivot.position = Vector3(0.0, 0.82, 0.0)
	add_child(torso_pivot)

	# Pelvis / Shorts hip block
	var pelvis_mesh := _make_box(Vector3(0.38, 0.20, 0.24), mat_shorts)
	pelvis_mesh.name = "PelvisShorts"
	pelvis_mesh.position = Vector3(0.0, 0.05, 0.0)
	torso_pivot.add_child(pelvis_mesh)

	# Upper Torso / Jersey
	var chest_mesh := _make_box(Vector3(0.42, 0.48, 0.25), mat_jersey)
	chest_mesh.name = "JerseyTorso"
	chest_mesh.position = Vector3(0.0, 0.38, 0.0)
	torso_pivot.add_child(chest_mesh)

	# Collar accent
	var collar_mesh := _make_box(Vector3(0.20, 0.05, 0.26), mat_shorts)
	collar_mesh.name = "Collar"
	collar_mesh.position = Vector3(0.0, 0.61, 0.0)
	torso_pivot.add_child(collar_mesh)

	# Shirt Number on Back (and Front small)
	number_label = Label3D.new()
	number_label.name = "ShirtNumberLabel"
	number_label.text = "9"
	number_label.font_size = 44
	number_label.pixel_size = 0.0055
	number_label.modulate = Color(0.98, 0.98, 0.98)
	number_label.outline_size = 6
	number_label.outline_modulate = Color(0.08, 0.08, 0.08)
	number_label.position = Vector3(0.0, 0.40, 0.13)
	torso_pivot.add_child(number_label)

	# 2. Head & Hair
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.66, 0.0)
	torso_pivot.add_child(head_pivot)

	var head_mesh := MeshInstance3D.new()
	head_mesh.name = "HeadMesh"
	var sphere := SphereMesh.new()
	sphere.radius = 0.145
	sphere.height = 0.29
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = mat_skin
	head_mesh.mesh = sphere
	head_mesh.position = Vector3(0.0, 0.14, 0.0)
	head_pivot.add_child(head_mesh)

	var hair_mesh := _make_box(Vector3(0.27, 0.10, 0.28), mat_hair)
	hair_mesh.name = "HairCap"
	hair_mesh.position = Vector3(0.0, 0.24, 0.01)
	head_pivot.add_child(hair_mesh)

	# 3. Left & Right Arms (Short-sleeve Jersey + Skin forearm)
	left_arm_pivot = _build_arm("LeftArmPivot", Vector3(-0.27, 0.58, 0.0))
	torso_pivot.add_child(left_arm_pivot)

	right_arm_pivot = _build_arm("RightArmPivot", Vector3(0.27, 0.58, 0.0))
	torso_pivot.add_child(right_arm_pivot)

	# 4. Left & Right Legs (Shorts thigh + Skin knee + Socks calf + Football Boots)
	left_leg_pivot = _build_leg("LeftLegPivot", Vector3(-0.12, 0.0, 0.0))
	torso_pivot.add_child(left_leg_pivot)

	right_leg_pivot = _build_leg("RightLegPivot", Vector3(0.12, 0.0, 0.0))
	torso_pivot.add_child(right_leg_pivot)

	# 5. Active player selection indicator ring on ground
	active_ring = MeshInstance3D.new()
	active_ring.name = "ActiveIndicatorRing"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.52
	cyl.bottom_radius = 0.52
	cyl.height = 0.02
	cyl.radial_segments = 16
	cyl.material = mat_ring
	active_ring.mesh = cyl
	active_ring.position = Vector3(0.0, 0.02, 0.0)
	active_ring.visible = false
	add_child(active_ring)


func _build_arm(node_name: String, pivot_pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_pos

	# Jersey Sleeve
	var sleeve := _make_box(Vector3(0.13, 0.20, 0.13), mat_jersey)
	sleeve.name = "Sleeve"
	sleeve.position = Vector3(0.0, -0.09, 0.0)
	pivot.add_child(sleeve)

	# Lower Arm (Skin)
	var forearm := _make_box(Vector3(0.105, 0.28, 0.105), mat_skin)
	forearm.name = "Forearm"
	forearm.position = Vector3(0.0, -0.32, 0.0)
	pivot.add_child(forearm)

	return pivot


func _build_leg(node_name: String, pivot_pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_pos

	# Shorts thigh
	var shorts_leg := _make_box(Vector3(0.16, 0.24, 0.17), mat_shorts)
	shorts_leg.name = "ShortsThigh"
	shorts_leg.position = Vector3(0.0, -0.12, 0.0)
	pivot.add_child(shorts_leg)

	# Bare knee (Skin)
	var knee := _make_box(Vector3(0.13, 0.14, 0.13), mat_skin)
	knee.name = "KneeSkin"
	knee.position = Vector3(0.0, -0.30, 0.0)
	pivot.add_child(knee)

	# Football Socks (Stutzen)
	var sock := _make_box(Vector3(0.135, 0.30, 0.135), mat_socks)
	sock.name = "SockCalf"
	sock.position = Vector3(0.0, -0.52, 0.0)
	pivot.add_child(sock)

	# Football Boot (Fußballschuh, forward is -Z in local player space)
	var boot := _make_box(Vector3(0.14, 0.11, 0.26), mat_boots)
	boot.name = "FootballBoot"
	boot.position = Vector3(0.0, -0.73, -0.04)
	pivot.add_child(boot)

	return pivot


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
	boot_col: Color = Color(0.10, 0.10, 0.12)
) -> void:
	if mat_jersey == null:
		_init_materials()
	mat_jersey.albedo_color = jersey_col
	mat_shorts.albedo_color = shorts_col
	mat_socks.albedo_color = socks_col
	mat_boots.albedo_color = boot_col
	if number_label != null:
		number_label.text = str(shirt_num)


func set_active_indicator(is_active: bool, ring_color: Color = Color(1.0, 0.88, 0.15)) -> void:
	if active_ring != null:
		active_ring.visible = is_active
		mat_ring.albedo_color = ring_color


func trigger_pass_anim() -> void:
	current_state = AnimState.PASS
	action_timer = 0.0
	action_duration = 0.24


func trigger_shoot_anim() -> void:
	current_state = AnimState.SHOOT
	action_timer = 0.0
	action_duration = 0.35


func update_animation(delta: float, horizontal_speed: float) -> void:
	if torso_pivot == null:
		return

	anim_time += delta

	# Handle one-shot Pass / Shoot animations first
	if current_state == AnimState.PASS or current_state == AnimState.SHOOT:
		action_timer += delta
		var progress := clampf(action_timer / action_duration, 0.0, 1.0)
		var swing := sin(progress * PI) # 0 -> 1 -> 0
		var kick_amp := 0.85 if current_state == AnimState.PASS else 1.35

		# Right leg swings forward (-X rotation swings local -Z boot forward/up)
		right_leg_pivot.rotation.x = lerp(-0.4, kick_amp, swing)
		left_leg_pivot.rotation.x = -0.25 * swing
		left_arm_pivot.rotation.x = 0.65 * swing
		right_arm_pivot.rotation.x = -0.55 * swing
		torso_pivot.rotation.x = 0.15 * swing
		torso_pivot.position.y = 0.82

		if action_timer >= action_duration:
			current_state = AnimState.IDLE if horizontal_speed < 0.25 else AnimState.RUN
		return

	# Locomotion state selection
	if horizontal_speed > 0.25:
		current_state = AnimState.RUN
		var speed_ratio := clampf(horizontal_speed / 8.5, 0.35, 1.45)
		var cycle := anim_time * 10.5 * speed_ratio
		var leg_swing := sin(cycle) * 0.72 * speed_ratio
		var arm_swing := sin(cycle) * 0.60 * speed_ratio

		left_leg_pivot.rotation.x = leg_swing
		right_leg_pivot.rotation.x = -leg_swing
		left_arm_pivot.rotation.x = -arm_swing
		right_arm_pivot.rotation.x = arm_swing

		# Subtle vertical bounce & forward lean while running
		torso_pivot.position.y = 0.82 + abs(cos(cycle)) * 0.035
		torso_pivot.rotation.x = -0.08 * speed_ratio
	else:
		current_state = AnimState.IDLE
		var breathe := sin(anim_time * 2.6) * 0.04
		left_leg_pivot.rotation.x = move_toward(left_leg_pivot.rotation.x, 0.0, delta * 6.0)
		right_leg_pivot.rotation.x = move_toward(right_leg_pivot.rotation.x, 0.0, delta * 6.0)
		left_arm_pivot.rotation.x = move_toward(left_arm_pivot.rotation.x, breathe, delta * 6.0)
		right_arm_pivot.rotation.x = move_toward(right_arm_pivot.rotation.x, -breathe, delta * 6.0)
		torso_pivot.position.y = move_toward(torso_pivot.position.y, 0.82, delta * 4.0)
		torso_pivot.rotation.x = move_toward(torso_pivot.rotation.x, 0.0, delta * 6.0)
