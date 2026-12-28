extends StaticBody3D
class_name Pitch

@export var pitch_length: float = 60.0
@export var pitch_width: float = 40.0
@export var boundary_margin: float = 5.0
@export var goal_width: float = 7.32
@export var goal_height: float = 2.44
@export var goal_depth: float = 2.0

var stadium_root: Node3D = null
const Art = preload("res://scripts/football_art.gd")
var art_root: Node3D
var art_stadium: Node3D
var art_lod := "low"
var art_size := "medium"
var show_stadium := true
var surroundings: Node3D
var surroundings_place := ""
var crowd: StadiumCrowd = null
var crowd_teams := [Color(0.10, 0.36, 0.86), Color(0.84, 0.14, 0.18), "HEIM"]

var city_look := {}                    # Look and club colour for the stadiums made by StadiumBuilder
var city_color := Color.BLUE


# stadium_size: "small", "medium", "large" or "city:<club>" for the club's own ground
func apply_art(lod: String, stadium_size: String) -> bool:
	var root := Node3D.new()
	root.name = "BlenderPitch"
	var field := Art.instantiate("res://assets/pitch/pitch_60x40_%s.glb" % lod)
	var left := Art.instantiate("res://assets/pitch/goal_%s.glb" % lod)
	var right := Art.instantiate("res://assets/pitch/goal_%s.glb" % lod)
	var seats := []
	var stadium: Node3D
	if stadium_size.begins_with("city:"):
		stadium = StadiumBuilder.build(stadium_size.trim_prefix("city:"), city_look, city_color, lod, seats)
	else:
		stadium = Art.instantiate("res://assets/stadium/stadium_%s_%s.glb" % [stadium_size,lod])
	if field == null or left == null or right == null or stadium == null:
		for node in [field,left,right,stadium,root]:
			if node != null: node.free()
		return false
	root.add_child(field)
	_natural_green(field)
	left.position.x = -pitch_length/2.0
	root.add_child(left)
	right.position.x = pitch_length/2.0
	right.rotation.y = PI
	root.add_child(right)
	for x in [-pitch_length/2.0,pitch_length/2.0]:
		for z in [-pitch_width/2.0,pitch_width/2.0]:
			var flag := Art.instantiate("res://assets/pitch/corner_flag_%s.glb" % lod)
			if flag != null:
				flag.position = Vector3(x,0,z)
				root.add_child(flag)
	root.add_child(stadium)
	if is_instance_valid(art_root):
		remove_child(art_root)
		art_root.queue_free()
	# Hide legacy renderer only. CollisionShape3D children remain exactly as before.
	for child in get_children():
		if child is MeshInstance3D or (child is Node3D and child.name in ["GoalLeft","GoalRight","StadiumRoot"]):
			child.hide()
	if stadium_root != null:
		stadium_root.hide()
	art_root = root
	add_child(root)
	art_stadium = stadium
	art_stadium.visible = show_stadium
	crowd = StadiumCrowd.new()
	crowd.name = "Crowd"
	stadium.add_child(crowd)
	crowd.home_color = crowd_teams[0]
	crowd.away_color = crowd_teams[1]
	crowd.home_text = crowd_teams[2]
	crowd.build(stadium_size, lod, seats)
	art_lod = lod
	art_size = stadium_size
	return true



func _ready() -> void:
	collision_layer = 1
	collision_mask = 7
	_build_ground()
	_build_markings()
	_build_boundary_walls()
	_build_goal(-pitch_length * 0.5, -1.0, "GoalLeft")
	_build_goal(pitch_length * 0.5, 1.0, "GoalRight")
	_build_stadium_tribunes()
	apply_art(art_lod, art_size)


# The grass was painted for a flat light; out of doors it is less glaring.
func _natural_green(field: Node3D) -> void:
	for node: MeshInstance3D in field.find_children("*", "MeshInstance3D", true, false):
		for s in range(node.mesh.get_surface_count()):
			var original := node.mesh.surface_get_material(s) as BaseMaterial3D
			if original != null and "rass" in original.resource_name + node.name:
				var paint := original.duplicate() as BaseMaterial3D
				paint.albedo_color = Color(1.02, 0.80, 0.66) * original.albedo_color
				paint.metallic_specular = 0.2
				node.set_surface_override_material(s, paint)


