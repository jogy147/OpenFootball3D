extends Node
class_name Commentary
## Spoken lines with subtitles. Sound files: assets/audio/kommentar/<key>_<number>.mp3 (or .ogg, .wav). Without a file only the subtitle appears.

const FOLDER := "res://assets/audio/kommentar/"
# key -> [priority, lines...]; a line only interrupts one of lower priority
const LINES := {
	"anpfiff": [2, "Der Ball rollt! Auf geht's!", "Anpfiff! Wir freuen uns auf ein packendes Spiel.", "Und los geht's, das Spiel läuft!"],
	"tor_einfach": [4, "Tor! Der Ball ist drin!", "Tor! Da musste er nur noch einschieben.", "Und da zappelt der Ball im Netz!", "Drin ist das Ding! Aus kürzester Entfernung!"],
	"tor_gut": [4, "Tor! Sauber abgeschlossen!", "Tor! Das hat er richtig gut gemacht!", "Tor! Eiskalt vor dem Kasten!", "Tor! Rein damit! Was für ein Abschluss!"],
	"tor_klasse": [4, "Was für ein Tor! Klasse gemacht!", "Tor! Den hält kein Torwart der Welt!", "Ein richtig schönes Tor! Großartig!", "Tor! Sehen Sie sich das an! Herrlich herausgespielt!"],
	"tor_traum": [4, "Unglaublich! Ein Traumtor!", "Das darf doch nicht wahr sein! Was für ein Hammer!", "Dieses Tor schauen wir uns noch hundert Mal an!", "Tor! Nein! Das gibt es doch nicht! Ich fasse es nicht!"],
	"eigentor": [4, "Oh nein! Ein Eigentor!", "Das tut weh. Ins eigene Netz!"],
	"ausgleich": [4, "Der Ausgleich! Jetzt ist alles wieder offen!", "Tor! Und damit steht es unentschieden!"],
	"parade": [2, "Stark gehalten!", "Der Torwart ist zur Stelle!", "Was für eine Parade!", "Da macht er sich ganz lang!", "Unfassbar! Wie holt er den denn raus?"],
	"knapp": [1, "Das war knapp!", "Knapp vorbei!", "Da fehlten nur ein paar Zentimeter!", "Den hätte er machen können.", "Oh, das gibt es doch nicht! Vorbei!"],
	"ecke": [1, "Es gibt Ecke.", "Eckball. Jetzt wird es gefährlich.", "Alle Großen sind mit aufgerückt."],
	"abseits": [3, "Abseits! Die Fahne ist oben.", "Da stand er einen Schritt zu weit vorn.", "Das war klar im Abseits."],
	"foul": [2, "Foul! Da pfeift der Schiedsrichter.", "Das war zu ungestüm.", "Freistoß. Da kann man nichts sagen.", "Autsch! Das tat schon beim Zuschauen weh."],
	"gelb": [3, "Dafür gibt es die Gelbe Karte!", "Gelb! Da muss er jetzt aufpassen."],
	"rot": [4, "Rot! Er muss vom Platz!", "Platzverweis! Das wird jetzt ganz schwer."],
	"elfmeter": [4, "Elfmeter! Der Schiedsrichter zeigt auf den Punkt!", "Es gibt Strafstoß!"],
	"elfmeter_tor": [4, "Drin! Ganz sicher verwandelt.", "Der Torwart war chancenlos!"],
	"elfmeter_gehalten": [4, "Nicht drin! Unfassbar!", "Verschossen! Das gibt es doch nicht!"],
	"elfmeterschiessen": [4, "Jetzt geht es ins Elfmeterschießen! Nichts für schwache Nerven."],
	"verlaengerung": [4, "Wir gehen in die Verlängerung!", "Neunzig Minuten reichen nicht. Es gibt Verlängerung!"],
	"verletzung": [3, "Er bleibt liegen. Das sieht nicht gut aus.", "Da muss wohl gewechselt werden."],
	"wechsel": [1, "Frische Kräfte kommen ins Spiel.", "Der Trainer reagiert und wechselt."],
	"halbzeit": [4, "Halbzeit! Durchatmen für beide Teams.", "Pause! Die Spieler gehen in die Kabine."],
	"schluss_sieg": [4, "Schluss! Der Sieg ist perfekt!", "Abpfiff! Ein verdienter Erfolg."],
	"schluss_remis": [4, "Abpfiff! Am Ende steht es unentschieden.", "Das war's. Beide Teams teilen sich die Punkte."],
	"pokalsieg": [5, "Der Pokal ist gewonnen! Was für ein Tag!", "Da ist das Ding! Der Pokalsieger steht fest!"],
	"meister": [5, "Die Meisterschaft ist entschieden! Herzlichen Glückwunsch!"],
	"regen": [1, "Es regnet in Strömen. Der Ball wird heute schnell."],
	"schnee": [1, "Fußball im Schnee! Heute wird mit dem orangenen Ball gespielt."],
	"chance": [1, "Jetzt wird es gefährlich!", "Er ist durch! Nur noch der Torwart!", "Da ist Platz!", "Schieß doch! Jetzt schieß doch!"],
}

const PAUSE := 0.3

signal line_spoken(key: String, number: int)

