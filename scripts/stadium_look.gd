extends RefCounted
class_name StadiumLook
## Every club has its own ground: size, colours, time of day and surroundings.

const CLUBS := {
	"berlin_blau": {"name": "Spree-Arena", "size": "large", "roof": Color(0.62, 0.74, 0.98), "steel": Color(0.35, 0.45, 0.75),
		"sky": Color(0.52, 0.70, 0.90), "sun": Color(1.0, 0.98, 0.94), "sun_energy": 1.15, "ambient": 0.42, "ground": Color(0.33, 0.42, 0.28), "place": "tower_city"},
	"muenchen_rot": {"name": "Alpenblick-Arena", "size": "large", "roof": Color(1.0, 0.45, 0.42), "steel": Color(0.95, 0.95, 0.95),
		"sky": Color(0.44, 0.68, 0.95), "sun": Color(1.0, 0.99, 0.95), "sun_energy": 1.2, "ambient": 0.45, "ground": Color(0.30, 0.52, 0.24), "place": "mountains"},
	"hamburg_nord": {"name": "Hafenstadion", "size": "medium", "roof": Color(0.55, 0.78, 0.86), "steel": Color(0.30, 0.38, 0.45),
		"sky": Color(0.66, 0.71, 0.76), "sun": Color(0.92, 0.95, 1.0), "sun_energy": 0.95, "ambient": 0.55, "ground": Color(0.36, 0.40, 0.36), "place": "harbour"},
	"dortmund_gold": {"name": "Zechenpark", "size": "large", "roof": Color(0.98, 0.84, 0.22), "steel": Color(0.95, 0.80, 0.15),
		"sky": Color(0.09, 0.11, 0.20), "sun": Color(0.95, 0.97, 1.0), "sun_energy": 1.0, "ambient": 0.42, "ground": Color(0.16, 0.20, 0.16), "place": "colliery"},
	"rhein_gruen": {"name": "Waldstadion am Rhein", "size": "small", "roof": Color(0.45, 0.80, 0.50), "steel": Color(0.45, 0.33, 0.22),
		"sky": Color(0.60, 0.80, 0.95), "sun": Color(1.0, 0.97, 0.88), "sun_energy": 1.2, "ambient": 0.45, "ground": Color(0.24, 0.46, 0.20), "place": "forest"},
	"frankfurt_adler": {"name": "Skyline-Park", "size": "medium", "roof": Color(0.42, 0.42, 0.46), "steel": Color(0.80, 0.18, 0.20),
		"sky": Color(0.86, 0.58, 0.44), "sun": Color(1.0, 0.86, 0.72), "sun_energy": 1.1, "ambient": 0.45, "ground": Color(0.32, 0.34, 0.28), "place": "skyline"},
	"stuttgart_neckar": {"name": "Neckarblick", "size": "medium", "roof": Color(0.94, 0.94, 0.96), "steel": Color(0.80, 0.20, 0.20),
		"sky": Color(0.55, 0.74, 0.94), "sun": Color(1.0, 0.98, 0.93), "sun_energy": 1.2, "ambient": 0.44, "ground": Color(0.34, 0.48, 0.24), "place": "vineyard"},
	"leipzig_linden": {"name": "Lindenhain", "size": "medium", "roof": Color(0.74, 0.55, 0.86), "steel": Color(0.42, 0.25, 0.52),
		"sky": Color(0.80, 0.66, 0.70), "sun": Color(1.0, 0.90, 0.80), "sun_energy": 1.1, "ambient": 0.46, "ground": Color(0.34, 0.42, 0.26), "place": "monument"},
	"koeln_dom": {"name": "Domblick-Stadion", "size": "medium", "roof": Color(1.0, 0.70, 0.40), "steel": Color(0.55, 0.55, 0.58),
		"sky": Color(0.58, 0.72, 0.86), "sun": Color(1.0, 0.98, 0.94), "sun_energy": 1.1, "ambient": 0.46, "ground": Color(0.32, 0.40, 0.28), "place": "cathedral"},
	"bremen_weser": {"name": "Weserwehr", "size": "small", "roof": Color(0.35, 0.68, 0.62), "steel": Color(0.20, 0.35, 0.35),
		"sky": Color(0.62, 0.72, 0.78), "sun": Color(0.96, 0.97, 1.0), "sun_energy": 1.0, "ambient": 0.52, "ground": Color(0.32, 0.44, 0.30), "place": "windmill"},
	"freiburg_wald": {"name": "Tannenkessel", "size": "small", "roof": Color(0.62, 0.34, 0.34), "steel": Color(0.38, 0.27, 0.18),
		"sky": Color(0.50, 0.72, 0.92), "sun": Color(1.0, 0.98, 0.92), "sun_energy": 1.2, "ambient": 0.42, "ground": Color(0.20, 0.40, 0.18), "place": "mountains"},
	"dresden_elbe": {"name": "Elbufer-Arena", "size": "medium", "roof": Color(1.0, 0.88, 0.40), "steel": Color(0.50, 0.15, 0.18),
		"sky": Color(0.90, 0.68, 0.48), "sun": Color(1.0, 0.88, 0.74), "sun_energy": 1.1, "ambient": 0.45, "ground": Color(0.36, 0.42, 0.24), "place": "baroque"},
	"rostock_kueste": {"name": "Leuchtturmstadion", "size": "small", "roof": Color(0.70, 0.88, 0.98), "steel": Color(0.16, 0.26, 0.48),
		"sky": Color(0.62, 0.82, 0.96), "sun": Color(1.0, 0.99, 0.96), "sun_energy": 1.2, "ambient": 0.48, "ground": Color(0.62, 0.58, 0.42), "place": "beach"},
	"nuernberg_burg": {"name": "Burggraben", "size": "small", "roof": Color(0.80, 0.42, 0.46), "steel": Color(0.45, 0.42, 0.40),
		"sky": Color(0.12, 0.13, 0.22), "sun": Color(0.95, 0.97, 1.0), "sun_energy": 1.0, "ambient": 0.42, "ground": Color(0.18, 0.22, 0.16), "place": "castle_hill"},
	"kassel_loewen": {"name": "Löwengrube", "size": "small", "roof": Color(1.0, 0.52, 0.64), "steel": Color(0.40, 0.22, 0.28),
		"sky": Color(0.55, 0.74, 0.90), "sun": Color(1.0, 0.98, 0.94), "sun_energy": 1.15, "ambient": 0.45, "ground": Color(0.28, 0.46, 0.22), "place": "cascade"},
	"harz_brocken": {"name": "Hexentanzplatz", "size": "small", "roof": Color(0.60, 0.66, 0.74), "steel": Color(0.70, 0.50, 0.14),
		"sky": Color(0.64, 0.70, 0.78), "sun": Color(0.95, 0.96, 1.0), "sun_energy": 1.0, "ambient": 0.52, "ground": Color(0.26, 0.40, 0.22), "place": "mountains"},
}