func set_look(look: Dictionary, host: Color, guest: Color) -> void:
	if art_stadium != null:
		StadiumLook.paint(art_stadium, look, host, guest)
	if surroundings_place != look.name:
		surroundings_place = look.name
		if is_instance_valid(surroundings):
			surroundings.queue_free()
		surroundings = StadiumLook.build_surroundings(look)
		add_child(surroundings)
	surroundings.visible = show_stadium


# The TV camera looks over the south stand; its roof would be in the way.
func hide_roof_for(camera: Camera3D) -> void:
	var top := art_stadium.get_node_or_null("SouthTop") as Node3D if art_stadium != null else null
	if top != null:
		var at := camera.global_position
		top.visible = not (at.y < 42.0 and at.z > 11.0 and at.z < 75.0 and absf(at.x) < 62.0)


func set_crowd_teams(home: Color, away: Color, text: String) -> void:
	crowd_teams = [home, away, text]
	if is_instance_valid(crowd):
		crowd.set_teams(home, away, text)


func set_stadium_details_visible(show_details: bool) -> void:
	show_stadium = show_details
	if is_instance_valid(surroundings):
		surroundings.visible = show_details
	if art_stadium != null:
		art_stadium.visible = show_details
	elif stadium_root != null:
		stadium_root.visible = show_details


func _build_ground() -> void:
	var ground_mesh := MeshInstance3D.new()
	ground_mesh.name = "GroundMesh"
	var box := BoxMesh.new()
	box.size = Vector3(pitch_length + boundary_margin * 2.0, 0.5, pitch_width + boundary_margin * 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.48, 0.16)
	mat.roughness = 0.90
	box.material = mat
	ground_mesh.mesh = box
	ground_mesh.position = Vector3(0.0, -0.25, 0.0)
	add_child(ground_mesh)

	# Alternating mowed turf stripes (12 stripes across the 60m length)
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.18, 0.56, 0.21)
	stripe_mat.roughness = 0.88
	var stripe_width: float = pitch_length / 12.0
	for i in range(6):
		var stripe := MeshInstance3D.new()
		stripe.name = "TurfStripe_%d" % i
		var sb := BoxMesh.new()
		sb.size = Vector3(stripe_width, 0.005, pitch_width)
		sb.material = stripe_mat
		stripe.mesh = sb
		var x_center: float = -pitch_length * 0.5 + stripe_width * (float(i) * 2.0 + 0.5)
		stripe.position = Vector3(x_center, 0.003, 0.0)
		add_child(stripe)

	var col := CollisionShape3D.new()
	col.name = "GroundCollision"
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = Vector3(0.0, -0.25, 0.0)
	add_child(col)


