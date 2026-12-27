extends Node
class_name Commentary
## Spoken lines with subtitles. Sound files: assets/audio/kommentar/<key>_<number>.ogg, own recordings
## as .mp3 with the same name win. Without a file only the subtitle appears.

const FOLDER := "res://assets/audio/kommentar/"
# key -> [priority, lines...]; a line only interrupts one of lower priority
const LINES := {
	"anpfiff": [2, "Der Ball rollt! Auf geht's!", "Anpfiff! Wir freuen uns auf ein packendes Spiel.", "Und los geht's, das Spiel läuft!"],
	"tor_einfach": [4, "Tor! Der Ball ist drin!", "Tor! Da musste er nur noch einschieben.", "Und da zappelt der Ball im Netz!"],
	"tor_gut": [4, "Tor! Sauber abgeschlossen!", "Tor! Das hat er richtig gut gemacht!", "Tor! Eiskalt vor dem Kasten!"],
	"tor_klasse": [4, "Was für ein Tor! Klasse gemacht!", "Tor! Den hält kein Torwart der Welt!", "Ein richtig schönes Tor! Großartig!"],
	"tor_traum": [4, "Unglaublich! Ein Traumtor!", "Das darf doch nicht wahr sein! Was für ein Hammer!", "Dieses Tor schauen wir uns noch hundert Mal an!"],
	"eigentor": [4, "Oh nein! Ein Eigentor!", "Das tut weh. Ins eigene Netz!"],
	"ausgleich": [4, "Der Ausgleich! Jetzt ist alles wieder offen!", "Tor! Und damit steht es unentschieden!"],
	"parade": [2, "Stark gehalten!", "Der Torwart ist zur Stelle!", "Was für eine Parade!", "Da macht er sich ganz lang!"],
	"knapp": [1, "Das war knapp!", "Knapp vorbei!", "Da fehlten nur ein paar Zentimeter!", "Den hätte er machen können."],
	"ecke": [1, "Es gibt Ecke.", "Eckball. Jetzt wird es gefährlich.", "Alle Großen sind mit aufgerückt."],
	"abseits": [3, "Abseits! Die Fahne ist oben.", "Da stand er einen Schritt zu weit vorn.", "Das war klar im Abseits."],
	"foul": [2, "Foul! Da pfeift der Schiedsrichter.", "Das war zu ungestüm.", "Freistoß. Da kann man nichts sagen."],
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
	"chance": [1, "Jetzt wird es gefährlich!", "Er ist durch! Nur noch der Torwart!", "Da ist Platz!"],
}

signal line_spoken(key: String, number: int)

var enabled := true
var voice_enabled := true
var _voice := AudioStreamPlayer.new()
var _label: Label
var _last := {}          # key -> last number
var _priority := 0
var _busy := 0.0
var _quiet := 0.0        # Pause after a line


func _ready() -> void:
	_voice.bus = MatchAudio.BUS
	add_child(_voice)


func attach(hud: Node) -> void:
	_label = Label.new()
	_label.position = Vector2(240, 682)
	_label.size = Vector2(800, 30)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08))
	_label.add_theme_constant_override("outline_size", 8)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_label)


func _process(delta: float) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	if _busy > 0.0:
		_busy -= delta
		if _busy <= 0.0:
			_priority = 0
			_label.text = ""
			_quiet = 2.5


func say(key: String) -> void:
	if not LINES.has(key):
		return
	var priority: int = LINES[key][0]
	if (_busy > 0.0 and priority <= _priority) or (_quiet > 0.0 and priority < 3):
		return
	var count: int = LINES[key].size() - 1
	var number := randi_range(1, count)
	if number == int(_last.get(key, 0)):
		number = number % count + 1
	speak(key, number)
	line_spoken.emit(key, number)


# Exactly this line; the guest of a network match hears the host's choice.
func speak(key: String, number: int) -> void:
	if not LINES.has(key) or number < 1 or number >= LINES[key].size():
		return
	_last[key] = number
	_priority = LINES[key][0]
	var text: String = LINES[key][number]
	_busy = 1.4 + text.length() * 0.055
	if not enabled:
		return # Only the guest may want to hear it
	if _label != null:
		_label.text = text
	var stream := _find("%s_%d" % [key, number]) if voice_enabled else null
	_voice.stop()
	if stream != null:
		_voice.stream = stream
		_voice.volume_db = MatchAudio.gain_for(stream, -15.0)
		_voice.play()
		_busy = maxf(_busy, stream.get_length() + 0.3)


func _find(file: String) -> AudioStream:
	for extension in ["mp3", "ogg", "wav"]:
		if ResourceLoader.exists(FOLDER + file + "." + extension):
			return load(FOLDER + file + "." + extension) as AudioStream
	return null


func silence() -> void:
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
