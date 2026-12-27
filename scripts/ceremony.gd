extends Node3D
class_name Ceremony
## The winners line up, the captain lifts the trophy, confetti falls. Ends on a key press.

var game: GameManager
var active := false
var _winners: Array = []
var _time := 0.0
var _trophy: Node3D
var _confetti: MultiMeshInstance3D


func setup(p_game: GameManager) -> void:
	game = p_game


func begin(side: String, title: String, golden: bool) -> void:
	active = true
	_time = 0.0
	_winners = game.players_of(side).duplicate()
	game._freeze_goal_world()
	game.ball.hide()
	game.events.referee.hide()
	for p in game.home_players + game.away_players:
		p.visual.set_active_indicator(false)
		p.visible = p in _winners
	var n := _winners.size()
	for i in range(n):
		var angle := lerpf(-1.05, 1.05, float(i) / maxf(n - 1, 1))
		var p: Player = _winners[i]
		p.global_position = Vector3(sin(angle) * 5.2, 0.02, -cos(angle) * 3.6 + 1.2)
		if i == n / 2:
			p.global_position = Vector3(0.0, 0.02, 0.2)
		p.rotation.y = PI # Towards the TV camera
	_build_trophy(Color(0.98, 0.80, 0.25) if golden else Color(0.85, 0.88, 0.94))
	_build_confetti(game.team_of(side))
	game.show_banner(title, game._skip_hint(), Color.TRANSPARENT)
	game.audio.play_cheer(3, true)
	if is_instance_valid(game.pitch.crowd):
		game.pitch.crowd.celebrate(side == game.venue_side, 1.0, 20.0)


func tick(delta: float) -> void:
	_time += delta
	var lift := smoothstep(0.8, 2.0, _time)
	for i in range(_winners.size()):
		var p: Player = _winners[i]
		p.visual.celebrate_pose(fmod(_time + i * 0.23, 1.9) if i != _winners.size() / 2 else 0.9 * lift, 0.78)
	_trophy.global_position = Vector3(0.0, lerpf(1.25, 2.25, lift), 0.75)
	_trophy.rotation.y = _time * 1.2
	var turn := sin(_time * 0.22) * 0.65
	game.camera.fov = 46.0
	game.camera.global_position = Vector3(sin(turn) * 10.5, 3.1 + 1.6 * sin(_time * 0.17), cos(turn) * 10.5)
	game.camera.look_at(Vector3(0.0, 1.55, 0.0))


func end() -> void:
	if not active:
		return
	active = false
	for p in game.home_players + game.away_players:
		p.show()
	if _trophy != null:
		_trophy.queue_free()
		_trophy = null
	if _confetti != null:
		_confetti.queue_free()
		_confetti = null
	game.ball.show()
	game.events.referee.show()
	game._unfreeze_world()
	game.hide_banner()


func _build_trophy(metal: Color) -> void:
	_trophy = Node3D.new()
	add_child(_trophy)
	var material := StandardMaterial3D.new()
	material.albedo_color = metal
	material.metallic = 0.55
	material.roughness = 0.25
	material.emission_enabled = true
	material.emission = metal * 0.25
	for part: Array in [[0.0, 0.16, 0.12, 0.10], [0.13, 0.05, 0.05, 0.16], [0.33, 0.20, 0.07, 0.26]]: # height, top, bottom, length
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[1]
		mesh.bottom_radius = part[2]
		mesh.height = part[3]
		mesh.radial_segments = 20
		mesh.material = material
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position.y = part[0]
		_trophy.add_child(node)
	for x: float in [-0.21, 0.21]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.06
		ring.outer_radius = 0.085
		ring.rings = 14
		ring.ring_segments = 6
		ring.material = material
		var handle := MeshInstance3D.new()
		handle.mesh = ring
		handle.position = Vector3(x, 0.34, 0.0)
		handle.rotation.x = PI * 0.5
		_trophy.add_child(handle)


func _build_confetti(team: TeamData) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.10, 0.14)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/confetti.gdshader")
	quad.material = material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = quad
	many.instance_count = 360
	for i in range(many.instance_count):
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(randf_range(-9, 9), randf_range(0, 11), randf_range(-7, 7))))
		many.set_instance_color(i, [team.primary_color, team.shorts_color, Color(1.0, 0.84, 0.25)][i % 3])
	_confetti = MultiMeshInstance3D.new()
	_confetti.multimesh = many
	_confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_confetti.custom_aabb = AABB(Vector3(-12, -1, -10), Vector3(24, 14, 20))
	add_child(_confetti)
