extends RefCounted
class_name FigureLook
## Faces, shirts and shoes of the players. The bodies come from tools/blender/make_people.py.

const FOLDER := "res://assets/figuren/"
const PEOPLE := 8                       # Figures 0-7 play in the field, 8 and 9 keep goal
const HAIR := [
	["glatt", Color(0.33, 0.23, 0.16)], ["glatt", Color(0.66, 0.48, 0.28)], ["locken", Color(0.09, 0.07, 0.06)], ["locken", Color(0.13, 0.09, 0.07)],
	["glatt", Color(0.11, 0.09, 0.08)], ["glatt", Color(0.22, 0.15, 0.11)], ["glatt", Color(0.18, 0.12, 0.09)], ["locken", Color(0.08, 0.06, 0.05)],
	["glatt", Color(0.27, 0.19, 0.13)], ["locken", Color(0.10, 0.08, 0.06)]]
const BOOTS := [Color(0.13, 0.13, 0.15), Color(0.88, 0.88, 0.86), Color(0.80, 0.86, 0.12), Color(0.92, 0.30, 0.12), Color(0.12, 0.42, 0.78), Color(0.13, 0.13, 0.15), Color(0.86, 0.16, 0.42)]
const LETTERS := {"A": Rect2i(0, 150, 19, 40), "B": Rect2i(22, 150, 17, 40), "C": Rect2i(42, 150, 20, 40), "D": Rect2i(65, 150, 19, 40), "E": Rect2i(87, 150, 14, 40), "F": Rect2i(104, 150, 14, 40), "G": Rect2i(121, 150, 20, 40), "H": Rect2i(144, 150, 19, 40), "I": Rect2i(166, 150, 8, 40), "J": Rect2i(177, 150, 15, 40), "K": Rect2i(195, 150, 18, 40), "L": Rect2i(216, 150, 13, 40), "M": Rect2i(232, 150, 24, 40), "N": Rect2i(259, 150, 19, 40), "O": Rect2i(281, 150, 20, 40), "P": Rect2i(304, 150, 16, 40), "Q": Rect2i(323, 150, 20, 40), "R": Rect2i(346, 150, 17, 40), "S": Rect2i(366, 150, 16, 40), "T": Rect2i(385, 150, 15, 40), "U": Rect2i(403, 150, 18, 40), "V": Rect2i(424, 150, 19, 40), "W": Rect2i(446, 150, 27, 40), "X": Rect2i(476, 150, 18, 40), "Y": Rect2i(497, 150, 17, 40), "Z": Rect2i(517, 150, 15, 40), "Ä": Rect2i(535, 150, 19, 40), "Ö": Rect2i(557, 150, 20, 40), "Ü": Rect2i(580, 150, 18, 40), "-": Rect2i(601, 150, 15, 40), ".": Rect2i(619, 150, 8, 40), "Ł": Rect2i(0, 194, 13, 40), "Ś": Rect2i(16, 194, 16, 40), "Ż": Rect2i(35, 194, 15, 40), "Ć": Rect2i(53, 194, 20, 40), "É": Rect2i(76, 194, 14, 40)}
static var _materials := {}
static var _shirts := {}
static var _masks := {}


static func path(figure: int, lod: String) -> String:
	return FOLDER + "figur_%d_%s.glb" % [figure, lod]


## The same person always gets the same face.
static func figure_for(person: String, keeper: bool) -> int:
	var number := absi(hash(person))
	return PEOPLE + number % 2 if keeper else number % PEOPLE


static func forget() -> void:
	_materials.clear()


