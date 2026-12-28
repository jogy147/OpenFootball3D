extends Resource
class_name TeamData

@export var team_id: String = "home_fc"
@export var team_name: String = "FC Berlin Blau"
@export var short_name: String = "BER"
@export var primary_color: Color = Color(0.10, 0.35, 0.85)
@export var shorts_color: Color = Color(0.95, 0.95, 0.97)
@export var socks_color: Color = Color(0.10, 0.35, 0.85)
@export var gk_color: Color = Color(0.15, 0.72, 0.30)
@export var budget: int = 12000000
@export var formation_name: String = "4-3-3"
@export var division_tier: int = 1 # 1 = 1. Liga, 2 = 2. Liga (architecture ready for promotion/relegation)

# Squad: index 0..10 = Starting XI (Aufstellung), index 11+ = Bench / Reserves
var squad: Array[PlayerData] = []
var tactical_offsets: Array[Vector3] = []

var form := 0.0        # How the season goes, in points of strength; the same in the league and in the cups

# League Standings Stats
var played: int = 0
var wins: int = 0
var draws: int = 0
var losses: int = 0
var goals_for: int = 0
var goals_against: int = 0
var points: int = 0


func _init(
	p_id: String = "home_fc",
	p_name: String = "FC Berlin Blau",
	p_short: String = "BER",
	p_primary: Color = Color(0.10, 0.35, 0.85),
	p_shorts: Color = Color(0.95, 0.95, 0.97),
	p_socks: Color = Color(0.10, 0.35, 0.85)
) -> void:
	team_id = p_id
	team_name = p_name
	short_name = p_short
	primary_color = p_primary
	shorts_color = p_shorts
	socks_color = p_socks
	tactical_offsets = get_formation_offsets(formation_name)


static func get_default_433_offsets() -> Array[Vector3]:
	return get_formation_offsets("4-3-3")


static func get_formation_offsets(fmt: String) -> Array[Vector3]:
	match fmt:
		"4-4-2":
			return [
				Vector3(-27.5, 0.0, 0.0),    # 0: GK
				Vector3(-19.0, 0.0, -12.5),  # 1: LB
				Vector3(-20.5, 0.0, -4.5),   # 2: CB
				Vector3(-20.5, 0.0, 4.5),    # 3: CB
				Vector3(-19.0, 0.0, 12.5),   # 4: RB
				Vector3(-9.5, 0.0, -12.0),   # 5: LM
				Vector3(-11.0, 0.0, -4.0),   # 6: LCM
				Vector3(-11.0, 0.0, 4.0),    # 7: RCM
				Vector3(-9.5, 0.0, 12.0),    # 8: RM
				Vector3(-2.5, 0.0, -4.5),    # 9: LS (#9)
				Vector3(-2.5, 0.0, 4.5)      # 10: RS
			]
		"3-5-2":
			return [
				Vector3(-27.5, 0.0, 0.0),    # 0: GK
				Vector3(-20.0, 0.0, -8.5),   # 1: LCB
				Vector3(-21.0, 0.0, 0.0),    # 2: CB
				Vector3(-20.0, 0.0, 8.5),    # 3: RCB
				Vector3(-11.0, 0.0, -13.5),  # 4: LWB
				Vector3(-12.0, 0.0, -5.5),   # 5: LCM
				Vector3(-13.5, 0.0, 0.0),    # 6: CDM
				Vector3(-12.0, 0.0, 5.5),    # 7: RCM
				Vector3(-11.0, 0.0, 13.5),   # 8: RWB
				Vector3(-2.5, 0.0, -4.5),    # 9: ST (#9)
				Vector3(-2.5, 0.0, 4.5)      # 10: ST
			]
		_:
			# Default 4-3-3
			return [
				Vector3(-27.5, 0.0, 0.0),    # 0: GK (#1)
				Vector3(-19.0, 0.0, -12.5),  # 1: LB (#3)
				Vector3(-20.5, 0.0, -4.5),   # 2: CB (#4)
				Vector3(-20.5, 0.0, 4.5),    # 3: CB (#5)
				Vector3(-19.0, 0.0, 12.5),   # 4: RB (#2)
				Vector3(-10.0, 0.0, -8.5),   # 5: LCM (#8)
				Vector3(-12.0, 0.0, 0.0),    # 6: CDM (#6)
				Vector3(-10.0, 0.0, 8.5),    # 7: RCM (#10)
				Vector3(-3.0, 0.0, -12.0),   # 8: LW (#11)
				Vector3(-2.0, 0.0, 0.0),     # 9: ST (#9)
				Vector3(-3.0, 0.0, 12.0)     # 10: RW (#7)
			]


func set_formation(new_formation: String) -> void:
	formation_name = new_formation
	tactical_offsets = get_formation_offsets(formation_name)


func swap_lineup_players(idx_a: int, idx_b: int) -> bool:
	if idx_a < 0 or idx_b < 0 or idx_a >= squad.size() or idx_b >= squad.size() or idx_a == idx_b:
		return false
	var temp := squad[idx_a]
	squad[idx_a] = squad[idx_b]
	squad[idx_b] = temp
	return true


