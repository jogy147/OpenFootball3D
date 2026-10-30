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

var squad: Array[PlayerData] = []
var tactical_offsets: Array[Vector3] = []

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
	tactical_offsets = get_default_433_offsets()


static func get_default_433_offsets() -> Array[Vector3]:
	# Normalized offsets for a team attacking in +X direction (centered around X in [-0.46, 0.25] of pitch_length)
	# Multiplied by pitch dimensions at runtime or stored directly in meters for a 60x40 pitch:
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


func get_team_rating() -> int:
	if squad.is_empty():
		return 75
	var total := 0
	var count := mini(11, squad.size())
	for i in range(count):
		total += squad[i].get_overall_rating()
	return int(round(float(total) / float(count)))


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


static func create_preset_team(
	p_id: String,
	p_name: String,
	p_short: String,
	p_primary: Color,
	p_shorts: Color,
	p_socks: Color,
	base_ovr: float,
	name_prefix: String
) -> TeamData:
	var team := TeamData.new(p_id, p_name, p_short, p_primary, p_shorts, p_socks)
	var roles: Array[String] = ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "ST", "ST", "ST"]
	var numbers: Array[int] = [1, 3, 4, 5, 2, 8, 6, 10, 11, 9, 7]
	var surnames: Array[String] = [
		"Lehmann", "Schulz", "Bauer", "Vogel", "Keller",
		"Wagner", "Fischer", "Kroos", "Brandt", "Mueller", "Richter"
	]

	for i in range(11):
		var role := roles[i]
		var spd := base_ovr + (5.0 if role == "ST" else (-4.0 if role == "GK" else 0.0)) + float((i * 3) % 5 - 2)
		var sta := base_ovr + (4.0 if role == "MID" else 0.0) + float((i * 2) % 5 - 2)
		var sht := base_ovr + (6.0 if role == "ST" else (-8.0 if role == "GK" else -1.0)) + float((i * 5) % 5 - 2)
		var pas := base_ovr + (5.0 if role == "MID" else 0.0) + float((i * 7) % 5 - 2)
		var ctl := base_ovr + (4.0 if role != "GK" else -5.0) + float((i * 4) % 5 - 2)
		var p_name_str := "%s %s" % [name_prefix, surnames[i]]
		var age := 20 + ((i * 3) % 11)
		var pd := PlayerData.new(p_name_str, numbers[i], role, spd, sta, sht, pas, ctl, age)
		team.squad.append(pd)

	return team
