extends Node
class_name Training
## Training ground: one exercise at a time, endless repetitions, with a hit counter.

const MODES := {
	"frei": ["Freies Üben", "Nur du, der Ball und ein Torwart."],
	"schuss": ["Torschuss", "Wechselnde Positionen vor dem Tor."],
	"pass": ["Pässe dosieren", "Triff den Kreis: Taste halten bestimmt die Weite."],
	"freistoss": ["Freistöße", "Über die Mauer oder um sie herum."],
	"elfmeter": ["Elfmeter", "Ecke wählen und verwandeln."],
	"halten": ["Elfmeter halten", "Du bist der Torwart: tanzen, Pfiff abwarten, springen."],
	"zweikampf": ["Ball abnehmen", "Ein Gegner läuft auf dich zu. Hol dir den Ball!"],
	"ecke": ["Ecken", "Zielen, flanken, einköpfen."],
}

var game: GameManager
var active := false
var mode := "frei"
var attempts := 0
var hits := 0
var _time := 0.0         # Since the repetition began
var _played := false     # The ball is on its way
var _flight := 0.0       # Time since the ball left the foot
var _pause := 0.0        # Counts down to the next repetition
var _ring: MeshInstance3D
var tutorial := Tutorial.new()
var _rival: Player       # The opponent who runs at you or takes the penalty
var _rng := RandomNumberGenerator.new()


func setup(p_game: GameManager) -> void:
	game = p_game
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.75
	torus.outer_radius = 2.0
	torus.rings = 32
	torus.ring_segments = 4
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1.0, 0.86, 0.15)
	torus.material = paint
	_ring.mesh = torus
	_ring.scale.y = 0.15
	_ring.hide()
	game.add_child.call_deferred(_ring)


# The teams stand on the pitch already; sends everybody home who is not needed.
func begin(p_mode: String) -> void:
	active = true
	mode = p_mode
	attempts = 0
	hits = 0
	if mode == "einfuehrung":
		tutorial.begin(game, self)
		_keep(tutorial.cast())
	elif mode != "ecke":
		var stay := [game.active_player, game.keeper_of("Away")]
		if mode in ["halten", "zweikampf"]:
			_rival = game.away_players[9]
			stay.append(_rival)
		if mode == "halten":
			stay.append(game.keeper_of("Home"))
		if mode == "freistoss":
			stay.append_array(game.away_players.filter(func(p: Player) -> bool: return p.role == "DEF").slice(0, 3))
		_keep(stay)
		if mode == "pass":
			for p: Player in game.away_players:
				p.leave_pitch()
			game.away_players.clear()
		game.goal_presentation.configure(game.home_players + game.away_players, game.ball)
	game.events.referee.hide()
	next()


func _keep(stay: Array) -> void:
	for p in game.home_players + game.away_players:
		if not p in stay:
			p.leave_pitch()
	game.home_players.assign(game.home_players.filter(func(p: Player) -> bool: return p in stay))
	game.away_players.assign(game.away_players.filter(func(p: Player) -> bool: return p in stay))
	game.goal_presentation.configure(game.home_players + game.away_players, game.ball)


func ring_at(spot: Vector3) -> void:
	_ring.global_position = Vector3(spot.x, 0.05, spot.z)
	_ring.show()


func ring_position() -> Vector3:
	return _ring.global_position


func wait(seconds: float) -> void:
	_pause = seconds


func stop() -> void:
	active = false
	_ring.hide()


func next() -> void:
	_time = 0.0
	_pause = 0.0
	_played = false
	_flight = 0.0
	game.set_active_human_player(game.active_player)
	_ring.hide()
	game.goal_reset_cooldown = 0.0
	for p in game.home_players + game.away_players:
		p.reset_match_state()
		p.velocity = Vector3.ZERO
		p.fatigue = 0.0
		p.current_stamina = 100.0
	var keeper := game.keeper_of("Away")
	if keeper != null:
		keeper.global_position = Vector3(28.6, 0.02, 0.0)
	match mode:
		"einfuehrung":
			tutorial.prepare()
		"freistoss":
			game.events._setup_free_kick("Home", Vector3(30.0 - _rng.randf_range(15.0, 20.0), 0.25, _rng.randf_range(-9.0, 9.0)))
			game.set_piece_timer = 120.0
		"elfmeter":
			game.events._setup_penalty("Home")
			game.set_piece_timer = 120.0
		"halten":
			game.events._setup_penalty("Away", _rival)
			game.events._keeper_banner("Elfmeter halten%s" % ("" if attempts == 0 else "   %d von %d" % [hits, attempts]))
			return
		"zweikampf":
			var from := Vector3(12.0, 0.02, _rng.randf_range(-6.0, 6.0))
			_stand(Vector3(1.0, 0.02, from.z * 0.5), Vector3.RIGHT)
			_rival.global_position = from
			_rival.facing_direction = Vector3.LEFT
			_rival.rotation.y = PI * 0.5
			game.ball.reset_ball(from + Vector3(-0.8, 0.21, 0.0))
			game.ball.take_control(_rival)
			game._transition_to_state(GameManager.MatchState.PLAYING, "Training")
		"ecke":
			game._setup_set_piece(GameManager.MatchState.CORNER, "Home", Vector3(29.65, 0.35, 19.65 * (1.0 if _rng.randf() < 0.5 else -1.0)))
			game.events.prepare_corner("Home")
			game.set_piece_timer = 120.0
		_:
			var spot := Vector3(6.0, 0.02, 0.0)
			if mode == "schuss":
				spot = Vector3(30.0 - _rng.randf_range(10.0, 19.0), 0.02, _rng.randf_range(-9.0, 9.0))
			elif mode == "pass":
				spot = Vector3(-10.0, 0.02, 0.0)
				var target := Vector3.ZERO
				while target == Vector3.ZERO or absf(target.x) > 26.0 or absf(target.z) > 16.0:
					target = spot + Vector3.RIGHT.rotated(Vector3.UP, _rng.randf_range(-PI, PI)) * _rng.randf_range(8.0, 28.0)
				_ring.global_position = Vector3(target.x, 0.05, target.z)
				_ring.show()
			_stand(spot, (Vector3(29.0, 0.0, 0.0) if mode != "pass" else _ring.global_position) - spot)
			game._transition_to_state(GameManager.MatchState.PLAYING, "Training")
	show_help()


