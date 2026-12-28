extends RefCounted
class_name ClubBook
## The clubs that came with 2.5: third league, regional league and the guests of the Königsklasse.
## All of them are invented; their grounds are variations of the building plans in stadium_builder.gd.

# id, name, short, shirt, shorts, strength, league (0: abroad)
const CLUBS := [
	["saar_stahl", "SV Saar Stahl", "SAA", Color(0.16, 0.22, 0.52), Color(0.85, 0.85, 0.88), 65.0, 3],
	["ruhrpott_09", "Ruhrpott 09", "RUH", Color(0.13, 0.13, 0.15), Color(0.95, 0.95, 0.95), 64.0, 3],
	["foerde_05", "Förde 05", "FOE", Color(0.10, 0.45, 0.72), Color(0.90, 0.20, 0.20), 64.0, 3],
	["muensterland", "VfB Münsterland", "MSL", Color(0.10, 0.50, 0.24), Color(0.12, 0.12, 0.14), 63.0, 3],
	["erzland", "Glückauf Erzland", "ERZ", Color(0.52, 0.16, 0.60), Color(0.95, 0.95, 0.95), 63.0, 3],
	["schwabenalb", "1. FC Schwabenalb", "ALB", Color(0.88, 0.16, 0.20), Color(0.95, 0.95, 0.95), 62.0, 3],
	["havelland", "Havelland 03", "HAV", Color(0.20, 0.62, 0.90), Color(0.95, 0.95, 0.95), 61.0, 3],
	["donautal", "Donautal SV", "DON", Color(0.96, 0.52, 0.10), Color(0.15, 0.20, 0.42), 60.0, 3],
	["emsheide", "SV Emsheide", "EMS", Color(0.56, 0.72, 0.18), Color(0.95, 0.95, 0.95), 59.0, 4],
	["allgaeu", "FC Allgäu Alpin", "ALG", Color(0.90, 0.90, 0.94), Color(0.10, 0.38, 0.72), 58.0, 4],
	["eifelfeuer", "TuS Eifelfeuer", "EIF", Color(0.92, 0.34, 0.08), Color(0.14, 0.14, 0.16), 58.0, 4],
	["spreewald", "Spreewald Kickers", "SPW", Color(0.08, 0.40, 0.20), Color(0.92, 0.86, 0.30), 57.0, 4],
	["inselfreunde", "Sylter Inselfreunde", "SYL", Color(0.98, 0.86, 0.22), Color(0.14, 0.36, 0.72), 57.0, 4],
	["rhoen", "Rhön United", "RHO", Color(0.40, 0.26, 0.16), Color(0.95, 0.92, 0.84), 56.0, 4],
	["rennsteig", "SC Rennsteig", "REN", Color(0.76, 0.10, 0.30), Color(0.12, 0.34, 0.20), 55.0, 4],
	["wendland", "Wendland 1921", "WEN", Color(0.42, 0.46, 0.52), Color(0.98, 0.76, 0.16), 54.0, 4],
	["madrid", "Corona Madrid", "MAD", Color(0.94, 0.94, 0.97), Color(0.94, 0.94, 0.97), 86.0, 0],
	["manchester", "Manchester Cotton", "MCR", Color(0.46, 0.74, 0.94), Color(0.95, 0.95, 0.95), 85.0, 0],
	["barcelona", "Costa Barcelona", "BAR", Color(0.10, 0.56, 0.58), Color(0.95, 0.70, 0.20), 85.0, 0],
	["paris", "Paris Lumière", "PAR", Color(0.12, 0.14, 0.34), Color(0.12, 0.14, 0.34), 84.0, 0],
	["london", "London Thames", "LON", Color(0.80, 0.12, 0.16), Color(0.95, 0.95, 0.95), 84.0, 0],
	["mersey", "Mersey Harbour", "MER", Color(0.06, 0.42, 0.36), Color(0.95, 0.95, 0.95), 83.0, 0],
	["mailand", "Milano Duomo", "MIL", Color(0.32, 0.12, 0.38), Color(0.12, 0.12, 0.14), 82.0, 0],
	["turin", "Torino Alpi", "TUR", Color(0.62, 0.10, 0.14), Color(0.95, 0.95, 0.95), 80.0, 0],
	["lissabon", "Lisboa Atlântico", "LIS", Color(0.96, 0.58, 0.14), Color(0.10, 0.44, 0.30), 79.0, 0],
	["amsterdam", "Amsterdam Gracht", "AMS", Color(0.98, 0.46, 0.06), Color(0.95, 0.95, 0.95), 79.0, 0],
	["porto", "Porto Douro", "POR", Color(0.10, 0.28, 0.62), Color(0.95, 0.95, 0.95), 78.0, 0],
	["istanbul", "Istanbul Bosporus", "IST", Color(0.92, 0.78, 0.14), Color(0.10, 0.18, 0.46), 77.0, 0],
	["bruegge", "Brügge Belfried", "BRG", Color(0.18, 0.18, 0.22), Color(0.90, 0.76, 0.24), 76.0, 0],
	["wien", "Wien Donaustadt", "WIE", Color(0.52, 0.34, 0.68), Color(0.95, 0.95, 0.95), 75.0, 0],
]

