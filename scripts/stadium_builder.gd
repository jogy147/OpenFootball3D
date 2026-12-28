extends RefCounted
class_name StadiumBuilder
## Builds a different stadium for every club out of simple parts: stands, roofs, facades, landmarks.
## The designs take up the character of each city, they are not copies of real buildings.
## Everything ends up in very few meshes, so it is quick to draw even on small graphics chips.

const Art = preload("res://scripts/football_art.gd")
const HX := 35.2                  # Front of the stands, half length
const HZ := 25.2                  # and half width
const TUNNEL := 2.6               # Half width of the gap in the north stand

# ring: "rect" four separate stands, "round" closed with rounded corners, "oval", "octagon"
# tiers: [front, back (metres behind the front line), height at the front, height at the back]
const DESIGNS := {
	"berlin_blau": {"ring": "oval", "tiers": [[0, 12, 1.2, 8.0], [13.5, 25, 11.0, 19.0]], "seat": Color(0.34, 0.42, 0.56), "wall": Color(0.80, 0.76, 0.67), "track": Color(0.16, 0.36, 0.68),
		"facade": "columns", "top": 21.0, "roof": [12, 28, 24.0, 21.5], "roof_color": Color(0.86, 0.89, 0.93), "glass_edge": 5.0, "gate": true},
	"muenchen_rot": {"ring": "round", "radius": 20.0, "tiers": [[0, 9, 1.0, 5.6], [10, 18, 7.4, 13.2], [19, 27, 15.6, 23.0]], "seat": Color(0.55, 0.57, 0.60), "wall": Color(0.62, 0.64, 0.67),
		"facade": "cushions", "top": 27.0, "roof": [5, 31, 28.0, 27.0], "roof_color": Color(0.93, 0.94, 0.97), "cushion_roof": true},
	"hamburg_nord": {"ring": "round", "radius": 16.0, "tiers": [[0, 10, 1.2, 6.4], [11, 24, 9.0, 19.5]], "seat": Color(0.16, 0.34, 0.52), "wall": Color(0.70, 0.73, 0.76),
		"facade": "stairs", "top": 19.5, "roof": [3, 27, 24.0, 27.5], "roof_color": Color(0.96, 0.96, 0.94), "membrane": 2.2, "masts": 40.0},
	"dortmund_gold": {"ring": "rect", "tiers": [[0, 11, 1.2, 8.0], [12, 23, 11.0, 20.0]], "west": [[0, 26, 1.2, 24.0]], "seat": Color(0.30, 0.30, 0.32), "wall": Color(0.46, 0.47, 0.50), "west_seat": Color(0.95, 0.80, 0.10),
		"facade": "glass", "top": 22.0, "roof": [1, 27, 26.0, 28.0], "roof_color": Color(0.32, 0.33, 0.36), "pylons": Color(0.98, 0.84, 0.08)},
	"rhein_gruen": {"ring": "round", "radius": 24.0, "tiers": [[0, 15, 1.2, 10.5]], "seat": Color(0.20, 0.44, 0.26), "wall": Color(0.72, 0.68, 0.58),
		"facade": "wood", "top": 13.0, "roof": [2, 21, 17.0, 14.5], "roof_color": Color(0.36, 0.58, 0.30), "glass_edge": 6.0},
	"frankfurt_adler": {"ring": "round", "radius": 6.0, "tiers": [[0, 11, 1.2, 7.4], [12, 23, 11.0, 20.0]], "seat": Color(0.24, 0.24, 0.27), "wall": Color(0.55, 0.57, 0.60),
		"facade": "glass", "top": 24.0, "roof": [8, 27, 25.0, 26.0], "roof_color": Color(0.22, 0.23, 0.26), "spokes": true, "light_bands": Color(0.95, 0.20, 0.22)},
	"stuttgart_neckar": {"ring": "oval", "tiers": [[0, 11, 1.2, 7.0], [12, 21, 9.2, 15.5]], "seat": Color(0.80, 0.22, 0.24), "wall": Color(0.88, 0.88, 0.86),
		"facade": "arches", "top": 16.0, "roof": [2, 25, 20.5, 19.0], "roof_color": Color(0.97, 0.97, 0.95), "membrane": 3.4, "ring_beam": Color(0.86, 0.87, 0.90)},
	"leipzig_linden": {"ring": "round", "radius": 18.0, "tiers": [[0, 12, 1.2, 7.4], [13, 22, 9.6, 16.0]], "seat": Color(0.44, 0.36, 0.52), "wall": Color(0.74, 0.74, 0.76), "wave": 0.38,
		"facade": "embankment", "top": 15.0, "roof": [4, 25, 21.0, 19.0], "roof_color": Color(0.80, 0.84, 0.90), "glass_edge": 7.0},
	"koeln_dom": {"ring": "rect", "tiers": [[0, 10, 1.2, 6.6], [11, 22, 9.5, 18.0]], "seat": Color(0.62, 0.20, 0.16), "wall": Color(0.62, 0.63, 0.65),
		"facade": "glass", "top": 19.0, "roof": [1, 24, 22.0, 21.0], "roof_color": Color(0.56, 0.58, 0.62), "light_towers": true},
	"bremen_weser": {"ring": "octagon", "radius": 13.0, "tiers": [[0, 9, 1.2, 5.6], [10, 20, 8.0, 15.0]], "seat": Color(0.14, 0.42, 0.34), "wall": Color(0.52, 0.30, 0.24),
		"facade": "brick", "top": 17.0, "roof": [4, 23, 18.5, 18.0], "roof_color": Color(0.12, 0.18, 0.32), "solar": true, "floodlights": 46.0},
	"freiburg_wald": {"ring": "rect", "tiers": [[0, 14, 1.2, 10.0]], "seat": Color(0.40, 0.24, 0.16), "wall": Color(0.46, 0.32, 0.20),
		"facade": "wood", "top": 10.0, "gable": true, "roof_color": Color(0.36, 0.17, 0.12), "firs": true},
	"dresden_elbe": {"ring": "round", "radius": 9.0, "tiers": [[0, 20, 1.2, 16.0]], "seat": Color(0.96, 0.78, 0.12), "wall": Color(0.40, 0.40, 0.42),
		"facade": "fins", "fin_color": Color(0.99, 0.80, 0.08), "top": 19.0, "roof": [2, 24, 20.0, 20.0], "roof_color": Color(0.88, 0.89, 0.90), "trusses": Color(0.99, 0.80, 0.08)},
	"rostock_kueste": {"ring": "rect", "tiers": [[0, 9, 1.2, 6.0], [10, 18, 8.0, 14.0]], "seat": Color(0.24, 0.42, 0.62), "wall": Color(0.84, 0.88, 0.92),
		"facade": "bands", "top": 15.0, "roof": [2, 21, 19.0, 16.0], "roof_color": Color(0.32, 0.58, 0.82), "sails": true, "lighthouse": true},
	"nuernberg_burg": {"ring": "octagon", "radius": 17.0, "tiers": [[0, 17, 1.2, 12.0]], "seat": Color(0.46, 0.16, 0.18), "wall": Color(0.74, 0.56, 0.42),
		"facade": "castle", "top": 15.0, "moat": true},
	"kassel_loewen": {"ring": "oval", "tiers": [[0, 9, 0.8, 5.0], [10, 18, 6.6, 11.4]], "seat": Color(0.70, 0.62, 0.50), "wall": Color(0.82, 0.72, 0.56),
		"facade": "arcade", "top": 14.5, "lions": true, "floodlights": 34.0},
	"harz_brocken": {"ring": "rect", "tiers": [[0, 13, 1.2, 9.4]], "seat": Color(0.34, 0.38, 0.44), "wall": Color(0.42, 0.42, 0.42),
		"facade": "wood", "top": 9.4, "gable": true, "roof_color": Color(0.24, 0.27, 0.32), "skip": ["east"], "rocks": true, "floodlights": 28.0},
	"finale": {"ring": "round", "radius": 22.0, "tiers": [[0, 10, 1.2, 6.4], [11, 19, 8.6, 14.6], [20, 29, 17.4, 25.4]], "seat": Color(0.50, 0.44, 0.30), "wall": Color(0.66, 0.66, 0.70),
		"facade": "fins", "fin_color": Color(0.95, 0.80, 0.36), "top": 28.0, "roof": [8, 33, 30.0, 28.5], "roof_color": Color(0.90, 0.90, 0.92), "arch": Color(1.0, 0.84, 0.34)},
}

