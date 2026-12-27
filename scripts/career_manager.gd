extends RefCounted
class_name CareerManager

signal career_updated()

const DEFAULT_SAVE_PATH: String = "user://career_save_v1_1.json"

# 1. Liga (Active 6-Club League) & 2. Liga (Prepared Promotion/Relegation Pool)
var clubs: Array[TeamData] = []
var second_division_clubs: Array[TeamData] = []
var user_club_index: int = 0
var current_matchday: int = 1
var total_matchdays: int = 10
var season_year: int = 2026
var schedule: Array = [] # Array of Matchday Arrays: {"home": idx, "away": idx, "played": bool, "home_goals": int, "away_goals": int}
var transfer_market: Array[PlayerData] = []
var training_sessions_left: int = 2

# Prepared Architecture Data Structures for v1.2+ (Cups, International, Youth Academy & Scouting)
var national_cup_state: Dictionary = {
	"competition_name": "DFB-Ligapokal (Fiktiv)",
	"current_round": "Viertelfinale",
	"active": true
}
var international_cup_state: Dictionary = {
	"competition_name": "Euro Champions Trophy",
	"phase": "Ligaphase",
	"qualified_clubs": ["berlin_blau", "muenchen_rot", "dortmund_gold"]
}
var youth_academy_prospects: Array[PlayerData] = []
var scouting_reports: Array[Dictionary] = []


func _init() -> void:
	_init_default_league()
	_init_second_division_and_youth()
	_init_transfer_market()
	_generate_schedule()


func start_new_career(selected_club_idx: int = 0) -> void:
	_init_default_league()
	_init_second_division_and_youth()
	_init_transfer_market()
	_generate_schedule()
	user_club_index = clampi(selected_club_idx, 0, clubs.size() - 1)
	current_matchday = 1
	season_year = 2026
	training_sessions_left = 2
	career_updated.emit()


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


func _init_second_division_and_youth() -> void:
	second_division_clubs.clear()
	var c1 := TeamData.create_preset_team(
		"koeln_dom", "1. FC Domstadt", "KOE",
		Color(0.85, 0.15, 0.15), Color(0.95, 0.95, 0.95), Color(0.85, 0.15, 0.15),
		71.0, "KOE"
	)
	c1.division_tier = 2
	second_division_clubs.append(c1)

	var c2 := TeamData.create_preset_team(
		"stuttgart_neckar", "VfB Neckar Weiß", "STU",
		Color(0.92, 0.92, 0.95), Color(0.82, 0.14, 0.14), Color(0.92, 0.92, 0.95),
		72.0, "STU"
	)
	c2.division_tier = 2
	second_division_clubs.append(c2)

	youth_academy_prospects.clear()
	youth_academy_prospects.append(PlayerData.new("Noah Becker (U19)", 31, "MID", 72.0, 74.0, 68.0, 73.0, 74.0, 17))
	youth_academy_prospects.append(PlayerData.new("Leo Hoffmann (U19)", 33, "ST", 76.0, 70.0, 74.0, 66.0, 72.0, 18))