const FINAL := {"name": "Finalstadion", "size": "large", "roof": Color(0.98, 0.90, 0.62), "steel": Color(0.90, 0.78, 0.40),
	"sky": Color(0.10, 0.11, 0.24), "sun": Color(0.97, 0.98, 1.0), "sun_energy": 1.05, "ambient": 0.45, "ground": Color(0.18, 0.22, 0.18), "place": "skyline"}


static func of(team_id: String) -> Dictionary:
	return CLUBS.get(team_id, CLUBS["berlin_blau"])


# Tints copies of the model's materials, the imported ones stay as they are.
static func paint(stadium: Node3D, look: Dictionary, club: Color, second: Color) -> void:
	for node: MeshInstance3D in stadium.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for s in range(node.mesh.get_surface_count()):
			var original := node.mesh.surface_get_material(s) as StandardMaterial3D
			if original == null:
				continue
			var tint := Color.WHITE
			if "ArchConcreteRoof" in original.resource_name:
				tint = look.roof.lerp(Color.WHITE, 0.38)
			elif "DarkSteel" in original.resource_name:
				tint = look.steel * 2.2
			elif "ClubRed" in original.resource_name:
				tint = club
			elif "ClubBlue" in original.resource_name:
				tint = second
			else:
				continue
			var material := original.duplicate() as StandardMaterial3D
			material.albedo_color = Color(original.albedo_color.r * tint.r, original.albedo_color.g * tint.g, original.albedo_color.b * tint.b) if not "Club" in original.resource_name else tint
			node.set_surface_override_material(s, material)


# ------------------------------------------------------------------ surroundings