# Vertices per material: solid, glow (unshaded), glass
var _parts := {}
var _target := "main"             # "main" or "top": the south roof hides while the TV camera looks over it
var _design := {}
var _club := Color.BLUE
var _night := false
var _surface := ""                # Photographed surface for what is "solid" at the moment
var quads: Array = []             # Seats for the crowd: front-left, front-right, back-left, back-right


static func has(id: String) -> bool:
	return DESIGNS.has(id) or ClubBook.GROUNDS.has(id)


# Returns the stadium; its child "SouthTop" may be hidden. "quads" receives the seat areas.
static func build(id: String, look: Dictionary, club: Color, lod: String, seat_quads: Array) -> Node3D:
	var builder := StadiumBuilder.new()
	return builder._build(id, look, club, lod, seat_quads)


func _build(id: String, look: Dictionary, club: Color, lod: String, seat_quads: Array) -> Node3D:
	_design = DESIGNS[id] if DESIGNS.has(id) else ClubBook.design(id)
	_club = club
	_night = look.sky.get_luminance() < 0.25
	var root := Node3D.new()
	root.name = "City_" + id
	_ground()
	for line: Dictionary in _lines():
		if line.side in _design.get("skip", []):
			continue
		_stand(line)
		if _design.has("roof"):
			_roof(line)
		if _design.has("gable"):
			_gable(line)
		_facade(line)
	_landmarks()
	seat_quads.assign(quads)
	for target in ["main", "top"]:
		var node := _mesh(target)
		node.name = "Building" if target == "main" else "SouthTop"
		root.add_child(node)
	_furniture(root, lod)
	return root


# ------------------------------------------------------------------ ground plan

# Lines of points along the front of the stands. "points": [position, direction outwards]
func _lines() -> Array:
	var result := []
	if _design.ring == "rect":
		for side: String in ["north", "south", "east", "west"]:
			var points := []
			var long := side in ["north", "south"]
			var half := HX - 1.0 if long else HZ - 1.6
			var steps: Array = _steps(half, 6, side == "north")
			for s: float in steps:
				match side:
					"north": points.append([Vector3(s, 0, -HZ), Vector3(0, 0, -1)])
					"south": points.append([Vector3(-s, 0, HZ), Vector3(0, 0, 1)])
					"east": points.append([Vector3(HX, 0, s), Vector3(1, 0, 0)])
					"west": points.append([Vector3(-HX, 0, -s), Vector3(-1, 0, 0)])
			result.append({"side": side, "points": points, "closed": false})
		return result
	var ring := []
	if _design.ring == "oval":
		# Wide enough that the corners of the pitch fit in
		var a := 47.0
		var b := 34.5
		var gap := asin(TUNNEL / a)
		var angles := [-PI * 0.5 - gap, -PI * 0.5 + gap]
		var count := 47
		for i in range(1, count):
			angles.append(-PI * 0.5 + gap + (TAU - 2.0 * gap) * i / count)
		for angle: float in angles:
			ring.append([Vector3(cos(angle) * a, 0, sin(angle) * b), Vector3(cos(angle) * b, 0, sin(angle) * a).normalized()])
	else:
		var r: float = _design.radius
		var steps_corner: int = 1 if _design.ring == "octagon" else 6
		# A bigger radius pushes the straight sides outwards, so the corner flags stay inside.
		var push := _push()
		var hx := HX + push
		var hz := HZ + push
		for s: float in _steps(hx - r, 5, true):
			ring.append([Vector3(s, 0, -hz), Vector3(0, 0, -1)])
		_corner(ring, Vector3(hx - r, 0, -hz + r), r, -PI * 0.5, steps_corner)
		for s: float in _steps(hz - r, 3, false):
			ring.append([Vector3(hx, 0, s), Vector3(1, 0, 0)])
		_corner(ring, Vector3(hx - r, 0, hz - r), r, 0.0, steps_corner)
		for s: float in _steps(hx - r, 5, false):
			ring.append([Vector3(-s, 0, hz), Vector3(0, 0, 1)])
		_corner(ring, Vector3(-hx + r, 0, hz - r), r, PI * 0.5, steps_corner)
		for s: float in _steps(hz - r, 3, false):
			ring.append([Vector3(-hx, 0, -s), Vector3(-1, 0, 0)])
		_corner(ring, Vector3(-hx + r, 0, -hz + r), r, PI, steps_corner)
	ring.append(ring[0])
	return [{"side": "all", "points": ring, "closed": true}]


# How far the straight sides move out so that the cut corners stay clear of the boards
func _push() -> float:
	var radius: float = _design.get("radius", 0.0)
	return maxf(0.0, (radius - 1.2) * 0.5 if _design.ring == "octagon" else radius * 0.293)


func _steps(half: float, each_side: int, tunnel: bool) -> Array:
	var result := []
	if tunnel:
		for i in range(each_side):
			result.append(lerpf(-half, -TUNNEL, float(i) / each_side))
		result.append(-TUNNEL)
		for i in range(each_side + 1):
			result.append(lerpf(TUNNEL, half, float(i) / each_side))
	else:
		for i in range(each_side * 2 + 1):
			result.append(lerpf(-half, half, float(i) / (each_side * 2)))
	return result


func _corner(ring: Array, middle: Vector3, radius: float, from: float, steps: int) -> void:
	for i in range(1, steps):
		var angle := from + PI * 0.5 * i / steps
		var out := Vector3(cos(angle), 0, sin(angle))
		ring.append([middle + out * radius, out])


