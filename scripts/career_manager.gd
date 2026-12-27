extends RefCounted
class_name CareerManager

signal career_updated()

const DEFAULT_SAVE_PATH: String = "user://career_save_v1_1.json"

# All 16 clubs in a fixed order; TeamData.division_tier says who plays in which league.
const CLUBS := [ # id, name, short, shirt, shorts, strength, league
	["berlin_blau", "FC Berlin Blau", "BER", Color(0.10, 0.36, 0.86), Color(0.95, 0.95, 0.97), 78.0, 1],
	["muenchen_rot", "SC München Rot", "MUN", Color(0.84, 0.14, 0.18), Color(0.14, 0.14, 0.16), 80.0, 1],
	["hamburg_nord", "SV Hamburg Nord", "HAM", Color(0.12, 0.58, 0.78), Color(0.95, 0.95, 0.95), 75.0, 1],
	["dortmund_gold", "BV Westfalen Gold", "DOR", Color(0.95, 0.82, 0.12), Color(0.12, 0.12, 0.14), 79.0, 1],
	["rhein_gruen", "VfL Rhein Grün", "RHE", Color(0.14, 0.65, 0.32), Color(0.95, 0.95, 0.95), 74.0, 1],
	["frankfurt_adler", "SG Main Adler", "FRA", Color(0.18, 0.18, 0.20), Color(0.85, 0.15, 0.18), 76.0, 1],
	["stuttgart_neckar", "TSV Neckar Weiß", "NEC", Color(0.92, 0.92, 0.95), Color(0.82, 0.14, 0.14), 74.0, 1],
	["leipzig_linden", "SpVgg Lindenstadt", "LIN", Color(0.52, 0.20, 0.62), Color(0.95, 0.95, 0.95), 73.0, 1],
	["koeln_dom", "1. FC Domstadt", "DOM", Color(0.90, 0.42, 0.10), Color(0.95, 0.95, 0.95), 71.0, 2],
	["bremen_weser", "Weser SV", "WES", Color(0.08, 0.48, 0.42), Color(0.95, 0.95, 0.95), 71.0, 2],
	["freiburg_wald", "SC Schwarzwald", "SWA", Color(0.42, 0.08, 0.12), Color(0.12, 0.12, 0.12), 70.0, 2],
	["dresden_elbe", "Elbflorenz 1898", "ELB", Color(0.98, 0.76, 0.05), Color(0.45, 0.10, 0.15), 69.0, 2],
	["rostock_kueste", "Küstenwacht Ostsee", "KUE", Color(0.62, 0.84, 0.95), Color(0.10, 0.20, 0.42), 69.0, 2],
	["nuernberg_burg", "FC Burgstadt", "BUR", Color(0.55, 0.08, 0.16), Color(0.95, 0.95, 0.95), 68.0, 2],
	["kassel_loewen", "Hessen Löwen", "LOE", Color(0.88, 0.20, 0.42), Color(0.95, 0.95, 0.95), 67.0, 2],
	["harz_brocken", "Brocken 04", "BRO", Color(0.36, 0.42, 0.50), Color(0.88, 0.62, 0.12), 66.0, 2],
]
const CUP_ROUNDS := ["Achtelfinale", "Viertelfinale", "Halbfinale", "Finale"]
const CUP_AFTER := [2, 6, 10, 13]      # League matchdays that must be over before each round
const PLACES := 2                      # Clubs going up and down

var clubs: Array[TeamData] = []
var cup := {}                          # {round, fixtures: [{home, away, played, home_goals, away_goals, note, winner}], winner, results}
var season_report: Array[String] = []  # What the season decided, shown until the next one starts
var honours: Array[String] = []        # The user's titles
var user_club_index: int = 0
var current_matchday: int = 1
var total_matchdays: int = 10
var season_year: int = 2026
var schedule: Array = [] # Array of Matchday Arrays: {"home": idx, "away": idx, "played": bool, "home_goals": int, "away_goals": int}
var transfer_market: Array[PlayerData] = []
var training_sessions_left: int = 2

var resting_names := {}                # Surname of a retired player -> {year, first}
var season_news := {}                  # What happened to the squads in the last summer
var migrated := false                  # An old save has just been converted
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
	season_report.clear()
	honours.clear()
	resting_names.clear()
	season_news.clear()
	training_sessions_left = 2
	career_updated.emit()


