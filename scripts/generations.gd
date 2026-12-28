extends RefCounted
class_name Generations
## Between two seasons: the young improve, the old slow down or stop, talents come up.

const SQUAD_LIMIT := 18
const MARKET_SIZE := 10
const NAME_REST := 4          # Seasons before the surname of a retired player comes back
const ATTRIBUTES := ["speed", "stamina", "shot_power", "pass_accuracy", "ball_control"]
# Difference to the overall strength by position, in the order above
const PROFILE := {"GK": [-4.0, 1.0, -8.0, 0.0, -5.0], "DEF": [0.0, 0.0, -1.0, 0.0, 4.0], "MID": [0.0, 4.0, -1.0, 5.0, 4.0], "ST": [5.0, 0.0, 6.0, 0.0, 4.0]}

var career: CareerManager
var _club: TeamData = null    # Whose newcomers get their names now
var _used := {}               # Surnames on duty


func _init(p_career: CareerManager) -> void:
	career = p_career


# ------------------------------------------------------------------ the players

# Keepers mature and age four years later.
static func football_age(p: PlayerData) -> int:
	return p.age - (4 if p.role == "GK" else 0)


# How good can he get? Known for everybody, but only shown for the young.
static func give_potential(p: PlayerData) -> void:
	if p.potential > 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p.player_name + str(p.shirt_number))
	p.potential = clampf(p.strength() + maxf(0.0, 25.0 - football_age(p)) * rng.randf_range(0.2, 1.1), 40.0, 94.0)


# Clubs made before 2.4 had nobody over 30. The spread depends only on the name, so it is the same everywhere.
static func starting_age(p: PlayerData, place: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p.player_name) + 77
	var years := [18, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34]
	var age: int = years[posmod(place * 7 + rng.randi_range(0, 5), years.size())]
	return age + (2 if p.role == "GK" else 0)


static func _change(p: PlayerData) -> float:
	var age := football_age(p)
	var played := clampf(p.appearances / 14.0, 0.0, 1.0)
	if age <= 24:
		var step := (randf_range(1.6, 4.0) if age <= 20 else randf_range(0.8, 2.6)) * lerpf(0.55, 1.2, played)
		return clampf(p.potential - p.strength(), 0.0, step)
	if age <= 30:
		return randf_range(-0.5, 0.6) if p.strength() >= p.potential else randf_range(0.0, 1.0)
	return -randf_range(0.5, 1.5) if age <= 32 else -randf_range(1.2, 2.8)


# One year older. The legs go first, the eye for the pass stays.
static func grow(p: PlayerData) -> int:
	give_potential(p)
	var before := p.get_overall_rating()
	var change := _change(p)
	p.age += 1
	var weights := [1.0, 1.0, 1.0, 1.0, 1.0]
	if change < 0.0 and football_age(p) > 30:
		weights = [1.9, 1.6, 0.9, 0.2, 0.4]
	for i in range(ATTRIBUTES.size()):
		var value: float = p.get(ATTRIBUTES[i])
		p.set(ATTRIBUTES[i], clampf(value + change * weights[i] + randf_range(-0.3, 0.3), 30.0, 99.0))
	p.revalue()
	p.appearances = 0
	p.trend = p.get_overall_rating() - before
	return p.trend


static func stops(p: PlayerData) -> bool:
	var chance: float = {33: 0.12, 34: 0.30, 35: 0.55, 36: 0.80}.get(football_age(p), 0.0 if football_age(p) < 33 else 1.0)
	return randf() < chance


# strength: how good he is now, potential: how good he can get
func create(role: String, age: int, strength: float, potential: float, number: int) -> PlayerData:
	var profile: Array = PROFILE.get(role, PROFILE.MID)
	var mean := 0.0
	for value: float in profile:
		mean += value / 5.0
	var values := []
	for value: float in profile:
		values.append(clampf(strength + value - mean + randf_range(-2.0, 2.0), 30.0, 99.0))
	var p := PlayerData.new(new_name(role), number, role, values[0], values[1], values[2], values[3], values[4], age)
	p.potential = clampf(maxf(potential, strength), 40.0, 94.0)
	p.revalue()
	return p


# ------------------------------------------------------------------ names