# Own line-up and formation, same players
func copy() -> TeamData:
	var other := TeamData.new(team_id, team_name, short_name, primary_color, shorts_color, socks_color)
	other.gk_color = gk_color
	other.division_tier = division_tier
	other.set_formation(formation_name)
	other.squad = squad.duplicate()
	return other


func get_total_wage_bill() -> int:
	var sum_wages := 0
	for p in squad:
		sum_wages += p.wage
	return sum_wages


func get_team_rating() -> int:
	if squad.is_empty():
		return 75
	var total := 0
	var count := mini(11, squad.size())
	for i in range(count):
		total += squad[i].get_overall_rating()
	return int(round(float(total) / float(count)))


# How tired the first eleven is on average (0 fresh to 35)
func tiredness() -> float:
	var sum := 0.0
	var count := mini(11, squad.size())
	for i in range(count):
		sum += squad[i].tired
	return sum / maxf(count, 1)


func get_goal_difference() -> int:
	return goals_for - goals_against


func record_match_result(gf: int, ga: int) -> void:
	played += 1
	goals_for += gf
	goals_against += ga
	if gf > ga:
		wins += 1
		points += 3
	elif gf == ga:
		draws += 1
		points += 1
	else:
		losses += 1


func reset_season_stats() -> void:
	played = 0
	wins = 0
	draws = 0
	losses = 0
	goals_for = 0
	goals_against = 0
	points = 0
	for p in squad:
		p.goals = 0
		p.yellows = 0


func to_dict() -> Dictionary:
	var squad_arr: Array = []
	for p in squad:
		squad_arr.append(p.to_dict())
	return {
		"team_id": team_id,
		"team_name": team_name,
		"short_name": short_name,
		"primary_color": primary_color.to_html(),
		"shorts_color": shorts_color.to_html(),
		"socks_color": socks_color.to_html(),
		"budget": budget,
		"formation_name": formation_name,
		"division_tier": division_tier,
		"played": played,
		"wins": wins,
		"draws": draws,
		"losses": losses,
		"goals_for": goals_for,
		"goals_against": goals_against,
		"points": points,
		"squad": squad_arr
	}


func load_from_dict(d: Dictionary) -> void:
	budget = int(d.get("budget", budget))
	formation_name = str(d.get("formation_name", formation_name))
	division_tier = int(d.get("division_tier", division_tier))
	tactical_offsets = get_formation_offsets(formation_name)
	played = int(d.get("played", 0))
	wins = int(d.get("wins", 0))
	draws = int(d.get("draws", 0))
	losses = int(d.get("losses", 0))
	goals_for = int(d.get("goals_for", 0))
	goals_against = int(d.get("goals_against", 0))
	points = int(d.get("points", 0))
	if d.has("squad") and typeof(d["squad"]) == TYPE_ARRAY:
		var s_arr: Array = d["squad"]
		if not s_arr.is_empty():
			squad.clear()
			for item in s_arr:
				if typeof(item) == TYPE_DICTIONARY:
					squad.append(PlayerData.from_dict(item))
			Talents.hand_out(squad, posmod(hash(team_id), 5))


static func create_preset_team(
	p_id: String,
	p_name: String,
	p_short: String,
	p_primary: Color,
	p_shorts: Color,
	p_socks: Color,
	base_ovr: float,
	club_number: int
) -> TeamData:
	var team := TeamData.new(p_id, p_name, p_short, p_primary, p_shorts, p_socks)
	# 11 Starters + 4 Substitute Bench Players (15-player squad so lineup editing & selling work smoothly)
	var roles: Array[String] = [
		"GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "ST", "ST", "ST",
		"GK", "DEF", "MID", "ST"
	]
	var numbers: Array[int] = [1, 3, 4, 5, 2, 8, 6, 10, 11, 9, 7, 12, 13, 16, 18]
	for i in range(roles.size()):
		var role := roles[i]
		var bench_penalty := -2.0 if i >= 11 else 0.0
		var spd := base_ovr + bench_penalty + (5.0 if role == "ST" else (-4.0 if role == "GK" else 0.0)) + float((i * 3) % 5 - 2)
		var sta := base_ovr + bench_penalty + (4.0 if role == "MID" else 0.0) + float((i * 2) % 5 - 2)
		var sht := base_ovr + bench_penalty + (6.0 if role == "ST" else (-8.0 if role == "GK" else -1.0)) + float((i * 5) % 5 - 2)
		var pas := base_ovr + bench_penalty + (5.0 if role == "MID" else 0.0) + float((i * 7) % 5 - 2)
		var ctl := base_ovr + bench_penalty + (4.0 if role != "GK" else -5.0) + float((i * 4) % 5 - 2)
		var p_name_str := PlayerNames.full(club_number * 15 + i) if club_number < 16 else ClubBook.player_name(club_number, p_id, i, role)
		var pd := PlayerData.new(p_name_str, numbers[i], role, spd, sta, sht, pas, ctl, 25)
		pd.age = Generations.starting_age(pd, i + club_number)
		Generations.give_potential(pd)
		pd.revalue()
		team.squad.append(pd)
	Talents.hand_out(team.squad, posmod(hash(p_id), 5))

	return team
