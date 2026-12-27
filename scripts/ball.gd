extends RigidBody3D
class_name Ball

@export var radius: float = 0.22
@export var ball_mass: float = 0.43
@export var bounciness: float = 0.62
@export var friction_value: float = 0.48
@export var max_ball_speed: float = 32.0

var spawn_position: Vector3 = Vector3(0.0, 0.45, 0.0)
var last_touch_team: String = "Home"
var last_touch_player: Node3D = null
var restart_touch_lock: float = 0.0
# A single owner, independent of last touch (which is needed for the rules).
var controlled_by: Node3D = null
var possession_age := 0.0
var possession_lock := 0.0
var pickup_lock := 0.0
var intended_receiver: Node3D = null
var curve := Vector3.ZERO    # Sideways pull of a curled shot, m/s2
var curve_time := 0.0
static var pass_weight := 1.0 # Wet or snowy pitch, see weather.gd
var high_ball := false     # A cross that can be headed
var human_pass_side := ""   # Whoever receives a human pass is controlled next

func take_control(owner: Node3D) -> void:
	controlled_by = owner
	possession_age = 0.0
	possession_lock = 1.05
	intended_receiver = null
	human_pass_side = ""
	high_ball = false
	curve_time = 0.0
	last_touch_player = owner
	last_touch_team = owner.get("team_side")
	sleeping = false
	linear_velocity = Vector3.ZERO

func release_control(wait: float = 0.20) -> void:
	controlled_by = null
	possession_age = 0.0
	possession_lock = 0.0
	pickup_lock = wait
	intended_receiver = null
	human_pass_side = ""
	high_ball = false
	curve_time = 0.0

const Art = preload("res://scripts/football_art.gd")
var art_ball: Node3D

func apply_art(lod: String) -> bool:
	var model := Art.instantiate("res://assets/pitch/football_%s.glb" % lod)
	if model == null:
		return false
	if is_instance_valid(art_ball):
		remove_child(art_ball)
		art_ball.queue_free()
	art_ball = model
	art_ball.name = "BlenderBall"
	# Existing gameplay radius is 0.22m; model radius 0.11m.
	# Scale only the render mesh to preserve all proven gameplay physics.
	art_ball.scale = Vector3.ONE * (radius / 0.11)
	add_child(art_ball)
	var fallback := get_node_or_null("MeshInstance3D") as Node3D
	if fallback != null: fallback.hide()
	return true

func get_replay_visual() -> Node3D:
	return art_ball if is_instance_valid(art_ball) else get_node_or_null("MeshInstance3D") as Node3D



func _ready() -> void:
	add_to_group("ball")
	# Layer 2 = Ball; collides with Layer 1 (Ground & Goalposts).
	# Players do NOT have collision_mask on Layer 2, preventing RigidBody-vs-CharacterBody vertical launch glitches!
	collision_layer = 2
	collision_mask = 1

	mass = ball_mass
	continuous_cd = true
	linear_damp = 0.42
	angular_damp = 0.55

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
		mat.albedo_color = Color(0.97, 0.97, 0.97)
		mat.roughness = 0.35
		sphere_mesh.material = mat
		mesh_inst.mesh = sphere_mesh
		add_child(mesh_inst)

		# Classic black pentagon accents on ball so spin is visually recognizable
		var patch_mat := StandardMaterial3D.new()
		patch_mat.albedo_color = Color(0.10, 0.10, 0.12)
		var patch_dirs: Array[Vector3] = [
			Vector3(1, 0, 0), Vector3(-1, 0, 0),
			Vector3(0, 1, 0), Vector3(0, -1, 0),
			Vector3(0, 0, 1), Vector3(0, 0, -1)
		]
		for d in patch_dirs:
			var p_mesh := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.11, 0.11, 0.11)
			b.material = patch_mat
			p_mesh.mesh = b
			p_mesh.position = d * (radius * 0.72)
			mesh_inst.add_child(p_mesh)

	apply_art("low")


