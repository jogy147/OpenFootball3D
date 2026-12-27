extends RefCounted

# Godot's standardized joypad mapping supports Xbox 360 and compatible pads.
const DEADZONE := 0.23
const MENU_THRESHOLD := 0.65
var device := -1
var stick := Vector2.ZERO
var held := {}
var trigger := 0.0
var left_trigger := 0.0
var sprint_button := JOY_BUTTON_RIGHT_SHOULDER

func reset(release_device: bool = false) -> void:
	stick = Vector2.ZERO
	held.clear()
	trigger = 0.0
	left_trigger = 0.0
	if release_device:
		device = -1

func accepts(event: InputEvent) -> bool:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	if device == -1:
		if event is InputEventJoypadButton and not event.pressed:
			return false
		if event is InputEventJoypadMotion:
			if event.axis in [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT]:
				if event.axis_value < 0.5:
					return false
			elif event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] or absf(event.axis_value) <= DEADZONE:
				return false
		device = event.device
	return event.device == device

# Returns true only for the initial press, not repeats or releases.
func update(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		var was_pressed := bool(held.get(event.button_index, false))
		held[event.button_index] = event.pressed
		return event.pressed and not was_pressed
	if event is InputEventJoypadMotion:
		match event.axis:
			JOY_AXIS_LEFT_X: stick.x = event.axis_value
			JOY_AXIS_LEFT_Y: stick.y = event.axis_value
			JOY_AXIS_TRIGGER_RIGHT: trigger = clampf(event.axis_value, 0.0, 1.0)
			JOY_AXIS_TRIGGER_LEFT: left_trigger = clampf(event.axis_value, 0.0, 1.0)
	return false

func movement() -> Vector2:
	var dpad := Vector2(
		int(held.get(JOY_BUTTON_DPAD_RIGHT, false)) - int(held.get(JOY_BUTTON_DPAD_LEFT, false)),
		int(held.get(JOY_BUTTON_DPAD_DOWN, false)) - int(held.get(JOY_BUTTON_DPAD_UP, false)))
	if dpad != Vector2.ZERO:
		return dpad.limit_length()
	var magnitude := stick.length()
	if magnitude <= DEADZONE:
		return Vector2.ZERO
	return stick.normalized() * clampf((magnitude - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)

func sprinting() -> bool:
	return bool(held.get(sprint_button, false)) or trigger >= 0.5

# Held for curled shots and chips
func finesse() -> bool:
	return left_trigger >= 0.4

func menu_direction() -> Vector2i:
	var d := movement()
	if maxf(absf(d.x), absf(d.y)) < MENU_THRESHOLD:
		return Vector2i.ZERO
	if absf(d.x) > absf(d.y):
		return Vector2i(int(signf(d.x)), 0)
	return Vector2i(0, int(signf(d.y)))