func _build_markings() -> void:
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.96, 0.96, 0.96)
	line_mat.roughness = 0.65
	var line_thickness: float = 0.16
	var y_pos: float = 0.012

	# Sidelines (Top and Bottom along Z)
	_create_line(Vector3(0.0, y_pos, -pitch_width * 0.5), Vector3(pitch_length, 0.015, line_thickness), line_mat)
	_create_line(Vector3(0.0, y_pos, pitch_width * 0.5), Vector3(pitch_length, 0.015, line_thickness), line_mat)
	# Goal lines (Left and Right along X)
	_create_line(Vector3(-pitch_length * 0.5, y_pos, 0.0), Vector3(line_thickness, 0.015, pitch_width), line_mat)
	_create_line(Vector3(pitch_length * 0.5, y_pos, 0.0), Vector3(line_thickness, 0.015, pitch_width), line_mat)
	# Halfway line
	_create_line(Vector3(0.0, y_pos, 0.0), Vector3(line_thickness, 0.015, pitch_width), line_mat)

	# Center circle & center spot
	var center_circle := MeshInstance3D.new()
	center_circle.name = "CenterCircle"
	var torus := TorusMesh.new()
	torus.inner_radius = 5.82
	torus.outer_radius = 6.0
	torus.rings = 28
	torus.ring_segments = 8
	torus.material = line_mat
	center_circle.mesh = torus
	center_circle.position = Vector3(0.0, y_pos, 0.0)
	add_child(center_circle)

	var center_spot := MeshInstance3D.new()
	var spot_cyl := CylinderMesh.new()
	spot_cyl.top_radius = 0.28
	spot_cyl.bottom_radius = 0.28
	spot_cyl.height = 0.02
	spot_cyl.material = line_mat
	center_spot.mesh = spot_cyl
	center_spot.position = Vector3(0.0, y_pos, 0.0)
	add_child(center_spot)

	# Penalty boxes (16m box), 5m Goal area boxes & Penalty spots
	var pen_depth: float = 9.5
	var pen_width: float = 20.0
	var goal_box_depth: float = 3.5
	var goal_box_width: float = 11.0

	for side_sign: float in [-1.0, 1.0]:
		var x_front: float = side_sign * (pitch_length * 0.5 - pen_depth)
		var x_mid: float = side_sign * (pitch_length * 0.5 - pen_depth * 0.5)
		_create_line(Vector3(x_front, y_pos, 0.0), Vector3(line_thickness, 0.015, pen_width), line_mat)
		_create_line(Vector3(x_mid, y_pos, -pen_width * 0.5), Vector3(pen_depth, 0.015, line_thickness), line_mat)
		_create_line(Vector3(x_mid, y_pos, pen_width * 0.5), Vector3(pen_depth, 0.015, line_thickness), line_mat)

		# 5m Goal Area
		var gx_front: float = side_sign * (pitch_length * 0.5 - goal_box_depth)
		var gx_mid: float = side_sign * (pitch_length * 0.5 - goal_box_depth * 0.5)
		_create_line(Vector3(gx_front, y_pos, 0.0), Vector3(line_thickness, 0.015, goal_box_width), line_mat)
		_create_line(Vector3(gx_mid, y_pos, -goal_box_width * 0.5), Vector3(goal_box_depth, 0.015, line_thickness), line_mat)
		_create_line(Vector3(gx_mid, y_pos, goal_box_width * 0.5), Vector3(goal_box_depth, 0.015, line_thickness), line_mat)

		# Penalty Spot
		var p_spot := MeshInstance3D.new()
		p_spot.mesh = spot_cyl
		p_spot.position = Vector3(side_sign * (pitch_length * 0.5 - 6.8), y_pos, 0.0)
		add_child(p_spot)