var enabled := true
var voice_enabled := true
var _voice := AudioStreamPlayer.new()
var _label: Label
var _last := {}          # key -> last number
var _priority := 0
var _busy := 0.0
var _quiet := 0.0        # Pause after a line
var _queue: Array[String] = [] # Greeting before kick-off, one after the other
var _wait := 0.0
var _presenting := false
var _follow := ""        # Name to call right after the running line


func _ready() -> void:
	_voice.bus = MatchAudio.BUS
	add_child(_voice)


func attach(hud: Node) -> void:
	_label = Label.new()
	_label.position = Vector2(330, 638)
	_label.size = Vector2(720, 72)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08))
	_label.add_theme_constant_override("outline_size", 8)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_label)


func _process(delta: float) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	if not _queue.is_empty() and _busy <= 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_wait = PAUSE
			_presenting = true
			var key: String = _queue.pop_front()
			var number: int = _last[key]
			speak(key, number)
			_busy = _length(key, number)
			line_spoken.emit(key, number)
			return
	if _busy > 0.0:
		_busy -= delta
		if _busy <= 0.0 and _follow != "":
			var key := _follow
			_follow = ""
			speak(key, 1)
			line_spoken.emit(key, 1)
		elif _busy <= 0.0:
			_priority = 0
			_label.text = ""
			_quiet = 2.5
			_presenting = not _queue.is_empty()


static func entry(key: String) -> Array:
	if key.begins_with("@"): # @tor:Name or @ball:Name
		var call := NameCalls.text(key.get_slice(":", 1), key.get_slice(":", 0).substr(1))
		return [] if call == "" else [4 if key.begins_with("@tor") else 2, call]
	if LINES.has(key) or IntroTexts.LINES.has(key):
		return LINES[key] if LINES.has(key) else IntroTexts.LINES[key]
	var line := ClubBook.line(key)
	return [] if line == "" else [5 if key.begins_with("name_") else 3, line]


# Speaks these lines in a row and returns how many seconds that takes.
func present(keys: Array[String], delay: float) -> float:
	silence()
	if not enabled:
		return 0.0
	_queue = keys.duplicate()
	_wait = delay
	var seconds := delay
	for key in keys:
		# The choice is made now, so that the length is right.
		var number := randi_range(1, entry(key).size() - 1)
		_last[key] = number
		seconds += _length(key, number) + PAUSE
	return seconds


func is_presenting() -> bool:
	return not _queue.is_empty() or _presenting


func is_speaking() -> bool:
	return _voice.playing


func _length(key: String, number: int) -> float:
	var stream := _find(key, number) if voice_enabled else null
	return stream.get_length() if stream != null else 1.4 + str(entry(key)[number]).length() * 0.055


# Calls a player by his name; after a goal it follows the line that is running.
func say_name(data: PlayerData, kind: String) -> bool:
	var name := NameCalls.surname(data)
	var key := "@%s:%s" % [kind, name]
	if entry(key).is_empty() or not enabled:
		return false
	if kind == "tor":
		_follow = key
		return true
	if voice_enabled and _find(key, 1) == null:
		return false
	if _busy > 0.0 or _quiet > 0.0:
		return false
	speak(key, 1)
	line_spoken.emit(key, 1)
	return true


func say(key: String) -> void:
	if entry(key).is_empty():
		return
	var priority: int = entry(key)[0]
	if (_busy > 0.0 and priority <= _priority) or (_quiet > 0.0 and priority < 3):
		return
	var count: int = entry(key).size() - 1
	var number := randi_range(1, count)
	if number == int(_last.get(key, 0)):
		number = number % count + 1
	speak(key, number)
	line_spoken.emit(key, number)


# Exactly this line; the guest of a network match hears the host's choice.
func speak(key: String, number: int) -> void:
	if number < 1 or number >= entry(key).size():
		return
	_last[key] = number
	_priority = entry(key)[0]
	var text: String = entry(key)[number]
	_busy = 1.4 + text.length() * 0.055
	if not enabled:
		return # Only the guest may want to hear it
	if _label != null:
		_label.text = text
	var stream := _find(key, number) if voice_enabled else null
	_voice.stop()
	if stream != null:
		_voice.stream = stream
		_voice.volume_db = MatchAudio.gain_for(stream, -11.0 if _priority >= 4 else -14.5) # Big moments rise above the cheering
		_voice.play()
		_busy = maxf(_busy, stream.get_length() + 0.3)


func _find(key: String, number: int) -> AudioStream:
	var path := FOLDER + "%s_%d" % [key, number]
	if key.begins_with("@"):
		path = NameCalls.file(key.get_slice(":", 1), key.get_slice(":", 0).substr(1))
	for extension in ["mp3", "ogg", "wav"]:
		if ResourceLoader.exists(path + "." + extension):
			return load(path + "." + extension) as AudioStream
	return null


func silence() -> void:
	_queue.clear()
	_follow = ""
	_presenting = false
	_voice.stop()
	_busy = 0.0
	_quiet = 0.0
	_priority = 0
	if _label != null:
		_label.text = ""


func set_mode(index: int) -> void:
	enabled = index < 2
	voice_enabled = index == 0
	if not enabled:
		silence()
