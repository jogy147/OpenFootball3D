extends RefCounted
class_name CareerManager

signal career_updated()

var clubs: Array[TeamData] = []
var user_club_index: int = 0
var current_matchday: int = 1
var total_matchdays: int = 10
var season_year: int = 2026
var schedule: Array = [] # Array of Matchday Arrays, each item: {"home": idx, "away": idx, "played": bool, "home_goals": int, "away_goals": int}
var transfer_market: Array[PlayerData] = []
var training_sessions_left: int = 2


func _init() -> void:
	_init_default_league()
	_init_transfer_market()
	_generate_schedule()


func _init_default_league() -> void:
	clubs.clear()
	clubs.append(TeamData.create_preset_team(
		"berlin_blau", "FC Berlin Blau", "BER",
		Color(0.10, 0.36, 0.86), Color(0.95, 0.95, 0.97), Color(0.10, 0.36, 0.86),
		78.0, "BER"
	))
	clubs.append(TeamData.create_preset_team(
		"muenchen_rot", "SC München Rot", "MUN",
		Color(0.84, 0.14, 0.18), Color(0.14, 0.14, 0.16), Color(0.84, 0.14, 0.18),
		80.0, "MUN"
	))
	clubs.append(TeamData.create_preset_team(
		"hamburg_nord", "SV Hamburg Nord", "HAM",
		Color(0.12, 0.58, 0.78), Color(0.95, 0.95, 0.95), Color(0.15, 0.20, 0.35),
		75.0, "HAM"
	))
	clubs.append(TeamData.create_preset_team(
		"dortmund_gold", "BV Westfalen Gold", "DOR",
		Color(0.95, 0.82, 0.12), Color(0.12, 0.12, 0.14), Color(0.95, 0.82, 0.12),
		79.0, "DOR"
	))
	clubs.append(TeamData.create_preset_team(
		"rhein_gruen", "VfL Rhein Grün", "RHE",
		Color(0.14, 0.65, 0.32), Color(0.95, 0.95, 0.95), Color(0.14, 0.65, 0.32),
		74.0, "RHE"
	))
	clubs.append(TeamData.create_preset_team(
		"frankfurt_adler", "SG Main Adler", "FRA",
		Color(0.18, 0.18, 0.20), Color(0.85, 0.15, 0.18), Color(0.18, 0.18, 0.20),
		76.0, "FRA"
	))


func _init_transfer_market() -> void:
	transfer_market.clear()
	transfer_market.append(PlayerData.new("Lukas Silva", 19, "ST", 86.0, 82.0, 85.0, 78.0, 84.0, 22))
	transfer_market.append(PlayerData.new("Mateo Kovac", 14, "MID", 79.0, 88.0, 77.0, 86.0, 85.0, 24))
	transfer_market.append(PlayerData.new("David AlabaJr", 15, "DEF", 82.0, 84.0, 74.0, 81.0, 80.0, 23))
	transfer_market.append(PlayerData.new("Karim AdeyemiX", 21, "ST", 91.0, 80.0, 81.0, 75.0, 83.0, 21))
	transfer_market.append(PlayerData.new("Florian WirtzX", 17, "MID", 84.0, 85.0, 82.0, 89.0, 90.0, 20))
	transfer_market.append(PlayerData.new("Manuel NeuerJr", 12, "GK", 70.0, 85.0, 72.0, 80.0, 78.0, 25))


func _generate_schedule() -> void:
	schedule.clear()
	var n := clubs.size()
	var indices: Array[int] = []
	for i in range(n):
		indices.append(i)

	# Double round-robin (10 matchdays for 6 clubs)
	for round_idx in range((n - 1) * 2):
		var matchday_fixtures: Array = []
		var reverse := round_idx >= (n - 1)
		for i in range(n / 2):
			var c1 := indices[i]
			var c2 := indices[n - 1 - i]
			var home_idx := c2 if reverse else c1
			var away_idx := c1 if reverse else c2
			matchday_fixtures.append({
				"home": home_idx,
				"away": away_idx,
				"played": false,
				"home_goals": 0,
				"away_goals": 0
			})
		schedule.append(matchday_fixtures)
		# Rotate indices[1..n-1]
		var last := indices[n - 1]
		for k in range(n - 1, 1, -1):
			indices[k] = indices[k - 1]
		indices[1] = last

	total_matchdays = schedule.size()
	current_matchday = 1


func get_user_club() -> TeamData:
	return clubs[clampi(user_club_index, 0, clubs.size() - 1)]


func select_user_club(idx: int) -> void:
	user_club_index = clampi(idx, 0, clubs.size() - 1)
	career_updated.emit()


func get_current_user_fixture() -> Dictionary:
	if current_matchday > schedule.size():
		return {}
	var md_list: Array = schedule[current_matchday - 1]
	for fix in md_list:
		if fix["home"] == user_club_index or fix["away"] == user_club_index:
			return fix
	return md_list[0] if not md_list.is_empty() else {}


func get_next_opponent_club() -> TeamData:
	var fix := get_current_user_fixture()
	if fix.is_empty():
		var fallback_idx := (user_club_index + 1) % clubs.size()
		return clubs[fallback_idx]
	var opp_idx: int = fix["away"] if fix["home"] == user_club_index else fix["home"]
	return clubs[opp_idx]


func is_user_home_in_next_match() -> bool:
	var fix := get_current_user_fixture()
	if fix.is_empty():
		return true
	return fix["home"] == user_club_index


