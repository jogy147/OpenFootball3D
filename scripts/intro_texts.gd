extends RefCounted
class_name IntroTexts
## What the commentator says while the camera flies over the stadium. The stories are invented, like the clubs.
## Same layout as Commentary.LINES: key -> [priority, lines...]

const LINES := {
	"gruss_liga": [3, "Einen wunderschönen guten Tag, liebe Fußballfreunde, und herzlich willkommen zum Ligaspiel!", "Hallo und herzlich willkommen! Schauen Sie sich dieses Stadion an, was für eine Kulisse!", "Es ist Spieltag! Schön, dass Sie dabei sind, das wird ein Fußballfest!"],
	"gruss_freundschaft": [3, "Herzlich willkommen zum Freundschaftsspiel! Aber geschenkt wird sich hier heute nichts, das kann ich Ihnen versprechen.", "Hallo zusammen! Es geht nur um die Ehre, und das ist ja bekanntlich das Wichtigste."],
	"gruss_pokal": [3, "Pokalabend, liebe Fußballfreunde! Heute gibt es kein Morgen: Wer verliert, ist raus!", "Willkommen im Pokal! Und der hat ja bekanntlich seine eigenen Gesetze."],
	"gruss_finale": [5, "Das ist er, der Tag, von dem alle geträumt haben! Willkommen zum Pokalfinale! Und das sind die Finalisten:"],
	"gruss_koenigsklasse": [3, "Flutlicht an, Gänsehaut an! Das ist die Königsklasse, die Besten aus ganz Europa!", "Königsklasse, liebe Fußballfreunde! Auf diese Abende arbeitet ein Verein ein ganzes Jahr lang hin."],
	"hinspiel_heim": [3, "Das erste Duell in dieser Saison ging an die Gastgeber. Die Gäste haben also noch eine Rechnung offen."],
	"hinspiel_gast": [3, "Das erste Duell in dieser Saison haben die Gäste gewonnen. Das wollen die Hausherren heute geraderücken!"],
	"hinspiel_remis": [3, "Im ersten Duell dieser Saison gab es keinen Sieger. Höchste Zeit, das zu klären!"],
	"duell": [3,
		"An das letzte Duell der beiden erinnern sich alle: Der Ball platzte beim Schuss, und die Hülle flog ins Tor. Gezählt hat es nicht.",
		"Beim letzten Mal fiel hier in der Nachspielzeit das Flutlicht aus. Als es wieder anging, lag der Ball im Netz. Wer geschossen hat, weiß bis heute keiner.",
		"Vor Jahren haben sich die beiden Kapitäne vor dem Anpfiff umarmt. Nach dem Abpfiff übrigens nicht mehr.",
		"Das letzte Spiel zwischen beiden endete vier zu vier. Nach einem vier zu null zur Halbzeit!",
		"Einmal liefen beide Mannschaften in denselben Trikots auf. Gespielt wurde dann mit gelben Leibchen.",
		"Bei ihrem letzten Treffen traf ein Torwart aus siebzig Metern. Mit Rückenwind, sagt der andere Torwart."],
	"heim_berlin_blau": [3, "Der FC Berlin Blau bittet zum Tanz, hier in der Spree-Arena!"],
	"heim_muenchen_rot": [3, "Der SC München Rot empfängt heute in der Alpenblick-Arena, und das Panorama gibt es gratis dazu!"],
	"heim_hamburg_nord": [3, "Der SV Hamburg Nord lädt ein ins Hafenstadion. Die Schiffshörner haben Sie sicher schon gehört!"],
	"heim_dortmund_gold": [3, "Der BV Westfalen Gold ist der Hausherr hier im Zechenpark. Lauter wird es nirgends!"],
	"heim_rhein_gruen": [3, "Der VfL Rhein Grün empfängt im Waldstadion am Rhein, mitten im Grünen!"],
	"heim_frankfurt_adler": [3, "Die SG Main Adler bittet in den Skyline-Park, hoch über den Dächern der Stadt!"],
	"heim_stuttgart_neckar": [3, "Der TSV Neckar Weiß spielt zu Hause am Neckarblick, zwischen Fluss und Weinbergen!"],
	"heim_leipzig_linden": [3, "Die SpVgg Lindenstadt empfängt im Lindenhain, und hier ist heute alles lila!"],
	"heim_koeln_dom": [3, "Der 1. FC Domstadt ruft ins Domblick-Stadion, und die ganze Stadt ist auf den Beinen!"],
	"heim_bremen_weser": [3, "Der Weser SV ist Gastgeber am Weserwehr. Hier riecht es nach Fluss und nach Bratwurst!"],
	"heim_freiburg_wald": [3, "Der SC Schwarzwald empfängt im Tannenkessel, ringsum nichts als Wald!"],
	"heim_dresden_elbe": [3, "Elbflorenz 1898 spielt daheim in der Elbufer-Arena, ganz in Gelb!"],
	"heim_rostock_kueste": [3, "Die Küstenwacht Ostsee empfängt im Leuchtturmstadion, und der Wind spielt hier immer mit!"],
	"heim_nuernberg_burg": [3, "Der FC Burgstadt verteidigt heute seinen Burggraben. Die Zugbrücke ist unten!"],
	"heim_kassel_loewen": [3, "Die Hessen Löwen empfangen in der Löwengrube. Freiwillig geht da keiner rein!"],
	"heim_harz_brocken": [3, "Brocken 04 bittet auf den Hexentanzplatz, das höchste Stadion der Liga!"],
	"gast_berlin_blau": [3, "Und zu Gast ist der FC Berlin Blau, die Hauptstädter!"],
	"gast_muenchen_rot": [3, "Und zu Gast ist der SC München Rot. Die kommen selten, um zu verlieren!"],
	"gast_hamburg_nord": [3, "Und zu Gast ist der SV Hamburg Nord. Moin zusammen!"],
	"gast_dortmund_gold": [3, "Und zu Gast ist der BV Westfalen Gold, mit einem ganzen Sonderzug voller Fans!"],
	"gast_rhein_gruen": [3, "Und zu Gast ist der VfL Rhein Grün, immer für eine Überraschung gut!"],
	"gast_frankfurt_adler": [3, "Und zu Gast ist die SG Main Adler, bissig wie eh und je!"],
	"gast_stuttgart_neckar": [3, "Und zu Gast ist der TSV Neckar Weiß, technisch immer eine Augenweide!"],
	"gast_leipzig_linden": [3, "Und zu Gast ist die SpVgg Lindenstadt, jung, schnell und frech!"],
	"gast_koeln_dom": [3, "Und zu Gast ist der 1. FC Domstadt, mit den sangesfreudigsten Fans im Land!"],
	"gast_bremen_weser": [3, "Und zu Gast ist der Weser SV, norddeutsch, trocken und gefährlich!"],
	"gast_freiburg_wald": [3, "Und zu Gast ist der SC Schwarzwald. Laufen können die, neunzig Minuten lang!"],
	"gast_dresden_elbe": [3, "Und zu Gast ist Elbflorenz 1898, der Traditionsklub von der Elbe!"],
	"gast_rostock_kueste": [3, "Und zu Gast ist die Küstenwacht Ostsee. Denen ist kein Wetter zu schlecht!"],
	"gast_nuernberg_burg": [3, "Und zu Gast ist der FC Burgstadt, eine Abwehr wie eine Festung!"],
	"gast_kassel_loewen": [3, "Und zu Gast sind die Hessen Löwen, und die haben Hunger mitgebracht!"],
	"gast_harz_brocken": [3, "Und zu Gast ist Brocken 04, die Kletterer aus dem Harz!"],
	"name_berlin_blau": [5, "Der FC Berlin Blau!"],
	"name_muenchen_rot": [5, "Der SC München Rot!"],
	"name_hamburg_nord": [5, "Der SV Hamburg Nord!"],
	"name_dortmund_gold": [5, "Der BV Westfalen Gold!"],
	"name_rhein_gruen": [5, "Der VfL Rhein Grün!"],
	"name_frankfurt_adler": [5, "Die SG Main Adler!"],
	"name_stuttgart_neckar": [5, "Der TSV Neckar Weiß!"],
	"name_leipzig_linden": [5, "Die SpVgg Lindenstadt!"],
	"name_koeln_dom": [5, "Der 1. FC Domstadt!"],
	"name_bremen_weser": [5, "Der Weser SV!"],
	"name_freiburg_wald": [5, "Der SC Schwarzwald!"],
	"name_dresden_elbe": [5, "Elbflorenz 1898!"],
	"name_rostock_kueste": [5, "Die Küstenwacht Ostsee!"],
	"name_nuernberg_burg": [5, "Der FC Burgstadt!"],
	"name_kassel_loewen": [5, "Die Hessen Löwen!"],
	"name_harz_brocken": [5, "Brocken 04!"],
	"story_berlin_blau": [3, "Die Berliner haben ihr letztes Heimspiel in der fünfundneunzigsten Minute gedreht. Der Torschütze hatte da nur noch einen Schuh an!", "Bei den Berlinern kam der Mannschaftsbus einmal nicht durch den Verkehr. Die Elf fuhr mit der U-Bahn und gewann drei zu null."],
	"story_muenchen_rot": [3, "Die Münchner haben letztes Jahr elf Spiele in Folge gewonnen. Im zwölften trafen sie viermal, leider zweimal ins eigene Tor.", "Der Zeugwart der Münchner vergaß einmal die Stollenschuhe. Gewonnen haben sie trotzdem, in Turnschuhen!"],
	"story_hamburg_nord": [3, "In Hamburg schoss ein Verteidiger den Ball mal aus dem Stadion direkt auf ein Containerschiff. Der Ball ist jetzt in Singapur.", "Die Hamburger spielten einmal im dichten Nebel. Der Torwart merkte erst in der Kabine, dass Schluss war."],
	"story_dortmund_gold": [3, "Bei den Westfalen traf ein Achtzehnjähriger im ersten Spiel gleich dreimal. Am nächsten Morgen schrieb er eine Mathearbeit.", "Die Westfalen lagen hier schon null zu drei zurück, zehn Minuten vor Schluss. Am Ende stand es vier zu drei!"],
	"story_rhein_gruen": [3, "Beim VfL lief mal ein Reh aufs Spielfeld. Es dribbelte an drei Mann vorbei, sagen die Fans.", "Die Rheinländer retteten sich einst am letzten Spieltag mit einem Tor vom eigenen Torwart. Per Kopf!"],
	"story_frankfurt_adler": [3, "Die Adler haben einmal ein ganzes Pokalspiel lang nur gemauert und dann vierzehn Elfmeter verwandelt.", "Ihr Kapitän spielte schon mit gebrochener Nase, verlorenem Zahn und einem Grinsen. Alles im selben Spiel."],
	"story_stuttgart_neckar": [3, "Beim TSV gab es mal ein Tor nach fünfunddreißig Pässen am Stück. Der Trainer schimpfte trotzdem: einer zu viel!", "Die Weißen gewannen einst eine Schlammschlacht. Nach dem Spiel erkannte sie keiner mehr, die eigene Mutter nicht."],
	"story_leipzig_linden": [3, "Die Lindenstädter waren vor ein paar Jahren noch ein Thekenteam. Und jetzt schauen Sie sich das hier an!", "Bei Lindenstadt traf ein Einwechselspieler nach sieben Sekunden. Seine Trainingsjacke hatte er da noch an."],
	"story_koeln_dom": [3, "Die Domstädter feiern sogar Unentschieden wie eine Meisterschaft. Warten Sie mal ab, was bei einem Sieg los ist!", "In der Domstadt wurde mal ein Spiel unterbrochen, weil die ganze Kurve schunkelte und der Platzwart mitmachte."],
	"story_bremen_weser": [3, "Beim Weser SV stand der Rasen einmal knöcheltief unter Wasser. Das Siegtor kam per Schwimmzug.", "Der Weser SV drehte ein Spiel nach einer Kabinenpredigt, die man noch auf dem Parkplatz hören konnte."],
	"story_freiburg_wald": [3, "Die Schwarzwälder trainieren am Berg. Bergauf! Und in der Schlussviertelstunde merkt man das.", "Im Tannenkessel landete der Ball einmal in einer Tanne. Der Linksaußen kletterte hoch und holte ihn persönlich."],
	"story_dresden_elbe": [3, "Bei Elbflorenz trafen schon Opa, Vater und Sohn. Drei Generationen, dreimal in den Winkel!", "Ihr Aufstieg gelang in der letzten Sekunde der Saison. Die Stadt hat drei Tage nicht geschlafen."],
	"story_rostock_kueste": [3, "Bei Windstärke acht verwandelte die Küstenwacht mal eine Ecke direkt. Gezielt hatte der Schütze auf den Mitspieler!", "Ihr Torwart arbeitete früher auf einem Kutter. Der hält alles fest, was glitschig ist."],
	"story_nuernberg_burg": [3, "Der FC Burgstadt blieb einmal neun Spiele ohne Gegentor. Der Torwart hat in der Zeit angeblich ein Buch gelesen.", "Burgstadt ist schon so oft ab- und aufgestiegen, der Fahrstuhl im Stadion trägt das Vereinswappen."],
	"story_kassel_loewen": [3, "Die Löwen warfen im Pokal einmal gleich drei Favoriten raus. Da war das Gebrüll bis ins Nachbarland zu hören!", "Ihr Stürmer hat mal gewettet, dass er mit links trifft. Er traf zweimal, und der Zeugwart musste Tango tanzen."],
	"story_harz_brocken": [3, "Bei Brocken 04 war es einmal so neblig, dass das Siegtor erst nach dem Duschen bestätigt wurde.", "Die Mannschaft vom Brocken reist gern mit der Dampflok an. Pünktlich war sie noch nie, gefährlich immer."],
}