# Every recorded surname is there once. A retired player's name rests for a few seasons.
func new_name(role: String) -> String:
	if _used.is_empty():
		_collect_names()
	if _club != null and ClubBook.is_abroad(_club.team_id):
		var free := ClubBook.foreign_names(_club.team_id, role == "GK").filter(func(name: String) -> bool: return not _in_squad(name))
		return "%s. %s" % [PlayerNames.FIRST.pick_random().left(1), free.pick_random()]
	var keeper := role == "GK"
	var fresh: Array[String] = []
	var rested: Array[String] = []
	var tired: Array[String] = []
	for entry in NameCalls.NAMES.split(" "):
		var surname := entry.trim_suffix("*")
		if entry.ends_with("*") != keeper or _used.has(surname) or _in_squad(surname):
			continue
		if not career.resting_names.has(surname):
			fresh.append(surname)
		elif career.season_year - int(career.resting_names[surname].year) >= NAME_REST:
			rested.append(surname)
		else:
			tired.append(surname)
	var pool := fresh if not fresh.is_empty() else (rested if not rested.is_empty() else tired)
	if pool.is_empty():
		# 32 clubs have more players than there are recorded names: a namesake at another club
		pool = ClubBook._recorded(keeper).filter(func(name: String) -> bool: return not _in_squad(name))
	var chosen: String = pool.pick_random()
	if pool == tired: # Then at least the one that has rested longest
		for surname in tired:
			if int(career.resting_names[surname].year) < int(career.resting_names[chosen].year):
				chosen = surname
	_used[chosen] = true
	var before := str(career.resting_names.get(chosen, {}).get("first", ""))
	var first: String = PlayerNames.FIRST.pick_random().left(1)
	while first == before:
		first = PlayerNames.FIRST.pick_random().left(1)
	career.resting_names.erase(chosen)
	return "%s. %s" % [first, chosen]


func _in_squad(surname: String) -> bool:
	return _club != null and _club.squad.any(func(p: PlayerData) -> bool: return NameCalls.surname(p) == surname)


func _collect_names() -> void:
	_used = {"": true}
	for club in career.clubs:
		for p in club.squad:
			_used[NameCalls.surname(p)] = true
	for p in career.transfer_market:
		_used[NameCalls.surname(p)] = true


func _leaves_football(p: PlayerData) -> void:
	var surname := NameCalls.surname(p)
	_used.erase(surname)
	career.resting_names[surname] = {"year": career.season_year, "first": p.player_name.left(1)}


# ------------------------------------------------------------------ the summer break

# The new season has begun already (season_year). Returns what the user should know.
func summer() -> Dictionary:
	_collect_names()
	var news := {"year": career.season_year, "changes": [], "retired": [], "youth": [], "league": []}
	for i in range(career.clubs.size()):
		var mine := i == career.user_club_index
		var club := career.clubs[i]
		var strength := _level(club, i)
		_club = club
		var newcomers: Array[PlayerData] = []
		for k in range(club.squad.size()):
			var p := club.squad[k]
			var old := p.get_overall_rating()
			var step := grow(p)
			if mine and step != 0:
				news.changes.append([p.player_name, p.role, p.age, old, old + step])
			if stops(p):
				_leaves_football(p)
				var text := "%s (%s, %d)" % [p.player_name, p.role, p.age]
				if mine:
					news.retired.append(text)
				elif old >= 80:
					news.league.append("%s hört auf: %s" % [club.short_name, text])
				var talent := _talent(p.role, strength, p.shirt_number)
				club.squad[k] = talent
				if mine:
					newcomers.append(talent)
					news.youth.append(_describe(talent))
				elif talent.potential >= 86.0:
					news.league.append("Riesentalent bei %s: %s" % [club.short_name, _describe(talent)])
		if mine:
			_bench_the_new(club, newcomers)
			_academy(club, strength, news)
		else:
			_let_somebody_go(club, strength)
			_best_line_up(club)
		Talents.hand_out(club.squad, posmod(hash(club.team_id), 5))
	_club = null
	_refresh_market()
	news.changes.sort_custom(func(a: Array, b: Array) -> bool: return int(a[4]) - int(a[3]) > int(b[4]) - int(b[3]))
	return news


static func _describe(p: PlayerData) -> String:
	return "%s (%s, %d)  Stärke %d, kann %d werden" % [p.player_name, p.role, p.age, p.get_overall_rating(), roundi(p.potential)]