func _physics_process(delta: float) -> void:
	restart_touch_lock = maxf(0.0, restart_touch_lock - delta)
	pickup_lock = maxf(0.0, pickup_lock - delta)
	possession_lock = maxf(0.0, possession_lock - delta)
	if is_instance_valid(controlled_by):
		possession_age += delta
	if curve_time > 0.0:
		curve_time -= delta
		linear_velocity += curve * delta
	# Prevent unrealistic ball velocities or falling below ground
	if linear_velocity.length() > max_ball_speed:
		linear_velocity = linear_velocity.normalized() * max_ball_speed
	if global_position.y < -1.0 or not global_position.is_finite():
		reset_ball(Vector3(clampf(global_position.x, -29.0, 29.0), 0.45, clampf(global_position.z, -19.0, 19.0)))


func kick(direction: Vector3, power: float, upward_lift: float = 0.0) -> void:
	release_control()
	var dir_norm := direction.normalized()
	if not dir_norm.is_finite() or dir_norm.length_squared() < 0.0001:
		dir_norm = Vector3(1.0, 0.0, 0.0)
	# Set predictable kick velocity + impulse so passes and shots feel crisp
	var current_horiz := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var damped := current_horiz * 0.25
	linear_velocity = Vector3(damped.x, maxf(0.0, linear_velocity.y * 0.2), damped.z)
	var impulse := dir_norm * power + Vector3.UP * upward_lift
	apply_central_impulse(impulse)


# Impulse for a flat pass that reaches the given distance still rolling at about 4.5 m/s
# (measured on this pitch, not calculated).
static func pass_power_for(distance: float) -> float:
	return (2.85 + clampf(distance, 2.0, 34.0) * 0.285) * pass_weight


# High ball that comes down at the target.
func lob_to(target: Vector3) -> void:
	release_control()
	var way := target - global_position
	way.y = 0.0
	var seconds := 0.9 + way.length() * 0.036
	var fall := 1.0 - exp(-linear_damp * seconds)
	high_ball = true
	linear_velocity = way * linear_damp / fall + Vector3.UP * (9.8 * seconds / fall - 9.8 / linear_damp)


# Chip: passes the target point at the given height after the given time.
func chip_to(target: Vector3, seconds: float, height: float) -> void:
	release_control()
	var way := target - global_position
	way.y = 0.0
	var fall := 1.0 - exp(-linear_damp * seconds)
	high_ball = true
	linear_velocity = way * linear_damp / fall + Vector3.UP * (((height - global_position.y) * linear_damp + 9.8 * seconds) / fall - 9.8 / linear_damp)


# Curled ball: starts outside the target by the given angle and bends back onto it.
func curl_to(target: Vector3, speed: float, lift: float, degrees: float) -> void:
	release_control()
	var way := target - global_position
	way.y = 0.0
	var distance := way.length()
	var seconds := distance / (speed * 0.86)
	var offset := distance * tan(deg_to_rad(degrees))
	var direction := way.normalized().rotated(Vector3.UP, deg_to_rad(degrees))
	linear_velocity = direction * speed + Vector3.UP * lift
	# Pull at a right angle to the straight line, back towards it
	curve = way.normalized().rotated(Vector3.UP, -signf(degrees) * PI * 0.5) * (2.0 * absf(offset) / (seconds * seconds))
	curve_time = seconds * 1.05
	angular_velocity = Vector3.UP * -signf(degrees) * 25.0


func set_tint(color: Color) -> void:
	if not is_instance_valid(art_ball):
		return
	for node: MeshInstance3D in art_ball.find_children("*", "MeshInstance3D", true, false):
		for i in range(node.mesh.get_surface_count()):
			if color == Color.WHITE:
				node.set_surface_override_material(i, null)
				continue
			var original := node.mesh.surface_get_material(i) as StandardMaterial3D
			if original != null and original.albedo_color.get_luminance() > 0.4:
				var material := original.duplicate() as StandardMaterial3D
				material.albedo_color = color
				node.set_surface_override_material(i, material)


func reset_ball(new_position: Vector3 = spawn_position) -> void:
	restart_touch_lock = 0.0
	release_control(0.0)
	sleeping = false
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
