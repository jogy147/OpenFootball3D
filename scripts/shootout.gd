extends Node
class_name Shootout
## Penalty shoot-out: five each, then sudden death. Both teams shoot at the same goal.

const KICKS := 5

var game: GameManager
var active := false
var taken := {"Home": [], "Away": []}   # true = scored
var _side := "Home"
var _time := 0.0
var _pause := 0.0
var _flying := false
var _order := {"Home": [], "Away": []}
var human := true      # Somebody plays the home team


func setup(p_game: GameManager) -> void:
	game = p_game


func begin() -> void:
	active = true
	human = game.active_player != null and game.active_player.is_human_controlled
	taken = {"Home": [], "Away": []}
	_side = "Home" if randf() < 0.5 else "Away"
	for side in ["Home", "Away"]:
		var list := game.players_of(side).filter(func(p: Player) -> bool: return p.role != "GK")
		list.sort_custom(func(a: Player, b: Player) -> bool: return a.attr_shot_power > b.attr_shot_power)
		var keeper := game.keeper_of(side)
		if keeper != null:
			list.append(keeper) # Everybody shoots once before anybody shoots twice
		_order[side] = list
	game.commentary.say("elfmeterschiessen")
	_next()


func stop() -> void:
	active = false


func goals(side: String) -> int:
	return taken[side].count(true)


func score_text() -> String:
	var sides := game.shown_sides()
	return "%d:%d" % [goals(sides[0]), goals(sides[1])]


# "WES 3:4 BER"
func _line() -> String:
	return game.pairing(" %s " % score_text())


# Row of hits and misses for the banner
func marks(side: String) -> String:
	return " ".join(taken[side].map(func(hit: bool) -> String: return "●" if hit else "○"))


func winner() -> String:
	var h := goals("Home")
	var a := goals("Away")
	var hn: int = taken.Home.size()
	var an: int = taken.Away.size()
	if hn <= KICKS and an <= KICKS:
		if h > a + KICKS - an:
			return "Home"
		if a > h + KICKS - hn:
			return "Away"
	if hn >= KICKS and hn == an and h != a:
		return "Home" if h > a else "Away"
	return ""


func _next() -> void:
	_time = 0.0
	_pause = 0.0
	_flying = false
	# Always the same end, whoever shoots
	if game.attack_sign(_side) < 0.0:
		game.swap_sides()
	var list: Array = _order[_side]
	var taker: Player = list[taken[_side].size() % list.size()]
	for p in game.home_players + game.away_players:
		p.reset_match_state()
		p.velocity = Vector3.ZERO
		p.ai_enabled = p.role == "GK"
		p.set_human_controlled(false)
	var row := {"Home": 0, "Away": 0}
	for p in game.home_players + game.away_players:
		if p.role != "GK" and p != taker: # The others wait in the centre circle
			var n: int = row[p.team_side]
			row[p.team_side] += 1
			var left := -1.0 if p.team_side == "Home" else 1.0
			game.events._place(p, Vector3(0.4 + 1.5 * (n % 3), 0.02, left * (1.2 + 1.05 * (n / 3))))
			game.events._look_at(p, Vector3(29.0, 0.0, 0.0))
	var idle := game.keeper_of(_side)
	if idle != null and idle != taker:
		game.events._place(idle, Vector3(14.0, 0.02, -15.0))
		idle.ai_enabled = false
	taker.ai_enabled = true
	if _side == "Home":
		game.set_active_human_player(taker)
	game.events._setup_penalty(_side, taker)
	var title := "ELFMETERSCHIESSEN  %s   ·   %s" % [_line(), taker.player_data.player_name]
	game.show_banner(title, "schießt", Color.TRANSPARENT)
	if game.events.penalty_keeper != null:
		game.events._keeper_banner(title)
	elif game.events.awaiting_kick:
		game.goal_banner.text = game.events.penalty_help(title)


# While the ball is on its way
func tick(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			var side := winner()
			if side != "":
				active = false
				for p in game.home_players + game.away_players:
					p.ai_enabled = true
				game.finish_match(side)
			else:
				_side = "Away" if _side == "Home" else "Home"
				_next()
		return
	_time += delta
	if not _flying:
		_flying = true
		# No rebounds: the taker has had his chance.
		game.set_piece_taker.ai_enabled = false
		game.set_piece_taker.set_human_controlled(false)
	var ball := game.ball
	var holder := ball.controlled_by as Player
	var at := ball.global_position
	if (holder != null and holder.role == "GK" and holder.team_side != _side) or game.missed_goal() or absf(at.x) > 32.6 or absf(at.z) > 20.0 or _time > 2.8:
		_done(false)


func on_goal(team: String) -> void:
	if _pause <= 0.0:
		_done(team == _side)


func _done(hit: bool) -> void:
	taken[_side].append(hit)
	_pause = 1.7
	if hit:
		game.audio.play_cheer(1, _side == game.venue_side)
	else:
		game.audio.play_gasp()
	game.commentary.say("elfmeter_tor" if hit else "elfmeter_gehalten")
	game.show_banner(("DRIN!" if hit else "VERSCHOSSEN!") + "   " + _line(),
		"%s    |    %s" % game.shown_sides().map(marks), Color.TRANSPARENT)
	game._update_hud()
