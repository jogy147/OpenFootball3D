extends StaticBody3D
class_name Pitch

@export var pitch_length: float = 60.0
@export var pitch_width: float = 40.0
@export var boundary_margin: float = 5.0
@export var goal_width: float = 7.32
@export var goal_height: float = 2.44
@export var goal_depth: float = 2.0


func _ready() -> void:
	_build_ground()
	_build_markings()
	_build_boundary_walls()
	_build_goal(-pitch_length * 0.5, -1.0, "GoalLeft")
	_build_goal(pitch_length * 0.5, 1.0, "GoalRight")
	_build_stadium_tribunes()


func _build_ground() -> void:
	var ground_mesh := MeshInstance3D.new()
	ground_mesh.name = "GroundMesh"
	var box := BoxMesh.new()
	box.size = Vector3(pitch_length + boundary_margin * 2.0, 0.5, pitch_width + boundary_margin * 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.50, 0.17)
	mat.roughness = 0.88
	box.material = mat
	ground_mesh.mesh = box
	ground_mesh.position = Vector3(0.0, -0.25, 0.0)
	add_child(ground_mesh)

	# Subtle lighter turf stripes (low-poly, un-collided visual detail)
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.18, 0.55, 0.20)
	stripe_mat.roughness = 0.88
	var stripe_width := pitch_length / 10.0
	for i in range(5):
		var stripe := MeshInstance3D.new()
		stripe.name = "TurfStripe_%d" % i
		var sb := BoxMesh.new()
		sb.size = Vector3(stripe_width, 0.005, pitch_width)
		sb.material = stripe_mat
		stripe.mesh = sb
		var x_center := -pitch_length * 0.5 + stripe_width * (float(i) * 2.0 + 0.5)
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
	line_mat.albedo_color = Color(0.95, 0.95, 0.95)
	line_mat.roughness = 0.7
	var line_thickness := 0.15
	var y_pos := 0.012

	# Sidelines (Top and Bottom along Z)
	_create_line(Vector3(0.0, y_pos, -pitch_width * 0.5), Vector3(pitch_length, 0.015, line_thickness), line_mat)
	_create_line(Vector3(0.0, y_pos, pitch_width * 0.5), Vector3(pitch_length, 0.015, line_thickness), line_mat)
	# Goal lines (Left and Right along X)
	_create_line(Vector3(-pitch_length * 0.5, y_pos, 0.0), Vector3(line_thickness, 0.015, pitch_width), line_mat)
	_create_line(Vector3(pitch_length * 0.5, y_pos, 0.0), Vector3(line_thickness, 0.015, pitch_width), line_mat)
	# Halfway line
	_create_line(Vector3(0.0, y_pos, 0.0), Vector3(line_thickness, 0.015, pitch_width), line_mat)

	# Penalty boxes (Left and Right)
	var pen_depth: float = 9.5
	var pen_width: float = 20.0
	for side_sign: float in [-1.0, 1.0]:
		var x_front: float = side_sign * (pitch_length * 0.5 - pen_depth)
		var x_mid: float = side_sign * (pitch_length * 0.5 - pen_depth * 0.5)
		_create_line(Vector3(x_front, y_pos, 0.0), Vector3(line_thickness, 0.015, pen_width), line_mat)
		_create_line(Vector3(x_mid, y_pos, -pen_width * 0.5), Vector3(pen_depth, 0.015, line_thickness), line_mat)
		_create_line(Vector3(x_mid, y_pos, pen_width * 0.5), Vector3(pen_depth, 0.015, line_thickness), line_mat)


func _create_line(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	m.mesh = b
	m.position = pos
	add_child(m)


func _build_boundary_walls() -> void:
	var wall_height := 4.5
	var total_length := pitch_length + boundary_margin * 2.0
	var total_width := pitch_width + boundary_margin * 2.0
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
	post_mat.albedo_color = Color(0.95, 0.95, 0.95)
	post_mat.roughness = 0.35

	var post_radius := 0.08
	for z_sign in [-1.0, 1.0]:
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

	# Back net collision & semi-transparent mesh
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.85, 0.85, 0.85, 0.35)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var back_net := MeshInstance3D.new()
	var back_box := BoxMesh.new()
	back_box.size = Vector3(0.1, goal_height, goal_width)
	back_box.material = net_mat
	back_net.mesh = back_box
	back_net.position = Vector3(dir_sign * goal_depth, goal_height * 0.5, 0.0)
	goal_root.add_child(back_net)

	var back_col := CollisionShape3D.new()
	var back_shape := BoxShape3D.new()
	back_shape.size = back_box.size
	back_col.shape = back_shape
	back_col.position = Vector3(x_line + dir_sign * goal_depth, goal_height * 0.5, 0.0)
	add_child(back_col)

	# Side nets (Left/Right of goal box so side shots don't enter through the side)
	for side_z_sign in [-1.0, 1.0]:
		var side_net := MeshInstance3D.new()
		var side_box := BoxMesh.new()
		side_box.size = Vector3(goal_depth, goal_height, 0.1)
		side_box.material = net_mat
		side_net.mesh = side_box
		side_net.position = Vector3(dir_sign * goal_depth * 0.5, goal_height * 0.5, side_z_sign * goal_width * 0.5)
		goal_root.add_child(side_net)

		var side_col := CollisionShape3D.new()
		var side_shape := BoxShape3D.new()
		side_shape.size = side_box.size
		side_col.shape = side_shape
		side_col.position = Vector3(x_line + dir_sign * goal_depth * 0.5, goal_height * 0.5, side_z_sign * goal_width * 0.5)
		add_child(side_col)


func _build_stadium_tribunes() -> void:
	var stadium_root := Node3D.new()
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

	# Advertising board along the far sideline (-Z, visible in TV broadcast camera)
	var ad_board := MeshInstance3D.new()
	ad_board.name = "AdvertisingBoardNorth"
	var ad_box := BoxMesh.new()
	ad_box.size = Vector3(pitch_length + 4.0, 0.95, 0.25)
	ad_box.material = board_mat
	ad_board.mesh = ad_box
	ad_board.position = Vector3(0.0, 0.48, -pitch_width * 0.5 - 2.2)
	stadium_root.add_child(ad_board)

	# Stepped North Tribune (Main background grandstand visible in TV camera)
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

	# Tribune roof over North Stand
	var roof_mesh := MeshInstance3D.new()
	roof_mesh.name = "TribuneRoofNorth"
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(pitch_length + 12.0, 0.35, 10.5)
	roof_box.material = concrete_mat
	roof_mesh.mesh = roof_box
	roof_mesh.position = Vector3(0.0, 6.8, -pitch_width * 0.5 - 7.0)
	north_tribune.add_child(roof_mesh)

	# West & East Goal-End Stands (compact low-poly stands behind both goals)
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