static func build_surroundings(look: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Surroundings"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(look.name)
	var night: bool = look.sky.get_luminance() < 0.25
	_box(root, Vector3(2400, 0.4, 2400), Vector3(0, -1.1, 0), look.ground)
	# Forecourt and roads
	var asphalt := Color(0.26, 0.27, 0.29)
	_box(root, Vector3(190, 0.3, 170), Vector3(0, -0.95, 0), asphalt.lightened(0.12))
	for x: float in [-105.0, 105.0]:
		_box(root, Vector3(9, 0.3, 2400), Vector3(x, -0.85, 0), asphalt)
		_box(root, Vector3(0.4, 0.32, 2400), Vector3(x, -0.83, 0), Color(0.85, 0.85, 0.85))
	for z: float in [-96.0, 96.0]:
		_box(root, Vector3(2400, 0.3, 9), Vector3(0, -0.84, z), asphalt)
		_box(root, Vector3(2400, 0.32, 0.4), Vector3(0, -0.82, z), Color(0.85, 0.85, 0.85))
	var water := func(p: Vector2) -> bool: return false
	match look.place:
		"harbour":
			_box(root, Vector3(2400, 0.3, 260), Vector3(0, -0.7, -290), Color(0.16, 0.30, 0.40))
			water = func(p: Vector2) -> bool: return p.y < -145.0
			for i in range(5):
				var x := -170.0 + i * 85.0
				_crane(root, Vector3(x, 0, -152), Color(0.85, 0.30, 0.15) if i % 2 == 0 else Color(0.20, 0.45, 0.75))
			for i in range(3):
				_ship(root, Vector3(-150.0 + i * 140.0, 0, -200.0 - 22.0 * (i % 2)), rng)
		"forest":
			_box(root, Vector3(2400, 0.3, 46), Vector3(0, -0.7, -150), Color(0.20, 0.40, 0.52))
			_box(root, Vector3(12, 1.2, 60), Vector3(70, 1.0, -150), Color(0.70, 0.66, 0.60))
			water = func(p: Vector2) -> bool: return absf(p.y + 150.0) < 27.0
		"mountains":
			for i in range(13):
				var height := rng.randf_range(70.0, 150.0)
				var at := Vector3(-420.0 + i * 70.0, -2.0, -400.0 - rng.randf() * 60.0)
				_cone(root, 95.0, height, at, Color(0.36, 0.42, 0.50))
				_cone(root, 95.0 * 0.36, height * 0.365, at + Vector3(0, height * 0.64, 0), Color(0.97, 0.98, 1.0))
		"tower_city":
			_cylinder(root, 4.0, 130.0, Vector3(-150, 64, -190), Color(0.80, 0.81, 0.84))
			_cylinder(root, 0.9, 55.0, Vector3(-150, 155, -190), Color(0.85, 0.30, 0.28))
			var ball := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 12.0
			sphere.height = 24.0
			sphere.radial_segments = 20
			sphere.rings = 10
			sphere.material = _material(Color(0.72, 0.76, 0.82))
			ball.mesh = sphere
			ball.position = Vector3(-150, 118, -190)
			root.add_child(ball)
		"cathedral":
			_river(root)
			water = func(p: Vector2) -> bool: return absf(p.y + 150.0) < 27.0 or (absf(p.x + 60.0) < 40.0 and p.y < -190.0 and p.y > -260.0)
			var stone := Color(0.36, 0.35, 0.36)
			_box(root, Vector3(64, 34, 22), Vector3(-50, 16, -222), stone)
			_box(root, Vector3(18, 34, 50), Vector3(-44, 16, -222), stone)
			_gable_roof(root, Vector3(64, 16, 24), Vector3(-50, 41, -222), stone.darkened(0.2))
			for z: float in [-233.0, -211.0]:
				_box(root, Vector3(17, 66, 17), Vector3(-88, 32, z), stone.lightened(0.05))
				_cone(root, 10.0, 62.0, Vector3(-88, 65, z), stone.darkened(0.1))
		"baroque":
			_river(root)
			water = func(p: Vector2) -> bool: return absf(p.y + 150.0) < 27.0 or (absf(p.x) < 70.0 and p.y < -185.0 and p.y > -250.0)
			var sand := Color(0.80, 0.70, 0.52)
			_box(root, Vector3(44, 36, 44), Vector3(-30, 17, -215), sand)
			_ball(root, 21.0, Vector3(-30, 44, -215), sand.darkened(0.12))
			_cylinder(root, 5.0, 16.0, Vector3(-30, 70, -215), sand)
			_cone(root, 4.0, 14.0, Vector3(-30, 78, -215), Color(0.35, 0.55, 0.48))
			for x: float in [-54.0, -6.0]:
				_cylinder(root, 5.0, 44.0, Vector3(x, 21, -196), sand.lightened(0.05))
				_cone(root, 5.0, 12.0, Vector3(x, 43, -196), Color(0.35, 0.55, 0.48))
			_box(root, Vector3(70, 20, 20), Vector3(50, 9, -212), sand.lightened(0.08))
		"monument":
			water = func(p: Vector2) -> bool: return absf(p.x + 120.0) < 50.0 and p.y < -150.0
			var stone := Color(0.42, 0.38, 0.36)
			for k in range(5):
				_box(root, Vector3(70 - k * 11, 20, 60 - k * 9), Vector3(-120, 9 + k * 19, -230), stone.lightened(0.04 * k))
			_ball(root, 13.0, Vector3(-120, 98, -230), stone.lightened(0.15))
			_box(root, Vector3(46, 0.4, 60), Vector3(-120, -0.6, -165), Color(0.22, 0.38, 0.48))
		"windmill":
			_river(root)
			water = func(p: Vector2) -> bool: return absf(p.y + 150.0) < 27.0
			for i in range(3):
				var at := Vector3(-140.0 + i * 120.0, 0, -200.0 - 30.0 * (i % 2))
				_cylinder(root, 11.0, 40.0, at + Vector3(0, 19, 0), Color(0.86, 0.84, 0.78))
				_cone(root, 9.0, 9.0, at + Vector3(0, 39, 0), Color(0.40, 0.20, 0.14))
				for k in range(4):
					var blade := _box(root, Vector3(3.2, 26, 0.5), at + Vector3(0, 38, 11) + Vector3(sin(k * PI * 0.5 + 0.4), cos(k * PI * 0.5 + 0.4), 0) * 14.0, Color(0.95, 0.94, 0.90))
					blade.rotation.z = -(k * PI * 0.5 + 0.4)
			_ship(root, Vector3(60, 0, -150), rng)
		"beach":
			_box(root, Vector3(2400, 0.3, 400), Vector3(0, -0.7, -330), Color(0.16, 0.42, 0.56))
			_box(root, Vector3(2400, 0.34, 34), Vector3(0, -0.72, -120), Color(0.92, 0.84, 0.62))
			water = func(p: Vector2) -> bool: return p.y < -100.0
			for i in range(9):
				var at := Vector3(-260.0 + i * 62.0, 0, -165.0 - rng.randf() * 130.0)
				_box(root, Vector3(12, 2.4, 4), at + Vector3(0, 0.6, 0), Color(0.95, 0.95, 0.95))
				_cone(root, 6.0, 24.0, at + Vector3(0, 2, 0), Color(0.98, 0.98, 1.0) if i % 3 != 0 else Color(0.90, 0.30, 0.25)).scale.z = 0.08
			for i in range(36):
				_box(root, Vector3(2.6, 3.2, 2.4), Vector3(-160.0 + i * 9.0, 0.6, -112.0 - (i % 3) * 5.0), Color(0.95, 0.95, 0.90) if i % 2 == 0 else Color(0.25, 0.45, 0.75))
		"castle_hill":
			water = func(p: Vector2) -> bool: return Vector2(p.x + 120.0, p.y + 235.0).length() < 88.0
			_cone(root, 95.0, 62.0, Vector3(-120, -2, -235), Color(0.24, 0.36, 0.20))
			var stone := Color(0.72, 0.52, 0.40)
			_box(root, Vector3(66, 26, 26), Vector3(-120, 48, -235), stone)
			_gable_roof(root, Vector3(68, 14, 28), Vector3(-120, 68, -235), Color(0.52, 0.22, 0.16))
			for x: float in [-156.0, -86.0]:
				_cylinder(root, 9.0, 56.0, Vector3(x, 56, -232), stone.lightened(0.05))
				_cone(root, 10.0, 20.0, Vector3(x, 84, -232), Color(0.52, 0.22, 0.16))
		"cascade":
			water = func(p: Vector2) -> bool: return Vector2(p.x, p.y + 300.0).length() < 140.0
			_cone(root, 190.0, 90.0, Vector3(0, -2, -330), Color(0.18, 0.34, 0.16))
			for k in range(9):
				_box(root, Vector3(13, 1.4, 13), Vector3(0, 4 + k * 8.6, -168 - k * 16.5), Color(0.62, 0.78, 0.88))
			_box(root, Vector3(46, 22, 40), Vector3(0, 88, -326), Color(0.62, 0.58, 0.50))
			_cone(root, 12.0, 34.0, Vector3(0, 99, -326), Color(0.66, 0.62, 0.54))
		"vineyard":
			_river(root)
			water = func(p: Vector2) -> bool: return p.y < -120.0
			for k in range(9):
				_box(root, Vector3(900, 9, 26), Vector3(0, 3 + k * 8.0, -200 - k * 24), Color(0.36, 0.46, 0.18) if k % 2 == 0 else Color(0.50, 0.42, 0.26))
			_box(root, Vector3(12, 18, 10), Vector3(60, 84, -400), Color(0.90, 0.86, 0.74))
		"colliery":
			_winding_tower(root, Vector3(-140, 0, -170))
			for i in range(3):
				_cylinder(root, 5.0, 80.0, Vector3(120.0 + i * 24.0, 39, -190), Color(0.55, 0.36, 0.30))
	# Houses or towers, one draw call each
	var tall: bool = look.place in ["skyline", "tower_city"]
	var houses: Array = []
	var roofs: Array = []
	var trees: Array = []
	var trunks: Array = []
	var wood: bool = look.place in ["forest", "mountains"]
	for i in range(900):
		var p := Vector2(rng.randf_range(-430, 430), rng.randf_range(-430, 330))
		var blocked: bool = (absf(p.x) < 100.0 and absf(p.y) < 90.0) or absf(absf(p.x) - 105.0) < 13.0 or absf(absf(p.y) - 96.0) < 13.0 or water.call(p)
		if blocked:
			continue
		if i % 3 == 0 and not (wood and i % 4 != 0):
			var size := Vector3(rng.randf_range(9, 17), rng.randf_range(6, 11), rng.randf_range(8, 14))
			if tall and p.y < -100.0 and rng.randf() < 0.75:
				size.y = rng.randf_range(35, 120) if look.place == "skyline" else rng.randf_range(16, 38)
			var shade := Color.from_hsv(rng.randf_range(0.04, 0.12), rng.randf_range(0.05, 0.25), rng.randf_range(0.60, 0.90))
			if size.y > 15.0:
				shade = Color.from_hsv(0.58, 0.18, rng.randf_range(0.40, 0.72))
			if night:
				shade = shade.darkened(0.45).lerp(Color(1.0, 0.82, 0.45), 0.25)
			houses.append([Transform3D(Basis.from_scale(size), Vector3(p.x, size.y * 0.5 - 1.0, p.y)), shade])
			if size.y < 15.0:
				roofs.append([Transform3D(Basis.from_scale(Vector3(size.x * 1.08, 4.0, size.z * 1.08)), Vector3(p.x, size.y + 1.0, p.y)), Color(0.55, 0.24, 0.18).darkened(rng.randf() * 0.3)])
		else:
			var height := rng.randf_range(7, 13)
			var leaf := Color(0.14, 0.36, 0.14).lerp(Color(0.30, 0.50, 0.18), rng.randf())
			if night:
				leaf = leaf.darkened(0.5)
			trees.append([Transform3D(Basis.from_scale(Vector3(height * 0.55, height, height * 0.55)), Vector3(p.x, height * 0.5 + 0.8, p.y)), leaf])
			trunks.append([Transform3D(Basis.from_scale(Vector3(0.9, 3.0, 0.9)), Vector3(p.x, 0.4, p.y)), Color(0.35, 0.25, 0.16)])
	# Parking: rows of cars in front of the ground
	var cars: Array = []
	for row in range(4):
		for n in range(44):
			if rng.randf() < 0.18:
				continue
			var paint_color := Color.from_hsv(rng.randf(), rng.randf_range(0.0, 0.8), rng.randf_range(0.25, 0.95))
			cars.append([Transform3D(Basis.from_scale(Vector3(1.9, 1.4, 4.2)), Vector3(-86.0 + n * 4.0, -0.1, 62.0 + row * 7.2 if row < 3 else 62.0 + 21.6)), paint_color])
	var cube := BoxMesh.new()
	_crowd_of(root, cube, houses)
	_crowd_of(root, cube, trunks)
	_crowd_of(root, cube, cars)
	var gable := PrismMesh.new()
	_crowd_of(root, gable, roofs)
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 0.5
	crown.height = 1.0
	crown.radial_segments = 6
	crown.rings = 1
	_crowd_of(root, crown, trees)
	return root


static func _crowd_of(root: Node3D, mesh: PrimitiveMesh, items: Array) -> void:
	if items.is_empty():
		return
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	mesh = mesh.duplicate()
	mesh.material = material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = items.size()
	for i in range(items.size()):
		many.set_instance_transform(i, items[i][0])
		many.set_instance_color(i, items[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	return material


static func _add(root: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	mesh.material = _material(color)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return node


static func _box(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(root, mesh, at, color)


static func _cylinder(root: Node3D, radius: float, height: float, at: Vector3, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.75
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	_add(root, mesh, at, color)


static func _river(root: Node3D) -> void:
	_box(root, Vector3(2400, 0.3, 46), Vector3(0, -0.7, -150), Color(0.20, 0.40, 0.52))
	_box(root, Vector3(12, 1.2, 60), Vector3(70, 1.0, -150), Color(0.70, 0.66, 0.60))


static func _ball(root: Node3D, radius: float, at: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 18
	mesh.rings = 9
	_add(root, mesh, at, color)


static func _gable_roof(root: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := PrismMesh.new()
	mesh.size = Vector3(size.z, size.y, size.x)
	_add(root, mesh, at, color).rotation.y = PI * 0.5


# "at" is the middle of the foot
static func _cone(root: Node3D, radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 1
	return _add(root, mesh, at + Vector3(0, height * 0.5, 0), color)


static func _crane(root: Node3D, at: Vector3, color: Color) -> void:
	for x: float in [-7.0, 7.0]:
		for z: float in [-5.0, 5.0]:
			_box(root, Vector3(1.4, 34, 1.4), at + Vector3(x, 16, z), color)
	_box(root, Vector3(16, 2.4, 12), at + Vector3(0, 33, 0), color)
	_box(root, Vector3(3, 2.6, 78), at + Vector3(0, 37, -22), color)
	_box(root, Vector3(1.4, 18, 1.4), at + Vector3(0, 45, 0), color)


static func _ship(root: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	_box(root, Vector3(92, 7, 15), at + Vector3(0, 2, 0), Color(0.18, 0.22, 0.32))
	_box(root, Vector3(9, 16, 13), at + Vector3(-38, 13, 0), Color(0.93, 0.93, 0.92))
	for i in range(6):
		for level in range(2 + rng.randi() % 2):
			_box(root, Vector3(10.5, 4, 13), at + Vector3(-24.0 + i * 11.5, 7.6 + level * 4.2, 0), Color.from_hsv(rng.randf(), 0.65, 0.75))


static func _winding_tower(root: Node3D, at: Vector3) -> void:
	var steel := Color(0.50, 0.20, 0.16)
	for x: float in [-9.0, 9.0]:
		for z: float in [-7.0, 7.0]:
			_box(root, Vector3(1.8, 62, 1.8), at + Vector3(x, 30, z), steel)
	for y: float in [15.0, 30.0, 45.0, 61.0]:
		_box(root, Vector3(20, 1.6, 16), at + Vector3(0, y, 0), steel)
	for x: float in [-4.5, 4.5]:
		var wheel := TorusMesh.new()
		wheel.inner_radius = 5.0
		wheel.outer_radius = 6.4
		wheel.rings = 20
		wheel.ring_segments = 6
		_add(root, wheel, at + Vector3(x, 68, 0), Color(0.75, 0.62, 0.20)).rotation.z = PI / 2.0
	for z: float in [10.0, 22.0]:
		var strut := _box(root, Vector3(1.8, 66, 1.8), at + Vector3(0, 28, z), steel)
		strut.rotation.x = -0.35