func _create_line(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	m.mesh = b
	m.position = pos
	add_child(m)


func _build_boundary_walls() -> void:
	var wall_height: float = 4.5
	var total_length: float = pitch_length + boundary_margin * 2.0
	var total_width: float = pitch_width + boundary_margin * 2.0
	_add_invisible_wall(Vector3(0.0, wall_height * 0.5, -total_width * 0.5), Vector3(total_length, wall_height, 0.5))
	_add_invisible_wall(Vector3(0.0, wall_height * 0.5, total_width * 0.5), Vector3(total_length, wall_height, 0.5))
	_add_invisible_wall(Vector3(-total_length * 0.5, wall_height * 0.5, 0.0), Vector3(0.5, wall_height, total_width))
	_add_invisible_wall(Vector3(total_length * 0.5, wall_height * 0.5, 0.0), Vector3(0.5, wall_height, total_width))


func _add_invisible_wall(pos: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	add_child(col)


func _build_goal(x_line: float, dir_sign: float, node_name: String) -> void:
	var goal_root := Node3D.new()
	goal_root.name = node_name
	goal_root.position = Vector3(x_line, 0.0, 0.0)
	add_child(goal_root)

	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.96, 0.96, 0.98)
	post_mat.roughness = 0.3

	var net_strut_mat := StandardMaterial3D.new()
	net_strut_mat.albedo_color = Color(0.88, 0.90, 0.92)
	net_strut_mat.roughness = 0.6

	var post_radius: float = 0.08
	for z_sign: float in [-1.0, 1.0]:
		var post_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = post_radius
		cyl.bottom_radius = post_radius
		cyl.height = goal_height
		cyl.radial_segments = 12
		cyl.material = post_mat
		post_mesh.mesh = cyl
		post_mesh.position = Vector3(0.0, goal_height * 0.5, z_sign * goal_width * 0.5)
		goal_root.add_child(post_mesh)

		var post_col := CollisionShape3D.new()
		var post_shape := CylinderShape3D.new()
		post_shape.radius = post_radius
		post_shape.height = goal_height
		post_col.shape = post_shape
		post_col.position = Vector3(x_line, goal_height * 0.5, z_sign * goal_width * 0.5)
		add_child(post_col)

	# Crossbar
	var crossbar_mesh := MeshInstance3D.new()
	var bar_box := BoxMesh.new()
	bar_box.size = Vector3(post_radius * 2.0, post_radius * 2.0, goal_width + post_radius * 2.0)
	bar_box.material = post_mat
	crossbar_mesh.mesh = bar_box
	crossbar_mesh.position = Vector3(0.0, goal_height, 0.0)
	goal_root.add_child(crossbar_mesh)

	var crossbar_col := CollisionShape3D.new()
	var crossbar_shape := BoxShape3D.new()
	crossbar_shape.size = bar_box.size
	crossbar_col.shape = crossbar_shape
	crossbar_col.position = Vector3(x_line, goal_height, 0.0)
	add_child(crossbar_col)

	# Visible Goal Net (Back, Top & Side translucent panels + crisp white grid mesh strands)
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.92, 0.94, 0.96, 0.38)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var back_net := MeshInstance3D.new()
	back_net.name = "BackNetPanel"
	var back_box := BoxMesh.new()
	back_box.size = Vector3(0.08, goal_height, goal_width)
	back_box.material = net_mat
	back_net.mesh = back_box
	back_net.position = Vector3(dir_sign * goal_depth, goal_height * 0.5, 0.0)
	goal_root.add_child(back_net)

	# Horizontal and vertical net grid bars on back net so net is clearly visible on any GPU
	for h_idx in range(1, 5):
		var h_y: float = (goal_height / 5.0) * float(h_idx)
		var strand := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.03, 0.025, goal_width)
		sb.material = net_strut_mat
		strand.mesh = sb
		strand.position = Vector3(dir_sign * goal_depth, h_y, 0.0)
		goal_root.add_child(strand)

	for v_idx in range(-4, 5):
		var v_z: float = float(v_idx) * (goal_width / 10.0)
		var v_strand := MeshInstance3D.new()
		var vb := BoxMesh.new()
		vb.size = Vector3(0.03, goal_height, 0.025)
		vb.material = net_strut_mat
		v_strand.mesh = vb
		v_strand.position = Vector3(dir_sign * goal_depth, goal_height * 0.5, v_z)
		goal_root.add_child(v_strand)

	# Roof net panel
	var top_net := MeshInstance3D.new()
	var top_box := BoxMesh.new()
	top_box.size = Vector3(goal_depth, 0.05, goal_width)
	top_box.material = net_mat
	top_net.mesh = top_box
	top_net.position = Vector3(dir_sign * goal_depth * 0.5, goal_height, 0.0)
	goal_root.add_child(top_net)

	var back_col := CollisionShape3D.new()
	var back_shape := BoxShape3D.new()
	back_shape.size = Vector3(0.15, goal_height, goal_width)
	back_col.shape = back_shape
	back_col.position = Vector3(x_line + dir_sign * goal_depth, goal_height * 0.5, 0.0)
	add_child(back_col)

	# The roof holds the ball too: a shot over the bar must not fall into the goal.
	var top_col := CollisionShape3D.new()
	var top_shape := BoxShape3D.new()
	top_shape.size = Vector3(goal_depth, 0.12, goal_width)
	top_col.shape = top_shape
	top_col.position = Vector3(x_line + dir_sign * goal_depth * 0.5, goal_height + 0.06, 0.0)
	add_child(top_col)

	# Side nets & collisions
	for side_z_sign: float in [-1.0, 1.0]:
		var side_net := MeshInstance3D.new()
		var side_box := BoxMesh.new()
		side_box.size = Vector3(goal_depth, goal_height, 0.08)
		side_box.material = net_mat
		side_net.mesh = side_box
		side_net.position = Vector3(dir_sign * goal_depth * 0.5, goal_height * 0.5, side_z_sign * goal_width * 0.5)
		goal_root.add_child(side_net)

		var side_col := CollisionShape3D.new()
		var side_shape := BoxShape3D.new()
		side_shape.size = Vector3(goal_depth, goal_height, 0.15)
		side_col.shape = side_shape
		side_col.position = Vector3(x_line + dir_sign * goal_depth * 0.5, goal_height * 0.5, side_z_sign * goal_width * 0.5)
		add_child(side_col)


