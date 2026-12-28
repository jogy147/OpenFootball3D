extends RefCounted
class_name Bindings
## Keys and controller buttons for every action, changeable in the settings.

const ACTIONS := [["up", "Nach oben"], ["down", "Nach unten"], ["left", "Nach links"], ["right", "Nach rechts"], ["sprint", "Sprint"],
	["pass", "Pass"], ["shoot", "Schuss"], ["curl", "Angeschnitten"], ["chip", "Lupfer"], ["tackle", "Zweikampf"], ["jump", "Kopfball"],
	["switch", "Spieler wechseln"], ["next", "Nächster Spieler"], ["coach", "Trainer"], ["style", "Spielweise"]]
const KEYS := [{
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "sprint": [KEY_SHIFT],
	"pass": [KEY_E, KEY_J, KEY_SPACE], "shoot": [KEY_R, KEY_K, KEY_ENTER, KEY_KP_ENTER], "curl": [KEY_X], "chip": [KEY_V],
	"tackle": [KEY_F, KEY_L], "jump": [KEY_C], "switch": [KEY_TAB], "next": [KEY_Q], "coach": [KEY_T], "style": [KEY_G]
}, {
	"up": [KEY_UP], "down": [KEY_DOWN], "left": [KEY_LEFT], "right": [KEY_RIGHT], "sprint": [KEY_ENTER, KEY_KP_ENTER],
	"pass": [KEY_COMMA, KEY_KP_1], "shoot": [KEY_PERIOD, KEY_KP_2], "curl": [KEY_M, KEY_KP_3], "chip": [KEY_N, KEY_KP_4],
	"tackle": [KEY_MINUS, KEY_KP_0], "jump": [KEY_H, KEY_KP_6], "switch": [KEY_B, KEY_KP_5], "next": [], "coach": [], "style": []
}]
# LT together with pass or shoot gives chip and curl; stick and D-pad always steer.
const PAD := {"sprint": JOY_BUTTON_RIGHT_SHOULDER, "pass": JOY_BUTTON_A, "shoot": JOY_BUTTON_B, "tackle": JOY_BUTTON_X, "jump": JOY_BUTTON_Y,
	"switch": JOY_BUTTON_LEFT_SHOULDER, "next": JOY_BUTTON_BACK, "coach": JOY_BUTTON_RIGHT_STICK, "style": JOY_BUTTON_LEFT_STICK}
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_GUIDE: "Xbox", JOY_BUTTON_MISC1: "Share",
	JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2", JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4"}
const KEY_NAMES := {KEY_SPACE: "Leertaste", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_MINUS: "-",
	KEY_CTRL: "Strg", KEY_BACKSPACE: "Rück", KEY_DELETE: "Entf", KEY_INSERT: "Einfg", KEY_HOME: "Pos1", KEY_END: "Ende", KEY_PAGEUP: "Bild↑", KEY_PAGEDOWN: "Bild↓"}

var keys: Array[Dictionary] = []
var pad := {}
var shared_keyboard := false      # Two players at one keyboard: the second one's keys are taken from the first


func _init() -> void:
	reset()


func reset() -> void:
	keys = [KEYS[0].duplicate(true), KEYS[1].duplicate(true)]
	pad = PAD.duplicate()


func action_of(keycode: int, who: int = 0) -> String:
	if who == 0 and shared_keyboard and action_of(keycode, 1) != "":
		return ""
	for action: String in keys[who]:
		if keycode in keys[who][action]:
			return action
	return ""


func is_down(action: String, who: int = 0) -> bool:
	for keycode: int in keys[who][action]:
		if Input.is_key_pressed(keycode) and (who == 1 or not shared_keyboard or action_of(keycode, 1) == ""):
			return true
	return false


func direction(who: int) -> Vector2:
	return Vector2(int(is_down("right", who)) - int(is_down("left", who)), int(is_down("down", who)) - int(is_down("up", who))).limit_length()


func pad_action(button: int, finesse: bool) -> String:
	for action: String in pad:
		if pad[action] == button:
			if finesse:
				return {"pass": "chip", "shoot": "curl"}.get(action, action)
			return action
	return ""


# The new key replaces the old ones; whoever had it before loses it.
func set_key(who: int, action: String, keycode: int) -> void:
	for other: String in keys[who]:
		keys[who][other].erase(keycode)
	keys[who][action] = [keycode]


func set_button(action: String, button: int) -> void:
	for other: String in pad:
		if pad[other] == button:
			pad[other] = pad[action] # Swap, so that no action is left without a button
	pad[action] = button


func key_name(action: String, who: int = 0) -> String:
	var list: Array = keys[who][action]
	if list.is_empty():
		return "–"
	return KEY_NAMES.get(list[0], OS.get_keycode_string(list[0]))


func button_name(action: String) -> String:
	match action:
		"chip": return "LT+" + button_name("pass")
		"curl": return "LT+" + button_name("shoot")
		"up", "down", "left", "right": return "Stick"
	return PAD_NAMES.get(pad.get(action, -1), "Taste %d" % int(pad.get(action, -1)))


# "{shoot} Schuss" becomes "[R] Schuss" or "[B] Schuss"; {move} is the way to steer.
func fill(text: String, for_pad: bool, who: int = 0) -> String:
	for entry: Array in ACTIONS:
		var tag := "{%s}" % entry[0]
		if tag in text:
			text = text.replace(tag, "[%s]" % (button_name(entry[0]) if for_pad else key_name(entry[0], who)))
	if "{move}" in text:
		var arrows := key_name("up", who) + key_name("left", who) + key_name("down", who) + key_name("right", who)
		text = text.replace("{move}", "Stick" if for_pad else arrows)
	if "{skip}" in text:
		text = text.replace("{skip}", "[A / B / Start]" if for_pad else "[Leertaste / Enter]")
	return text


func store(config: ConfigFile) -> void:
	config.set_value("keys", "first", keys[0])
	config.set_value("keys", "second", keys[1])
	config.set_value("keys", "pad", pad)


func restore(config: ConfigFile) -> void:
	for who in 2:
		var stored: Variant = config.get_value("keys", ["first", "second"][who], null)
		if stored is Dictionary:
			for action: String in keys[who]:
				if stored.get(action) is Array and stored[action].all(func(k: Variant) -> bool: return k is int):
					keys[who][action] = stored[action].duplicate()
	var buttons: Variant = config.get_value("keys", "pad", null)
	if buttons is Dictionary:
		for action: String in pad:
			if buttons.get(action) is int:
				pad[action] = buttons[action]