# Keys in the order they are spoken
static func program(game: GameManager) -> Array[String]:
	var host: String = game.team_of(game.venue_side).team_id
	var guest: String = game.team_of("Away" if game.venue_side == "Home" else "Home").team_id
	var result: Array[String] = []
	var euro := not game.is_friendly_match and game.career.is_next_match_euro()
	if not game.is_friendly_match and game.career.is_cup_final():
		result.assign(["gruss_finale", "name_" + host, "name_" + guest])
	else:
		result.append("gruss_" + ("freundschaft" if game.is_friendly_match else ("koenigsklasse" if euro else ("pokal" if game.knockout else "liga"))))
		result.append_array(["heim_" + host, "gast_" + guest] as Array[String])
	var earlier := "" if game.is_friendly_match or game.knockout or euro else _first_leg(game.career)
	if earlier != "":
		result.append(earlier)
	else:
		result.append(["duell", "story_" + host, "story_" + guest].pick_random())
	return result.filter(func(key: String) -> bool: return not Commentary.entry(key).is_empty())


# The true result of this season's first match between the two
static func _first_leg(career: CareerManager) -> String:
	var now := career.get_current_user_fixture()
	if now.is_empty():
		return ""
	for number in range(mini(career.current_matchday - 1, career.schedule.size())):
		for match_data: Dictionary in career.schedule[number]:
			var turned := int(match_data.home) == int(now.away) and int(match_data.away) == int(now.home)
			var same := int(match_data.home) == int(now.home) and int(match_data.away) == int(now.away) # Schedules made by 2.0
			if match_data.played and (turned or same):
				var difference := (int(match_data.away_goals) - int(match_data.home_goals)) * (1 if turned else -1)
				return "hinspiel_remis" if difference == 0 else ("hinspiel_heim" if difference > 0 else "hinspiel_gast")
	return ""