# Building plan to start from, changes to it, name of the ground, surroundings, sky
const GROUNDS := {
	"saar_stahl": ["harz_brocken", {"seat": Color(0.20, 0.26, 0.50), "wall": Color(0.40, 0.42, 0.48), "roof_color": Color(0.30, 0.32, 0.40), "facade": "bands", "skip": [], "floodlights": 30.0}, "Hochofenpark", "colliery", "evening"],
	"ruhrpott_09": ["bremen_weser", {"seat": Color(0.22, 0.22, 0.24), "wall": Color(0.42, 0.26, 0.20), "tiers": [[0, 12, 1.2, 8.0]], "top": 10.0, "roof": [2, 16, 12.0, 11.0]}, "Kohlenkeller", "colliery", "night"],
	"foerde_05": ["rostock_kueste", {"seat": Color(0.16, 0.44, 0.70), "tiers": [[0, 12, 1.2, 8.4]], "top": 10.0, "roof": [2, 15, 14.0, 11.0]}, "Fördestadion", "harbour", "day"],
	"muensterland": ["freiburg_wald", {"seat": Color(0.16, 0.44, 0.24), "wall": Color(0.56, 0.34, 0.26), "facade": "brick", "roof_color": Color(0.20, 0.34, 0.22)}, "Reiterwiese", "windmill", "day"],
	"erzland": ["nuernberg_burg", {"seat": Color(0.46, 0.22, 0.54), "wall": Color(0.62, 0.60, 0.58), "tiers": [[0, 13, 1.2, 9.0]], "top": 11.0}, "Bergmannsgrube", "castle_hill", "night"],
	"schwabenalb": ["freiburg_wald", {"seat": Color(0.74, 0.18, 0.20), "wall": Color(0.80, 0.78, 0.72), "facade": "arches", "roof_color": Color(0.60, 0.60, 0.62)}, "Albtrauf-Stadion", "vineyard", "day"],
	"havelland": ["kassel_loewen", {"seat": Color(0.24, 0.52, 0.74), "wall": Color(0.80, 0.80, 0.82), "tiers": [[0, 12, 0.8, 7.0]], "top": 9.0, "facade": "arches"}, "Havelufer", "forest", "day"],
	"donautal": ["harz_brocken", {"seat": Color(0.86, 0.48, 0.14), "wall": Color(0.70, 0.62, 0.50), "roof_color": Color(0.24, 0.28, 0.46), "skip": ["west"], "floodlights": 30.0}, "Donauschleife", "baroque", "evening"],
	"emsheide": ["harz_brocken", {"seat": Color(0.46, 0.58, 0.22), "tiers": [[0, 9, 1.0, 6.0]], "top": 6.6, "roof_color": Color(0.34, 0.40, 0.20), "skip": ["east", "west"], "floodlights": 24.0}, "Heidesportplatz", "windmill", "day"],
	"allgaeu": ["freiburg_wald", {"seat": Color(0.70, 0.72, 0.78), "tiers": [[0, 9, 1.0, 6.0]], "top": 6.6, "roof_color": Color(0.46, 0.26, 0.16), "skip": ["east"], "floodlights": 24.0}, "Almwiese", "mountains", "day"],
	"eifelfeuer": ["harz_brocken", {"seat": Color(0.80, 0.34, 0.14), "tiers": [[0, 9, 1.0, 6.0]], "top": 6.6, "roof_color": Color(0.22, 0.20, 0.20), "skip": ["west"], "floodlights": 24.0}, "Am Vulkankrater", "castle_hill", "evening"],
	"spreewald": ["freiburg_wald", {"seat": Color(0.20, 0.42, 0.24), "tiers": [[0, 8, 1.0, 5.4]], "top": 6.0, "roof_color": Color(0.30, 0.24, 0.18), "skip": ["east", "west"], "floodlights": 22.0}, "Gurkenkahn-Arena", "forest", "day"],
	"inselfreunde": ["harz_brocken", {"seat": Color(0.90, 0.80, 0.32), "wall": Color(0.86, 0.88, 0.90), "tiers": [[0, 9, 1.0, 6.0]], "top": 6.6, "facade": "bands", "roof_color": Color(0.30, 0.50, 0.76), "skip": ["west"], "floodlights": 24.0}, "Dünenplatz", "beach", "day"],
	"rhoen": ["harz_brocken", {"seat": Color(0.42, 0.32, 0.24), "tiers": [[0, 8, 1.0, 5.4]], "top": 6.0, "roof_color": Color(0.36, 0.24, 0.16), "skip": ["east"], "rocks": true, "floodlights": 22.0}, "Schafweide", "mountains", "evening"],
	"rennsteig": ["freiburg_wald", {"seat": Color(0.62, 0.16, 0.28), "tiers": [[0, 9, 1.0, 6.0]], "top": 6.6, "roof_color": Color(0.20, 0.34, 0.22), "skip": ["west"], "floodlights": 24.0}, "Am Rennsteig", "forest", "day"],
	"wendland": ["harz_brocken", {"seat": Color(0.48, 0.50, 0.54), "wall": Color(0.56, 0.34, 0.26), "facade": "brick", "tiers": [[0, 8, 1.0, 5.4]], "top": 6.0, "roof_color": Color(0.80, 0.62, 0.20), "skip": ["east", "west"], "floodlights": 22.0}, "Rundlingsdorf", "windmill", "day"],
	"madrid": ["finale", {"seat": Color(0.40, 0.42, 0.56), "fin_color": Color(0.88, 0.90, 0.96), "roof_color": Color(0.94, 0.94, 0.96)}, "Estadio Corona", "skyline", "night"],
	"manchester": ["hamburg_nord", {"seat": Color(0.40, 0.62, 0.80), "roof_color": Color(0.86, 0.92, 0.96)}, "Cotton Mill Park", "skyline", "grey"],
	"barcelona": ["berlin_blau", {"seat": Color(0.12, 0.44, 0.48), "wall": Color(0.86, 0.72, 0.52), "roof_color": Color(0.92, 0.88, 0.78)}, "Camp de la Costa", "beach", "day"],
	"paris": ["frankfurt_adler", {"seat": Color(0.14, 0.18, 0.40), "light_bands": Color(0.95, 0.86, 0.50), "roof_color": Color(0.34, 0.36, 0.44)}, "Stade Lumière", "skyline", "night"],
	"london": ["koeln_dom", {"seat": Color(0.66, 0.16, 0.18), "wall": Color(0.58, 0.40, 0.32)}, "Thames Lane", "harbour", "grey"],
	"mersey": ["dortmund_gold", {"seat": Color(0.10, 0.38, 0.32), "west_seat": Color(0.12, 0.50, 0.42), "pylons": Color(0.16, 0.56, 0.46), "wall": Color(0.52, 0.32, 0.26)}, "Dockside", "harbour", "evening"],
	"mailand": ["leipzig_linden", {"seat": Color(0.36, 0.20, 0.42), "wall": Color(0.70, 0.66, 0.64), "facade": "fins", "fin_color": Color(0.72, 0.58, 0.80), "top": 16.0}, "Stadio del Duomo", "cathedral", "night"],
	"turin": ["stuttgart_neckar", {"seat": Color(0.52, 0.14, 0.18)}, "Stadio delle Alpi Bianche", "mountains", "day"],
	"lissabon": ["dresden_elbe", {"seat": Color(0.90, 0.50, 0.16), "fin_color": Color(0.98, 0.60, 0.16), "trusses": Color(0.95, 0.95, 0.95)}, "Estádio do Mar", "beach", "evening"],
	"amsterdam": ["muenchen_rot", {"seat": Color(0.80, 0.42, 0.14), "roof_color": Color(0.90, 0.88, 0.84)}, "Grachtenarena", "windmill", "day"],
	"porto": ["dresden_elbe", {"seat": Color(0.14, 0.30, 0.60), "fin_color": Color(0.30, 0.52, 0.86), "trusses": Color(0.92, 0.92, 0.95)}, "Estádio do Douro", "vineyard", "evening"],
	"istanbul": ["dortmund_gold", {"seat": Color(0.18, 0.24, 0.46), "west_seat": Color(0.92, 0.78, 0.16), "pylons": Color(0.18, 0.28, 0.60)}, "Boğaz Stadı", "harbour", "night"],
	"bruegge": ["nuernberg_burg", {"seat": Color(0.30, 0.30, 0.34), "wall": Color(0.60, 0.38, 0.28)}, "Belfortstadion", "baroque", "grey"],
	"wien": ["stuttgart_neckar", {"seat": Color(0.46, 0.34, 0.60), "ring_beam": Color(0.70, 0.60, 0.80)}, "Praterwiese", "baroque", "day"],
}
const SKIES := {
	"day": {"sky": Color(0.55, 0.76, 0.94), "sun": Color(1.0, 0.98, 0.93), "sun_energy": 1.2, "ambient": 0.45, "ground": Color(0.28, 0.46, 0.22)},
	"evening": {"sky": Color(0.88, 0.62, 0.46), "sun": Color(1.0, 0.87, 0.73), "sun_energy": 1.1, "ambient": 0.45, "ground": Color(0.34, 0.40, 0.26)},
	"grey": {"sky": Color(0.66, 0.71, 0.76), "sun": Color(0.93, 0.95, 1.0), "sun_energy": 0.98, "ambient": 0.55, "ground": Color(0.32, 0.40, 0.30)},
	"night": {"sky": Color(0.09, 0.11, 0.20), "sun": Color(0.95, 0.97, 1.0), "sun_energy": 1.0, "ambient": 0.42, "ground": Color(0.16, 0.20, 0.16)},
}