func _stand(spot: Vector3, look: Vector3) -> void:
	var p := game.active_player
	look.y = 0.0
	p.global_position = spot
	p.facing_direction = look.normalized()
	p.rotation.y = atan2(-look.x, -look.z)
	game.ball.reset_ball(spot + p.facing_direction * 0.7 + Vector3(0.0, 0.21, 0.0))
	game.ball.take_control(p)


func show_help() -> void:
	if mode == "einfuehrung":
		tutorial.show_help()
		return
	var help: String = {
		"pass": "{pass} halten = weiter · Richtung mit {move}",
		"elfmeter": "Zielen: {move} · {shoot} halten, im grünen Bereich loslassen",
		"zweikampf": "{move} hinlaufen · {tackle} geht zum Ball, am besten von vorn oder von der Seite",
		"ecke": "{move} zielen · {shoot} Flanke · {pass} flach",
	}.get(mode, "{shoot} Schuss (halten = fester) · {curl} angeschnitten · {chip} Lupfer")
	var text := game.keys.fill(help, game.controller_prompt)
	var count := "" if mode == "frei" or attempts == 0 else "   %d von %d" % [hits, attempts]
	game.show_banner("TRAINING: %s%s" % [MODES[mode][0], count], text, Color.TRANSPARENT)


func result(hit: bool, text: String) -> void:
	if _pause > 0.0:
		return
	attempts += 1
	hits += 1 if hit else 0
	_pause = 1.5
	game.show_banner(text, "%d von %d" % [hits, attempts], Color.TRANSPARENT)


func on_goal(team: String) -> void:
	if _pause > 0.0:
		return
	if mode == "einfuehrung":
		if team == "Home" and Tutorial.STEPS[tutorial.step][0] in ["schuss", "effet"]:
			game.audio.play_cheer(1, true)
			tutorial.passed("TOR!")
		else:
			tutorial.again("Lieber auf das andere Tor")
		return
	if mode == "halten":
		game.audio.play_gasp()
		result(false, "DRIN!")
		return
	if team == "Home":
		var level := game.rate_goal(true)
		game.audio.play_cheer(level, true)
		result(true, ["TOR!", "TOR!", "KLASSE TOR!", "TRAUMTOR!"][level])
	else:
		result(false, "Falsches Tor!")


# Called instead of the match clock and the rules while the state is PLAYING.
func tick(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0 and mode == "einfuehrung" and tutorial.done:
			game.finish_tutorial()
		elif _pause <= 0.0:
			next()
		return
	_time += delta
	var ball := game.ball
	var at := ball.global_position
	var free := ball.controlled_by == null
	if free:
		_played = true
	_flight = _flight + delta if free else 0.0
	var holder := ball.controlled_by as Player
	if mode == "einfuehrung":
		tutorial.tick(_time, _played, _flight)
		return
	# A hard shot is behind the line before the goal is reported: inside the goal is not out.
	var out := game.missed_goal() or absf(at.x) > 32.6 or absf(at.z) > 20.3
	if mode == "pass":
		if _played and free and Vector2(at.x - _ring.global_position.x, at.z - _ring.global_position.z).length() < 2.0 and ball.linear_velocity.length() < 7.5:
			result(true, "GENAU GETROFFEN!")
		elif _played and (out or (_flight > 0.4 and ball.linear_velocity.length() < 0.7)):
			var gap := Vector2(at.x + 10.0, at.z).length() - Vector2(_ring.global_position.x + 10.0, _ring.global_position.z).length()
			result(false, "Zu weit" if gap > 1.0 else ("Zu kurz" if gap < -1.0 else "Knapp daneben"))
		return
	if mode == "halten":
		if ball.last_touch_team == "Home":
			game.audio.play_cheer(1, true)
			result(true, "GEHALTEN!")
		elif out:
			result(true, "DANEBEN!  Gut verwirrt")
		elif _time > 3.0:
			result(true, "Zu schwach!")
		return
	if mode == "zweikampf":
		# He comes at you in curves
		_rival.simulated_input_dir = Vector2(-0.8, sin(_time * 1.7) * 0.45)
		if holder == game.active_player:
			_rival.simulated_input_dir = Vector2.ZERO
			result(true, "BALL GEWONNEN!")
		elif out or _rival.global_position.x < -14.0 or _time > 12.0:
			_rival.simulated_input_dir = Vector2.ZERO
			result(false, "Er ist vorbei")
		return
	if holder != null and holder.team_side == "Away":
		result(false, "GEHALTEN!" if holder.role == "GK" else "Abgewehrt")
	elif out:
		if mode == "frei":
			next()
		else:
			result(false, "Daneben")
	elif mode != "frei" and _flight > 0.4 and ball.linear_velocity.length() < 0.5:
		result(false, "Noch einmal")
	elif mode == "ecke" and _time > 9.0:
		result(false, "Abgewehrt")
