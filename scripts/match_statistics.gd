extends RefCounted
class_name MatchStatistics
## Counts what happens in a match, for the break, the final whistle and the player of the match.

const TEAM_KEYS := ["shots", "saves", "possession", "passes", "passes_ok", "tackles", "corners", "offsides", "on_target"]

var team := {"Home": {}, "Away": {}}
var players := {}        # PlayerData -> {side, goals, assists, passes, passes_ok, tackles, saves, shots}
var goals: Array = []    # {side, minute, text}
var _pass := {}          # Pass on its way: {player, side}
var _assist := {}        # Last completed pass: {from, to, time}


func _init() -> void:
	for side in ["Home", "Away"]:
		for key in TEAM_KEYS:
			team[side][key] = 0
		team[side]["possession"] = 0.0


func of(p: Player) -> Dictionary:
	if not players.has(p.player_data):
		players[p.player_data] = {"side": p.team_side, "goals": 0, "assists": 0, "passes": 0, "passes_ok": 0, "tackles": 0, "saves": 0, "shots": 0}
	return players[p.player_data]


func add(p: Player, key: String) -> void:
	of(p)[key] += 1
	team[p.team_side][key] += 1


func pass_played(p: Player) -> void:
	add(p, "passes")
	_pass = {"player": p, "side": p.team_side}


# Somebody has the ball under control (or has headed it).
func touched(p: Player, time: float) -> void:
	if not _pass.is_empty():
		if _pass.side == p.team_side and _pass.player != p:
			add(_pass.player, "passes_ok")
			_assist = {"from": _pass.player, "to": p, "time": time}
		elif _pass.side != p.team_side and p.role != "GK":
			add(p, "tackles") # Intercepted
		_pass = {}


func goal(scorer: Player, side: String, own_goal: bool, minute: int, time: float) -> void:
	var text := "%d'  " % minute
	if scorer != null and scorer.player_data != null:
		text += scorer.player_data.player_name
		if own_goal:
			text += " (Eigentor)"
		else:
			of(scorer)["goals"] += 1
			team[side]["on_target"] += 1
			if not _assist.is_empty() and _assist.to == scorer and time - float(_assist.time) < 9.0:
				of(_assist.from)["assists"] += 1
				text += "  (Vorlage %s)" % _assist.from.player_data.player_name
	goals.append({"side": side, "minute": minute, "text": text})
	_assist = {}
	_pass = {}


func scorers() -> Dictionary:
	var result := {}
	for data: PlayerData in players:
		if int(players[data].goals) > 0:
			result[data] = int(players[data].goals)
	return result


func rating(data: PlayerData, winner: String) -> float:
	var s: Dictionary = players[data]
	var missed := int(s.passes) - int(s.passes_ok)
	return clampf(6.0 + s.goals * 1.1 + s.assists * 0.7 + s.passes_ok * 0.03 - missed * 0.04 + s.tackles * 0.12 + s.saves * 0.32 + (0.3 if s.side == winner else 0.0), 3.0, 10.0)


func best_player(winner: String) -> PlayerData:
	var best: PlayerData = null
	for data: PlayerData in players:
		if best == null or rating(data, winner) > rating(best, winner):
			best = data
	return best


# Everything the screen needs, as plain values, so it can also go to the guest of a network match.
func summary(game: GameManager) -> Dictionary:
	var h: Dictionary = team.Home
	var a: Dictionary = team.Away
	var total := maxf(h.possession + a.possession, 0.1)
	var ball_share := roundi(100.0 * h.possession / total)
	var rate := func(t: Dictionary) -> String: return "%d%%" % roundi(100.0 * t.passes_ok / maxi(t.passes, 1)) if t.passes > 0 else "–"
	var fouls: Dictionary = game.events.foul_count
	var cards := {"Home": 0, "Away": 0}
	for data in game.events.yellow_cards:
		for side in ["Home", "Away"]:
			if data in game.team_of(side).squad:
				cards[side] += int(game.events.yellow_cards[data])
	var red := {"Home": 0, "Away": 0}
	for data in game.events.sent_off:
		red["Home" if data in game.home_team_data.squad else "Away"] += 1
	var rows := [
		["Ballbesitz", "%d%%" % ball_share, "%d%%" % (100 - ball_share), h.possession, a.possession],
		["Schüsse", str(h.shots), str(a.shots), h.shots, a.shots],
		["Aufs Tor", str(h.on_target), str(a.on_target), h.on_target, a.on_target],
		["Paraden", str(h.saves), str(a.saves), h.saves, a.saves],
		["Pässe", str(h.passes), str(a.passes), h.passes, a.passes],
		["Passquote", rate.call(h), rate.call(a), float(h.passes_ok) / maxi(h.passes, 1), float(a.passes_ok) / maxi(a.passes, 1)],
		["Ballgewinne", str(h.tackles), str(a.tackles), h.tackles, a.tackles],
		["Ecken", str(h.corners), str(a.corners), h.corners, a.corners],
		["Abseits", str(h.offsides), str(a.offsides), h.offsides, a.offsides],
		["Fouls", str(fouls.Home), str(fouls.Away), fouls.Home, fouls.Away],
		["Gelb / Rot", "%d / %d" % [cards.Home, red.Home], "%d / %d" % [cards.Away, red.Away], cards.Home + red.Home, cards.Away + red.Away],
	]
	var winner := "Home" if game.score_home > game.score_away else ("Away" if game.score_away > game.score_home else "")
	var star := best_player(winner)
	var shown := goals.duplicate(true)
	var sides := game.shown_sides()
	if sides[0] == "Away":
		# Played away: the host on the left, like on every other board
		for row: Array in rows:
			row.assign([row[0], row[2], row[1], row[4], row[3]])
		for entry: Dictionary in shown:
			entry.side = "Home" if entry.side == "Away" else "Away"
	return {"rows": rows, "goals": shown, "home": game.team_of(sides[0]).team_name, "away": game.team_of(sides[1]).team_name,
		"score": "%d : %d" % [game.goals_of(sides[0]), game.goals_of(sides[1])], "extra": game.result_note(),
		"home_color": game.team_of(sides[0]).primary_color, "away_color": game.team_of(sides[1]).primary_color,
		"star": "" if star == null else "%s   Note %.1f" % [star.player_name, rating(star, winner)]}