const LANGUAGE := {"madrid": "es", "barcelona": "es", "manchester": "en", "london": "en", "mersey": "en", "paris": "fr", "mailand": "it", "turin": "it",
	"lissabon": "pt", "porto": "pt", "amsterdam": "nl", "bruegge": "nl", "istanbul": "tr", "wien": "at"}


# What the commentator says about these clubs: at home, as a guest, only the name, a story
const WORDS := {
	"saar_stahl": ["Der SV Saar Stahl heizt ein, hier im Hochofenpark! Kühl wird es heute nur beim Bier.", "Und zu Gast ist der SV Saar Stahl, hart wie der Name!", "Der SV Saar Stahl!", "Beim SV Saar Stahl schoss ein Verteidiger den Pfosten krumm. Der Zeugwart hat ihn in der Halbzeit wieder gerade gehämmert."],
	"ruhrpott_09": ["Ruhrpott 09 bittet in den Kohlenkeller. Hier wird Fußball noch gearbeitet!", "Und zu Gast ist Ruhrpott 09, ehrlich, laut und unbequem!", "Ruhrpott 09!", "Bei Ruhrpott 09 dauerte die Kabinenansprache einmal nur drei Sekunden. Der Trainer sagte: Los jetzt! Sie gewannen fünf zu null."],
	"foerde_05": ["Förde 05 lädt ein ins Fördestadion. Bitte festhalten, es weht eine steife Brise!", "Und zu Gast ist Förde 05, frisch vom Wasser!", "Förde 05!", "Bei Förde 05 flog ein Freistoß bei Sturm erst raus aufs Wasser und dann zurück ins Tor. Der Schütze behauptet bis heute: Absicht!"],
	"muensterland": ["Der VfB Münsterland empfängt auf der Reiterwiese. Die Pferde sind heute alle im Stall!", "Und zu Gast ist der VfB Münsterland. Angereist, so erzählt man sich, mit dem Fahrrad!", "Der VfB Münsterland!", "Der VfB Münsterland musste einmal unterbrechen, weil drei Ponys im Strafraum standen. Der Schiedsrichter entschied auf Abseits."],
	"erzland": ["Glückauf aus der Bergmannsgrube! Gastgeber ist Glückauf Erzland, und das Grubenlicht brennt schon!", "Und zu Gast ist Glückauf Erzland. Die graben sich in jedes Spiel hinein!", "Glückauf Erzland!", "Bei Glückauf Erzland fiel mal der Strom aus. Die Fans leuchteten mit ihren Grubenlampen, und das Spiel ging weiter."],
	"schwabenalb": ["Der 1. FC Schwabenalb empfängt im Albtrauf-Stadion. Geschenkt gibt es hier nichts!", "Und zu Gast ist der 1. FC Schwabenalb. Sparsam mit Fehlern, sagt man!", "Der 1. FC Schwabenalb!", "Beim 1. FC Schwabenalb wird jeder Ball gespielt, bis er auseinanderfällt. Einer davon hat schon drei Aufstiege erlebt."],
	"havelland": ["Havelland 03 bittet ans Havelufer. Schöner kann ein Stadion kaum liegen!", "Und zu Gast ist Havelland 03, ruhig wie der Fluss, aber mit starker Strömung!", "Havelland 03!", "Bei Havelland 03 paddelte die Mannschaft einmal zum Auswärtsspiel. Den Sieg nahm sie mit, die Paddel vergaß sie."],
	"donautal": ["Der Donautal SV empfängt an der Donauschleife. Hier nimmt jeder Ball die Kurve!", "Und zu Gast ist der Donautal SV, ganz in Orange und kein bisschen schüchtern!", "Der Donautal SV!", "Beim Donautal SV fiel der Ball einmal in die Donau. Gefunden wurde er drei Tage später, zwei Städte weiter."],
	"emsheide": ["Der SV Emsheide lädt auf den Heidesportplatz. Zwei Tribünen, viel Wind und ganz viel Herz!", "Und zu Gast ist der SV Emsheide. Klein, aber hartnäckig wie Heidekraut!", "Der SV Emsheide!", "Beim SV Emsheide mäht eine Schafherde den Rasen. Vor Heimspielen arbeitet sie sogar sonntags."],
	"allgaeu": ["Der FC Allgäu Alpin empfängt auf der Almwiese. Achten Sie auf die Kuhglocken!", "Und zu Gast ist der FC Allgäu Alpin. Höhenluft in den Lungen, Käse im Gepäck!", "Der FC Allgäu Alpin!", "Beim FC Allgäu Alpin gab es einmal eine Rückgabe über fünfzig Meter. Der Platz war damals etwas steil."],
	"eifelfeuer": ["TuS Eifelfeuer spielt am Vulkankrater. Und hier brodelt es heute gewaltig!", "Und zu Gast ist TuS Eifelfeuer. Bitte Abstand halten, die sind heiß!", "TuS Eifelfeuer!", "Bei Eifelfeuer qualmte einst der Elfmeterpunkt. Es war nur Nebel, aber der Torwart sprang schon vor dem Schuss."],
	"spreewald": ["Die Spreewald Kickers empfangen in der Gurkenkahn-Arena. Das wird bestimmt keine Gurkentruppe!", "Und zu Gast sind die Spreewald Kickers, knackig und würzig!", "Die Spreewald Kickers!", "Bei den Spreewald Kickers bekommt der beste Spieler nach jedem Sieg ein Glas Gurken. Einer hat schon hundertzwölf."],
	"inselfreunde": ["Die Sylter Inselfreunde empfangen auf dem Dünenplatz. Sand in den Schuhen gehört dazu!", "Und zu Gast sind die Sylter Inselfreunde. Die Fähre war sogar pünktlich!", "Die Sylter Inselfreunde!", "Bei den Inselfreunden klaute eine Möwe dem Linienrichter die Fahne. Danach gab es achtzig Minuten lang kein Abseits."],
	"rhoen": ["Rhön United empfängt auf der Schafweide. Das Publikum blökt heute besonders laut!", "Und zu Gast ist Rhön United, zäh wie Wanderstiefel!", "Rhön United!", "Bei Rhön United köpfte einmal ein Schafbock den Ball zur Ecke. Er steht seitdem auf dem Mannschaftsfoto."],
	"rennsteig": ["Der SC Rennsteig bittet zum Heimspiel in den Wald. Ausdauer ist hier Vereinssprache!", "Und zu Gast ist der SC Rennsteig. Gelaufen wird bis zum Umfallen!", "Der SC Rennsteig!", "Beim SC Rennsteig verlief sich ein neuer Spieler im Wald. Er kam erst zur zweiten Halbzeit und schoss gleich das Siegtor."],
	"wendland": ["Wendland 1921 empfängt im Rundlingsdorf. Hier kennt jeder jeden, und heute sind alle da!", "Und zu Gast ist Wendland 1921, der gemütlichste Verein der Liga. Bis zum Anpfiff!", "Wendland 1921!", "Bei Wendland 1921 sitzt der Bürgermeister an der Kasse, seine Frau brät die Würste, und ihr Sohn steht im Tor."],
	"madrid": ["Ein Abend im Estadio Corona! Corona Madrid empfängt, und leiser wird es heute nicht mehr!", "Und zu Gast ist Corona Madrid. Größere Namen gibt es in Europa kaum!", "Corona Madrid!", "Bei Corona Madrid gibt es angeblich einen eigenen Raum nur für die Pokale. Und einen zweiten für die Staubtücher."],
	"manchester": ["Manchester Cotton empfängt im Cotton Mill Park. Und natürlich, es nieselt!", "Und zu Gast ist Manchester Cotton. Feines Garn, starke Fäden!", "Manchester Cotton!", "Manchester Cotton spielte einmal neunzig Minuten im Dauerregen. Die Fans fanden, es sei ein trockener Tag gewesen."],
	"barcelona": ["Willkommen am Meer! Costa Barcelona empfängt im Camp de la Costa!", "Und zu Gast ist Costa Barcelona. Kurzpass, Kurzpass, Kurzpass, Tor!", "Costa Barcelona!", "Costa Barcelona hielt den Ball einmal elf Minuten am Stück. Der Gegner bat danach um eine Trinkpause."],
	"paris": ["Bonsoir aus dem Stade Lumière! Paris Lumière empfängt, und die ganze Stadt leuchtet!", "Und zu Gast ist Paris Lumière, elegant bis in die Schnürsenkel!", "Paris Lumière!", "Bei Paris Lumière verspätete sich der Anstoß einmal um fünf Minuten. Die Frisuren waren noch nicht fertig."],
	"london": ["Good evening von der Thames Lane! London Thames bittet zum Heimspiel!", "Und zu Gast ist London Thames. Der Tee wird heute in der Halbzeit gereicht!", "London Thames!", "Bei London Thames war der Nebel mal so dicht, dass beide Torhüter noch da standen, als alle anderen längst beim Essen saßen."],
	"mersey": ["Mersey Harbour empfängt an der Dockside. Und gleich singt hier das ganze Stadion!", "Und zu Gast ist Mersey Harbour, mit den lautesten Fans von der Insel!", "Mersey Harbour!", "Mersey Harbour lag einmal null zu drei hinten. Dann sang das Stadion, und es stand vier zu drei."],
	"mailand": ["Buonasera aus dem Stadio del Duomo! Milano Duomo empfängt, und verteidigen können sie!", "Und zu Gast ist Milano Duomo. Hinten dicht, vorne eiskalt!", "Milano Duomo!", "Milano Duomo gewann einmal zehn Spiele hintereinander eins zu null. Beim elften entschuldigte sich der Trainer für das zweite Tor."],
	"turin": ["Torino Alpi empfängt, und dahinter leuchten die Berge. Was für ein Bild!", "Und zu Gast ist Torino Alpi, eiskalt wie ein Gletscher!", "Torino Alpi!", "Bei Torino Alpi trainiert der Torwart im Winter mit Schneebällen. Bei echten Bällen langweilt er sich."],
	"lissabon": ["Boa noite aus dem Estádio do Mar! Lisboa Atlântico empfängt, und man riecht das Meer!", "Und zu Gast ist Lisboa Atlântico. Die spielen wie die Wellen, immer und immer wieder!", "Lisboa Atlântico!", "Bei Lisboa Atlântico fährt der Mannschaftsbus auf Schienen. Er quietscht, aber er kommt immer an."],
	"amsterdam": ["Amsterdam Gracht empfängt in der Grachtenarena. Alles Orange, wohin man schaut!", "Und zu Gast ist Amsterdam Gracht. Da darf sogar der Torwart dribbeln!", "Amsterdam Gracht!", "Bei Amsterdam Gracht kommt die ganze Mannschaft mit dem Rad. Einer fuhr mal in die Gracht und traf am Abend trotzdem doppelt."],
	"porto": ["Porto Douro empfängt im Estádio do Douro, hoch über dem Fluss!", "Und zu Gast ist Porto Douro. Gereift wie ein guter Wein!", "Porto Douro!", "Bei Porto Douro lagert im Stadionkeller ein Fass für den nächsten großen Titel. Es wurde schon mehrfach nachgefüllt."],
	"istanbul": ["Istanbul Bosporus empfängt, und Sie hören es selbst: Das ist kein Stadion, das ist ein Vulkan!", "Und zu Gast ist Istanbul Bosporus, mit Feuer im Herzen und Fans aus zwei Kontinenten!", "Istanbul Bosporus!", "Bei Istanbul Bosporus wechselte der Ball bei einem Abschlag angeblich den Kontinent. Er kam per Fähre zurück."],
	"bruegge": ["Brügge Belfried empfängt im Belfortstadion, und die Glocken läuten schon!", "Und zu Gast ist Brügge Belfried. Pünktlich wie ein Glockenspiel!", "Brügge Belfried!", "Bei Brügge Belfried bekommt jeder Torschütze eine Portion Fritten. Ihr Stürmer musste deshalb schon auf Diät."],
	"wien": ["Grüß Gott auf der Praterwiese! Wien Donaustadt empfängt, und das Riesenrad dreht sich schon!", "Und zu Gast ist Wien Donaustadt. Charmant, aber nur bis zum Anpfiff!", "Wien Donaustadt!", "Bei Wien Donaustadt wird jedes Tor noch einmal im Kaffeehaus besprochen. Das dauert meist länger als das Spiel."],
}