func record_user_match_and_simulate_rest(user_home_goals: int, user_away_goals: int) -> Array[String]:
	var results_summary: Array[String] = []
	if current_matchday > schedule.size():
		return results_summary

	var md_list: Array = schedule[current_matchday - 1]
	for fix in md_list:
		if fix["played"]:
			continue
		var h_idx: int = fix["home"]
		var a_idx: int = fix["away"]
		var h_club: TeamData = clubs[h_idx]
		var a_club: TeamData = clubs[a_idx]
		var hg := 0
		var ag := 0

		if h_idx == user_club_index or a_idx == user_club_index:
			hg = user_home_goals
			ag = user_away_goals
		else:
			# Simulate AI vs AI match based on team ratings
			var h_ovr := h_club.get_team_rating()
			var a_ovr := a_club.get_team_rating()
			hg = maxi(0, int(round(float(h_ovr - a_ovr + 75) / 38.0)) + ((h_idx + current_matchday) % 3 - 1))
			ag = maxi(0, int(round(float(a_ovr - h_ovr + 72) / 40.0)) + ((a_idx + current_matchday) % 2))

		fix["played"] = true
		fix["home_goals"] = hg
		fix["away_goals"] = ag
		h_club.record_match_result(hg, ag)
		a_club.record_match_result(ag, hg)

		# Matchday ticket & broadcast revenue
		h_club.budget += 280000 + (120000 if hg > ag else 50000)
		a_club.budget += 180000 + (120000 if ag > hg else 50000)

		results_summary.append("%s %d : %d %s" % [h_club.short_name, hg, ag, a_club.short_name])

	current_matchday += 1
	training_sessions_left = 2
	career_updated.emit()
	return results_summary


func train_player(player_idx: int, attr_name: String = "all") -> String:
	var club := get_user_club()
	if training_sessions_left <= 0:
		return "Keine Trainingseinheiten an diesem Spieltag übrig!"
	if player_idx < 0 or player_idx >= club.squad.size():
		return "Ungültiger Spieler ausgewählt."
	var training_cost := 75000
	if club.budget < training_cost:
		return "Nicht genug Vereinsbudget für Spezialtraining!"

	club.budget -= training_cost
	training_sessions_left -= 1
	var p := club.squad[player_idx]
	var old_ovr := p.get_overall_rating()
	p.apply_training(attr_name, 2.0)
	var new_ovr := p.get_overall_rating()
	career_updated.emit()
	return "%s trainiert (%s)! OVR %d -> %d (-75k EUR)" % [p.player_name, attr_name.to_upper(), old_ovr, new_ovr]


func buy_transfer_player(market_idx: int, replace_squad_idx: int = -1) -> String:
	if market_idx < 0 or market_idx >= transfer_market.size():
		return "Spieler auf dem Transfermarkt nicht verfügbar."
	var club := get_user_club()
	var target := transfer_market[market_idx]
	if club.budget < target.market_value:
		return "Budget zu niedrig! Benötigt: %d EUR" % target.market_value

	club.budget -= target.market_value
	transfer_market.remove_at(market_idx)

	if replace_squad_idx >= 0 and replace_squad_idx < club.squad.size():
		var outgoing := club.squad[replace_squad_idx]
		target.shirt_number = outgoing.shirt_number
		club.squad[replace_squad_idx] = target
		transfer_market.append(outgoing)
	else:
		# Replace lowest OVR player of matching role so starting XI immediately improves
		var best_replace := 9
		for i in range(club.squad.size()):
			if club.squad[i].role == target.role:
				best_replace = i
				break
		var outgoing := club.squad[best_replace]
		target.shirt_number = outgoing.shirt_number
		club.squad[best_replace] = target
		transfer_market.append(outgoing)

	career_updated.emit()
	return "Transfer abgeschlossen: %s (OVR %d) verpflichtet!" % [target.player_name, target.get_overall_rating()]


func extend_player_contract(player_idx: int) -> String:
	var club := get_user_club()
	if player_idx < 0 or player_idx >= club.squad.size():
		return "Ungültiger Spieler."
	var p := club.squad[player_idx]
	var signing_bonus := p.wage * 6
	if club.budget < signing_bonus:
		return "Nicht genug Budget für Handgeld (%d EUR)!" % signing_bonus
	club.budget -= signing_bonus
	p.contract_years += 2
	p.wage = int(float(p.wage) * 1.1)
	career_updated.emit()
	return "Vertrag mit %s um 2 Jahre verlängert (Laufzeit: %d J.)!" % [p.player_name, p.contract_years]


func get_sorted_standings() -> Array[TeamData]:
	var sorted: Array[TeamData] = []
	for c in clubs:
		sorted.append(c)
	sorted.sort_custom(func(a: TeamData, b: TeamData) -> bool:
		if a.points != b.points:
			return a.points > b.points
		if a.get_goal_difference() != b.get_goal_difference():
			return a.get_goal_difference() > b.get_goal_difference()
		return a.goals_for > b.goals_for
	)
	return sorted


func save_career(path: String = "user://career_save_v1.json") -> bool:
	var data := {
		"user_club_index": user_club_index,
		"current_matchday": current_matchday,
		"season_year": season_year,
		"training_sessions_left": training_sessions_left,
		"clubs": []
	}
	for c in clubs:
		data["clubs"].append({
			"team_id": c.team_id,
			"budget": c.budget,
			"played": c.played,
			"wins": c.wins,
			"draws": c.draws,
			"losses": c.losses,
			"goals_for": c.goals_for,
			"goals_against": c.goals_against,
			"points": c.points
		})
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true
