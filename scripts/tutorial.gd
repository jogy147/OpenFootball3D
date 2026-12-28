extends RefCounted
class_name Tutorial
## Introduction for new players on the training ground: one thing at a time, repeated until it works.

const STEPS := [
	["laufen", "Laufen", "{move} steuert deinen Spieler. Lauf in den gelben Kreis!"],
	["sprint", "Sprint", "Halte {sprint} beim Laufen. Bring den Ball in den Kreis!"],
	["pass", "Pass", "Schau zum Mitspieler und drück kurz {pass}."],
	["weit", "Weiter Pass", "Halte {pass}: je länger, desto weiter. Der Ball soll im Kreis liegen bleiben."],
	["schuss", "Schuss", "{shoot} schießt, halten schießt fester. Ganz voll geht oft drüber. Mit {move} wählst du die Ecke."],
	["effet", "Angeschnitten", "{curl} dreht den Ball um den Torwart, {chip} hebt ihn darüber. Triff!"],
	["zweikampf", "Zweikampf", "Lauf zum Gegner und nimm ihm mit {tackle} den Ball ab."],
	["torwart", "Torwart", "Dein Torwart hat den Ball: {pass} Abwurf, {shoot} Abschlag. Halten = weiter."],
]

var game: GameManager
var ground: Training
var step := 0
var done := false
var _me: Player
var _mate: Player
var _keeper: Player
var _rival: Player


func begin(p_game: GameManager, p_ground: Training) -> void:
	game = p_game
	ground = p_ground
	step = 0
	done = false
	_me = game.home_players[9]
	_mate = game.home_players[7]
	_keeper = game.keeper_of("Home")
	_rival = game.away_players.filter(func(p: Player) -> bool: return p.role == "DEF")[0]


func cast() -> Array:
	return [_me, _mate, _keeper, _rival, game.keeper_of("Away")]


func _statue(p: Player, spot: Vector3, look: Vector3) -> void:
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	p.global_position = spot
	p.facing_direction = look.normalized()
	p.rotation.y = atan2(-look.x, -look.z)


func prepare() -> void:
	var kind: String = STEPS[step][0]
	var guard := game.keeper_of("Away")
	game.set_active_human_player(_me)
	_me.set_physics_process(true)
	_statue(_mate, Vector3(-20.0, 0.02, 14.0), Vector3.RIGHT)
	_statue(_rival, Vector3(20.0, 0.02, -15.0), Vector3.LEFT)
	_statue(_keeper, Vector3(-28.6, 0.02, 0.0), Vector3.RIGHT)
	guard.set_physics_process(true)
	var spot := Vector3(0.0, 0.02, 0.0)
	match kind:
		"laufen":
			spot = Vector3(-8.0, 0.02, 2.0)
			ground.ring_at(Vector3(4.0, 0.0, -5.0))
		"sprint":
			spot = Vector3(4.0, 0.02, -5.0)
			ground.ring_at(Vector3(-14.0, 0.0, 6.0))
		"pass":
			spot = Vector3(-4.0, 0.02, 3.0)
			_statue(_mate, Vector3(5.0, 0.02, -1.0), Vector3(-9.0, 0.0, 4.0))
		"weit":
			spot = Vector3(-10.0, 0.02, 0.0)
			ground.ring_at(Vector3(11.0, 0.0, 0.0))
		"schuss", "effet":
			spot = Vector3(17.0, 0.02, 3.0 if kind == "schuss" else -4.0)
			# The first goals should not be hard: he stands still, for the curl right in the way.
			_statue(guard, Vector3(28.6, 0.02, -0.6) if kind == "schuss" else Vector3(25.0, 0.02, -1.5), Vector3.LEFT)
		"zweikampf":
			spot = Vector3(-5.0, 0.02, 0.0)
			_statue(_rival, Vector3(3.0, 0.02, 0.0), Vector3.LEFT)
		"torwart":
			_statue(_mate, Vector3(-13.0, 0.02, 4.0), Vector3.LEFT)
	var look := Vector3(29.0, 0.0, 0.0) - spot
	if kind == "pass":
		look = _mate.global_position - spot
	elif kind in ["laufen", "sprint", "weit"]:
		look = ground.ring_position() - spot
	ground._stand(spot, look)
	if kind == "laufen":
		game.ball.reset_ball(Vector3(10.0, 0.23, 10.0))
	elif kind == "zweikampf":
		game.ball.reset_ball(_rival.global_position + Vector3(-0.7, 0.21, 0.0))
		game.ball.take_control(_rival)
	elif kind == "torwart":
		_me.set_physics_process(false)
		_keeper.set_physics_process(true)
		_keeper.global_position = Vector3(-27.0, 0.02, 0.0)
		game.ball.reset_ball(_keeper.global_position + Vector3(0.45, 1.05, 0.0))
		game.ball.take_control(_keeper)
		_keeper.gk_holding = true
		game.set_active_human_player(_keeper)
	game._transition_to_state(GameManager.MatchState.PLAYING, "Einführung")