func _at(point: Array, out: float, height: float) -> Vector3:
	return point[0] + point[1] * out + Vector3(0, height, 0)


# Higher long sides, lower ends
func _swing(point: Array) -> float:
	return 1.0 + float(_design.get("wave", 0.0)) * (absf(point[1].z) - 0.45)


func _tiers(side: String) -> Array:
	return _design.get(side, _design.tiers)


func _depth(side: String) -> float:
	return float(_tiers(side)[-1][1])


func _is_south(a: Array, b: Array) -> bool:
	return a[0].z + b[0].z > 0.0 and (a[1].z + b[1].z) > 0.5


func _is_gate(a: Array, b: Array) -> bool:
	return _design.has("gate") and a[1].x + b[1].x < -1.93


# ------------------------------------------------------------------ parts

# What the walls of this ground are made of
func _wall_surface() -> String:
	return {"brick": "ziegel", "castle": "burgmauer", "arches": "sandstein", "arcade": "sandstein", "columns": "sandstein", "wood": "holz"}.get(_design.facade, "beton")


func _stand(line: Dictionary) -> void:
	_surface = "beton_boden"
	var points: Array = line.points
	var tiers := _tiers(line.side)
	var seat: Color = _design.get(line.side + "_seat", _design.seat)
	var wall: Color = _design.wall
	for i in range(points.size() - 1):
		var a: Array = points[i]
		var b: Array = points[i + 1]
		var tunnel: bool = absf(a[0].x + b[0].x) < 0.2 and a[0].z < 0.0
		for n in range(tiers.size()):
			var tier: Array = tiers[n]
			var front: float = tier[0]
			var y0: float = tier[2]
			var y1: float = tier[3]
			var swing_a := _swing(a) if n == tiers.size() - 1 else 1.0
			var swing_b := _swing(b) if n == tiers.size() - 1 else 1.0
			if n == 0 and tunnel:
				y0 = lerpf(y0, y1, 4.4 / (float(tier[1]) - front))
				front += 4.4
				_quad(_at(a, front, 0), _at(b, front, 0), _at(b, front, y0), _at(a, front, y0), Color(0.10, 0.11, 0.13))
			if _is_gate(a, b) and n > 0:
				continue
			var fl := _at(a, front, y0)
			var fr := _at(b, front, y0)
			var bl := _at(a, front + (float(tier[1]) - front) * swing_a, y0 + (y1 - y0) * swing_a)
			var br := _at(b, front + (float(tier[1]) - front) * swing_b, y0 + (y1 - y0) * swing_b)
			quads.append([fl, fr, bl, br])
			# Steps in two shades
			var rows := 4
			for k in range(rows):
				_quad(fl.lerp(bl, float(k) / rows), fr.lerp(br, float(k) / rows), fr.lerp(br, float(k + 1) / rows), fl.lerp(bl, float(k + 1) / rows), seat.darkened(0.12 * (k % 2)))
			# Wall below the first row, with a bright edge
			var low := 0.0 if n == 0 else float(tiers[n - 1][3]) + 0.3
			if not tunnel or n > 0:
				_quad(_at(a, front, low), _at(b, front, low), fr, fl, wall if n > 0 else wall.darkened(0.25))
			if n > 0:
				_quad(_at(a, front - 0.05, y0 - 0.9), _at(b, front - 0.05, y0 - 0.9), _at(b, front - 0.05, y0), _at(a, front - 0.05, y0), _club, "glow" if _night else "solid")
				_quad(_at(a, float(tiers[n - 1][1]), low), _at(b, float(tiers[n - 1][1]), low), _at(b, front, low), _at(a, front, low), wall)
	# Closed ends of separate stands
	if not line.closed:
		for end: Array in [points[0], points[-1]]:
			for tier: Array in tiers:
				var f := _at(end, tier[0], tier[2])
				var g := _at(end, tier[1], tier[3])
				_quad(_at(end, tier[0], 0), _at(end, tier[1], 0), g, f, wall)


func _roof(line: Dictionary) -> void:
	_surface = "" if _design.has("membrane") or _design.has("cushion_roof") or _design.has("solar") else "blech"
	var points: Array = line.points
	var roof: Array = _design.roof
	var color: Color = _design.roof_color
	var depth := _depth(line.side) + 1.0
	var outer := maxf(float(roof[1]), depth)
	var peak: float = _design.get("membrane", 0.0)
	var under := color.darkened(0.35)
	for i in range(points.size() - 1):
		var a: Array = points[i]
		var b: Array = points[i + 1]
		_target = "top" if _is_south(a, b) else "main"
		if _is_gate(a, b):
			continue
		var ga := _swing(a)
		var gb := _swing(b)
		var ia := _at(a, roof[0], roof[2] * ga)
		var ib := _at(b, roof[0], roof[2] * gb)
		var oa := _at(a, outer * lerpf(1.0, ga, 0.5), roof[3] * ga)
		var ob := _at(b, outer * lerpf(1.0, gb, 0.5), roof[3] * gb)
		var glass_edge: float = _design.get("glass_edge", 0.0)
		if glass_edge > 0.0:
			var t := glass_edge / (outer - float(roof[0]))
			var ma := ia.lerp(oa, t)
			var mb := ib.lerp(ob, t)
			_quad(ia, ib, mb, ma, Color(0.80, 0.90, 0.98, 0.35), "glass")
			_beam(ia, ib, 0.35, color)
			ia = ma
			ib = mb
		if peak > 0.0:
			# Tent roof: a ridge between two valleys in every bay
			var im := (ia + ib) * 0.5 + Vector3(0, peak, 0)
			var om := (oa + ob) * 0.5 + Vector3(0, peak * 0.7, 0)
			_quad(ia, im, om, oa, color)
			_quad(im, ib, ob, om, color.darkened(0.07))
		elif _design.has("cushion_roof"):
			for k in range(3):
				_cushion(ia.lerp(oa, k / 3.0), ib.lerp(ob, k / 3.0), ib.lerp(ob, (k + 1) / 3.0), ia.lerp(oa, (k + 1) / 3.0), Vector3(0, 0.9, 0), color.darkened(0.06 * ((i + k) % 2)), "solid")
			_quad(ia, ib, ob, oa, under)
		elif _design.has("solar"):
			for k in range(4):
				_quad(ia.lerp(oa, k / 4.0), ib.lerp(ob, k / 4.0), ib.lerp(ob, (k + 0.9) / 4.0), ia.lerp(oa, (k + 0.9) / 4.0), color.lightened(0.10 * (k % 2)))
			_quad(ia - Vector3(0, 0.3, 0), ib - Vector3(0, 0.3, 0), ob - Vector3(0, 0.3, 0), oa - Vector3(0, 0.3, 0), under)
		else:
			_quad(ia, ib, ob, oa, color.darkened(0.05 * (i % 2)))
			_quad(ia - Vector3(0, 0.7, 0), ib - Vector3(0, 0.7, 0), ob - Vector3(0, 0.7, 0), oa - Vector3(0, 0.7, 0), under)
			_quad(ia - Vector3(0, 0.7, 0), ib - Vector3(0, 0.7, 0), ib, ia, _club if _design.has("sails") else color)
		# Lamps along the inner edge
		if not _design.has("floodlights"):
			var lamp := (ia + ib) * 0.5 - Vector3(0, 0.9, 0)
			_box(Vector3(2.2, 0.5, 0.5), lamp, Color(1.0, 0.98, 0.90), "glow", _turn(a[1]))
		if _design.has("spokes"):
			_beam(ia + Vector3(0, 0.3, 0), oa + Vector3(0, 3.6, 0), 0.5, Color(0.72, 0.74, 0.78))
			_beam(oa + Vector3(0, 3.6, 0), _at(a, outer, 0), 0.6, Color(0.72, 0.74, 0.78))
		if _design.has("trusses"):
			_beam(ia + Vector3(0, 0.6, 0), oa + Vector3(0, 4.5, 0), 0.55, _design.trusses)
			_beam(oa + Vector3(0, 4.5, 0), _at(a, outer + 3.0, 0), 0.7, _design.trusses)
		if _design.has("ring_beam"):
			_beam(oa + Vector3(0, 0.6, 0), ob + Vector3(0, 0.6, 0), 1.0, _design.ring_beam)
			_beam(oa, _at(a, outer, 0), 0.5, _design.ring_beam)
		if _design.has("masts") and i % 2 == 0:
			var foot := _at(a, outer + 2.0, 0)
			var tip := _at(a, outer + 4.5, _design.masts)
			_beam(foot, tip, 0.75, Color(0.92, 0.93, 0.95))
			_beam(tip, ia + Vector3(0, 0.4, 0), 0.14, Color(0.50, 0.53, 0.58))
			_beam(tip, ia.lerp(oa, 0.5) + Vector3(0, 0.6, 0), 0.14, Color(0.50, 0.53, 0.58))
			_beam(tip, _at(a, outer + 13.0, 0), 0.16, Color(0.50, 0.53, 0.58))
	# Back edge and gables of straight roofs
	if not line.closed:
		for end: Array in [points[0], points[-1]]:
			_target = "top" if end[1].z > 0.5 else "main"
			_beam(_at(end, roof[0], roof[2] - 0.35), _at(end, outer, float(roof[3]) - 0.35), 0.8, color)
			_beam(_at(end, outer - 0.5, 0), _at(end, outer - 0.5, roof[3]), 0.9, _design.wall)
	_target = "main"


