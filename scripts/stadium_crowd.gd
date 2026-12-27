extends Node3D
class_name StadiumCrowd
## Animated fans on the existing stands: cheer after goals and hold up a card choreo.
## Seats are derived from the crowd surfaces of the stadium model, so every stadium works.

const Art = preload("res://scripts/football_art.gd")
const SHADER := preload("res://shaders/crowd.gdshader")
const SPACING := {"low": Vector2(0.92, 1.2), "medium": Vector2(0.80, 1.05), "high": Vector2(0.70, 0.92)}
# 5x7 pixel letters, one string per row; only what club names need plus digits-free text.
const FONT := {
	"A": ["01110","10001","10001","11111","10001","10001","10001"], "B": ["11110","10001","10001","11110","10001","10001","11110"],
	"C": ["01111","10000","10000","10000","10000","10000","01111"], "D": ["11110","10001","10001","10001","10001","10001","11110"],
	"E": ["11111","10000","10000","11110","10000","10000","11111"], "F": ["11111","10000","10000","11110","10000","10000","10000"],
	"G": ["01111","10000","10000","10011","10001","10001","01111"], "H": ["10001","10001","10001","11111","10001","10001","10001"],
	"I": ["11111","00100","00100","00100","00100","00100","11111"], "J": ["00111","00010","00010","00010","00010","10010","01100"],
	"K": ["10001","10010","10100","11000","10100","10010","10001"], "L": ["10000","10000","10000","10000","10000","10000","11111"],
	"M": ["10001","11011","10101","10101","10001","10001","10001"], "N": ["10001","11001","10101","10011","10001","10001","10001"],
	"O": ["01110","10001","10001","10001","10001","10001","01110"], "P": ["11110","10001","10001","11110","10000","10000","10000"],
	"Q": ["01110","10001","10001","10001","10101","10010","01101"], "R": ["11110","10001","10001","11110","10100","10010","10001"],
	"S": ["01111","10000","10000","01110","00001","00001","11110"], "T": ["11111","00100","00100","00100","00100","00100","00100"],
	"U": ["10001","10001","10001","10001","10001","10001","01110"], "V": ["10001","10001","10001","10001","10001","01010","00100"],
	"W": ["10001","10001","10001","10101","10101","11011","10001"], "X": ["10001","01010","00100","00100","00100","01010","10001"],
	"Y": ["10001","01010","00100","00100","00100","00100","00100"], "Z": ["11111","00001","00010","00100","01000","10000","11111"]}

static var _fan_mesh: ArrayMesh
static var _seat_cache: Dictionary = {}

var stands: Array[Dictionary] = [] # {"mesh": MultiMeshInstance3D, "material": ShaderMaterial, "key": String, "cols": int, "rows": int}
var fan_count := 0
var home_color := Color(0.1, 0.36, 0.86)
var away_color := Color(0.84, 0.14, 0.18)
var home_text := "HEIM"
var _cheer := {"home": 0.0, "away": 0.0}
var _cheer_target := {"home": 0.0, "away": 0.0}
var _cheer_time := 0.0
var _choreo := 0.0
var _choreo_target := 0.0


func build(stadium_size: String, lod: String, own_quads: Array = []) -> bool:
	for child in get_children():
		child.queue_free()
	stands.clear()
	fan_count = 0
	var quads := own_quads if not own_quads.is_empty() else _seat_quads(stadium_size)
	if quads.is_empty():
		return false
	var spacing: Vector2 = SPACING.get(lod, SPACING["low"])
	var groups := {}
	for quad: Array in quads:
		_seat_fans(quad, spacing, groups)
	for key: String in groups:
		_create_stand(key, groups[key], spacing)
	set_teams(home_color, away_color, home_text)
	return true


# The model's crowd surfaces are sloped quads: front-left, back-right, front-right, back-left.
static func _seat_quads(stadium_size: String) -> Array:
	if _seat_cache.has(stadium_size):
		return _seat_cache[stadium_size]
	var quads := []
	var model := Art.instantiate("res://assets/stadium/stadium_%s_low.glb" % stadium_size)
	if model == null:
		return quads
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for s in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(s)
			if material == null or not "CrowdSeats" in material.resource_name:
				continue
			var arrays := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for t in range(0, idx.size() - 5, 6):
				var corners: Array[Vector3] = []
				for k in range(6):
					var point := v[idx[t + k]]
					if not corners.any(func(c: Vector3) -> bool: return c.distance_to(point) < 0.05):
						corners.append(point)
				if corners.size() != 4:
					continue
				corners.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
				var front := [corners[0], corners[1]]
				var back := [corners[2], corners[3]]
				# Keep left with left, so rows do not cross.
				if (front[1] - front[0]).dot(back[1] - back[0]) < 0.0:
					back.reverse()
				quads.append([front[0], front[1], back[0], back[1]])
	model.free()
	_seat_cache[stadium_size] = quads
	return quads