static func line(key: String) -> String:
	var kind := key.get_slice("_", 0)
	var id := key.trim_prefix(kind + "_")
	var place := ["heim", "gast", "name", "story"].find(kind)
	return WORDS[id][place] if WORDS.has(id) and place >= 0 else ""


static func is_abroad(id: String) -> bool:
	return LANGUAGE.has(id)


# The same place in the same squad always gets the same name.
static func player_name(club_number: int, id: String, place: int, role: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + (club_number * 15 + place + 40) * 7919
	var first: String = PlayerNames.FIRST[rng.randi_range(0, PlayerNames.FIRST.size() - 1)]
	first = first.left(1)
	if LANGUAGE.has(id):
		return "%s. %s" % [first, _squad_name(id, place, role)]
	# Surnames the commentator knows; keepers have their own ones.
	var list := _recorded(role == "GK")
	var number := (club_number - 16) * (2 if role == "GK" else 13) + place
	return "%s. %s" % [first, list[number % list.size()]]


# Two clubs may share a language and then have namesakes.
static func _squad_name(id: String, place: int, role: String) -> String:
	var list := foreign_names(id, role == "GK")
	return list[(place + absi(hash(id)) % list.size()) % list.size()] if role != "GK" else list[0 if place == 0 else 1]


static func foreign_names(id: String, keeper: bool) -> Array[String]:
	var result: Array[String] = []
	for entry: String in NameCalls.FOREIGN[LANGUAGE.get(id, "en")].split(" "):
		if entry.ends_with("*") == keeper:
			result.append(entry.trim_suffix("*"))
	return result


static func _recorded(keeper: bool) -> Array[String]:
	var result: Array[String] = []
	for entry in NameCalls.NAMES.split(" "):
		if entry.ends_with("*") == keeper:
			result.append(entry.trim_suffix("*"))
	return result


static func design(id: String) -> Dictionary:
	if not GROUNDS.has(id):
		return {}
	var ground: Array = GROUNDS[id]
	var plan: Dictionary = StadiumBuilder.DESIGNS[ground[0]].duplicate()
	for own in ["lions", "gate", "lighthouse", "track", "rocks"]: # Landmarks stay where they belong
		plan.erase(own)
	plan.merge(ground[1], true)
	return plan


static func look(id: String) -> Dictionary:
	if not GROUNDS.has(id):
		return {}
	var ground: Array = GROUNDS[id]
	var plan := design(id)
	var result: Dictionary = SKIES[ground[4]].duplicate()
	result.merge({"name": ground[2], "size": "small", "roof": plan.get("roof_color", Color(0.7, 0.7, 0.7)), "steel": plan.wall, "place": ground[3]})
	return result
