extends RefCounted
class_name Surface
## Photographed surfaces and skies from Poly Haven (CC0), see assets/optik/HERKUNFT.txt.

const FOLDER := "res://assets/optik/"
# Average colour (linear), metres per tile, share of the photograph, depth of the structure, roughness
const KINDS := {
	"asphalt": [Vector3(0.1113, 0.1096, 0.0970), 7.0, 0.9, 0.7, 0.95], "beton_boden": [Vector3(0.2022, 0.1697, 0.1137), 6.0, 0.7, 0.6, 0.95],
	"beton": [Vector3(0.1062, 0.0806, 0.0581), 5.0, 0.6, 0.8, 0.9], "blech": [Vector3(0.4103, 0.4575, 0.4348), 3.0, 0.9, 1.6, 0.45],
	"burgmauer": [Vector3(0.1909, 0.1495, 0.0996), 4.0, 1.0, 1.2, 0.95], "dachziegel": [Vector3(0.1136, 0.0339, 0.0100), 6.0, 0.45, 1.2, 0.9],
	"holz": [Vector3(0.1612, 0.1383, 0.1099), 2.6, 1.0, 1.0, 0.85], "pflaster": [Vector3(0.2199, 0.1803, 0.1368), 4.0, 0.9, 0.9, 0.95],
	"putz": [Vector3(0.1860, 0.1576, 0.1118), 6.0, 0.5, 0.6, 0.95], "sand": [Vector3(0.2880, 0.2414, 0.1989), 9.0, 0.8, 1.0, 1.0],
	"sandstein": [Vector3(0.3034, 0.2474, 0.1487), 4.5, 0.9, 1.1, 0.95], "schiefer": [Vector3(0.1257, 0.1123, 0.0771), 4.5, 0.7, 1.2, 0.8],
	"wiese": [Vector3(0.1718, 0.1223, 0.0227), 22.0, 0.55, 0.6, 1.0], "ziegel_dunkel": [Vector3(0.1241, 0.0845, 0.0504), 2.2, 0.9, 1.2, 0.95],
	"ziegel": [Vector3(0.2815, 0.1385, 0.0838), 2.2, 0.9, 1.2, 0.95],
}
# Where the sun stands in the picture (0 to 1) and the colour at the horizon
const SKIES := {
	"tag_1": [0.595, Color(0.510, 0.531, 0.591)], "tag_2": [0.599, Color(0.608, 0.633, 0.708)],
	"abend_1": [0.601, Color(0.655, 0.612, 0.517)], "abend_2": [0.602, Color(0.507, 0.531, 0.559)],
	"grau_1": [0.588, Color(0.479, 0.494, 0.522)], "grau_2": [0.462, Color(0.438, 0.430, 0.420)],
	"nacht_1": [0.622, Color(0.10, 0.12, 0.14)], "nacht_2": [0.600, Color(0.13, 0.16, 0.20)],
}
static var detail := true               # Structure of the surfaces; off on the lowest quality
static var _made := {}


static func has(kind: String) -> bool:
	return KINDS.has(kind)


static func size(kind: String) -> float:
	return KINDS[kind][1]


static func material(kind: String) -> ShaderMaterial:
	var key := kind + ("" if detail else "-")
	if _made.has(key):
		return _made[key]
	var values: Array = KINDS[kind]
	var result := ShaderMaterial.new()
	result.shader = preload("res://scripts/surface.gdshader")
	result.set_shader_parameter("farbe", load(FOLDER + kind + ".jpg"))
	result.set_shader_parameter("struktur", load(FOLDER + kind + "_n.jpg") if detail else null)
	result.set_shader_parameter("mittel", values[0])
	result.set_shader_parameter("anteil", values[2])
	result.set_shader_parameter("tiefe", values[3] if detail else 0.0)
	result.set_shader_parameter("rauheit", values[4])
	_made[key] = result
	return result


# Which sky fits to this ground today? kind: 0 sun, 1 rain, 2 snow
static func sky_for(look: Dictionary, weather_kind: int) -> String:
	var number := "1" if absi(hash(str(look.name))) % 2 == 0 else "2"
	if look.sky.get_luminance() < 0.25:
		return "nacht_" + number
	if weather_kind > 0:
		return "grau_" + number
	if look.sky.r > look.sky.b:
		return "abend_" + number
	return ("grau_1" if look.sky.s < 0.16 else "tag_" + number)


static func horizon(sky: String) -> Color:
	return SKIES[sky][1]


static func show_sky(env: Environment, name: String, sun_direction: Vector3) -> void:
	var paint := PanoramaSkyMaterial.new()
	paint.panorama = load(FOLDER + "himmel_" + name + ".jpg")
	paint.filter = true
	if env.sky == null:
		env.sky = Sky.new()
		env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.sky_material = paint
	env.background_mode = Environment.BG_SKY
	# Turn the picture until its sun stands where the light comes from.
	var wanted := atan2(sun_direction.x, -sun_direction.z) / TAU
	env.sky_rotation = Vector3(0.0, -(wanted - (float(SKIES[name][0]) - 0.5)) * TAU, 0.0)