func _seat_fans(quad: Array, spacing: Vector2, groups: Dictionary) -> void:
	var middle: Vector3 = (quad[0] + quad[1] + quad[2] + quad[3]) * 0.25
	var side := ""
	if absf(middle.x) < 32.0:
		side = "north" if middle.z < 0.0 else "south"
	else:
		side = "east" if middle.x > 0.0 else "west"
	var key := side + ("_upper" if middle.y > 12.5 else "")
	# The TV camera stands above the south stand, so it needs fewer fans.
	var step := spacing * (1.5 if side == "south" else 1.0)
	var depth := Vector2(quad[2].x - quad[0].x, quad[2].z - quad[0].z).length()
	var rows := maxi(1, roundi(depth / step.y))
	var to_pitch: Vector3 = (quad[0] + quad[1] - quad[2] - quad[3])
	to_pitch.y = 0.0
	to_pitch = to_pitch.normalized()
	var along := Vector3.UP.cross(to_pitch)
	var turn := Basis(along, Vector3.UP, to_pitch)
	if not groups.has(key):
		groups[key] = []
	for row in range(rows):
		var t := (row + 0.5) / rows
		var left: Vector3 = quad[0].lerp(quad[2], t)
		var right: Vector3 = quad[1].lerp(quad[3], t)
		var cols := maxi(1, floori(left.distance_to(right) / step.x))
		for col in range(cols):
			groups[key].append(Transform3D(turn, left.lerp(right, (col + 0.5) / cols)))


func _create_stand(key: String, seats: Array, spacing: Vector2) -> void:
	var low := Vector3.INF
	var high := -Vector3.INF
	for seat: Transform3D in seats:
		low = low.min(seat.origin)
		high = high.max(seat.origin)
	var is_long := key.begins_with("north") or key.begins_with("south")
	var length := (high.x - low.x) if is_long else (high.z - low.z)
	var rows := _row_count(seats, is_long)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _get_fan_mesh()
	multimesh.instance_count = seats.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for i in range(seats.size()):
		var seat: Transform3D = seats[i]
		var p := seat.origin
		var u := ((p.x - low.x) if is_long else (p.z - low.z)) / maxf(length, 0.1)
		var v := 1.0 - (p.y - low.y) / maxf(high.y - low.y, 0.1)
		# Hit the middle of a pixel row, otherwise rows of the lettering get lost or doubled.
		v = (v * (rows - 1) + 0.5) / rows
		if key.begins_with("south") or key.begins_with("west"):
			u = 1.0 - u
		var size := rng.randf_range(0.94, 1.12)
		multimesh.set_instance_transform(i, Transform3D(seat.basis.scaled(Vector3(1.0, size, 1.0)), p + Vector3(0.0, 0.08, 0.0)))
		multimesh.set_instance_custom_data(i, Color(clampf(u, 0.0, 0.999), clampf(v, 0.0, 0.999), rng.randf(), 0.0 if _is_away_block(p) else 1.0))
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("card_size", Vector2(spacing.x * (1.5 if key.begins_with("south") else 1.0) * 1.03, spacing.y * 0.92))
	var node := MultiMeshInstance3D.new()
	node.name = "Fans_" + key
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	stands.append({"mesh": node, "material": material, "key": key,
		"cols": maxi(8, roundi(length / spacing.x)), "rows": rows})
	fan_count += seats.size()


func _row_count(seats: Array, is_long: bool) -> int:
	var heights := {}
	for seat: Transform3D in seats:
		# The block above the tunnel has its own row heights.
		if not is_long or absf(seat.origin.x) > 3.0:
			heights[snappedf(seat.origin.y, 0.02)] = true
	return maxi(2, heights.size())


# Visiting fans sit in the block next to the east stand.
func _is_away_block(p: Vector3) -> bool:
	return p.x > 33.0 and p.z < -3.0


func set_teams(p_home: Color, p_away: Color, p_text: String) -> void:
	home_color = p_home
	away_color = p_away
	home_text = p_text.to_upper()
	var neutral := [Color(0.92, 0.92, 0.94), Color(0.22, 0.24, 0.30), Color(0.55, 0.58, 0.64), Color(0.36, 0.42, 0.56)]
	for stand in stands:
		var multimesh: MultiMesh = stand.mesh.multimesh
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(stand.key) + 7
		for i in range(multimesh.instance_count):
			var data := multimesh.get_instance_custom_data(i)
			var club := home_color if data.a > 0.5 else away_color
			var shirt: Color = club if rng.randf() < 0.62 else neutral[rng.randi() % neutral.size()]
			multimesh.set_instance_color(i, shirt.lerp(Color.BLACK, rng.randf() * 0.2))
		stand.material.set_shader_parameter("choreo_tex", _choreo_texture(stand))