# Timber roof with a ridge, like a barn, open towards the pitch
func _gable(line: Dictionary) -> void:
	_surface = "schiefer"
	var points: Array = line.points
	var back := _depth(line.side) + 1.5
	var top: float = float(_tiers(line.side)[-1][3])
	var color: Color = _design.roof_color
	var wood := Color(0.50, 0.33, 0.19)
	var a: Array = points[0]
	var b: Array = points[-1]
	_target = "top" if a[1].z > 0.5 else "main"
	var eave := top + 4.5
	var ridge := top + 10.0
	var middle := back * 0.55
	for k in range(5):
		var t0 := k / 5.0
		var t1 := (k + 0.92) / 5.0
		for slope in [[-1.0, middle], [back + 1.0, middle]]:
			var ea := _at(a, slope[0], eave)
			var eb := _at(b, slope[0], eave)
			var ra := _at(a, slope[1], ridge)
			var rb := _at(b, slope[1], ridge)
			_quad(ea.lerp(ra, t0), eb.lerp(rb, t0), eb.lerp(rb, t1), ea.lerp(ra, t1), color.lightened(0.07 * (k % 2)))
	_surface = "holz"
	for i in range(0, points.size(), 2):
		var p: Array = points[i]
		if absf(p[0].x) < 3.0 and p[0].z < 0.0:
			continue
		_beam(_at(p, 5.0, 3.0), _at(p, 5.0, eave + 1.6), 0.4, wood)
		_beam(_at(p, back, 0), _at(p, back, eave), 0.6, wood)
		_beam(_at(p, -0.6, eave), _at(p, middle, ridge), 0.35, wood)
		_beam(_at(p, back + 0.6, eave), _at(p, middle, ridge), 0.35, wood)
		_beam(_at(p, -0.6, eave), _at(p, back + 0.6, eave), 0.35, wood)
	for end: Array in [a, b]:
		_tri(_at(end, 0.0, eave + 0.5), _at(end, back, eave + 0.5), _at(end, middle, ridge - 0.4), wood.lightened(0.12))
	_target = "main"


