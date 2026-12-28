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
	return ClubBook.look(team_id) if ClubBook.GROUNDS.has(team_id) else CLUBS.get(team_id, CLUBS["berlin_blau"])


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
	_night = night
	_horizon = Surface.horizon(Surface.sky_for(look, 0))
	_field(root, Vector2(2400, 2400), Vector3(0, -0.9, 0), look.ground.lerp(Color(0.40, 0.42, 0.26), 0.55), "wiese")
	# Forecourt and roads
	var asphalt := Color(0.22, 0.22, 0.23)
	_field(root, Vector2(190, 170), Vector3(0, -0.8, 0), Color(0.31, 0.31, 0.32), "asphalt")
	for x: float in [-105.0, 105.0]:
		_field(root, Vector2(9, 2400), Vector3(x, -0.7, 0), asphalt, "asphalt")
		_box(root, Vector3(0.4, 0.32, 2400), Vector3(x, -0.83, 0), Color(0.85, 0.85, 0.85))
	for z: float in [-96.0, 96.0]:
		_field(root, Vector2(2400, 9), Vector3(0, -0.69, z), asphalt, "asphalt")
		_box(root, Vector3(2400, 0.32, 0.4), Vector3(0, -0.82, z), Color(0.85, 0.85, 0.85))
	var water := func(p: Vector2) -> bool: return false
	match look.place:
		"harbour":
			_water(root, Vector2(2400, 260), Vector3(0, -0.55, -290))
			water = func(p: Vector2) -> bool: return p.y < -145.0
			for i in range(5):
				var x := -170.0 + i * 85.0
				_crane(root, Vector3(x, 0, -152), Color(0.85, 0.30, 0.15) if i % 2 == 0 else Color(0.20, 0.45, 0.75))
			for i in range(3):
				_ship(root, Vector3(-150.0 + i * 140.0, 0, -200.0 - 22.0 * (i % 2)), rng)
		"forest":
			_water(root, Vector2(2400, 46), Vector3(0, -0.55, -150))
			_box(root, Vector3(12, 1.2, 60), Vector3(70, 1.0, -150), Color(0.70, 0.66, 0.60))
			water = func(p: Vector2) -> bool: return absf(p.y + 150.0) < 27.0
		"mountains":
			_mountains(root, rng)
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
			_water(root, Vector2(46, 60), Vector3(-120, -0.4, -165))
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
			_water(root, Vector2(2400, 400), Vector3(0, -0.55, -330))
			_field(root, Vector2(2400, 40), Vector3(0, -0.45, -120), Color(0.86, 0.78, 0.60), "sand")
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
				roofs.append([Transform3D(Basis.from_scale(Vector3(size.x * 1.08, 4.0, size.z * 1.08)), Vector3(p.x, size.y + 1.0, p.y)), [Color(0.62, 0.30, 0.21), Color(0.50, 0.24, 0.18), Color(0.36, 0.35, 0.37), Color(0.55, 0.33, 0.24)][i % 4].darkened(rng.randf() * 0.25 + (0.4 if night else 0.0))])
		else:
			var height := rng.randf_range(7, 13)
			var leaf := Color(0.14, 0.36, 0.14).lerp(Color(0.30, 0.50, 0.18), rng.randf())
			if night:
				leaf = leaf.darkened(0.5)
			trees.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(height * 0.62, height, height * 0.62)), Vector3(p.x, -0.8, p.y)), leaf])
			trunks.append([Transform3D(Basis.from_scale(Vector3(0.9, height * 0.55, 0.9)), Vector3(p.x, -0.8, p.y)), Color(0.30, 0.22, 0.15).darkened(0.5 if night else 0.0)])
	# Parking: rows of cars in front of the ground
	var cars: Array = []
	for row in range(4):
		for n in range(44):
			if rng.randf() < 0.18:
				continue
			# Like on a real car park: mostly white, grey and black, now and then a colour
			var paint_color: Color = [Color(0.92, 0.92, 0.93), Color(0.10, 0.10, 0.11), Color(0.55, 0.57, 0.60), Color(0.33, 0.34, 0.37), Color(0.74, 0.76, 0.78), Color(0.07, 0.10, 0.20),
				Color(0.12, 0.24, 0.52), Color(0.60, 0.07, 0.08), Color(0.10, 0.27, 0.18), Color(0.80, 0.78, 0.70)][mini(rng.randi_range(0, 12), rng.randi_range(0, 9))]
			var spot := Vector3(-86.0 + n * 4.0 + rng.randf_range(-0.2, 0.2), -0.75, 62.0 + row * 7.2 + rng.randf_range(-0.3, 0.3))
			cars.append([Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03) + (PI if rng.randf() < 0.4 else 0.0)).scaled(Vector3.ONE * rng.randf_range(0.94, 1.08)), spot), paint_color])
	var cube := BoxMesh.new()
	var walls := ShaderMaterial.new()
	walls.shader = preload("res://scripts/houses.gdshader")
	walls.set_shader_parameter("putz", load(Surface.FOLDER + "putz.jpg"))
	walls.set_shader_parameter("mittel", Surface.KINDS.putz[0])
	walls.set_shader_parameter("nacht", 1.0 if night else 0.0)
	walls.set_shader_parameter("himmel", _horizon)
	_crowd_of(root, cube, houses, walls)
	_crowd_of(root, _roof_mesh(), roofs, Surface.material("dachziegel"))
	_crowd_of(root, _trunk_mesh(), trunks)
	_crowd_of(root, _car_mesh(), cars, _car_paint())
	var firs: Array = []
	var broad: Array = []
	for i in range(trees.size()):
		(firs if wood and i % 5 != 0 or not wood and i % 7 == 0 else broad).append(trees[i])
	_crowd_of(root, _fir_mesh(), firs)
	_crowd_of(root, _tree_mesh(), broad)
	return root


