extends RefCounted
class_name Talents
## Every player of a squad has a different speciality. The effects live in player.gd,
## match_events.gd and main.gd; this file only knows names, texts and who may have which.

const ALL := {
	"katze": ["Katze", "Reagiert blitzschnell auf Schüsse"],
	"elferkiller": ["Elfmeterkiller", "Ahnt beim Elfmeter oft die Ecke"],
	"abraeumer": ["Abräumer", "Gewinnt mehr Zweikämpfe"],
	"turm": ["Kopfballturm", "Stark in der Luft, vorne wie hinten"],
	"dauerlaeufer": ["Dauerläufer", "Wird kaum müde"],
	"fair": ["Saubermann", "Foult nur selten"],
	"eisern": ["Eisenmann", "Verletzt sich nie und bleibt robust"],
	"spielmacher": ["Spielmacher", "Pässe kommen genau an"],
	"zauberer": ["Ballzauberer", "Schnell am Ball und schwer zu trennen"],
	"flanke": ["Flankengott", "Ecken und Flanken landen punktgenau"],
	"balldieb": ["Balldieb", "Fängt Pässe ab"],
	"sprinter": ["Sprinter", "Der Schnellste im Team"],
	"knipser": ["Knipser", "Eiskalt vor dem Tor"],
	"fernschuss": ["Fernschütze", "Harte, genaue Schüsse aus der Distanz"],
	"joker": ["Joker", "Dreht auf, wenn er eingewechselt wird"],
}
const BY_ROLE := {
	"GK": ["katze", "elferkiller"],
	"DEF": ["abraeumer", "turm", "dauerlaeufer", "fair", "eisern"],
	"MID": ["spielmacher", "zauberer", "flanke", "balldieb"],
	"ST": ["sprinter", "knipser", "fernschuss", "joker"],
}


static func title(id: String) -> String:
	return ALL[id][0] if ALL.has(id) else ""


static func text(id: String) -> String:
	return ALL[id][1] if ALL.has(id) else ""


# Gives everybody without a speciality one that the squad does not have yet, if possible.
static func hand_out(squad: Array[PlayerData], shift: int = 0) -> void:
	var used := {}
	for p in squad:
		used[p.talent] = true
	for p in squad:
		if ALL.has(p.talent):
			continue
		var pool: Array = BY_ROLE.get(p.role, BY_ROLE["MID"])
		p.talent = pool[(p.shirt_number + shift) % pool.size()]
		for i in range(pool.size()):
			var candidate: String = pool[(i + shift) % pool.size()]
			if not used.has(candidate):
				p.talent = candidate
				break
		used[p.talent] = true
