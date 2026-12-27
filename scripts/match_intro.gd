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


func begin(home: Array[Player], away: Array[Player], p_camera: Camera3D) -> void:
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
		var walked := clampf((elapsed - WALK_START) * WALK_SPEED, 0.0, walker.length)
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


func _update_camera() -> void:
	if camera == null:
		return
	var hold := elapsed - arrival
	if elapsed < 5.0:
		# 1. The choreo unfolds on the main stand.
		var t := smoothstep(0.0, 5.0, elapsed)
		camera.fov = 52.0
		camera.global_position = Vector3(lerpf(-7.0, 0.0, t), lerpf(9.0, 7.0, t), lerpf(8.0, 1.0, t))
		camera.look_at(Vector3(0.0, 5.0, -31.0))
	elif elapsed < 10.5:
		# 2. Next to the tunnel while the teams come out.
		var t := (elapsed - 5.0) / 5.5
		camera.fov = 48.0
		camera.global_position = Vector3(lerpf(7.0, 5.5, t), 1.9, lerpf(-15.0, -9.5, t))
		camera.look_at(Vector3(0.0, 1.5, lerpf(-23.5, -18.0, t)))
	elif hold < -0.8:
		# 3. Along the row, face to face.
		var t := smoothstep(0.0, 1.0, (elapsed - 10.5) / maxf(arrival - 0.8 - 10.5, 0.1))
		var x := lerpf(-10.5, 9.0, t)
		camera.fov = 42.0
		camera.global_position = Vector3(x, 1.75, ROW_Z + 6.2)
		camera.look_at(Vector3(x - 1.2, 1.25, ROW_Z))
	else:
		# 4. Both teams in front of the choreo.
		var t := smoothstep(0.0, HOLD_SECONDS, hold + 0.8)
		camera.fov = 50.0
		camera.global_position = Vector3(0.0, lerpf(3.2, 5.0, t), lerpf(4.0, 8.0, t))
		camera.look_at(Vector3(0.0, 3.4, -20.0))
