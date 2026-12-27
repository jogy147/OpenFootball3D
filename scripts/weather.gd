extends Node3D
class_name Weather
## Sun, rain or snow: how the ball rolls, how the players grip, and what it looks like.

enum Kind { SUN, RAIN, SNOW }
const NAMES := ["Sonne", "Regen", "Schnee"]
# Ball: air/roll damping, friction, correction of the pass weight; players: acceleration
const EFFECT := [
	{"damp": 0.42, "friction": 0.48, "weight": 1.0, "grip": 1.0},
	{"damp": 0.36, "friction": 0.28, "weight": 0.97, "grip": 0.84},
	{"damp": 0.58, "friction": 0.62, "weight": 1.10, "grip": 0.88}]
const DROPS := 420

var kind := Kind.SUN
var _drops: MultiMeshInstance3D
var _cover: MeshInstance3D


static func random_kind(rng: RandomNumberGenerator = null) -> int:
	var roll := rng.randf() if rng != null else randf()
	return Kind.SUN if roll < 0.62 else (Kind.RAIN if roll < 0.88 else Kind.SNOW)


func grip() -> float:
	return EFFECT[kind].grip


func apply(p_kind: int, ball: Ball, sky: Environment, sun: DirectionalLight3D, look: Dictionary) -> void:
	kind = clampi(p_kind, 0, 2) as Kind
	var effect: Dictionary = EFFECT[kind]
	ball.linear_damp = effect.damp
	ball.physics_material_override.friction = effect.friction
	Ball.pass_weight = effect.weight
	ball.set_tint(Color(1.0, 0.45, 0.10) if kind == Kind.SNOW else Color.WHITE)
	var night: bool = look.sky.get_luminance() < 0.25
	var grey := Color(0.44, 0.48, 0.54) if kind == Kind.RAIN else Color(0.78, 0.81, 0.86)
	if night:
		grey = grey.darkened(0.75)
	if kind != Kind.SUN:
		sky.background_color = look.sky.lerp(grey, 0.75)
		sky.ambient_light_energy = look.ambient + 0.12
		if sun != null:
			sun.light_energy = look.sun_energy * (0.72 if kind == Kind.RAIN else 0.85)
			sun.light_color = look.sun.lerp(Color(0.85, 0.90, 1.0), 0.6)
	sky.fog_light_color = sky.background_color
	sky.fog_depth_begin = [420.0, 150.0, 130.0][kind]
	sky.fog_depth_end = [1050.0, 620.0, 560.0][kind]
	_show_cover(kind == Kind.SNOW)
	_show_drops()


func _show_cover(wanted: bool) -> void:
	if wanted and _cover == null:
		_cover = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(66, 46)
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/snow_cover.gdshader")
		plane.material = material
		_cover.mesh = plane
		_cover.position.y = 0.012
		_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_cover)
	if _cover != null:
		_cover.visible = wanted


func _show_drops() -> void:
	if _drops != null:
		_drops.queue_free()
		_drops = null
	if kind == Kind.SUN:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(0.018, 0.55) if kind == Kind.RAIN else Vector2(0.075, 0.075)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/falling.gdshader")
	material.set_shader_parameter("fall_speed", 17.0 if kind == Kind.RAIN else 2.6)
	material.set_shader_parameter("sway", 0.0 if kind == Kind.RAIN else 0.7)
	material.set_shader_parameter("tint", Color(0.80, 0.87, 0.97, 0.38) if kind == Kind.RAIN else Color(1.0, 1.0, 1.0, 0.9))
	quad.material = material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = DROPS
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(DROPS):
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-16, 16), rng.randf_range(0, 14), rng.randf_range(-16, 16))))
	_drops = MultiMeshInstance3D.new()
	_drops.multimesh = many
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.custom_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 30, 40))
	add_child(_drops)


# A box of drops travels with the camera.
func _process(_delta: float) -> void:
	if _drops == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var ahead := camera.global_position - camera.global_basis.z * 13.0
		_drops.global_position = Vector3(ahead.x, camera.global_position.y - 9.0, ahead.z)