func _init_default_league() -> void:
	clubs.clear()
	for i in range(CLUBS.size()):
		var c: Array = CLUBS[i]
		var club := TeamData.create_preset_team(c[0], c[1], c[2], c[3], c[4], c[3], c[5], i)
		club.division_tier = c[6]
		if c[6] == 2:
			club.budget = 7000000
		clubs.append(club)


func _init_second_division_and_youth() -> void:
	youth_academy_prospects.clear()
	youth_academy_prospects.append(PlayerData.new("N. Haselsiel (U19)", 31, "MID", 72.0, 74.0, 68.0, 73.0, 74.0, 17))
	youth_academy_prospects.append(PlayerData.new("L. Moorhauer (U19)", 33, "ST", 76.0, 70.0, 74.0, 66.0, 72.0, 18))


func _init_transfer_market() -> void:
	transfer_market.clear()
	var offers := [[19, "ST", 86, 82, 85, 78, 84, 22], [14, "MID", 79, 88, 77, 86, 85, 24], [15, "DEF", 82, 84, 74, 81, 80, 23],
		[21, "ST", 91, 80, 81, 75, 83, 21], [17, "MID", 84, 85, 82, 89, 90, 20], [22, "GK", 70, 85, 72, 80, 78, 25],
		[20, "MID", 87, 83, 80, 88, 92, 21], [24, "DEF", 80, 85, 75, 79, 78, 24], [25, "ST", 78, 74, 77, 70, 74, 19], [26, "DEF", 74, 78, 66, 72, 71, 20]]
	for i in range(offers.size()):
		var o: Array = offers[i]
		transfer_market.append(PlayerData.new(_market_name(i), o[0], o[1], o[2], o[3], o[4], o[5], o[6], o[7]))
	Talents.hand_out(transfer_market)
	for p in transfer_market:
		Generations.give_potential(p)
		p.revalue()


static func _market_name(i: int) -> String:
	return PlayerNames.full(245 + i % 30)


func _generate_schedule() -> void:
	schedule.clear()
	for tier in [1, 2]:
		var indices: Array[int] = []
		for i in range(clubs.size()):
			if clubs[i].division_tier == tier:
				indices.append(i)
		_add_league(indices)
	total_matchdays = schedule.size()
	current_matchday = 1
	cup = {"round": 0, "fixtures": [], "winner": -1, "results": []}
	_draw_cup_round(range(clubs.size()))


# Double round-robin: 14 matchdays for 8 clubs. Both leagues share the matchdays.
func _add_league(indices: Array[int]) -> void:
	var n := indices.size()
	for round_idx in range((n - 1) * 2):
		if schedule.size() <= round_idx:
			schedule.append([])
		# Home and away alternate, the second half of the season is mirrored.
		var flip := (round_idx % (n - 1) % 2 == 1) != (round_idx >= n - 1)
		for i in range(n / 2):
			var c1 := indices[i]
			var c2 := indices[n - 1 - i]
			var turned := flip if i == 0 else ((i % 2 == 1) != (round_idx >= n - 1))
			schedule[round_idx].append({"home": c2 if turned else c1, "away": c1 if turned else c2, "played": false, "home_goals": 0, "away_goals": 0})
		var last := indices[n - 1]
		for k in range(n - 1, 1, -1):
			indices[k] = indices[k - 1]
		indices[1] = last


# ------------------------------------------------------------------ cup

func _draw_cup_round(entrants: Array) -> void:
	entrants = entrants.duplicate()
	entrants.shuffle()
	cup.fixtures = []
	for i in range(0, entrants.size() - 1, 2):
		var a := int(entrants[i])
		var b := int(entrants[i + 1])
		# The lower league plays at home.
		if clubs[b].division_tier > clubs[a].division_tier:
			var t := a
			a = b
			b = t
		cup.fixtures.append({"home": a, "away": b, "played": false, "home_goals": 0, "away_goals": 0, "note": "", "winner": -1, "cup": true})


func cup_round_name() -> String:
	return CUP_ROUNDS[clampi(int(cup.round), 0, 3)]


# The cup round comes before the next league matchday.
func is_cup_due() -> bool:
	var number := int(cup.round)
	return int(cup.winner) < 0 and number < 4 and current_matchday > CUP_AFTER[number]


func _user_cup_fixture() -> Dictionary:
	if is_cup_due():
		for fixture: Dictionary in cup.fixtures:
			if int(fixture.home) == user_club_index or int(fixture.away) == user_club_index:
				return fixture
	return {}


func is_next_match_cup() -> bool:
	return not _user_cup_fixture().is_empty()