static func _crowd_of(root: Node3D, mesh: Mesh, items: Array, material: Material = null) -> void:
	if items.is_empty():
		return
	if material == null:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.95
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
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


static var _night := false
static var _horizon := Color(0.6, 0.7, 0.8)


# A flat piece of land with a photographed surface
static func _field(root: Node3D, size: Vector2, at: Vector3, color: Color, kind: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tile := Surface.size(kind)
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var p := Vector3(corner.x * size.x, 0.0, corner.y * size.y)
		tool.set_color(color.darkened(0.45) if _night else color)
		tool.set_normal(Vector3.UP)
		tool.set_tangent(Plane(Vector3.RIGHT, 1.0))
		tool.set_uv(Vector2(p.x, p.z) / tile)
		tool.add_vertex(p)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.position = at
	node.material_override = Surface.material(kind)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


static func _water(root: Node3D, size: Vector2, at: Vector3) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/water.gdshader")
	paint.set_shader_parameter("himmel", _horizon)
	paint.set_shader_parameter("tief", Color(0.02, 0.05, 0.08) if _night else Color(0.14, 0.27, 0.31))
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = at
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


# A range behind the ground: wooded feet, rock, snow on the peaks
static func _mountains(root: Node3D, rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() % 1000
	noise.frequency = 0.0042
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.52
	var wide := 90
	var deep := 34
	var points := []
	for j in deep + 1:
		var line := []
		for i in wide + 1:
			var x := lerpf(-900.0, 900.0, float(i) / wide)
			var z := lerpf(-250.0, -760.0, float(j) / deep)
			var rise := smoothstep(0.0, 0.55, float(j) / deep) * (1.0 - 0.45 * smoothstep(0.7, 1.0, float(j) / deep))
			var ends := 1.0 - 0.55 * pow(absf(x) / 900.0, 2.0)
			var height := (noise.get_noise_2d(x, z) * 0.5 + 0.5) * 235.0 * rise * ends + noise.get_noise_2d(x * 4.0, z * 4.0) * 9.0 * rise
			line.append(Vector3(x, height - 2.0, z))
		points.append(line)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in deep:
		for i in wide:
			var a: Vector3 = points[j][i]
			var b: Vector3 = points[j][i + 1]
			var c: Vector3 = points[j + 1][i + 1]
			var d: Vector3 = points[j + 1][i]
			for face: Array in [[a, b, c], [a, c, d]]:
				var normal: Vector3 = (face[2] - face[0]).cross(face[1] - face[0]).normalized()
				if normal.y < 0.0:
					normal = -normal
				for p: Vector3 in face:
					var steep := 1.0 - normal.y
					var tone := Color(0.20, 0.32, 0.17).lerp(Color(0.42, 0.41, 0.41), smoothstep(45.0, 85.0, p.y + steep * 45.0))
					tone = tone.lerp(Color(0.80, 0.83, 0.88), smoothstep(95.0, 125.0, p.y - steep * 55.0 + noise.get_noise_2d(p.x * 6.0, p.z * 6.0) * 14.0))
					tool.set_color(tone.darkened(0.55) if _night else tone)
					tool.set_normal(normal)
					tool.set_uv(Vector2(p.x, p.z) / 60.0)
					tool.set_tangent(Plane(Vector3.RIGHT, 1.0))
					tool.add_vertex(p)
	tool.index()
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = Surface.material("beton_boden")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


# ---- small models, used hundreds of times

static func _soft(tool: SurfaceTool, points: Array, normal_from: Vector3, color: Color) -> void:
	for p: Vector3 in points:
		tool.set_color(color)
		tool.set_normal((p - normal_from).normalized())
		tool.add_vertex(p)


# Height 1, foot at 0: three uneven clumps of leaves
static func _tree_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for clump: Array in [[Vector3(0.0, 0.66, 0.0), 0.40], [Vector3(0.24, 0.50, 0.12), 0.29], [Vector3(-0.22, 0.52, -0.14), 0.30], [Vector3(0.02, 0.48, -0.26), 0.24], [Vector3(-0.06, 0.45, 0.27), 0.25]]:
		var middle: Vector3 = clump[0]
		var radius: float = clump[1]
		var rows := 5
		var sides := 8
		var grid := []
		for r in rows + 1:
			var line := []
			var up := PI * r / rows
			for k in sides:
				var turn := TAU * (k + 0.5 * (r % 2)) / sides
				var bump := radius * rng.randf_range(0.82, 1.14)
				line.append(middle + Vector3(sin(up) * cos(turn) * bump, cos(up) * bump * 0.72, sin(up) * sin(turn) * bump))
			line.append(line[0])
			grid.append(line)
		for r in rows:
			for k in sides:
				# Light above, dark below
				var shade := lerpf(1.18, 0.55, float(r) / (rows - 1)) * rng.randf_range(0.88, 1.08)
				var tone := Color(shade, shade, shade * 0.95)
				_soft(tool, [grid[r][k], grid[r][k + 1], grid[r + 1][k + 1]], middle, tone)
				_soft(tool, [grid[r][k], grid[r + 1][k + 1], grid[r + 1][k]], middle, tone)
	return tool.commit()


static func _fir_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for level in 6:
		var foot := 0.10 + level * 0.145
		var tip := foot + 0.27
		var radius := 0.36 * (1.0 - level / 6.6)
		var sides := 9
		for k in sides:
			var t0 := TAU * k / sides + level
			var t1 := TAU * (k + 1) / sides + level
			var tm := (t0 + t1) * 0.5
			var far := radius * rng.randf_range(0.9, 1.15)
			var droop := foot - 0.03
			var a := Vector3(cos(t0) * radius * 0.72, foot + 0.035, sin(t0) * radius * 0.72)
			var b := Vector3(cos(t1) * radius * 0.72, foot + 0.035, sin(t1) * radius * 0.72)
			var m := Vector3(cos(tm) * far, droop, sin(tm) * far)
			var top := Vector3(0.0, minf(tip, 1.0), 0.0)
			var shade := lerpf(0.55, 1.05, level / 5.0) * rng.randf_range(0.85, 1.1)
			var inner := Vector3(0.0, foot - 0.05, 0.0)
			_soft(tool, [top, b, m], inner, Color(shade * 0.85, shade, shade * 0.95))
			_soft(tool, [top, m, a], inner, Color(shade * 0.75, shade * 0.9, shade * 0.85))
	return tool.commit()


static func _trunk_mesh() -> CylinderMesh:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.42
	trunk.height = 1.0
	trunk.radial_segments = 6
	trunk.rings = 1
	return trunk


# Gable roof with an overhang, prepared for the roof tiles
static func _roof_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ridge_a := Vector3(0.0, 0.5, -0.5)
	var ridge_b := Vector3(0.0, 0.5, 0.5)
	for side: float in [-1.0, 1.0]:
		var low_a := Vector3(side * 0.54, -0.5, -0.5)
		var low_b := Vector3(side * 0.54, -0.5, 0.5)
		var normal := Vector3(side * 0.42, 0.9, 0.0).normalized()
		var corners := [ridge_a, low_a, low_b, ridge_a, low_b, ridge_b]
		var spots := [Vector2(0, 0), Vector2(0, 1.3), Vector2(2, 1.3), Vector2(0, 0), Vector2(2, 1.3), Vector2(2, 0)]
		for i in 6:
			tool.set_color(Color.WHITE)
			tool.set_normal(normal)
			tool.set_tangent(Plane(Vector3(0, 0, 1), 1.0))
			tool.set_uv(spots[i])
			tool.add_vertex(corners[i])
	for end: float in [-0.46, 0.46]:
		for p: Vector3 in [Vector3(0.0, 0.46, end), Vector3(-0.46, -0.5, end), Vector3(0.46, -0.5, end)]:
			tool.set_color(Color(1.5, 1.9, 2.2))
			tool.set_normal(Vector3(0, 0, signf(end)))
			tool.set_tangent(Plane(Vector3.RIGHT, 1.0))
			tool.set_uv(Vector2(0.5, 0.5) + Vector2(p.x, p.y) * 0.05)
			tool.add_vertex(p)
	return tool.commit()


# A car of 4.3 metres: body, cabin with windows, wheels, lights. White parts take the paint.
static func _car_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color.WHITE
	var glass := Color(0.05, 0.06, 0.08)
	var rubber := Color(0.03, 0.03, 0.03)
	# Outline of the side, from the front to the back: [z, bottom, top]
	var body := [[-2.15, 0.35, 0.62], [-2.05, 0.28, 0.78], [-0.95, 0.24, 0.92], [1.55, 0.24, 0.98], [2.05, 0.28, 0.95], [2.15, 0.38, 0.70]]
	for i in body.size() - 1:
		var f: Array = body[i]
		var g: Array = body[i + 1]
		var wf := 0.90 if i > 0 else 0.80
		var wg := 0.90 if i < body.size() - 2 else 0.82
		_flat(tool, [Vector3(-wf, f[2], f[0]), Vector3(wf, f[2], f[0]), Vector3(wg, g[2], g[0]), Vector3(-wg, g[2], g[0])], white)
		for side: float in [-1.0, 1.0]:
			_flat(tool, [Vector3(side * wf, f[1], f[0]), Vector3(side * wg, g[1], g[0]), Vector3(side * wg, g[2], g[0]), Vector3(side * wf, f[2], f[0])], Color(0.92, 0.92, 0.92))
	_flat(tool, [Vector3(-0.8, 0.35, -2.15), Vector3(0.8, 0.35, -2.15), Vector3(0.8, 0.62, -2.15), Vector3(-0.8, 0.62, -2.15)], Color(0.35, 0.35, 0.35))
	_flat(tool, [Vector3(-0.8, 0.38, 2.15), Vector3(0.8, 0.38, 2.15), Vector3(0.8, 0.70, 2.15), Vector3(-0.8, 0.70, 2.15)], Color(0.6, 0.6, 0.6))
	# Cabin
	var low := [Vector3(-0.84, 0.92, -0.95), Vector3(0.84, 0.92, -0.95), Vector3(0.84, 0.97, 1.75), Vector3(-0.84, 0.97, 1.75)]
	var high := [Vector3(-0.66, 1.44, -0.15), Vector3(0.66, 1.44, -0.15), Vector3(0.64, 1.42, 1.15), Vector3(-0.64, 1.42, 1.15)]
	_flat(tool, high, white)
	for k in 4:
		_flat(tool, [low[k], low[(k + 1) % 4], high[(k + 1) % 4], high[k]], glass)
	# Pillars between the side windows
	for side: float in [-1.0, 1.0]:
		_flat(tool, [Vector3(side * 0.85, 0.93, 0.42), Vector3(side * 0.85, 0.93, 0.54), Vector3(side * 0.665, 1.44, 0.54), Vector3(side * 0.665, 1.44, 0.42)], white)
		for z: float in [-1.35, 1.35]:
			var ring := []
			for n in 10:
				ring.append(Vector3(side * 0.91, 0.33 + sin(TAU * n / 10.0) * 0.33, z + cos(TAU * n / 10.0) * 0.33))
			for n in 10:
				_flat(tool, [ring[n], ring[(n + 1) % 10], Vector3(side * 0.91, 0.33, z), Vector3(side * 0.91, 0.33, z)], rubber)
				_flat(tool, [ring[n].lerp(Vector3(side * 0.93, 0.33, z), 0.42), ring[(n + 1) % 10].lerp(Vector3(side * 0.93, 0.33, z), 0.42), Vector3(side * 0.93, 0.33, z), Vector3(side * 0.93, 0.33, z)], Color(0.45, 0.45, 0.47))
		_flat(tool, [Vector3(side * 0.78, 0.60, -2.16), Vector3(side * 0.48, 0.60, -2.17), Vector3(side * 0.48, 0.74, -2.10), Vector3(side * 0.80, 0.74, -2.08)], Color(1.6, 1.6, 1.5))
		_flat(tool, [Vector3(side * 0.80, 0.66, 2.16), Vector3(side * 0.52, 0.66, 2.17), Vector3(side * 0.52, 0.82, 2.13), Vector3(side * 0.82, 0.82, 2.11)], Color(0.9, 0.05, 0.05))
	return tool.commit()


static func _flat(tool: SurfaceTool, c: Array, color: Color) -> void:
	var normal: Vector3 = (c[2] - c[0]).cross(c[1] - c[0]).normalized()
	var middle: Vector3 = (c[0] + c[1] + c[2] + c[3]) * 0.25
	if normal.dot(middle - Vector3(0.0, 0.7, 0.0)) < 0.0:
		normal = -normal
	for i in [0, 1, 2, 0, 2, 3]:
		tool.set_color(color)
		tool.set_normal(normal)
		tool.add_vertex(c[i])


static func _car_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.28
	paint.metallic_specular = 0.6
	return paint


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
	_water(root, Vector2(2400, 46), Vector3(0, -0.55, -150))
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