func _facade(line: Dictionary) -> void:
	_surface = _wall_surface()
	var points: Array = line.points
	var style: String = _design.facade
	var wall: Color = _design.wall
	var top: float = _design.top
	var out := _depth(line.side) + 1.5
	if _design.has("roof"):
		out = maxf(out, float(_design.roof[1]) - 1.0)
	for i in range(points.size() - 1):
		var a: Array = points[i]
		var b: Array = points[i + 1]
		if _is_gate(a, b):
			continue
		_target = "top" if _is_south(a, b) and style != "embankment" else "main"
		var ha := top * _swing(a)
		var hb := top * _swing(b)
		var a0 := _at(a, out, 0)
		var b0 := _at(b, out, 0)
		var a1 := _at(a, out, ha)
		var b1 := _at(b, out, hb)
		var length := a0.distance_to(b0)
		match style:
			"columns":
				var inner_a := _at(a, out - 3.0, 0)
				var inner_b := _at(b, out - 3.0, 0)
				_quad(inner_a, inner_b, inner_b + Vector3(0, top, 0), inner_a + Vector3(0, top, 0), wall.darkened(0.38))
				for band: Array in [[0.0, 1.0], [9.4, 1.4], [18.6, 2.4]]:
					_slab(a, b, out - 3.2, out + 0.4, band[0], band[1], wall)
				var count := maxi(2, roundi(length / 3.0))
				for k in range(count):
					var foot := a0.lerp(b0, (k + 0.5) / count)
					_box(Vector3(1.0, 8.4, 1.2), foot + Vector3(0, 5.2, 0), wall, "solid", _turn(a[1]))
					_box(Vector3(0.9, 7.8, 1.0), foot + Vector3(0, 14.7, 0), wall.lightened(0.06), "solid", _turn(a[1]))
			"cushions":
				# Bulging diamond panels, white and in the club's colour, lit from inside at night
				var rows := 5
				var cols := maxi(1, roundi(length / 7.0))
				_quad(a0, b0, b1, a1, wall.darkened(0.3))
				for row in range(rows):
					var bulge := sin(PI * (row + 0.5) / rows) * 2.6
					for col in range(cols + row % 2):
						var u0 := (col - 0.5 * (row % 2)) / cols
						var push: Vector3 = (a[1] + b[1]).normalized()
						var y0 := top * row / rows + 0.8
						var y1 := top * (row + 1) / rows + 0.8
						var left := a0.lerp(b0, clampf(u0, 0.0, 1.0))
						var right := a0.lerp(b0, clampf(u0 + 1.0 / cols, 0.0, 1.0))
						if left.distance_to(right) < 0.5:
							continue
						var tone := Color(0.95, 0.95, 0.97) if (row * 2 + col + i) % 4 != 0 else _club.lerp(Color.WHITE, 0.15)
						_cushion(left + push * bulge + Vector3(0, y0, 0), right + push * bulge + Vector3(0, y0, 0), right + push * bulge + Vector3(0, y1, 0), left + push * bulge + Vector3(0, y1, 0), push * 1.1, tone, "glow" if _night else "solid")
			"stairs":
				_quad(a0, b0, _at(b, out - 5.0, top), _at(a, out - 5.0, top), wall.darkened(0.45))
				for level: float in [5.0, 10.5, 16.0]:
					_slab(a, b, out - 6.0, out + 0.6, level, 0.7, wall.lightened(0.15))
				var from: Vector3 = a0.lerp(b0, 0.1) + a[1] * 1.0 + Vector3(0, 0.0 if i % 2 == 0 else 10.5, 0)
				var to: Vector3 = a0.lerp(b0, 0.9) + b[1] * 1.0 + Vector3(0, 10.5 if i % 2 == 0 else 0.0, 0)
				_beam(from, to, 1.1, _club.lerp(Color.WHITE, 0.2))
				_beam(a0, a1, 0.7, wall)
			"glass":
				_quad(_at(a, out - 0.4, 0), _at(b, out - 0.4, 0), _at(b, out - 0.4, hb), _at(a, out - 0.4, ha), Color(0.20, 0.28, 0.36) if not _night else Color(0.95, 0.85, 0.55), "glow" if _night else "solid")
				var levels := 5
				for k in range(levels + 1):
					_beam(a0 + Vector3(0, ha * k / levels, 0), b0 + Vector3(0, hb * k / levels, 0), 0.5, _design.light_bands if _design.has("light_bands") and k in [2, 4] else wall, "glow" if _design.has("light_bands") and k in [2, 4] else "solid")
				var posts := maxi(1, roundi(length / 4.5))
				for k in range(posts):
					var foot := a0.lerp(b0, float(k) / posts)
					_beam(foot, foot + Vector3(0, lerpf(ha, hb, float(k) / posts), 0), 0.35, wall)
			"wood":
				var count := roundi(top / 1.1)
				for k in range(count):
					var y := k * 1.1
					var tone := Color(0.62, 0.42, 0.25).lerp(Color(0.46, 0.30, 0.18), (k * 7 % 5) / 5.0)
					_quad(a0 + Vector3(0, y, 0), b0 + Vector3(0, y, 0), b0 + Vector3(0, y + 0.85, 0), a0 + Vector3(0, y + 0.85, 0), tone)
				_quad(_at(a, out - 0.5, 0), _at(b, out - 0.5, 0), _at(b, out - 0.5, top), _at(a, out - 0.5, top), Color(0.18, 0.14, 0.11))
			"arches", "arcade", "brick":
				_quad(a0, b0, b1, a1, wall)
				var two: bool = style == "arcade"
				var count := maxi(1, roundi(length / (4.0 if two else 5.0)))
				for k in range(count):
					var u := (k + 0.5) / count
					for level: float in ([0.6, 7.6] if two else [1.0]):
						_arch(a0.lerp(b0, u) + (a[1] + b[1]).normalized() * 0.12 + Vector3(0, level, 0), (b0 - a0).normalized(), 2.6 if two else 3.2, 5.8 if two else top * 0.62, wall.darkened(0.62) if not _night else Color(1.0, 0.80, 0.45))
				_slab(a, b, out - 0.6, out + 0.5, top - 0.9, 0.9, wall.lightened(0.12))
				if two:
					_slab(a, b, out - 0.6, out + 0.5, 6.7, 0.7, wall.lightened(0.12))
				if style == "brick":
					_quad(a0 + a[1] * 0.1 + Vector3(0, top * 0.72, 0), b0 + b[1] * 0.1 + Vector3(0, top * 0.72, 0), b0 + b[1] * 0.1 + Vector3(0, top * 0.86, 0), a0 + a[1] * 0.1 + Vector3(0, top * 0.86, 0), _club)
			"fins":
				_quad(_at(a, out - 1.6, 0), _at(b, out - 1.6, 0), _at(b, out - 1.6, hb), _at(a, out - 1.6, ha), wall.darkened(0.45))
				var count := maxi(2, roundi(length / 1.7))
				for k in range(count):
					var foot := a0.lerp(b0, float(k) / count)
					var lean: Vector3 = a[1] * 1.4 * sin(PI * float(k) / count)
					_box(Vector3(0.28, ha - 2.0, 1.5), foot + lean + Vector3(0, ha * 0.5 + 0.6, 0), _design.fin_color, "glow" if _night else "solid", _turn(a[1]))
			"bands":
				for k in range(5):
					_quad(a0 + Vector3(0, top * k / 5.0, 0), b0 + Vector3(0, top * k / 5.0, 0), b0 + Vector3(0, top * (k + 1) / 5.0, 0), a0 + Vector3(0, top * (k + 1) / 5.0, 0), wall if k % 2 == 0 else Color(0.18, 0.36, 0.62))
			"castle":
				_quad(a0, b0, b1, a1, wall)
				var count := maxi(1, roundi(length / 3.0))
				for k in range(count):
					var foot := a0.lerp(b0, (k + 0.5) / count)
					_box(Vector3(1.7, 1.8, 1.4), foot + Vector3(0, top + 0.9, 0), wall.darkened(0.05), "solid", _turn((a[1] + b[1]).normalized()))
					if k % 2 == 0:
						_box(Vector3(0.6, 2.4, 0.3), foot + a[1] * 0.1 + Vector3(0, top * 0.6, 0), Color(0.12, 0.10, 0.09) if not _night else Color(1.0, 0.75, 0.35), "solid", _turn((a[1] + b[1]).normalized()))
				_slab(a, b, out - 2.4, out + 0.3, top - 0.7, 0.7, wall.lightened(0.08))
			"embankment":
				# The old bowl: a grass wall around the new stadium
				_surface = "wiese"
				_quad(_at(a, out + 20.0, 0), _at(b, out + 20.0, 0), _at(b, out + 6.0, 10.0), _at(a, out + 6.0, 10.0), Color(0.24, 0.42, 0.18).lightened(0.04 * (i % 2)))
				_surface = "pflaster"
				_quad(_at(a, out + 6.0, 10.0), _at(b, out + 6.0, 10.0), _at(b, out + 1.0, 10.0), _at(a, out + 1.0, 10.0), Color(0.60, 0.57, 0.50))
				_surface = "beton"
				_quad(_at(a, out, 0), _at(b, out, 0), _at(b, out, hb + 2.0), _at(a, out, ha + 2.0), wall)
				if i % 5 == 2:
					_beam(_at(a, out + 7.0, 10.3), _at(a, out - 1.0, 12.5), 1.6, Color(0.75, 0.76, 0.80))
	_target = "main"