func is_in_cup() -> bool:
	if int(cup.winner) >= 0:
		return int(cup.winner) == user_club_index
	return cup.fixtures.any(func(f: Dictionary) -> bool: return int(f.home) == user_club_index or int(f.away) == user_club_index)


func is_cup_final() -> bool:
	return is_next_match_cup() and int(cup.round) == 3


# Plays what is still open in this round and draws the next one.
func _finish_cup_round(summary: Array[String]) -> void:
	var winners: Array = []
	for fixture: Dictionary in cup.fixtures:
		if not fixture.played:
			var goals := simulate_score(clubs[int(fixture.home)], clubs[int(fixture.away)])
			_book_cup(fixture, goals.x, goals.y, "", -1)
		winners.append(int(fixture.winner))
		summary.append("%s %d : %d %s%s" % [clubs[int(fixture.home)].short_name, fixture.home_goals, fixture.away_goals, clubs[int(fixture.away)].short_name, fixture.note])
	cup.results.append({"name": cup_round_name(), "fixtures": cup.fixtures.duplicate(true)})
	if winners.size() == 1:
		cup.winner = winners[0]
		clubs[winners[0]].budget += 3000000
		if winners[0] == user_club_index:
			honours.append("Pokalsieger %d/%02d" % [season_year, (season_year + 1) % 100])
		return
	cup.round = int(cup.round) + 1
	_draw_cup_round(winners)


# winner -1: decided by the goals, or by a drawn lot if they are level.
func _book_cup(fixture: Dictionary, home_goals: int, away_goals: int, note: String, winner: int) -> void:
	fixture.played = true
	fixture.home_goals = home_goals
	fixture.away_goals = away_goals
	if winner < 0:
		winner = int(fixture.home) if home_goals > away_goals else int(fixture.away)
		if home_goals == away_goals:
			winner = int(fixture.home) if randf() < 0.5 else int(fixture.away)
			var losing := randi_range(2, 4)
			note = " n. E. %d:%d" % ([losing + 1, losing] if winner == int(fixture.home) else [losing, losing + 1])
	fixture.winner = winner
	fixture.note = note
	clubs[int(fixture.home)].budget += 300000
	clubs[int(fixture.away)].budget += 300000


# Rounds without the user are played in the background.
func _run_due_cup_rounds(summary: Array[String]) -> void:
	while is_cup_due() and _user_cup_fixture().is_empty():
		_finish_cup_round(summary)


# ------------------------------------------------------------------ results

static func _goals(mean: float) -> int:
	var limit := exp(-clampf(mean, 0.15, 5.0))
	var count := 0
	var product := randf()
	while product > limit and count < 9:
		count += 1
		product *= randf()
	return count


# Who scored in a match that was only calculated? Strikers more often than defenders.
static func _share_goals(club: TeamData, count: int) -> void:
	var chances: Array[float] = []
	var total := 0.0
	for i in range(club.squad.size()):
		var p := club.squad[i]
		var chance: float = {"ST": 10.0, "MID": 4.0, "DEF": 1.0}.get(p.role, 0.0) * pow(p.shot_power / 75.0, 3.0) * (1.0 if i < 11 else 0.25)
		if p.matches_out > 0:
			chance = 0.0
		chances.append(chance)
		total += chance
	for n in range(count):
		var pick := randf() * total
		for i in range(chances.size()):
			pick -= chances[i]
			if pick <= 0.0 and chances[i] > 0.0:
				club.squad[i].goals += 1
				break


# Best scorers of a league: [player, club], most goals first
func top_scorers(tier: int, count: int = 15) -> Array:
	var list := []
	for club in clubs:
		if club.division_tier == tier:
			for p in club.squad:
				if p.goals > 0:
					list.append([p, club])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0].goals > b[0].goals or (a[0].goals == b[0].goals and a[0].player_name < b[0].player_name))
	return list.slice(0, count)


static func simulate_score(home: TeamData, away: TeamData) -> Vector2i:
	var gap := float(home.get_team_rating() - away.get_team_rating())
	return Vector2i(_goals(1.65 + gap * 0.085), _goals(1.35 - gap * 0.085))


func get_user_club() -> TeamData:
	return clubs[clampi(user_club_index, 0, clubs.size() - 1)]


func select_user_club(idx: int) -> void:
	user_club_index = clampi(idx, 0, clubs.size() - 1)
	career_updated.emit()


func get_current_user_fixture() -> Dictionary:
	var cup_match := _user_cup_fixture()
	if not cup_match.is_empty():
		return cup_match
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


