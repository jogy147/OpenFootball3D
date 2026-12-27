extends RefCounted
class_name MatchIntro
## Walk-out before kick-off: card choreo, both teams leave the tunnel, line up in a row.
## Moves the real players while their game logic is paused; finish() can be called any time.

const WALK_SPEED := 1.9
const WALK_START := 2.2
const TUNNEL := Vector3(0.0, 0.0, -25.4)
const ROW_Z := -10.0
const LANE_X := 0.95
const HOLD_SECONDS := 5.0

var elapsed := 0.0
var walkers: Array[Dictionary] = [] # {"player", "path", "length"}
var arrival := 0.0
var camera: Camera3D
var waved := false
var extra := 0.0        # The flight takes longer when the commentator has more to say


func begin(home: Array[Player], away: Array[Player], p_camera: Camera3D, speech: float = 0.0) -> void:
	elapsed = 0.0
	waved = false
	arrival = 0.0
	camera = p_camera
	walkers.clear()
	for team in [home, away]:
		var side := -1.0 if team == home else 1.0
		for i in range(team.size()):
			var start := TUNNEL + Vector3(side * LANE_X, 0.0, -1.05 * i)
			# The first out of the tunnel walks to the far end, so nobody has to cross.
			var slot := Vector3(side * (1.3 + 1.05 * (team.size() - 1 - i)), 0.0, ROW_Z)
			var path := [start, Vector3(side * LANE_X, 0.0, -18.5), slot]
			var length: float = path[0].distance_to(path[1]) + path[1].distance_to(path[2])
			walkers.append({"player": team[i], "path": path, "length": length})
			arrival = maxf(arrival, WALK_START + length / WALK_SPEED)
	extra = clampf(speech - duration(), 0.0, 25.0)
	arrival += extra
	_update_players(0.0)
	_update_camera()


func duration() -> float:
	return arrival + HOLD_SECONDS


func tick(delta: float) -> bool:
	elapsed += delta
	_update_players(delta)
	_update_camera()
	return elapsed >= duration()


func _update_players(delta: float) -> void:
	for walker in walkers:
		var p: Player = walker.player
		var path: Array = walker.path
		var walked := clampf((elapsed - WALK_START - extra) * WALK_SPEED, 0.0, walker.length)
		var first: float = path[0].distance_to(path[1])
		var position: Vector3 = path[0].move_toward(path[1], walked) if walked < first else path[1].move_toward(path[2], walked - first)
		var moving := walked > 0.0 and walked < float(walker.length)
		var look: Vector3 = Vector3(0.0, 0.0, 1.0)
		if moving:
			look = (path[1] - path[0]) if walked < first else (path[2] - path[1])
		var angle := atan2(-look.x, -look.z)
		p.global_position = position + Vector3(0.0, 0.02, 0.0)
		p.rotation.y = rotate_toward(p.rotation.y, angle, delta * 5.0) if delta > 0.0 else angle
		p.velocity = Vector3.ZERO
		if p.visual != null:
			p.visual.update_animation(delta, WALK_SPEED if moving else 0.0)
	if not waved and elapsed > arrival + 1.4:
		waved = true
		for walker in walkers:
			if walker.player.visual != null:
				walker.player.visual.trigger_art_action("celebrate_fist_pump")


# One long drone flight: over the town, across the roof, down to the teams.
func _update_camera() -> void:
	if camera == null:
		return
	var slow := (12.0 + extra) / 12.0
	var shots := [ # time, position, point looked at, field of view
		[0.0, Vector3(150, 105, 185), Vector3(0, 0, -20), 50.0],
		[4.5 * slow, Vector3(95, 82, 112), Vector3(0, 0, -5), 50.0],
		[8.5 * slow, Vector3(28, 62, 58), Vector3(0, 0, -6), 50.0],
		[12.0 * slow, Vector3(0, 46, 16), Vector3(0, 0, -13), 46.0],
		[maxf(arrival - 1.0, 13.0 + extra), Vector3(0, 30, 11), Vector3(0, 0, -12), 42.0],
		[maxf(arrival - 1.0, 13.0 + extra) + HOLD_SECONDS + 1.0, Vector3(0, 15, 9), Vector3(0, 1.5, -12), 44.0]]
	var i := 0
	while i < shots.size() - 2 and elapsed >= shots[i + 1][0]:
		i += 1
	var a: Array = shots[i]
	var b: Array = shots[i + 1]
	var before: Array = shots[maxi(i - 1, 0)]
	var after: Array = shots[mini(i + 2, shots.size() - 1)]
	var t := clampf((elapsed - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	camera.fov = lerpf(a[3], b[3], t)
	camera.global_position = (a[1] as Vector3).cubic_interpolate(b[1], before[1], after[1], t)
	camera.look_at((a[2] as Vector3).cubic_interpolate(b[2], before[2], after[2], t))
