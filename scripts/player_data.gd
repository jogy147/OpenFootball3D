extends Resource
class_name PlayerData

@export var player_id: String = ""
@export var player_name: String = "Player"
@export var shirt_number: int = 9
@export var role: String = "ST" # GK, DEF, MID, ST
@export var age: int = 23

# Core Football Attributes (1 - 99 scale, FIFA-inspired)
@export var speed: float = 75.0
@export var stamina: float = 78.0
@export var shot_power: float = 76.0
@export var pass_accuracy: float = 75.0
@export var ball_control: float = 75.0

# Career Mode Contract & Development
@export var market_value: int = 1500000
@export var wage: int = 12000
@export var contract_years: int = 3
@export var current_stamina: float = 100.0
@export var xp: float = 0.0
@export var matches_out: int = 0        # Injured or suspended for this many matchdays
@export var out_reason: String = ""
@export var yellows: int = 0            # Yellow cards this season; every fifth costs a match
@export var potential: float = 0.0     # Best strength he can reach, 0: not decided yet
@export var appearances: int = 0       # League matches in the first eleven this season
@export var trend: int = 0             # Change of strength in the last summer
@export var goals: int = 0              # League goals this season
@export var tired: float = 0.0          # Left over from the last matches, 0 to 35
@export var talent: String = ""         # See talents.gd


func _init(
	p_name: String = "Player",
	p_number: int = 9,
	p_role: String = "ST",
	p_speed: float = 75.0,
	p_stamina: float = 78.0,
	p_shot: float = 76.0,
	p_pass: float = 75.0,
	p_control: float = 75.0,
	p_age: int = 23
) -> void:
	player_id = "%s_%d" % [p_name.to_lower().replace(" ", "_"), p_number]
	player_name = p_name
	shirt_number = p_number
	role = p_role
	speed = clampf(p_speed, 30.0, 99.0)
	stamina = clampf(p_stamina, 30.0, 99.0)
	shot_power = clampf(p_shot, 30.0, 99.0)
	pass_accuracy = clampf(p_pass, 30.0, 99.0)
	ball_control = clampf(p_control, 30.0, 99.0)
	age = p_age
	current_stamina = 100.0
	_recalculate_value()


func strength() -> float:
	return (speed + stamina + shot_power + pass_accuracy + ball_control) / 5.0


func get_overall_rating() -> int:
	return roundi(strength())


func _recalculate_value() -> void:
	var ovr := get_overall_rating()
	var age_factor := 1.2 if age <= 24 else (1.0 if age <= 29 else (0.7 if age <= 32 else 0.35))
	# The young are paid for what they may become.
	var promise := 1.0 + clampf(potential - strength(), 0.0, 20.0) * 0.05 if age <= 24 else 1.0
	market_value = int(max(300000.0, pow(maxf(float(ovr - 45), 1.0), 2.65) * 450.0 * age_factor * promise))
	wage = int(max(1500.0, float(market_value) * 0.0006))


func revalue() -> void:
	_recalculate_value()


func apply_training(attribute_name: String, boost: float = 1.5) -> void:
	match attribute_name:
		"speed":
			speed = clampf(speed + boost, 30.0, 99.0)
		"stamina":
			stamina = clampf(stamina + boost, 30.0, 99.0)
		"shot_power":
			shot_power = clampf(shot_power + boost, 30.0, 99.0)
		"pass_accuracy":
			pass_accuracy = clampf(pass_accuracy + boost, 30.0, 99.0)
		"ball_control":
			ball_control = clampf(ball_control + boost, 30.0, 99.0)
		"all":
			speed = clampf(speed + boost * 0.5, 30.0, 99.0)
			stamina = clampf(stamina + boost * 0.5, 30.0, 99.0)
			shot_power = clampf(shot_power + boost * 0.5, 30.0, 99.0)
			pass_accuracy = clampf(pass_accuracy + boost * 0.5, 30.0, 99.0)
			ball_control = clampf(ball_control + boost * 0.5, 30.0, 99.0)
	_recalculate_value()


func to_dict() -> Dictionary:
	return {
		"player_id": player_id,
		"player_name": player_name,
		"shirt_number": shirt_number,
		"role": role,
		"age": age,
		"speed": speed,
		"stamina": stamina,
		"shot_power": shot_power,
		"pass_accuracy": pass_accuracy,
		"ball_control": ball_control,
		"market_value": market_value,
		"wage": wage,
		"contract_years": contract_years,
		"current_stamina": current_stamina,
		"matches_out": matches_out,
		"out_reason": out_reason,
		"yellows": yellows,
		"talent": talent,
		"goals": goals,
		"potential": potential,
		"appearances": appearances,
		"trend": trend,
		"tired": tired
	}


static func from_dict(d: Dictionary) -> PlayerData:
	var p := PlayerData.new(
		str(d.get("player_name", "Player")),
		int(d.get("shirt_number", 9)),
		str(d.get("role", "ST")),
		float(d.get("speed", 75.0)),
		float(d.get("stamina", 75.0)),
		float(d.get("shot_power", 75.0)),
		float(d.get("pass_accuracy", 75.0)),
		float(d.get("ball_control", 75.0)),
		int(d.get("age", 23))
	)
	p.market_value = int(d.get("market_value", p.market_value))
	p.wage = int(d.get("wage", p.wage))
	p.contract_years = int(d.get("contract_years", 3))
	p.current_stamina = float(d.get("current_stamina", 100.0))
	p.matches_out = int(d.get("matches_out", 0))
	p.out_reason = str(d.get("out_reason", ""))
	p.yellows = int(d.get("yellows", 0))
	p.talent = str(d.get("talent", ""))
	p.goals = int(d.get("goals", 0))
	p.potential = float(d.get("potential", 0.0))
	p.appearances = int(d.get("appearances", 0))
	p.trend = int(d.get("trend", 0))
	p.tired = float(d.get("tired", 0.0))
	return p