# Goals from the user's point of view. A level cup match also needs to know who won the shoot-out.
func record_user_match_and_simulate_rest(user_goals: int, other_goals: int, user_won_shootout: Variant = null, note: String = "", scorers: Variant = null) -> Array[String]:
	var results_summary: Array[String] = []
	if is_season_over():
		start_new_season()
	var cup_match := _user_cup_fixture()
	if not cup_match.is_empty():
		var at_home := int(cup_match.home) == user_club_index
		var winner := -1
		if user_goals == other_goals and user_won_shootout != null:
			winner = user_club_index if user_won_shootout else (int(cup_match.away) if at_home else int(cup_match.home))
		_book_cup(cup_match, user_goals if at_home else other_goals, other_goals if at_home else user_goals, note, winner)
		_finish_cup_round(results_summary)
	else:
		_play_matchday(user_goals, other_goals, results_summary, scorers)

	# One more match served by everybody who is injured or suspended
	for club in clubs:
		for p in club.squad:
			if p.matches_out > 0:
				p.matches_out -= 1
	_run_due_cup_rounds(results_summary)
	if is_season_over() and season_report.is_empty():
		_close_season()
	training_sessions_left = 2
	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	return results_summary


# scorers: PlayerData -> goals of a match that was really played, null if it was only calculated
func _play_matchday(user_goals: int, other_goals: int, summary: Array[String], scorers: Variant = null) -> void:
	for fix: Dictionary in schedule[current_matchday - 1]:
		if fix["played"]:
			continue
		var h_club := clubs[int(fix["home"])]
		var a_club := clubs[int(fix["away"])]
		var goals := simulate_score(h_club, a_club)
		if int(fix["home"]) == user_club_index:
			goals = Vector2i(user_goals, other_goals)
		elif int(fix["away"]) == user_club_index:
			goals = Vector2i(other_goals, user_goals)
		if scorers is Dictionary and user_club_index in [int(fix["home"]), int(fix["away"])]:
			for p: PlayerData in scorers:
				p.goals += int(scorers[p])
		else:
			_share_goals(h_club, goals.x)
			_share_goals(a_club, goals.y)
		for club: TeamData in [h_club, a_club]:
			for i in range(mini(11, club.squad.size())):
				club.squad[i].appearances += 1
		fix["played"] = true
		fix["home_goals"] = goals.x
		fix["away_goals"] = goals.y
		h_club.record_match_result(goals.x, goals.y)
		a_club.record_match_result(goals.y, goals.x)
		# Matchday ticket & broadcast revenue minus weekly squad wages
		var share := 1.0 if h_club.division_tier == 1 else 0.7
		h_club.budget += int((380000 + (150000 if goals.x > goals.y else 60000)) * share) - h_club.get_total_wage_bill()
		a_club.budget += int((280000 + (150000 if goals.y > goals.x else 60000)) * share) - a_club.get_total_wage_bill()
		summary.append("%s %d : %d %s" % [h_club.short_name, goals.x, goals.y, a_club.short_name])
	current_matchday += 1


# ------------------------------------------------------------------ end of the season

func is_season_over() -> bool:
	return current_matchday > schedule.size() and int(cup.get("winner", 0)) >= 0


func _close_season() -> void:
	var first := get_sorted_standings(1)
	var second := get_sorted_standings(2)
	var names := func(list: Array) -> String: return " und ".join(list.map(func(c: TeamData) -> String: return c.team_name))
	season_report = [
		"Deutscher Meister: %s" % first[0].team_name,
		"Pokalsieger: %s" % clubs[int(cup.winner)].team_name,
		"Absteiger: %s" % names.call(first.slice(-PLACES)),
		"Aufsteiger: %s" % names.call(second.slice(0, PLACES))]
	var best := top_scorers(1, 1)
	if not best.is_empty():
		season_report.append("Torschützenkönig: %s (%s), %d Tore" % [best[0][0].player_name, best[0][1].short_name, best[0][0].goals])
	var season := "%d/%02d" % [season_year, (season_year + 1) % 100]
	for tier in [1, 2]:
		var king := top_scorers(tier, 1)
		if not king.is_empty() and king[0][1] == get_user_club():
			honours.append("Torschützenkönig%s %s: %s" % ["" if tier == 1 else " 2. Liga", season, king[0][0].player_name])
	first[0].budget += 5000000
	if first[0] == get_user_club():
		honours.append("Meister " + season)
	elif second[0] == get_user_club():
		honours.append("Meister 2. Liga " + season)