func _landmarks() -> void:
	_surface = ""
	var out := _depth("north") + 3.0
	# Covered way from the tunnel to the stand where the stand is further back
	var north := -34.5 if _design.ring == "oval" else -HZ - _push()
	if north < -29.0:
		_box(Vector3(4.6, 3.1, -29.0 - north + 2.0), Vector3(0, 1.55, (north - 2.0 - 29.0) * 0.5), _club.darkened(0.25))
	if _design.has("roof"):
		# Video walls under the roof behind both goals
		var front := 47.0 if _design.ring == "oval" else HX + _push()
		for x: float in [-1.0, 1.0]:
			if x < 0.0 and _design.has("gate"):
				continue
			var at := Vector3(x * (front + float(_design.roof[0]) + 1.5), float(_design.roof[2]) * _swing([Vector3.ZERO, Vector3(x, 0, 0)]) - 4.2, 0)
			_box(Vector3(0.6, 5.4, 12.0), at, Color(0.08, 0.09, 0.11))
			_box(Vector3(0.1, 4.6, 11.0), at - Vector3(x * 0.36, 0, 0), _club.lerp(Color(0.04, 0.05, 0.10), 0.35), "glow")
			for k in range(3):
				_box(Vector3(0.1, 0.5, 8.0 - k * 2.0), at - Vector3(x * 0.44, k * 1.3 - 1.3, 0), Color(0.96, 0.97, 1.0), "glow")
	if _design.has("gate"):
		# Open end with two towers and a view into the city
		for z: float in [-10.5, 10.5]:
			_box(Vector3(6, 34, 5), Vector3(-47.0 - out + 4.0, 17, z), _design.wall)
			_box(Vector3(6.6, 1.4, 5.6), Vector3(-47.0 - out + 4.0, 34.4, z), _design.wall.lightened(0.1))
		for k in range(5):
			var ring := 1.9
			for s in range(14):
				var p0 := TAU * s / 14.0
				var p1 := TAU * (s + 1) / 14.0
				var at := Vector3(-47.0 - out + 4.0, 29.0, (k - 2) * 3.4)
				if absf(at.z) < 8.0:
					_beam(at + Vector3(0, sin(p0) * ring, cos(p0) * ring), at + Vector3(0, sin(p1) * ring, cos(p1) * ring), 0.35, _club.lerp(Color.WHITE, 0.25))
		_beam(Vector3(-47.0 - out + 4.0, 29, -10), Vector3(-47.0 - out + 4.0, 29, 10), 0.2, Color(0.4, 0.4, 0.42))
	if _design.has("pylons"):
		var yellow: Color = _design.pylons
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_target = "top" if z > 0.0 else "main"
				for spot: Vector3 in [Vector3(x * 39.0, 0, z * (HZ + out)), Vector3(x * (HX + out + 2.0), 0, z * 27.0)]:
					var tip := spot + Vector3(-x * 1.0, 50, -z * 1.0)
					_beam(spot + Vector3(x * 4, 0, 0), tip, 1.1, yellow)
					_beam(spot - Vector3(x * 4, 0, 0), tip, 1.1, yellow)
					_beam(spot + Vector3(x * 1.6, 30, 0), spot + Vector3(-x * 1.6, 30, 0), 0.8, yellow)
					_beam(tip, Vector3(x * 30.0, 27, z * 27.0), 0.25, yellow)
					_beam(tip, Vector3(x * 14.0, 27, z * 29.0) if absf(spot.x) < 45.0 else Vector3(x * 37.0, 27, z * 10.0), 0.25, yellow)
	if _design.has("light_towers"):
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_target = "top" if z > 0.0 else "main"
				var foot := Vector3(x * (HX + 11.0), 0, z * (HZ + 11.0))
				for level in range(15):
					var y := level * 4.0
					_box(Vector3(5.4, 3.1, 5.4), foot + Vector3(0, y + 1.8, 0), Color(1.0, 0.86, 0.62).darkened(0.03 * (level % 2)), "glow")
					_box(Vector3(6.2, 0.7, 6.2), foot + Vector3(0, y + 3.7, 0), Color(0.45, 0.47, 0.50))
				_beam(foot + Vector3(0, 58, 0), Vector3(x * 10.0, 22.5, z * (HZ + 2.0)), 0.3, Color(0.7, 0.72, 0.75))
				_beam(foot + Vector3(0, 58, 0), Vector3(x * (HX + 2.0), 22.5, z * 6.0), 0.3, Color(0.7, 0.72, 0.75))
	if _design.has("floodlights"):
		var height: float = _design.floodlights
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_target = "top" if z > 0.0 else "main"
				var far := 8.0 if _design.ring == "rect" else 17.0
				var foot := Vector3(x * (HX + far), 0, z * (HZ + far))
				var steel := Color(0.50, 0.34, 0.20) if _design.has("gable") else Color(0.62, 0.65, 0.68)
				for leg: Vector3 in [Vector3(2, 0, 0), Vector3(-1, 0, 1.7), Vector3(-1, 0, -1.7)]:
					_beam(foot + leg, foot + leg * 0.35 + Vector3(0, height, 0), 0.45, steel)
				for level in range(1, 6):
					_box(Vector3(2.6, 0.3, 2.6), foot + Vector3(0, height * level / 6.0, 0), steel)
				var turn := Basis(Vector3.UP, atan2(-foot.x, -foot.z)) * Basis(Vector3.RIGHT, 0.45)
				_box(Vector3(9, 5.5, 0.7), foot + Vector3(0, height + 1.5, 0), Color(0.25, 0.27, 0.30), "solid", turn)
				for col in range(5):
					for row in range(3):
						_box(Vector3(1.3, 1.3, 0.3), foot + Vector3(0, height + 1.5, 0) + turn * Vector3((col - 2) * 1.7, (row - 1) * 1.7, 0.5), Color(1.0, 0.98, 0.88), "glow", turn)
	if _design.has("sails"):
		for x: float in [-26.0, -9.0, 9.0, 26.0]:
			for z: float in [-1.0, 1.0]:
				_target = "top" if z > 0.0 else "main"
				var foot := Vector3(x, 0, z * (HZ + out + 1.0))
				var tip := foot + Vector3(0, 38, z * 5.0)
				_beam(foot, tip, 0.7, Color(0.95, 0.96, 0.98))
				_tri(tip, Vector3(x - 7, 18.5, z * (HZ + 5.0)), Vector3(x + 7, 18.5, z * (HZ + 5.0)), Color(0.97, 0.98, 1.0))
	_target = "main"
	if _design.has("lighthouse"):
		var foot := Vector3(HX + 13.0, 0, -HZ - 13.0)
		for k in range(7):
			_cylinder(foot + Vector3(0, k * 5.5, 0), foot + Vector3(0, (k + 1) * 5.5, 0), 4.6 - k * 0.32, 4.6 - (k + 1) * 0.32, Color(0.84, 0.16, 0.16) if k % 2 == 0 else Color(0.96, 0.96, 0.96))
		_cylinder(foot + Vector3(0, 38.5, 0), foot + Vector3(0, 39.3, 0), 3.8, 3.8, Color(0.2, 0.2, 0.24))
		_cylinder(foot + Vector3(0, 39.3, 0), foot + Vector3(0, 43, 0), 1.9, 1.9, Color(1.0, 0.92, 0.60), "glow")
		_cylinder(foot + Vector3(0, 43, 0), foot + Vector3(0, 46, 0), 2.6, 0.1, Color(0.84, 0.16, 0.16))
	_target = "main"
	if _design.has("moat"):
		var wall: Color = _design.wall
		_surface = "burgmauer"
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_target = "top" if z > 0.0 else "main"
				var foot := Vector3(x * (HX + 13.0), 0, z * (HZ + 13.0))
				_cylinder(foot, foot + Vector3(0, 25, 0), 6.4, 6.0, wall.darkened(0.04))
				_cylinder(foot + Vector3(0, 25, 0), foot + Vector3(0, 27.5, 0), 7.0, 7.0, wall.lightened(0.06))
				_cylinder(foot + Vector3(0, 27.5, 0), foot + Vector3(0, 38, 0), 7.6, 0.1, Color(0.62, 0.24, 0.16))
				_beam(foot + Vector3(0, 38, 0), foot + Vector3(0, 43, 0), 0.25, Color(0.3, 0.3, 0.3))
				_quad(foot + Vector3(0, 43, 0), foot + Vector3(4, 43, 0), foot + Vector3(4, 40.6, 0), foot + Vector3(0, 40.6, 0), _club)
		_target = "main"
		_surface = ""
		# Water around the walls, with a bridge
		for line: Dictionary in _lines():
			for i in range(line.points.size() - 1):
				_quad(_at(line.points[i], out + 2.0, -0.55), _at(line.points[i + 1], out + 2.0, -0.55), _at(line.points[i + 1], out + 12.0, -0.55), _at(line.points[i], out + 12.0, -0.55), Color(0.18, 0.36, 0.44))
		_box(Vector3(12, 1.0, 7), Vector3(HX + out + 9.0, 0.0, 0), Color(0.48, 0.34, 0.22))
		_box(Vector3(12, 1.0, 7), Vector3(-HX - out - 9.0, 0.0, 0), Color(0.48, 0.34, 0.22))
	_target = "main"
	if _design.has("lions"):
		# Two stone lions guard the entrance side
		for z: float in [-9.0, 9.0]:
			var at := Vector3(47.0 + out + 4.0, 0, z)
			var stone := Color(0.90, 0.78, 0.50)
			_box(Vector3(7, 4, 4), at + Vector3(0, 2, 0), _design.wall)
			_box(Vector3(5.4, 2.6, 2.4), at + Vector3(-0.4, 5.6, 0), stone)
			_box(Vector3(2.0, 4.6, 2.6), at + Vector3(1.8, 6.8, 0), stone)
			_box(Vector3(3.0, 3.4, 3.6), at + Vector3(2.2, 9.6, 0), stone.darkened(0.25))
			_box(Vector3(2.0, 2.0, 2.0), at + Vector3(3.8, 9.6, 0), stone)
			_beam(at + Vector3(-3.0, 6.2, 0), at + Vector3(-4.4, 9.6, 0), 0.5, stone)
	_target = "main"
	if _design.has("rocks"):
		# The open end lies under a rock face with a waterfall
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in range(26):
			var z := -40.0 + i * 3.2
			var height := rng.randf_range(11.0, 30.0) * (1.0 - absf(z) / 70.0)
			var foot := Vector3(HX + 8.0 + rng.randf_range(0, 9), 0, z)
			_cylinder(foot + Vector3(0, -1, 0), foot + Vector3(rng.randf_range(0, 3), height, 0), rng.randf_range(4, 7), rng.randf_range(1, 2.6), Color(0.42, 0.43, 0.45).lightened(rng.randf() * 0.16), "solid", 6)
		_quad(Vector3(HX, 0.0, -36), Vector3(HX, 0.0, 36), Vector3(HX + 16, 2.5, 40), Vector3(HX + 16, 2.5, -40), Color(0.22, 0.38, 0.17))
		for i in range(40):
			var at := Vector3(HX + rng.randf_range(1.0, 7.0), 0, rng.randf_range(-24, 24))
			_cylinder(at, at + Vector3(0, rng.randf_range(0.5, 2.0), 0), rng.randf_range(0.5, 1.4), 0.3, Color(0.46, 0.47, 0.48).lightened(rng.randf() * 0.15), "solid", 5)
		_quad(Vector3(HX + 6.8, 0, -3), Vector3(HX + 6.8, 0, 0.5), Vector3(HX + 11, 22, 0), Vector3(HX + 11, 22, -2.4), Color(0.85, 0.93, 1.0))
	_target = "main"
	if _design.has("firs"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		for i in range(70):
			var angle := rng.randf() * TAU
			var foot := Vector3(cos(angle) * rng.randf_range(62, 88), 0, sin(angle) * rng.randf_range(52, 76))
			if foot.z > 50.0:
				continue
			var height := rng.randf_range(13, 24)
			for k in range(3):
				_cylinder(foot + Vector3(0, 1.5 + height * 0.24 * k, 0), foot + Vector3(0, height * (0.5 + 0.25 * k), 0), 4.2 - k * 1.1, 0.1, Color(0.07, 0.24, 0.12).lightened(rng.randf() * 0.08), "solid", 7)
	if _design.has("arch"):
		var gold: Color = _design.arch
		_target = "main"
		for lane: float in [-3.0, 3.0]:
			for s in range(30):
				var p0 := PI * s / 30.0
				var p1 := PI * (s + 1) / 30.0
				var at0 := Vector3(-cos(p0) * 78.0, sin(p0) * 66.0, -34.0 + lane * sin(p0))
				var at1 := Vector3(-cos(p1) * 78.0, sin(p1) * 66.0, -34.0 + lane * sin(p1))
				_beam(at0, at1, 1.6, gold, "glow")
				if lane > 0.0 and s % 2 == 0:
					_beam(at0, at0 + Vector3(0, 0, -2.0 * lane * sin(p0)), 0.6, gold)
				if lane > 0.0 and s > 5 and s < 25 and s % 3 == 0:
					_beam(at0, Vector3(at0.x * 0.8, 30, -34), 0.16, Color(0.8, 0.8, 0.82))
	_target = "main"


func _ground() -> void:
	_surface = "pflaster"
	# Forecourt under the stands, and a running track where there is one
	var paving := Color(0.40, 0.39, 0.37)
	for line: Dictionary in _lines():
		var points: Array = line.points
		for i in range(points.size() - 1):
			var a: Array = points[i]
			var b: Array = points[i + 1]
			if line.closed:
				var ia: Vector3 = Vector3(clampf(a[0].x, -35.0, 35.0), -0.02, clampf(a[0].z, -25.0, 25.0))
				var ib: Vector3 = Vector3(clampf(b[0].x, -35.0, 35.0), -0.02, clampf(b[0].z, -25.0, 25.0))
				_surface = "asphalt" if _design.has("track") else "wiese"
				_quad(ia, ib, b[0] + Vector3(0, -0.02, 0), a[0] + Vector3(0, -0.02, 0), _design.get("track", Color(0.20, 0.42, 0.20)))
				if _design.has("track"):
					for lane in [0.25, 0.5, 0.75]:
						_quad(ia.lerp(a[0], lane) + Vector3(0, 0.03, 0), ib.lerp(b[0], lane) + Vector3(0, 0.03, 0), ib.lerp(b[0], lane + 0.025) + Vector3(0, 0.03, 0), ia.lerp(a[0], lane + 0.025) + Vector3(0, 0.03, 0), Color(0.95, 0.95, 0.95))
			_surface = "pflaster"
			_quad(_at(a, 0, -0.1), _at(b, 0, -0.1), _at(b, 40, -0.1), _at(a, 40, -0.1), paving)
	if _design.ring == "rect":
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_box(Vector3(40, 0.1, 40), Vector3(x * (HX + 19.0), -0.16, z * (HZ + 19.0)), paving)


# Boards, tunnel and benches are the detailed models.
func _furniture(root: Node3D, lod: String) -> void:
	for entry: Array in [["ad_boards_ring", Vector3.ZERO, 0.0], ["player_tunnel", Vector3(0, 0, -25.4), 0.0], ["team_bench", Vector3(-8.5, 0, -24.2), 0.0], ["team_bench", Vector3(8.5, 0, -24.2), 0.0]]:
		var model := Art.instantiate("res://assets/stadium/%s_%s.glb" % [entry[0], lod])
		if model == null:
			continue
		model.position = entry[1]
		model.rotation.y = entry[2]
		root.add_child(model)


# ------------------------------------------------------------------ geometry

func _store(kind: String) -> Dictionary:
	if kind == "solid" and _surface != "":
		kind = _surface
	var key := _target + "/" + kind
	if not _parts.has(key):
		_parts[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "t": PackedFloat32Array(),
			"size": Surface.size(kind) if Surface.has(kind) else 1.0, "turned": kind == "holz"}
	return _parts[key]


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color, kind: String = "solid") -> void:
	var part := _store(kind)
	var normal := (c - a).cross(b - a).normalized()
	# The texture lies flat on every face, upright on walls.
	var along := Vector3.UP.cross(normal).normalized() if absf(normal.y) < 0.97 else Vector3.RIGHT
	var up := normal.cross(along)
	for p: Vector3 in [a, b, c]:
		var at := Vector2(p.dot(along), -p.dot(up)) / float(part.size)
		part.u.append(Vector2(at.y, at.x) if part.turned else at)
		part.t.append_array([along.x, along.y, along.z, 1.0])
		part.v.append(p)
		part.n.append(normal)
		part.c.append(color)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, kind: String = "solid") -> void:
	_tri(a, b, c, color, kind)
	_tri(a, c, d, color, kind)


