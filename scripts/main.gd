extends Node3D
class_name GameManager

signal score_updated(score_home: int, score_away: int)

var score_home: int = 0
var score_away: int = 0

@onready var pitch: Pitch = $Pitch
@onready var ball: Ball = $Ball
@onready var player: Player = $Player
@onready var camera: FollowCamera = $FollowCamera
@onready var goal_left: GoalDetector = $GoalLeftDetector
@onready var goal_right: GoalDetector = $GoalRightDetector
@onready var score_label: Label = $HUD/ScoreLabel


func _ready() -> void:
	if player != null and ball != null:
		player.ball_ref = ball
	if camera != null and player != null:
		camera.target = player

	if goal_left != null:
		goal_left.goal_scored.connect(_on_goal_scored)
	if goal_right != null:
		goal_right.goal_scored.connect(_on_goal_scored)

	_update_hud()


func _on_goal_scored(scoring_team: String, _goal_name: String) -> void:
	if scoring_team == "Home":
		score_home += 1
	else:
		score_away += 1
	_update_hud()
	reset_positions()


func _update_hud() -> void:
	if score_label != null:
		score_label.text = "OpenFootball3D v0.1 | HOME %d : %d AWAY | [WASD] Move [J] Pass [K] Shoot" % [score_home, score_away]
	score_updated.emit(score_home, score_away)


func reset_positions() -> void:
	if ball != null:
		ball.reset_ball(Vector3(0.0, 0.5, 0.0))
	if player != null:
		player.global_position = Vector3(-2.0, 0.1, 0.0)
		player.velocity = Vector3.ZERO
		player.facing_direction = Vector3(1.0, 0.0, 0.0)
