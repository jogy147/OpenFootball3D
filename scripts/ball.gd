extends RigidBody3D
class_name Ball

@export var radius: float = 0.22
@export var ball_mass: float = 0.43
@export var bounciness: float = 0.65
@export var friction_value: float = 0.45

var spawn_position: Vector3 = Vector3(0.0, 0.5, 0.0)
var last_touch_team: String = "Home"
var last_touch_player: Node3D = null


func _ready() -> void:
	add_to_group("ball")
	mass = ball_mass
	continuous_cd = true
	linear_damp = 0.35
	angular_damp = 0.4

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = bounciness
	phys_mat.friction = friction_value
	physics_material_override = phys_mat

	if get_node_or_null("CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var sphere_shape := SphereShape3D.new()
		sphere_shape.radius = radius
		col.shape = sphere_shape
		add_child(col)

	if get_node_or_null("MeshInstance3D") == null:
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = "MeshInstance3D"
		var sphere_mesh := SphereMesh.new()
		sphere_mesh.radius = radius
		sphere_mesh.height = radius * 2.0
		sphere_mesh.radial_segments = 16
		sphere_mesh.rings = 8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.96, 0.96, 0.96)
		mat.roughness = 0.35
		sphere_mesh.material = mat
		mesh_inst.mesh = sphere_mesh
		add_child(mesh_inst)


func kick(direction: Vector3, power: float, upward_lift: float = 0.0) -> void:
	var dir_norm := direction.normalized()
	var impulse := dir_norm * power + Vector3.UP * upward_lift
	apply_central_impulse(impulse)


func reset_ball(new_position: Vector3 = spawn_position) -> void:
	PhysicsServer3D.body_set_state(
		get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM,
		Transform3D(Basis.IDENTITY, new_position)
	)
	PhysicsServer3D.body_set_state(
		get_rid(),
		PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,
		Vector3.ZERO
	)
	PhysicsServer3D.body_set_state(
		get_rid(),
		PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,
		Vector3.ZERO
	)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = new_position