func _build_stadium_tribunes() -> void:
	stadium_root = Node3D.new()
	stadium_root.name = "StadiumEnvironment"
	add_child(stadium_root)

	var concrete_mat := StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.26, 0.28, 0.32)
	concrete_mat.roughness = 0.9

	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.08, 0.22, 0.48)
	board_mat.roughness = 0.6

	var seat_colors: Array[Color] = [
		Color(0.14, 0.36, 0.78),
		Color(0.82, 0.20, 0.22),
		Color(0.92, 0.78, 0.18)
	]

	# Advertising board along the far sideline (-Z)
	var ad_board := MeshInstance3D.new()
	ad_board.name = "AdvertisingBoardNorth"
	var ad_box := BoxMesh.new()
	ad_box.size = Vector3(pitch_length + 4.0, 0.95, 0.25)
	ad_box.material = board_mat
	ad_board.mesh = ad_box
	ad_board.position = Vector3(0.0, 0.48, -pitch_width * 0.5 - 2.2)
	stadium_root.add_child(ad_board)

	# Stepped North Tribune (Main background grandstand)
	var north_tribune := Node3D.new()
	north_tribune.name = "TribuneNorth"
	stadium_root.add_child(north_tribune)

	for tier in range(4):
		var step_mesh := MeshInstance3D.new()
		step_mesh.name = "Tier_%d" % tier
		var step_box := BoxMesh.new()
		step_box.size = Vector3(pitch_length + 10.0, 1.4, 2.2)
		var tier_mat := StandardMaterial3D.new()
		tier_mat.albedo_color = seat_colors[tier % seat_colors.size()] if tier > 0 else concrete_mat.albedo_color
		tier_mat.roughness = 0.85
		step_box.material = tier_mat
		step_mesh.mesh = step_box
		step_mesh.position = Vector3(0.0, 0.7 + float(tier) * 1.25, -pitch_width * 0.5 - 4.5 - float(tier) * 2.0)
		north_tribune.add_child(step_mesh)

	var roof_mesh := MeshInstance3D.new()
	roof_mesh.name = "TribuneRoofNorth"
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(pitch_length + 12.0, 0.35, 10.5)
	roof_box.material = concrete_mat
	roof_mesh.mesh = roof_box
	roof_mesh.position = Vector3(0.0, 6.8, -pitch_width * 0.5 - 7.0)
	north_tribune.add_child(roof_mesh)

	for side_sign: float in [-1.0, 1.0]:
		var stand_name := "TribuneWest" if side_sign < 0.0 else "TribuneEast"
		var end_stand := Node3D.new()
		end_stand.name = stand_name
		stadium_root.add_child(end_stand)

		for tier in range(3):
			var step_mesh := MeshInstance3D.new()
			var step_box := BoxMesh.new()
			step_box.size = Vector3(2.0, 1.3, pitch_width + 4.0)
			var tier_mat := StandardMaterial3D.new()
			tier_mat.albedo_color = seat_colors[(tier + 1) % seat_colors.size()]
			tier_mat.roughness = 0.85
			step_box.material = tier_mat
			step_mesh.mesh = step_box
			var x_pos: float = side_sign * (pitch_length * 0.5 + 5.2 + float(tier) * 1.9)
			step_mesh.position = Vector3(x_pos, 0.65 + float(tier) * 1.15, 0.0)
			end_stand.add_child(step_mesh)