func _init_transfer_market() -> void:
	transfer_market.clear()
	transfer_market.append(PlayerData.new("Lukas Silva", 19, "ST", 86.0, 82.0, 85.0, 78.0, 84.0, 22))
	transfer_market.append(PlayerData.new("Mateo Kovac", 14, "MID", 79.0, 88.0, 77.0, 86.0, 85.0, 24))
	transfer_market.append(PlayerData.new("David AlabaJr", 15, "DEF", 82.0, 84.0, 74.0, 81.0, 80.0, 23))
	transfer_market.append(PlayerData.new("Karim AdeyemiX", 21, "ST", 91.0, 80.0, 81.0, 75.0, 83.0, 21))
	transfer_market.append(PlayerData.new("Florian WirtzX", 17, "MID", 84.0, 85.0, 82.0, 89.0, 90.0, 20))
	transfer_market.append(PlayerData.new("Manuel NeuerJr", 12, "GK", 70.0, 85.0, 72.0, 80.0, 78.0, 25))
	transfer_market.append(PlayerData.new("Jamal MusialaX", 20, "MID", 87.0, 83.0, 80.0, 88.0, 92.0, 21))
	transfer_market.append(PlayerData.new("Nico SchlotterX", 24, "DEF", 80.0, 85.0, 75.0, 79.0, 78.0, 24))
	Talents.hand_out(transfer_market)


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
		start_new_season()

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
			# In 3D match mode, the user always plays as the Home side on pitch (score_home = user goals, score_away = opponent goals)
			if h_idx == user_club_index:
				hg = user_home_goals
				ag = user_away_goals
			else:
				hg = user_away_goals
				ag = user_home_goals
		else:
			var h_ovr := h_club.get_team_rating()
			var a_ovr := a_club.get_team_rating()
			hg = maxi(0, int(round(float(h_ovr - a_ovr + 75) / 38.0)) + ((h_idx + current_matchday) % 3 - 1))
			ag = maxi(0, int(round(float(a_ovr - h_ovr + 72) / 40.0)) + ((a_idx + current_matchday) % 2))

		fix["played"] = true
		fix["home_goals"] = hg
		fix["away_goals"] = ag
		h_club.record_match_result(hg, ag)
		a_club.record_match_result(ag, hg)

		# Matchday ticket & broadcast revenue minus weekly squad wages
		var h_wages := h_club.get_total_wage_bill()
		var a_wages := a_club.get_total_wage_bill()
		h_club.budget += 380000 + (150000 if hg > ag else 60000) - h_wages
		a_club.budget += 280000 + (150000 if ag > hg else 60000) - a_wages

		results_summary.append("%s %d : %d %s" % [h_club.short_name, hg, ag, a_club.short_name])

	# One more matchday served by everybody who is injured or suspended
	for club in clubs:
		for p in club.squad:
			if p.matches_out > 0:
				p.matches_out -= 1

	current_matchday += 1
	training_sessions_left = 2
	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return results_summary


# Injured and suspended starters make room for the best available substitute.
func replace_unavailable(club: TeamData) -> Array[String]:
	var changes: Array[String] = []
	for i in range(mini(11, club.squad.size())):
		var starter := club.squad[i]
		if starter.matches_out <= 0:
			continue
		var best := -1
		for j in range(11, club.squad.size()):
			var candidate := club.squad[j]
			if candidate.matches_out > 0 or (candidate.role == "GK") != (i == 0):
				continue
			if best < 0 or (candidate.role == starter.role and club.squad[best].role != starter.role):
				best = j
		if best >= 0:
			club.swap_lineup_players(i, best)
			changes.append("%s für %s (%s)" % [club.squad[i].player_name, starter.player_name, starter.out_reason])
	return changes


func start_new_season() -> String:
	season_year += 1
	for c in clubs:
		c.reset_season_stats()
		c.budget += 2500000
	_generate_schedule()
	training_sessions_left = 2
	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return "Neue Saison %d/%d gestartet! (+2.5 Mio EUR TV-Gelder)" % [season_year, season_year + 1]


func swap_club_lineup(idx_a: int, idx_b: int) -> String:
	var club := get_user_club()
	if not club.swap_lineup_players(idx_a, idx_b):
		return "Aufstellungswechsel nicht möglich (bitte zwei verschiedene Spieler wählen)."
	var p_a := club.squad[idx_a]
	var p_b := club.squad[idx_b]
	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return "Aufstellung geändert: %s <-> %s getauscht!" % [p_a.player_name, p_b.player_name]


func change_club_formation(new_fmt: String) -> String:
	var club := get_user_club()
	club.set_formation(new_fmt)
	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return "Taktische Formation auf %s umgestellt!" % new_fmt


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
	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return "%s trainiert (%s)! OVR %d -> %d (-75k EUR)" % [p.player_name, attr_name.to_upper(), old_ovr, new_ovr]