# Pillow: the middle stands out
func _cushion(a: Vector3, b: Vector3, c: Vector3, d: Vector3, push: Vector3, color: Color, kind: String) -> void:
	var middle := (a + b + c + d) * 0.25 + push
	_tri(a, b, middle, color.darkened(0.10), kind)
	_tri(b, c, middle, color, kind)
	_tri(c, d, middle, color.lightened(0.05), kind)
	_tri(d, a, middle, color.darkened(0.04), kind)


func _turn(out: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(out.x, out.z))


func _box(size: Vector3, at: Vector3, color: Color, kind: String = "solid", turn: Basis = Basis.IDENTITY) -> void:
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for x: float in [-h.x, h.x]:
		for y: float in [-h.y, h.y]:
			for z: float in [-h.z, h.z]:
				corners.append(at + turn * Vector3(x, y, z))
	for face: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		_quad(corners[face[0]], corners[face[1]], corners[face[2]], corners[face[3]], color, kind)


# Square bar between two points
func _beam(from: Vector3, to: Vector3, width: float, color: Color, kind: String = "solid") -> void:
	var way := to - from
	if way.length() < 0.05:
		return
	var forward := way.normalized()
	var side := forward.cross(Vector3.UP if absf(forward.y) < 0.95 else Vector3.RIGHT).normalized() * width * 0.5
	var up := side.cross(forward).normalized() * width * 0.5
	var ring := [side + up, side - up, -side - up, -side + up]
	for i in range(4):
		_quad(from + ring[i], from + ring[(i + 1) % 4], to + ring[(i + 1) % 4], to + ring[i], color, kind)