static func _base(key: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = key
	_materials[key] = material
	return material


static func skin(figure: int) -> StandardMaterial3D:
	var key := "Haut%d" % figure
	if _materials.has(key):
		return _materials[key]
	var material := _base(key)
	material.albedo_texture = load(FOLDER + "haut_%d.jpg" % figure)
	material.albedo_color = Color(0.80, 0.78, 0.77)
	material.roughness = 0.62
	material.metallic_specular = 0.35
	return material


static func hair(figure: int) -> StandardMaterial3D:
	var key := "Haare%d" % figure
	if _materials.has(key):
		return _materials[key]
	var material := _base(key)
	material.albedo_texture = load(FOLDER + "haar_%s.png" % HAIR[figure][0])
	material.albedo_color = HAIR[figure][1]
	_relief(material, "haar_%s_n" % HAIR[figure][0], 1.0)
	material.uv1_scale = Vector3(4, 1, 1) if HAIR[figure][0] == "glatt" else Vector3(5, 3, 1)
	material.roughness = 0.62
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func cloth(kind: String, color: Color) -> StandardMaterial3D:
	var key := kind + color.to_html()
	if _materials.has(key):
		return _materials[key]
	var material := _base(key)
	material.albedo_color = _in_daylight(color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.85
	material.metallic_specular = 0.25
	if kind == "Schuhe":
		material.albedo_texture = load(FOLDER + "schuhe.png")
		material.roughness = 0.4
		material.metallic_specular = 0.5
		material.cull_mode = BaseMaterial3D.CULL_BACK
	elif kind != "Handschuhe":
		material.albedo_texture = load(FOLDER + kind.to_lower() + ".png")
		_relief(material, kind.to_lower() + "_n", 1.0)
	return material


# White cloth in the sun must keep its folds.
static func _in_daylight(color: Color) -> Color:
	return Color(minf(color.r, 0.76), minf(color.g, 0.76), minf(color.b, 0.77))


static func _relief(material: StandardMaterial3D, picture: String, depth: float) -> void:
	material.normal_enabled = Surface.detail
	if Surface.detail:
		material.normal_texture = load(FOLDER + picture + ".png")
		material.normal_scale = depth


static func shirt(color: Color, second: Color, number: int, person: String, keeper: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "Trikot"
	material.albedo_texture = shirt_picture(color, second, number, person, keeper)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.85
	material.metallic_specular = 0.25
	_relief(material, "trikot_n", 1.0)
	return material


static func _mask(name: String) -> Image:
	if not _masks.has(name):
		var image := (load(FOLDER + name + ".png") as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.clear_mipmaps()
		_masks[name] = image
	return _masks[name]


static func _print(on: Image, name: String, from: Rect2i, to: Vector2i) -> void:
	var stencil := _mask(name)
	on.blend_rect(stencil, from if from.size.x > 0 else Rect2i(Vector2i.ZERO, stencil.get_size()), to)


# A pattern in any colour; kept, because the whole team wears it.
static func _pattern(number: int, color: Color) -> Image:
	var key := "%d%s" % [number, color.to_html()]
	if not _masks.has(key):
		var source := (load(FOLDER + "muster_%d.png" % number) as Texture2D).get_image()
		if source.is_compressed():
			source.decompress()
		source.convert(Image.FORMAT_L8)
		source.clear_mipmaps()
		var strength := source.get_data()
		var picture := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
		picture.fill(color)
		var bytes := picture.get_data()
		for i in strength.size():
			bytes[i * 4 + 3] = strength[i]
		picture.set_data(256, 256, false, Image.FORMAT_RGBA8, bytes)
		picture.resize(512, 512, Image.INTERPOLATE_BILINEAR)
		_masks[key] = picture
	return _masks[key]


## Front on the left, back on the right, sleeves in the strip below.
static func shirt_picture(color: Color, second: Color, number: int, person: String, keeper: bool) -> Texture2D:
	var family := person.split(" ")[-1].to_upper().replace("ß", "SS")
	var key := "%s:%s:%d:%s:%s" % [color.to_html(), second.to_html(), number, family, keeper]
	if _shirts.has(key):
		return _shirts[key]
	if _shirts.size() > 90:
		_shirts.clear()
	color = _in_daylight(color)
	second = _in_daylight(second)
	var picture := Image.create_empty(512, 512, false, Image.FORMAT_RGBA8)
	picture.fill(color)
	var tone := "_hell" if color.get_luminance() < 0.52 else "_dunkel"
	var whole := Rect2i()
	var design := absi(hash(color.to_html(false) + second.to_html(false)))
	if number > 0:
		# Two colours of the club side by side; when they are alike, a darker tone of the first.
		var other := second
		if absf(second.get_luminance() - color.get_luminance()) < 0.12 or design % 3 == 0:
			other = color.darkened(0.28) if color.get_luminance() > 0.12 else color.lightened(0.22)
		var pattern := 8 if keeper else 1 + design % 8
		# A strong contrast under the number would make it unreadable: tone in tone then.
		if pattern in [1, 2, 3, 4] and other == second:
			other = color.lerp(second, 0.45)
		picture.blend_rect(_pattern(pattern, other), Rect2i(0, 0, 512, 512), Vector2i.ZERO)
	_print(picture, "rand" + tone, whole, Vector2i.ZERO)
	if number > 0:
		_print(picture, "wappen" + tone, whole, Vector2i(150, 74))
		if not keeper:
			_print(picture, "sponsor_%d" % (design / 7 % 6) + tone, whole, Vector2i(72, 122))
		var digits := str(clampi(number, 1, 99))
		for i in digits.length():
			_print(picture, "schrift" + tone, Rect2i(int(digits[i]) * 64, 0, 64, 148), Vector2i(384 - digits.length() * 29 + i * 58 - 3, 104))
		var width := 0
		for letter in family:
			width += LETTERS[letter].size.x + 1 if LETTERS.has(letter) else 8
		if width > 0:
			var line := Image.create_empty(width, 40, false, Image.FORMAT_RGBA8)
			var at := 0
			for letter in family:
				if LETTERS.has(letter):
					_print(line, "schrift" + tone, LETTERS[letter], Vector2i(at, 0))
				at += LETTERS[letter].size.x + 1 if LETTERS.has(letter) else 8
			var wide := mini(width * 3 / 4, 128)
			line.resize(wide, 30, Image.INTERPOLATE_BILINEAR)
			picture.blend_rect(line, Rect2i(0, 0, wide, 30), Vector2i(384 - wide / 2, 66))
	var shade := _mask("falten_schatten")
	picture.blend_rect(shade, Rect2i(0, 0, 512, 512), Vector2i.ZERO)
	picture.generate_mipmaps()
	_shirts[key] = ImageTexture.create_from_image(picture)
	return _shirts[key]


## For all materials of one figure
static func dress(kind: String, figure: int, kit: Dictionary) -> StandardMaterial3D:
	match kind:
		"Haut": return skin(figure)
		"Haare": return hair(figure)
		"Trikot": return shirt(kit.shirt, kit.shorts, kit.number, kit.person, figure >= PEOPLE)
		"Handschuhe": return cloth(kind, Color(0.90, 0.92, 0.88) if absi(hash(kit.person)) % 2 == 0 else Color(0.95, 0.45, 0.12))
		"Schuhe": return cloth(kind, BOOTS[absi(hash(kit.person)) / 11 % BOOTS.size()] if kit.number > 0 else BOOTS[0])
	return cloth(kind, kit.shorts if kind == "Hose" else kit.socks)


static func preview(kind: String, figure: int) -> StandardMaterial3D:
	var tones := [Color(0.85, 0.08, 0.10), Color(0.95, 0.85, 0.10), Color(0.08, 0.35, 0.80), Color(0.95, 0.95, 0.95), Color(0.05, 0.45, 0.25), Color(0.1, 0.1, 0.12), Color(0.5, 0.05, 0.15), Color(0.2, 0.7, 0.85), Color(0.95, 0.5, 0.1), Color(0.5, 0.2, 0.6)]
	return dress(kind, figure, {"shirt": tones[figure], "shorts": tones[(figure + 3) % 10], "socks": tones[figure], "number": 7 + figure, "person": "Max Müller-%s" % "ABCDEFGHIJ"[figure]})