func is_champion() -> bool:
	return is_season_over() and get_sorted_standings()[0] == get_user_club() and get_user_club().division_tier == 1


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
	var tier_before := get_user_club().division_tier
	var down := get_sorted_standings(1).slice(-PLACES)
	var up := get_sorted_standings(2).slice(0, PLACES)
	for club: TeamData in down:
		club.division_tier = 2
	for club: TeamData in up:
		club.division_tier = 1
	season_report.clear()
	season_year += 1
	for c in clubs:
		c.reset_season_stats()
		c.budget += 2500000 if c.division_tier == 1 else 1500000
	season_news = Generations.new(self).summer()
	_generate_schedule()
	training_sessions_left = 2
	save_career(DEFAULT_SAVE_PATH)
	career_updated.emit()
	var tier := get_user_club().division_tier
	var news := " AUFSTIEG in die 1. Liga!" if tier < tier_before else (" Abstieg in die 2. Liga." if tier > tier_before else "")
	return "Neue Saison %d/%d in der %d. Liga.%s" % [season_year, season_year + 1, tier, news]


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


# tier 0: the user's league
func get_sorted_standings(tier: int = 0) -> Array[TeamData]:
	if tier == 0:
		tier = get_user_club().division_tier
	var sorted: Array[TeamData] = []
	for c in clubs:
		if c.division_tier == tier:
			sorted.append(c)
	sorted.sort_custom(func(a: TeamData, b: TeamData) -> bool:
		if a.points != b.points:
			return a.points > b.points
		if a.get_goal_difference() != b.get_goal_difference():
			return a.get_goal_difference() > b.get_goal_difference()
		if a.goals_for != b.goals_for:
			return a.goals_for > b.goals_for
		return clubs.find(a) < clubs.find(b)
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
		"version": "2.0",
		"user_club_index": user_club_index,
		"current_matchday": current_matchday,
		"total_matchdays": total_matchdays,
		"season_year": season_year,
		"training_sessions_left": training_sessions_left,
		"schedule": schedule,
		"clubs": clubs_arr,
		"transfer_market": market_arr,
		"cup": cup,
		"season_report": season_report,
		"honours": honours,
		"resting_names": resting_names,
		"season_news": season_news,
		"generations": true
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

	# Clubs are found by id: older saves had six of them in one league.
	for item in data.get("clubs", []):
		if item is Dictionary:
			for club in clubs:
				if club.team_id == str(item.get("team_id", "")):
					club.load_from_dict(item)
	if data.get("transfer_market") is Array:
		transfer_market.clear()
		for item in data["transfer_market"]:
			if item is Dictionary:
				transfer_market.append(PlayerData.from_dict(item))
		Talents.hand_out(transfer_market)

	season_report.assign(data.get("season_report", []))
	honours.assign(data.get("honours", []))
	resting_names = data.get("resting_names", {}) if data.get("resting_names") is Dictionary else {}
	season_news = data.get("season_news", {}) if data.get("season_news") is Dictionary else {}
	if not data.has("generations"):
		_spread_ages()
	if str(data.get("version", "")) == "2.0" and data.get("schedule") is Array and data.get("cup") is Dictionary:
		schedule = data["schedule"]
		cup = data["cup"]
		total_matchdays = schedule.size()
	else:
		_move_to_new_league()
	career_updated.emit()
	return true


# A career from before 2.0 keeps club, squad and money, and starts a fresh season in the bigger league.
func _move_to_new_league() -> void:
	for c in range(clubs.size()):
		var club := clubs[c]
		club.reset_season_stats()
		club.division_tier = CLUBS[c][6]
		for i in range(club.squad.size()):
			if PlayerNames.is_old(club.squad[i].player_name):
				club.squad[i].player_name = PlayerNames.full(c * 15 + i)
	for i in range(transfer_market.size()):
		if PlayerNames.is_old(transfer_market[i].player_name):
			transfer_market[i].player_name = _market_name(i)
	_generate_schedule()
	season_report = []
	migrated = true


# Careers from before 2.4: nobody was older than 30 and ages were never shown, so they are spread now.
func _spread_ages() -> void:
	for c in range(clubs.size()):
		for i in range(clubs[c].squad.size()):
			var p := clubs[c].squad[i]
			p.age = Generations.starting_age(p, i + c)
			p.revalue()
	for club in clubs:
		for p in club.squad:
			Generations.give_potential(p)
	for p in transfer_market:
		Generations.give_potential(p)
		p.revalue()
