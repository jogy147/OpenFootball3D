extends Node3D
class_name Referee
## Render-only referee: follows play at a distance and shows cards. No collision, no influence on the ball.

const Art = preload("res://scripts/football_art.gd")
const SPEED := 4.6

var visual: HumanoidVisual
var card: MeshInstance3D
var card_time := 0.0


func _ready() -> void:
	visual = HumanoidVisual.new()
	add_child(visual)
	# Number 0 leaves the shirt blank.
	visual.apply_kit(Color(0.09, 0.09, 0.11), Color(0.07, 0.07, 0.08), Color(0.09, 0.09, 0.11), 0)
	visual.set_art_variant("Home", "DEF", 1)
	card = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.20, 0.28, 0.02)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = material
	card.mesh = box
	card.position = Vector3(0.0, 2.25, -0.1)
	card.hide()
	add_child(card)
	global_position = Vector3(-3.0, 0.02, -5.0)


func wear(shirt: Color) -> void:
	visual.apply_kit(shirt, Color(0.07, 0.07, 0.08), Color(0.09, 0.09, 0.11), 0)


func follow(ball_position: Vector3, delta: float) -> void:
	# Stay a few metres beside play, on the side away from the TV camera.
	var target := Vector3(clampf(ball_position.x * 0.92, -24.0, 24.0), 0.02, clampf(ball_position.z - 6.0, -17.0, 12.0))
	_walk_to(target, delta, 1.5)


func attend(point: Vector3, delta: float) -> void:
	_walk_to(point + Vector3(1.5, 0.0, -1.2), delta, 0.2)
	if card_time > 0.0:
		card_time -= delta
		_look_at_flat(point, delta)
		card.visible = card_time > 0.0


func show_card(color: Color, seconds: float) -> void:
	(card.mesh as BoxMesh).material.albedo_color = color
	card_time = seconds
	card.show()


func hide_card() -> void:
	card_time = 0.0
	card.hide()


func _walk_to(target: Vector3, delta: float, stop: float) -> void:
	var gap := target - global_position
	gap.y = 0.0
	var speed := 0.0
	if gap.length() > stop:
		speed = minf(SPEED, gap.length() * 1.4)
		global_position += gap.normalized() * speed * delta
		_look_at_flat(target, delta)
	visual.update_animation(delta, speed)


func _look_at_flat(point: Vector3, delta: float) -> void:
	var look := point - global_position
	if Vector2(look.x, look.z).length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(-look.x, -look.z), delta * 6.0)
