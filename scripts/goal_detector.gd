extends Area3D
class_name GoalDetector

signal goal_scored(team_id: String, goal_name: String)

@export var defending_team: String = "Away"
@export var scoring_team: String = "Home"


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Ball or body.is_in_group("ball"):
		goal_scored.emit(scoring_team, name)