func _choreo_texture(stand: Dictionary) -> ImageTexture:
	var cols: int = stand.cols
	var rows: int = stand.rows
	var bright := Color(0.97, 0.97, 0.97) if home_color.get_luminance() < 0.6 else Color(0.08, 0.08, 0.10)
	var image := Image.create_empty(cols, rows, false, Image.FORMAT_RGB8)
	image.fill(home_color)
	if stand.key == "north":
		for x in range(cols):
			for y in [0, rows - 1]:
				image.set_pixel(x, y, bright)
		_draw_text(image, home_text, bright)
	else:
		for x in range(cols):
			if (x / 5) % 2 == 1:
				for y in range(rows):
					image.set_pixel(x, y, bright)
	if stand.key.begins_with("east"):
		# u runs along +Z here; the away block shows its own colours.
		for x in range(cols):
			if float(x) / cols < 0.42:
				for y in range(rows):
					image.set_pixel(x, y, away_color if (y / 2) % 2 == 0 else Color(0.95, 0.95, 0.95))
	return ImageTexture.create_from_image(image)


func _draw_text(image: Image, text: String, color: Color) -> void:
	var rows := image.get_height()
	var cell_y := maxi(1, (rows - 2) / 7)
	var cell_x := maxi(1, mini(image.get_width() / maxi(1, text.length() * 6 + 2), cell_y * 2))
	var width := (text.length() * 6 - 1) * cell_x
	var origin := Vector2i((image.get_width() - width) / 2, (rows - 7 * cell_y) / 2)
	for n in range(text.length()):
		var glyph: Array = FONT.get(text[n], [])
		for y in range(glyph.size()):
			for x in range(5):
				if glyph[y][x] == "1":
					image.fill_rect(Rect2i(origin + Vector2i((n * 6 + x) * cell_x, y * cell_y), Vector2i(cell_x, cell_y)), color)


func celebrate(home_scored: bool, strength: float = 1.0, seconds: float = 6.0) -> void:
	_cheer_target["home"] = strength if home_scored else 0.0
	_cheer_target["away"] = 0.0 if home_scored else 1.0
	_cheer_time = seconds


func set_choreo(active: bool) -> void:
	_choreo_target = 1.0 if active else 0.0


func calm_down() -> void:
	_cheer_target = {"home": 0.0, "away": 0.0}
	_cheer_time = 0.0
	_choreo_target = 0.0


func _process(delta: float) -> void:
	if _cheer_time > 0.0:
		_cheer_time -= delta
		if _cheer_time <= 0.0:
			_cheer_target = {"home": 0.0, "away": 0.0}
	var changed := false
	for side in ["home", "away"]:
		var speed := 1.5 if _cheer_target[side] > _cheer[side] else 0.45
		var next := move_toward(_cheer[side], _cheer_target[side], delta * speed)
		if next != _cheer[side]:
			_cheer[side] = next
			changed = true
	var choreo := move_toward(_choreo, _choreo_target, delta * 0.42)
	if choreo != _choreo:
		_choreo = choreo
		changed = true
	if not changed:
		return
	for stand in stands:
		stand.material.set_shader_parameter("cheer_home", _cheer["home"])
		stand.material.set_shader_parameter("cheer_away", _cheer["away"])
		stand.material.set_shader_parameter("choreo", _choreo)


static func _get_fan_mesh() -> ArrayMesh:
	if _fan_mesh != null:
		return _fan_mesh
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var add_quad := func(a: Vector2, b: Vector2, c: Vector2, d: Vector2, part: float, z: float, ends: Vector2) -> void:
		for item in [[a, ends.x], [b, ends.x], [c, ends.y], [a, ends.x], [c, ends.y], [d, ends.y]]:
			vertices.append(Vector3(item[0].x, item[0].y, z))
			uvs.append(Vector2(part, item[1]))
	add_quad.call(Vector2(-0.19, 0.0), Vector2(0.19, 0.0), Vector2(0.25, 0.60), Vector2(-0.25, 0.60), 0.0, 0.0, Vector2.ZERO)
	add_quad.call(Vector2(-0.10, 0.62), Vector2(0.10, 0.62), Vector2(0.125, 0.80), Vector2(-0.125, 0.80), 1.0, 0.02, Vector2.ZERO)
	add_quad.call(Vector2(-0.125, 0.80), Vector2(0.125, 0.80), Vector2(0.08, 0.92), Vector2(-0.08, 0.92), 1.0, 0.02, Vector2.ZERO)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.25
		add_quad.call(Vector2(x - 0.055, 0.58), Vector2(x + 0.055, 0.58), Vector2(x + 0.045, 0.06), Vector2(x - 0.045, 0.06), 2.0, 0.03, Vector2(0.0, 1.0))
	add_quad.call(Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(-0.5, 1.0), 3.0, 0.1, Vector2.ZERO)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_fan_mesh = ArrayMesh.new()
	_fan_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Raised arms and cards leave the resting bounds.
	_fan_mesh.custom_aabb = AABB(Vector3(-1.0, 0.0, -0.5), Vector3(2.0, 2.6, 1.0))
	return _fan_mesh
