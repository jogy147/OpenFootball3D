extends RefCounted
class_name NameCalls
## What the commentator says about single players. One recording per surname:
## assets/audio/namen/<surname>_tor.mp3 after a goal, <surname>_ball.mp3 on a run or, for keepers, after a save.

const FOLDER := "res://assets/audio/namen/"
const GOAL := ["{n}! {n} war das!", "Der Torschütze: {n}!", "{n}! Was für ein Mann!", "{n} macht ihn rein!", "Und es ist {n}!"]
const RUN := ["Jetzt {n}!", "{n} zieht los!", "{n} ist durch!", "Da ist {n}!"]
const SAVE := ["{n}! Was für ein Torwart!", "Stark, {n}!", "{n} hält ihn!"]
const LETTERS := {"ç": "c", "é": "e", "ć": "c", "ğ": "g", "š": "s", "ø": "o", "ü": "u", "ö": "o", "ä": "a"}
# In the order of the recordings, * marks keepers
const NAMES := "Kronrath* Altward Ziegengruber Quellstetter Adeyoru Otterward Birkenmoser Dorngruber Illerbrink Rabenhauer Moorhauer Moormoser* Silberwieser " \
	+ "Wackerhorst Altmoser Baltaçoğlu* Illerrath Rabenkamp Tannenstetter Quellkamp Birkenhorst Lindenstetter Illerkamp Graurath Altsieker Illermoser " \
	+ "Cervantini* Birkenbrink Wackerrath Tannenmoser Nebelkamp* Falkengruber Nebelbrink Kronbrink Lindenlohe Ulmensiel Quellbeck Dragovenko Falkenmoser " \
	+ "Dornwieser Tannenrath Eichmoser* Kronward Tannenlohe Ziegenhauer Falkenbrink* Nebelgruber Rabenbrink Etxebarro Haselkamp Quellsiel Birkenbeck Illerward " \
	+ "Nebelsiel Quellhauer Quellgruber Haselsieker* Wackerbeck Rabensieker Fontanelli Wackersiel* Eichgruber Silberbrink Lindenhorst Birkenhauer Birkensieker " \
	+ "Haselmoser Eichlohe Moorrath Silberbeck Gudmarsson Eichsieker* Moorward Ulmenlohe Nebelward Ottergruber* Dornlohe Ziegenhorst Falkenhorst Ulmenbrink " \
	+ "Haselstetter Halilovski Falkenkamp Altsiel Birkenlohe Otterhauer Nebelhorst* Nebelbeck Quelllohe Moorsiel Silbersieker* Wackerstetter Ibarrondo " \
	+ "Nebelstetter Grauhorst Silberrath Ottermoser Ulmenmoser Otterkamp Birkenrath Illerhauer Illerbeck* Quellhorst Jankulenko Silberhorst Grauward* Altbrink " \
	+ "Eichsiel Silberstetter Quellmoser Quellwieser Tannenkamp Quellbrink Rabensiel Kovarešić Haselhorst Graubeck* Tannenhorst Falkenwieser Ziegenward " \
	+ "Lindenbrink* Ulmenhauer Altlohe Ulmenrath Falkenstetter Lindqvarn Illerstetter Moorlohe Illersiel Dornsieker Ziegenmoser Graustetter* Wackergruber " \
	+ "Ziegenbrink Wackermoser Lindenwieser* Mbarendé Dornward Birkenwieser Falkenrath Falkenhauer Birkengruber Wackerhauer Ziegenkamp Altgruber Birkenkamp " \
	+ "Altwieser* Nakahiro Birkenstetter Falkenward Moorwieser* Lindenkamp Lindensiel Haselgruber Birkenward Ulmenward Ziegenstetter Eichstetter Okonjebe " \
	+ "Dornkamp Altstetter Hasellohe* Tannenbrink Nebelwieser Silbermoser Graulohe* Ulmensieker Eichwieser Dornbeck Petrovanu Tannenbeck Kronkamp Otterhorst " \
	+ "Silberhauer Haselhauer Moorhorst Kronhorst* Dornhauer Ulmenhorst Rabenstetter Quintarol* Eichrath Ulmenbeck Otterbeck Falkensiel Silberlohe " \
	+ "Ulmenstetter Tannensiel Moorsieker Nebelsieker Graubrink Radomirski* Wackerwieser Altrath Nebelrath Lindenhauer* Kronmoser Illergruber Rabenwieser " \
	+ "Wackerbrink Althauer Lindengruber Santavira Altbeck Graugruber Illerlohe Lindenbeck* Otterlohe Nebellohe Kronwieser Wackersieker* Ziegensiel " \
	+ "Lindenmoser Tshimbalu Rabenward Lindenrath Dornhorst Ziegenlohe Silbergruber Otterwieser Illerwieser Ulmenwieser* Rabengruber Eichhauer Uzunkaya " \
	+ "Krongruber* Birkensiel Rabenrath Tannensieker Graukamp Haselsiel Haselward Falkensieker Kronhauer Otterrath Villanostra Dornstetter* Illerhorst " \
	+ "Wackerlohe Otterstetter Kronsieker Wojtarczyk Altkamp Rabenhorst Althorst Haselwieser* Moorbeck Moorstetter Lindensieker Tannengruber" \
	+ " Diallovic Moorkamp Moorbrink* Rabenmoser Grausiel Silberward Ziegenrath Silbersiel Dornrath* Otterbrink Dornbrink Eichward Ziegenbeck Yamashoro Silberkamp* Illersieker Wackerward Tannenward Dornsiel Moorgruber Sørvang* Nebelhauer Ottersiel Ulmengruber Zerbinetti Eichhorst Wackerkamp* Graumoser Ziegensieker Haselbrink Grauwieser Tannenwieser Grausieker* Haselbeck Tannenhauer Amorinho Quellward Quellrath Grauhauer* Ulmenkamp Ziegenwieser Ottersieker Marchenaud Kronstetter Nebelmoser* Eichbrink Bjarkason Kronlohe Quellsieker Lindenward Falkenlohe* Eichkamp Rabenlohe Rabenbeck Eichbeck Kronsiel Kronbeck* Haselrath Falkenbeck Dornmoser"