# What talents of this club look like: tradition, and a little the league it plays in.
func _level(club: TeamData, index: int) -> float:
	var known: Array = career.tradition(index)
	return float(known[0]) + 2.0 * (int(known[1]) - club.division_tier)


func _talent(role: String, level: float, number: int) -> PlayerData:
	var potential := level + randf_range(-1.0, 7.0)
	if randf() < 0.07:
		potential = level + randf_range(9.0, 14.0) # Once in a while somebody very special
	return create(role, randi_range(17, 19), level - randf_range(4.0, 10.0), potential, number)


# During the season: somebody from the youth team fills a gap.
func call_up(club: TeamData, index: int, role: String) -> PlayerData:
	_club = club
	var talent := _talent(role, _level(club, index), _free_number(club))
	_club = null
	Talents.hand_out([talent] as Array[PlayerData])
	return talent


# A starter has stopped: the best substitute of his position takes over, the newcomer learns on the bench.
static func _bench_the_new(club: TeamData, newcomers: Array[PlayerData]) -> void:
	for i in range(mini(11, club.squad.size())):
		if not club.squad[i] in newcomers:
			continue
		var best := -1
		for j in range(11, club.squad.size()):
			if club.squad[j].role == club.squad[i].role and club.squad[j].get_overall_rating() > club.squad[i].get_overall_rating() and (best < 0 or club.squad[j].get_overall_rating() > club.squad[best].get_overall_rating()):
				best = j
		if best >= 0:
			club.swap_lineup_players(i, best)


# Every summer one talent comes up from the user's own academy.
func _academy(club: TeamData, level: float, news: Dictionary) -> void:
	var talent := _talent(["DEF", "MID", "MID", "ST"].pick_random(), level, _free_number(club))
	if club.squad.size() < SQUAD_LIMIT:
		club.squad.append(talent)
		news.youth.append(_describe(talent))
	else:
		career.transfer_market.append(talent)
		news.youth.append(_describe(talent) + "  –  Kader voll, er steht auf dem Transfermarkt")


static func _free_number(club: TeamData) -> int:
	for number in range(19, 60):
		if not club.squad.any(func(p: PlayerData) -> bool: return p.shirt_number == number):
			return number
	return 60


# Other clubs renew their bench as well.
func _let_somebody_go(club: TeamData, level: float) -> void:
	if randf() > 0.25 or club.squad.size() < 15:
		return
	var weakest := -1
	for j in range(11, club.squad.size()):
		if club.squad[j].age >= 23 and (weakest < 0 or club.squad[j].get_overall_rating() < club.squad[weakest].get_overall_rating()):
			weakest = j
	if weakest < 0:
		return
	var leaving := club.squad[weakest]
	career.transfer_market.append(leaving)
	club.squad[weakest] = _talent(leaving.role, level, leaving.shirt_number)


static func _best_line_up(club: TeamData) -> void:
	var slots := ["GK", "DEF", "DEF", "DEF", "DEF", "MID", "MID", "MID", "ST", "ST", "ST"]
	var left := club.squad.duplicate()
	left.sort_custom(func(a: PlayerData, b: PlayerData) -> bool: return a.get_overall_rating() > b.get_overall_rating())
	var order: Array[PlayerData] = []
	for role: String in slots:
		for p: PlayerData in left:
			if p.role == role:
				order.append(p)
				left.erase(p)
				break
	if order.size() == slots.size():
		for p: PlayerData in left:
			order.append(p)
		club.squad = order


# Some offers go, new ones come; the names of those who go rest.
func _refresh_market() -> void:
	var market := career.transfer_market
	for i in range(market.size() - 1, -1, -1):
		grow(market[i])
		if stops(market[i]) or randf() < 0.22:
			_leaves_football(market[i])
			market.remove_at(i)
	while market.size() > MARKET_SIZE + 4:
		_leaves_football(market[0])
		market.remove_at(0)
	var middle := clampf(career.get_user_club().get_team_rating(), 52.0, 78.0)
	while market.size() < MARKET_SIZE:
		var age := randi_range(18, 31)
		var strength := randf_range(middle - 7.0, middle + 9.0) - (6.0 if age < 21 else 0.0)
		market.append(create(["GK", "DEF", "DEF", "MID", "MID", "ST", "ST"].pick_random(), age, strength,
			strength + maxf(0.0, 25.0 - age) * randf_range(0.4, 1.8), randi_range(19, 40)))
	Talents.hand_out(market)