func _cylinder(from: Vector3, to: Vector3, r0: float, r1: float, color: Color, kind: String = "solid", sides: int = 12) -> void:
	for i in range(sides):
		var u := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		var w := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
		_quad(from + u * r0, from + w * r0, to + w * r1, to + u * r1, color, kind)
		_tri(to + u * r1, to + w * r1, to, color, kind)


# Horizontal ledge along the wall
func _slab(a: Array, b: Array, inner: float, outer: float, y: float, height: float, color: Color) -> void:
	_quad(_at(a, outer, y), _at(b, outer, y), _at(b, outer, y + height), _at(a, outer, y + height), color)
	_quad(_at(a, inner, y + height), _at(b, inner, y + height), _at(b, outer, y + height), _at(a, outer, y + height), color.lightened(0.05))
	_quad(_at(a, inner, y), _at(b, inner, y), _at(b, outer, y), _at(a, outer, y), color.darkened(0.3))


func _arch(foot: Vector3, along: Vector3, width: float, height: float, color: Color) -> void:
	var kind := "glow" if _night else "solid"
	var r := width * 0.5
	var spring := height - r
	_quad(foot - along * r, foot + along * r, foot + along * r + Vector3(0, spring, 0), foot - along * r + Vector3(0, spring, 0), color, kind)
	for i in range(6):
		var p0 := PI * i / 6.0
		var p1 := PI * (i + 1) / 6.0
		_tri(foot + Vector3(0, spring, 0), foot + along * cos(p0) * r + Vector3(0, spring + sin(p0) * r, 0), foot + along * cos(p1) * r + Vector3(0, spring + sin(p1) * r, 0), color, kind)


func _mesh(target: String) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for kind: String in ["solid", "glow", "glass"] + Surface.KINDS.keys():
		var key := target + "/" + kind
		if not _parts.has(key):
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _parts[key].v
		arrays[Mesh.ARRAY_NORMAL] = _parts[key].n
		arrays[Mesh.ARRAY_COLOR] = _parts[key].c
		if Surface.has(kind):
			arrays[Mesh.ARRAY_TEX_UV] = _parts[key].u
			arrays[Mesh.ARRAY_TANGENT] = _parts[key].t
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, Surface.material(kind))
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.albedo_color = Color.WHITE if kind == "glow" else Color(0.80, 0.80, 0.79) # White must not glare
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.9
		if kind == "glow":
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif kind == "glass":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.roughness = 0.2
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