func show_help() -> void:
	game.show_banner("%d von %d:  %s" % [step + 1, STEPS.size(), STEPS[step][1]], game.keys.fill(STEPS[step][2], game.controller_prompt), Color.TRANSPARENT)


func passed(text: String = "SEHR GUT!") -> void:
	step += 1
	done = step >= STEPS.size()
	if done:
		game.show_banner("GESCHAFFT!", "Du kannst alles, was du brauchst. Viel Spaß beim Spielen!", Color.TRANSPARENT)
	else:
		game.show_banner(text, "Weiter geht es mit: %s" % STEPS[step][1], Color.TRANSPARENT)
	ground.wait(4.0 if done else 1.8)


func again(text: String) -> void:
	game.show_banner(text, "Noch einmal!", Color.TRANSPARENT)
	ground.wait(1.4)


# flight: seconds since the ball is loose, played: it has been loose at all
func tick(time: float, played: bool, flight: float) -> void:
	var ball := game.ball
	var holder := ball.controlled_by as Player
	var at := Vector2(ball.global_position.x, ball.global_position.z)
	var ring := Vector2(ground.ring_position().x, ground.ring_position().z)
	var out := game.missed_goal() or absf(at.x) > 32.6 or absf(at.y) > 20.3
	match STEPS[step][0]:
		"laufen":
			if Vector2(_me.global_position.x, _me.global_position.z).distance_to(ring) < 2.0:
				passed()
		"sprint":
			if at.distance_to(ring) < 2.6 and holder == _me:
				passed()
			elif out:
				again("Der Ball ist weg")
			elif holder == null and flight > 6.0:
				again("Den Ball nicht vergessen")
		"pass":
			if holder == _mate:
				passed()
			elif out or flight > 3.5:
				again("Schau genau zum Mitspieler")
		"weit":
			var slow := ball.linear_velocity.length() < 7.0
			if played and holder == null and slow and at.distance_to(ring) < 3.2:
				passed("GENAU RICHTIG!")
			elif played and (out or (flight > 0.4 and ball.linear_velocity.length() < 0.7)):
				var gap := at.x - ring.x
				again("Zu weit" if gap > 2.0 or out else ("Zu kurz, halte länger" if gap < -2.0 else "Knapp daneben"))
		"schuss", "effet":
			if holder != null and holder.team_side == "Away":
				again("Gehalten")
			elif out:
				again("Daneben")
			elif flight > 0.5 and ball.linear_velocity.length() < 0.5:
				again("Zu schwach")
		"zweikampf":
			if holder == _me:
				passed()
			elif out or (holder == null and flight > 4.0):
				again("Der Ball ist weg")
		"torwart":
			if played and flight > 0.9:
				passed()
			elif holder == _keeper and not _keeper.gk_holding and time > 14.0:
				again("Nimm ihn wieder in die Hand")
