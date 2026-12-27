extends RefCounted
class_name PlayerNames
## Invented players. The same club always gets the same names, and no name appears twice in the league.

const FIRST := ["Arne", "Bela", "Carlo", "Deniz", "Emil", "Fiete", "Goran", "Hannes", "Ilja", "Jonte", "Kjell", "Lasse",
	"Milo", "Nevio", "Ole", "Piet", "Quirin", "Rasmus", "Sönke", "Tjark", "Ugo", "Veit", "Wim", "Xaver", "Yunus", "Zeno"]
const START := ["Alt", "Birken", "Dorn", "Eich", "Falken", "Grau", "Hasel", "Iller", "Kron", "Linden", "Moor", "Nebel", "Otter",
	"Quell", "Raben", "Silber", "Tannen", "Ulmen", "Wacker", "Ziegen"]
const END := ["kamp", "brink", "horst", "moser", "stetter", "wieser", "lohe", "rath", "sieker", "hauer", "gruber", "beck", "siel", "ward"]
const ABROAD := ["Adeyoru", "Baltaçoğlu", "Cervantini", "Dragovenko", "Etxebarro", "Fontanelli", "Gudmarsson", "Halilovski", "Ibarrondo",
	"Jankulenko", "Kovarešić", "Lindqvarn", "Mbarendé", "Nakahiro", "Okonjebe", "Petrovanu", "Quintarol", "Radomirski", "Santavira",
	"Tshimbalu", "Uzunkaya", "Villanostra", "Wojtarczyk", "Yamashoro", "Zerbinetti", "Amorinho", "Bjarkason", "Diallovic", "Marchenaud", "Sørvang"]


static func surnames() -> Array[String]:
	var all: Array[String] = []
	for a in START:
		for b in END:
			all.append(a + b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in range(all.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := all[i]
		all[i] = all[j]
		all[j] = t
	return all


# number: position of the player in the whole game (club * 15 + place in the squad)
static func full(number: int) -> String:
	var home := surnames()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + number * 7919
	var first: String = FIRST[rng.randi_range(0, FIRST.size() - 1)]
	# Every eleventh player comes from abroad, each of these names once.
	if number % 11 == 4 and number / 11 < ABROAD.size():
		return "%s. %s" % [first.left(1), ABROAD[number / 11]]
	return "%s. %s" % [first.left(1), home[number % home.size()]]


# Names from versions before 2.0: the same 15 everywhere, or close to real players.
static func is_old(player_name: String) -> bool:
	for old in ["Lehmann", "Schulz", "Bauer", "Vogel", "Keller", "Wagner", "Fischer", "Kroos", "Brandt", "Mueller", "Richter", "Sommer", "Tah", "Goretzka", "Havertz"]:
		if player_name.length() == old.length() + 4 and player_name.ends_with(" " + old):
			return true
	return player_name in ["Lukas Silva", "Mateo Kovac", "David AlabaJr", "Karim AdeyemiX", "Florian WirtzX", "Manuel NeuerJr", "Jamal MusialaX", "Nico SchlotterX"]
