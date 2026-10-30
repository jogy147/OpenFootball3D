extends StaticBody3D
class_name Pitch

@export var pitch_length: float = 60.0
@export var pitch_width: float = 40.0
@export var boundary_margin: float = 4.0
@export var goal_width: float = 7.32
@export var goal_height: float = 2.44
@export var goal_depth: float = 2.0


func _ready() -> void:
	_build_ground()
	_build_markings()
	_build_boundary_walls()
	_build_goal(-pitch_length * 0.5, -1.0, "GoalLeft")
	_build_goal(pitch_length * 0.5, 1.0, "GoalRight")


func _build_ground() -> void:
	var ground_mesh := MeshInstance3D.new()
	ground_mesh.name = "GroundMesh"
	var box := BoxMesh.new()
	box.size = Vector3(pitch_length + boundary_margin * 2.0, 0.5, pitch_width + boundary_margin * 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.52, 0.18)
	mat.roughness = 0.85
	box.material = mat
	ground_mesh.mesh = box
	ground_mesh.position = Vector3(0.0, -0.25, 0.0)
	add_child(ground_mesh)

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
	var line_thickness := 0.15
	var y_pos := 0.01

	# Sidelines (Top and Bottom along Z)
	_create_line(Vector3(0.0, y_pos, -pitch_width * 0.5), Vector3(pitch_length, 0.02, line_thickness), line_mat)
	_create_line(Vector3(0.0, y_pos, pitch_width * 0.5), Vector3(pitch_length, 0.02, line_thickness), line_mat)
	# Goal lines (Left and Right along X)
	_create_line(Vector3(-pitch_length * 0.5, y_pos, 0.0), Vector3(line_thickness, 0.02, pitch_width), line_mat)
	_create_line(Vector3(pitch_length * 0.5, y_pos, 0.0), Vector3(line_thickness, 0.02, pitch_width), line_mat)
	# Halfway line
	_create_line(Vector3(0.0, y_pos, 0.0), Vector3(line_thickness, 0.02, pitch_width), line_mat)


func _create_line(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	m.mesh = b
	m.position = pos
	add_child(m)


func _build_boundary_walls() -> void:
	var wall_height := 4.0
	var total_length := pitch_length + boundary_margin * 2.0
	var total_width := pitch_width + boundary_margin * 2.0
	# North & South walls
	_add_invisible_wall(Vector3(0.0, wall_height * 0.5, -total_width * 0.5), Vector3(total_length, wall_height, 0.5))
	_add_invisible_wall(Vector3(0.0, wall_height * 0.5, total_width * 0.5), Vector3(total_length, wall_height, 0.5))
	# West & East outer walls (behind the goals)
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
	post_mat.roughness = 0.3

	var post_radius := 0.08
	# Left & Right goalposts
	for z_sign in [-1.0, 1.0]:
		var post_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = post_radius
		cyl.bottom_radius = post_radius
		cyl.height = goal_height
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