func buy_transfer_player(market_idx: int, replace_squad_idx: int = -1) -> String:
	if market_idx < 0 or market_idx >= transfer_market.size():
		return "Spieler auf dem Transfermarkt nicht verfügbar."
	var club := get_user_club()
	var target := transfer_market[market_idx]
	if club.budget < target.market_value:
		return "Budget zu niedrig! Benötigt: %.2f Mio EUR" % (float(target.market_value) / 1000000.0)

	club.budget -= target.market_value
	transfer_market.remove_at(market_idx)

	if club.squad.size() < 18 and replace_squad_idx < 0:
		club.squad.append(target)
	elif replace_squad_idx >= 0 and replace_squad_idx < club.squad.size() and club.squad.size() >= 18:
		var outgoing := club.squad[replace_squad_idx]
		target.shirt_number = outgoing.shirt_number
		club.squad[replace_squad_idx] = target
		transfer_market.append(outgoing)
	else:
		# Put new signing directly into the squad (and swap into starting XI if a starter was selected)
		club.squad.append(target)
		if replace_squad_idx >= 0 and replace_squad_idx < 11:
			club.swap_lineup_players(replace_squad_idx, club.squad.size() - 1)

	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return "Transfer abgeschlossen: %s (OVR %d) für %.2f Mio EUR verpflichtet!" % [
		target.player_name, target.get_overall_rating(), float(target.market_value) / 1000000.0
	]


func sell_squad_player(squad_idx: int) -> String:
	var club := get_user_club()
	if club.squad.size() <= 11:
		return "Verkauf abgelehnt: Es müssen mindestens 11 Spieler im Kader verbleiben!"
	if squad_idx < 0 or squad_idx >= club.squad.size():
		return "Ungültiger Spieler zum Verkauf ausgewählt."

	var sold_player := club.squad[squad_idx]
	var transfer_fee := int(float(sold_player.market_value) * 0.90)
	club.budget += transfer_fee
	club.squad.remove_at(squad_idx)
	transfer_market.append(sold_player)

	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return "%s für %.2f Mio EUR verkauft! (Neues Budget: %.2f Mio EUR)" % [
		sold_player.player_name, float(transfer_fee) / 1000000.0, float(club.budget) / 1000000.0
	]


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
	save_career(DEFAULT_SAVE_PATH)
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


func has_saved_career(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_career(path: String = DEFAULT_SAVE_PATH) -> bool:
	var market_arr: Array = []
	for mp in transfer_market:
		market_arr.append(mp.to_dict())

	var clubs_arr: Array = []
	for c in clubs:
		clubs_arr.append(c.to_dict())

	var data := {
		"version": "1.1",
		"user_club_index": user_club_index,
		"current_matchday": current_matchday,
		"total_matchdays": total_matchdays,
		"season_year": season_year,
		"training_sessions_left": training_sessions_left,
		"schedule": schedule,
		"clubs": clubs_arr,
		"transfer_market": market_arr,
		"national_cup_state": national_cup_state,
		"international_cup_state": international_cup_state
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func load_career(path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var raw := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed

	user_club_index = int(data.get("user_club_index", 0))
	current_matchday = int(data.get("current_matchday", 1))
	total_matchdays = int(data.get("total_matchdays", 10))
	season_year = int(data.get("season_year", 2026))
	training_sessions_left = int(data.get("training_sessions_left", 2))

	if data.has("schedule") and typeof(data["schedule"]) == TYPE_ARRAY:
		schedule = data["schedule"]

	if data.has("clubs") and typeof(data["clubs"]) == TYPE_ARRAY:
		var c_arr: Array = data["clubs"]
		for i in range(mini(clubs.size(), c_arr.size())):
			if typeof(c_arr[i]) == TYPE_DICTIONARY:
				clubs[i].load_from_dict(c_arr[i])

	if data.has("transfer_market") and typeof(data["transfer_market"]) == TYPE_ARRAY:
		transfer_market.clear()
		var m_arr: Array = data["transfer_market"]
		for item in m_arr:
			if typeof(item) == TYPE_DICTIONARY:
				transfer_market.append(PlayerData.from_dict(item))
		Talents.hand_out(transfer_market)

	career_updated.emit()
	return true