# The players from abroad, three keepers and 17 others for each language (see club_book.gd)
const FOREIGN := {
	"es": "Valderanza* Montillosa* Castrueda* Sierralta Torremonda Olmedaro Ribanera Alamondo Castaverde Montarrubio Valdecera Riberando Torralvez Sierrondo Olmarenas Castellanera Montovalle Alamedez Valerondo Ribaltos",
	"en": "Ashworthy* Blackmere* Stonecombe* Woodbridger Northley Hillsworth Marshcombe Fairbridge Blackley Stonemere Ashcombe Woodworth Northmere Hillbridge Marshworth Fairley Blackcombe Stonebridger Ashmere Woodcombe",
	"fr": "Beaurivage* Montclairon* Rochefontaine* Valcourtin Boisclair Hautrive Fontbeau Clairmontel Beauchampart Montrivel Rochelieu Valfortin Boisrivard Hautchamp Fontcourt Clairvaleur Beaufontan Montboisier Rochevallon Valbeaumont",
	"it": "Bellandri* Montarosso* Castellucci* Fiorecchi Roveretti Santandri Vallarosso Pellucci Bellecchi Monterucci Castarosso Fiorandri Rovarosso Santecchi Vallucci Pellandri Fiorucci Montandri Rovecchi Bellarosso",
	"pt": "Alvadouro* Carvelhosa* Ribeiral* Santadouro Olivado Pinhelal Ferradosa Mourelhal Alvelosa Carvadouro Ribeirado Santelhal Oliveiral Pinhadouro Ferreiral Mouradosa Alvinhal Carvinhosa Pinheirado Ferradouro",
	"nl": "Waterstra* Dijkhuis* Molenman* Veldstra Zandhuis Kerksma Brugman Hoekstraat Watersma Dijkman Molensma Veldhuis Zandstra Kerkhuis Brugstra Hoeksma Waterhuis Dijksma Molenstra Veldsma",
	"tr": "Demirsoy* Yildirkan* Karataner* Aksoyer Güntaner Taskanat Denizsoy Bozdagli Demirtan Yildizsoy Karadenizli Aktaner Günsoylu Tasdemiroglu Denizkan Bozyeller Demirkanat Karasoylu Akyelken Güneskan",
	"at": "Almbichler* Koglreiter* Steininger* Waldegger Brandreiter Hofbichler Bergnerer Moosegger Almreiter Koglbichler Steinegger Waldbichler Brandegger Hofreiter Bergbichler Moosreiter Almegger Koglinger Steinreiter Waldinger",
}


static var _index := {}


static func number_of(surname: String) -> int:
	if _index.is_empty():
		var list := NAMES.split(" ")
		for i in range(list.size()):
			_index[list[i].trim_suffix("*")] = i if not list[i].ends_with("*") else -i - 1
		var next := list.size()
		for language: String in FOREIGN:
			for name: String in FOREIGN[language].split(" "):
				_index[name.trim_suffix("*")] = next if not name.ends_with("*") else -next - 1
				next += 1
	return _index.get(surname, 9999)


static func surname(data: PlayerData) -> String:
	return data.player_name.get_slice(" ", 1) if data != null and " " in data.player_name else ""


static func is_keeper(name: String) -> bool:
	return number_of(name) < 0


static func text(name: String, kind: String) -> String:
	var i := number_of(name)
	if i == 9999:
		return ""
	var list: Array = GOAL if kind == "tor" else (SAVE if i < 0 else RUN)
	return str(list[(i if i >= 0 else -i - 1) % list.size()]).replace("{n}", name)


static func file(name: String, kind: String) -> String:
	var result := ""
	for letter in name.to_lower():
		letter = LETTERS.get(letter, letter)
		if letter >= "a" and letter <= "z":
			result += letter
	return FOLDER + result + "_" + kind
