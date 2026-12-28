# OpenFootball3D – Entwicklungsgeschichte

<!-- current-release-16 -->
Aktuelle Testversion: **2.5.3** für Linux (DEB, amd64) und Windows 10/11 (Setup oder Portable-ZIP, x64).

**[Downloads und Installationshinweise](https://github.com/jogy147/OpenFootball3D/releases/latest)** · **[Feedback und Fehler melden](https://github.com/jogy147/OpenFootball3D/issues)**

Der Quellcode hier entspricht der Version 2.5. Die älteren Abschnitte unten dokumentieren die Entwicklungshistorie. Die Windows-Version hat einen automatisierten Start- und Installationstest bestanden; ein manueller grafischer Spieltest steht noch aus.


Ein eigenständiges, freies 3D-Fußballspiel mit Karrieremodus in **Godot 4.3 (GDScript, Compatibility/OpenGL-3-Renderer)** – frei von kostenpflichtigen Diensten oder urheberrechtlich geschützten Fremd-Assets und speziell für integrierte Intel-/AMD-Laptop-Grafikchips unter Kubuntu optimiert.

Detaillierte Entwicklungs- und Testberichte befinden sich in:
- [PROGRESS.md](file:///workspaces/OpenFootball3D/PROGRESS.md) – Fehleranalyse, durchgeführte Reparaturen in v1.1, grafische Xvfb-Tests und Paket-Prüfbericht.
- [ROADMAP.md](file:///workspaces/OpenFootball3D/ROADMAP.md) – Abgeschlossene Meilensteine (v0.1–v1.1) und Ausblick auf v1.2+.

---

## Installation & Deinstallation unter Kubuntu / Ubuntu / Debian (amd64)

Für Endnutzer steht das fertige Debian-Installationspaket **`openfootball3d_1.1.0-1_amd64.deb`** bereit. Es wird **kein** Godot-Editor, **kein** GitHub Codespace und **kein** Quellcode-Ordner benötigt.

### Unterstütztes Zielsystem
- **Betriebssystem:** Kubuntu 26.04 / Kubuntu 24.04 LTS (sowie Ubuntu/Debian-Derivate mit `glibc >= 2.34`)
- **Architektur:** 64-Bit Intel / AMD (`amd64` / `x86_64`)
- **Grafik:** OpenGL 3.3 / OpenGL ES 3.0 kompatible GPU (optimiert für ältere und aktuelle Intel HD/UHD/Iris sowie AMD Radeon GPUs)

### 1. Installation (.deb Paket)
Lade die Datei `openfootball3d_1.1.0-1_amd64.deb` aus den GitHub-Releases herunter und führe im Terminal (oder per Doppelklick in KDE Discover / QApt) folgenden Befehl aus:

```bash
# Optional: SHA256-Prüfsumme verifizieren
sha256sum -c openfootball3d_1.1.0-1_amd64.deb.sha256

# Paket installieren (löst Abhängigkeiten automatisch auf)
sudo apt install ./openfootball3d_1.1.0-1_amd64.deb
```

### 2. Spiel starten
- **Über das KDE-Startmenü (Application Launcher):** Unter *Spiele -> Sport* (bzw. Suche nach **OpenFootball3D**) das Spielsymbol anklicken.
- **Über das Terminal:** `openfootball3d` eingeben.
- **Speicherort für Spielstände & Einstellungen:** Alle Karrierespielstände (`career_save_v1_1.json`) und Logs werden ausschließlich im Benutzerverzeichnis unter `~/.local/share/OpenFootball3D/` (bzw. `$XDG_DATA_HOME/OpenFootball3D/`) gespeichert – niemals in `/usr`.

### 3. Deinstallation
```bash
sudo apt remove openfootball3d
```
*(Eigene Spielstände unter `~/.local/share/OpenFootball3D` bleiben dabei erhalten und können bei Bedarf manuell gelöscht werden.)*

---

## Steuerung im Spiel

| Taste / Eingabe | Aktion |
| :--- | :--- |
| **`Mausklick`** | Bedienung von Hauptmenü, Vereinsauswahl, Aufstellung, Transfermarkt & Einstellungen |
| **`W`, `A`, `S`, `D`** oder **Pfeiltasten** | Aktiven Spieler bewegen |
| **`Shift`** | Sprinten (verbraucht Ausdauer) |
| **`E`**, **`J`** oder **`Leertaste`** | Flachpass (mit Zielhilfe zum freien Mitspieler) |
| **`R`**, **`K`** oder **`Enter`** | Torschuss |
| **`X`** (Controller: LT + B) | Angeschnittener Schuss um Mauer oder Torwart herum |
| **`V`** (Controller: LT + A) | Lupfer über den Torwart, weiter weg vom Tor ein hoher Ball |
| **`F`** oder **`L`** | Zweikampf / Balleroberung (Tackle) |
| **`C`** | Kontrollierter Sprung / Kopfball-Sprung (mit Doppelsprung-Sperre) |
| **`Tab`** | Spielerwechsel zum **ballnächsten** geeigneten Feldspieler |
| **`Q`** | Spielerwechsel zum **nächsten geeigneten** Mitspieler (Rotation) |
| **`T`** | Trainer: auswechseln, Formation, Taktik |
| **`ESC`** oder **`M`** | Hauptmenü / Karrieremodus / Einstellungen öffnen & schließen |

---

## Lizenz- und Urheberrechtshinweise

- **Texturen und Himmel (`assets/optik/`):** Poly Haven, CC0 1.0.
- **Bewegungen (`assets/animations/bewegungen.res`):** Mesh2Motion, CC0 1.0.
- **Körper der Spieler (`assets/figuren/`):** abgeleitet aus dem MakeHuman-Grundmodell, CC0 1.0. Vereine, Sponsoren und Personen sind erfunden.
- **Projektcode & prozedurale Inhalte (`scripts/`, `scenes/`, `icon.svg`):** Im Repository wurde bisher keine Open-Source-Lizenzdatei (`LICENSE`) vergeben; es gelten die Urheberrechte des Projekterstellers (keine fremden FIFA-/EA-Assets enthalten). Details siehe [packaging/copyright](file:///workspaces/OpenFootball3D/packaging/copyright).
- **Laufzeit-Engine:** Basiert auf der offiziellen **Godot Engine v4.3-stable** (MIT/Expat-Lizenz, © Godot Engine contributors) sowie FreeType / Xiph / zlib. Vollständige Lizenztexte werden im Paket unter `/usr/share/doc/openfootball3d/copyright` mitgeliefert.

---

## Reproduzierbarer Paket-Build & Tests für Entwickler

```bash
# .deb Paket aus dem Repository neu bauen:
./packaging/build_deb.sh 1.1.0-1

# Headless-Regressionssuite mit isoliertem XDG_DATA_HOME ausführen:
XDG_DATA_HOME=/tmp/of3d_test ~/.local/bin/godot4 --headless --path /workspaces/OpenFootball3D -s res://tests/verify_v01.gd
```


## Gameplay 1.2 (Testzweig)

- Standard-Spieldauer: 6 Minuten reine Spielzeit; im Menü 3/6/10/15 Minuten einstellbar.
- Ca. 20 % geringere Laufgeschwindigkeit, sanftere Beschleunigung, längere KI-Entscheidungsintervalle und ruhigere TV-Kamera.
- E/R/F für Pass/Schuss/Zweikampf. J/K/L bleiben als Alternativen. Leertaste = Pass, Enter = Schuss.
- Drei rotierende Eckballvarianten, in beide Feldachsen gerichteter Neustart und 250 ms Schutz vor unmittelbar fehlerhafter erneuter Ballberührung.
- Kein pauschales Sperren regulärer weiterer Eckbälle.
- Test: `godot --headless --path . --fixed-fps 60 -s res://tests/verify_gameplay_v12.gd`.
- Torjubel, Replay, frei konfigurierbare Tasten, Controller und Blender-Grafik sind noch nicht Bestandteil dieses Testzweigs.
- Die installierte DEB-Datei 1.1.0 wird nicht durch diesen Quellcode ersetzt; der Karrierespeicherpfad bleibt unverändert.


## Gameplay 1.3 – Torjubel und Wiederholung (separater Testzweig)

- Ein Tor unterbricht das Spiel für 2,3 Sekunden Torjubel. Der letzte
  Ballkontakt bestimmt den Torschützen bzw. die Eigentor-Anzeige; bei
  unbekanntem Torschützen wird kein Name erfunden.
- Danach werden bis zu acht Sekunden tatsächlicher Spielverlauf mit 0,8-facher
  Geschwindigkeit in TV- und Tornähe-Perspektive wiedergegeben. Der Spielstand,
  die Uhr und die realen Physikobjekte bleiben währenddessen unverändert.
  Die Replay-Kopien sind reine Grafikobjekte ohne Physik.
- Leertaste, Enter oder Escape überspringen Jubel und Wiederholung. In den
  Einstellungen kann die Wiederholung ausgeschaltet werden (Jubel bleibt).
- Anschließend erhält die Gegenseite den Anstoß. Kein alter Eckball-Schütze
  und keine alten Eckball-Empfänger werden übernommen.
- Der Replay-Puffer speichert grafische Posen 20-mal pro Sekunde; er unterstützt
  die prozeduralen Gelenke und generische Godot-Skeleton3D-Knochenposen.
- Für späteren Blender-Import: Ein Skeleton3D muss im visuellen Spielerbaum
  liegen und vor `GoalPresentation.configure()` vorhanden sein. Nach Austausch
  der Spieler-Grafik müssen die Tracks neu konfiguriert werden. Die
  Jubelanimation verwendet bis zur Integration der echten Animationen die
  vorhandene prozedurale Figur.

### Tests

```bash
# Isolierter Testpfad: reguläre Karrieredaten werden nicht berührt.
export XDG_DATA_HOME="$(mktemp -d)"
export XDG_CONFIG_HOME="$(mktemp -d)"
godot --headless --path . --editor --import --quit
godot --headless --path . --fixed-fps 60 -s res://tests/verify_v01.gd
godot --headless --path . --fixed-fps 60 -s res://tests/verify_gameplay_v12.gd
godot --headless --path . --fixed-fps 60 -s res://tests/verify_goal_replay_v13.gd
```

Die drei Testdateien prüfen alte Funktionalität, 100 Eckbälle sowie echte
Torerkennung, Wiedergabe gespeicherter Ball-/Spielerpositionen und
23-Knochen-Posen anhand eines künstlichen Test-Skeletts, automatische und
manuelle Fortsetzung, Wiederholung aus, Eigentor, doppelte Torereignisse und
unveränderten Spielstand/Uhr während Replay. Die AGY-Modelle selbst sind
noch nicht in diesem Zweig enthalten. Ein grafischer Test auf der Intel HD 620,
die tatsächliche Qualität des neuen Stadions, die AGY-Animationen und
Zuschauerjubel-Ton stehen noch aus.

## Gameplay 1.4 – Xbox-360-Controller

Die Belegung verwendet Godots standardisierte Gamepad-Eingaben. Nach der
ersten Controller-Eingabe wechselt die obere Steuerungshilfe automatisch;
die Tastatur bleibt vollständig verwendbar.

| Xbox-360-Controller | Aktion |
| --- | --- |
| Linker Stick / Steuerkreuz | Laufen; Stick mit proportionaler Geschwindigkeit |
| RB oder RT | Sprint (gedrückt halten) |
| A | Pass |
| B | Schuss |
| X | Zweikampf |
| Y | Sprung |
| LB | Ballnächsten Spieler wählen |
| Back | Nächsten geeigneten Spieler wählen |
| Start | Menü öffnen / schließen |
| A, B oder Start während Torjubel / Replay | Überspringen |
| Menü: Stick / Steuerkreuz hoch/runter | Fokus wechseln (Halten wiederholt) |
| Menü: links/rechts | Option bzw. Listeneintrag wechseln; sonst Fokus |
| Menü: A / B | Bestätigen / zurück (A schaltet Optionen weiter) |

Ein einzelner aktiver Controller wird durch seine erste relevante Eingabe
gewählt. Bei Trennung oder Verlust des Fensterfokus werden gehaltene
Eingaben zurückgesetzt. Die Stick-Totzone beträgt 23 %, diagonal wird die
Geschwindigkeit begrenzt. Controller-Aktionen sind während Spielunterbrechungen
gesperrt. Die Belegung ist fest, noch nicht frei konfigurierbar.

Unter Linux muss der Xbox-360-Controller bzw. Funkempfänger zuerst vom
Betriebssystem erkannt werden. Die reale Hardware ist noch nicht geprüft.
Die automatisierten Tests verwenden standardisierte Godot-Joypad-Ereignisse
am Viewport (kein Treiber- oder Funkempfängertest). Alle Tests werden mit
separatem XDG-Datenverzeichnis ausgeführt, ohne den regulären Karriere-Spielstand
zu verändern.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
export XDG_CONFIG_HOME="$(mktemp -d)"
godot --headless --path . --editor --import --quit
godot --headless --path . --fixed-fps 60 -s res://tests/verify_controller_v14.gd
```

Der Controller-Zweig basiert auf Gameplay 1.3, enthält alle bisherigen
Gameplay- und Replay-Verbesserungen und wartet weiterhin auf die getrennten
AGY-Blender-Assets.

## Gameplay 1.5 – Blender-Grafik / Integration von AGY

- Importierte Originalmodelle für Spielfeld, Tore, Ball, vier Eckfahnen,
  drei Stadien und 22 Spieler mit je 23 Knochen.
- Grafikqualität Niedrig/Mittel/Hoch und Stadion Klein/Mittel/Groß im Menü.
  Niedrig (Intel-Profil) ist der Standard, Schatten standardmäßig aus.
- Separater Grafik-Layer: alle bestehenden Kollisionen, Regeln, Karriere,
  Steuerung und der Original-Savepfad bleiben erhalten. Die visuelle
  Ballgröße entspricht absichtlich der bisher getesteten Kollision
  (Radius 0,22 m, Modellradius 0,11 m).
- Gemeinsame Animationsbibliothek, Idle/Walk/Jog/Sprint, Pass/Schuss,
  Zweikampf, Sprung, Ecke/Einwurf sowie Torjubel. Animation läuft manuell
  mit der Physikzeit; Replay reproduziert echte Knochenposen.
- Vereine erhalten dynamische Farben und individuelle Rückennummern.
  Die Trikottextur wird aus der dokumentierten UV-Belegung neu erzeugt;
  ursprüngliche AGY-Texturen bleiben vollständig im Asset-Verzeichnis.
- Die alte prozedurale Grafik bleibt als unsichtbarer Fallback erhalten.
- AGYs Showcase separat: `godot --path . res://scenes/graphics_showcase.tscn`.

### Verifikation

```bash
export XDG_DATA_HOME="$(mktemp -d)"
export XDG_CONFIG_HOME="$(mktemp -d)"
godot --headless --path . --editor --import --quit
for t in verify_blender_assets verify_art_gameplay_v15 verify_v01 verify_gameplay_v12 verify_goal_replay_v13 verify_controller_v14; do
  godot --headless --path . --fixed-fps 60 -s res://tests/$t.gd || break
done
```

Alle sechs Suiten wurden mit Godot 4.7.2 erfolgreich ausgeführt.
AGYs 186 Asset-Prüfungen wurden erneut ausgeführt und bestanden. Die neue
Suite verifiziert 22 echte Skeleton3D-Modelle, Materialwechsel, Animation,
Replay und Grafikstufen. Weitere Regressionen umfassen 100 Eckbälle,
Karriere und Controller-Eingaben. Ein integrierter grafischer Test war
in der aktuellen Sitzung wegen fehlendem Zugriff auf X11/Wayland nicht
möglich. AGYs Showcase-Renderings sind nicht das laufende Match.
Noch offen: sichtbare Qualitätsprüfung am Laptop, echtes Controllergerät,
dynamisches Stadion-Scoreboard, zusätzliche Torwart-Aktionslogik,
Sound, Performanceoptimierung. Laufanimationen sind aktuell per
Geschwindigkeit geschaltet (kurze Überblendung), keine AnimationTree-
BlendSpace-Implementation.

## Version 1.9 – Mannschaftswahl, Besonderheiten, eigene Stadien, Internetspiel

- **Vorbereitung:** Vor jedem Spiel Mannschaft, Gegner und Spielort wählen, Spieler tauschen und Formation einstellen. In der Karriere erscheint derselbe Bildschirm vor dem Spieltag.
- **Besonderheiten (★):** Jeder der 15 Spieler eines Kaders hat eine andere: Katze, Elfmeterkiller, Abräumer, Kopfballturm, Dauerläufer, Saubermann, Eisenmann, Spielmacher, Ballzauberer, Flankengott, Balldieb, Sprinter, Knipser, Fernschütze, Joker. Anklicken zeigt die Wirkung.
- **Tabelle & Spielplan:** im Hauptmenü, in der Vorbereitung und nach jedem Ligaspiel.
- **Stadien:** Jeder Verein hat ein eigenes mit anderer Größe, Farbe, Tageszeit und Umgebung. In den Einstellungen lässt sich auch eine feste Größe wählen (kleiner = schneller).
- **Einlaufen:** Drohnenflug über das Stadion bis zur Aufstellung beider Teams.
- **Internetspiel:** Einer eröffnet und bekommt einen Code, der andere tippt ihn ein. Beide wählen ihre Mannschaft selbst. Dafür muss ein Vermittlungsserver erreichbar sein (Ordner `server/`, siehe `server/ANLEITUNG.md`), Spieler müssen nichts am Router einstellen. Das Heimnetz-Spiel geht weiterhin ohne Server.

### Vermittlungsserver einrichten

Auf einem Linux-Rechner, der aus dem Internet erreichbar ist: `sudo bash server/installieren.sh`, danach UDP-Port 24560 am Router auf diesen Rechner freigeben. Im Spiel unter *Zu zweit spielen* den Namen des Servers eintragen. Fest einbauen: `RELAY_DEFAULT` in `scripts/net_game.gd`.

Tests: `verify_match_v19.gd` und `tests/verify_network.sh` (direkt und über den Vermittlungsserver)

## Version 1.8.1 – Pässe dosieren, Ecken selbst schießen

- **Pass:** `E`/A kurz tippen spielt den besten Mitspieler mit passender Stärke an. Gedrückt halten spielt weiter (Kraftbalken), die Richtung bestimmt die Bewegungstaste.
- **Annahme:** Der Angespielte läuft dem Ball entgegen. Sobald er ihn hat, steuerst du ihn.
- **Ecke:** Du steuerst den Schützen und hast 20 Sekunden Zeit. Mit WASD oder Stick zielen, `R`/B flankt hoch, `E`/A spielt flach, halten = weiter. `E` tippen ohne Richtung = kurze Ecke.
- **Kopfbälle:** Flanken werden in der Luft entschieden. Mit W/S oder Stick wählst du die Torecke.
- Netzwerkspiel: Beide brauchen dieselbe Version.

Test: `godot --headless --fixed-fps 60 --path . -s res://tests/verify_match_v181.gd`

## Version 1.8 – Halbzeit, Trainer, Karten und Netzwerkspiel

- **Halbzeit:** Die Spieler gehen in die Kabine, das Trainermenü öffnet sich, danach werden die Seiten getauscht.
- **Trainer:** mit `T` oder dem rechten Stick (drücken) jederzeit im Spiel. Fünf Wechsel, Formation und Taktik. Müde Spieler werden langsamer, Verletzte sollten raus.
- **Regeln:** Fouls, Gelbe und Rote Karten, Gelb-Rot, Freistöße mit Mauer, Elfmeter und Verletzungen. In der Karriere folgen Sperren und Ausfälle. Abschaltbar in den Einstellungen.
- **Freistoß und Elfmeter:** Ecke mit W/S oder linkem Stick wählen, `R`/B schießt, `E`/A passt.
- **Zu zweit im Netzwerk:** Jeder an seinem Computer, beide mit derselben Version. Der Gastgeber spielt Heim, der Gast Auswärts.
  1. Gastgeber: *Zu zweit spielen (Netzwerk)* → *Spiel eröffnen*. Die eigene Adresse wird angezeigt.
  2. Gast: dasselbe Menü öffnen. Das Spiel wird im Heimnetz meist gefunden, sonst Adresse eintippen, dann *Beitreten*.
  3. Gastgeber: Teams wählen und *Anpfiff!*
  - Nur für das eigene Heimnetz gedacht. Firewall: UDP-Port 24555 beim Gastgeber, UDP-Port 24556 beim Gast für die automatische Suche.
  - Öffnet einer das Menü, pausiert das Spiel für beide. Geht der Gast, spielt der Computer weiter. Die Torwiederholung entfällt im Netzwerkspiel.

Tests: `godot --headless --fixed-fps 60 --path . -s res://tests/verify_match_v18.gd` und `GODOT_BIN=godot tests/verify_network.sh`

## Version 1.7 – Torwart, Fankurve und Einlaufen

- **Torwart:** erkennt Schüsse, hechtet, fängt oder lenkt um den Pfosten (Ecke).
- **KI:** läuft sich frei, spielt nach vorne, schießt in die Ecken, klärt vor dem eigenen Tor und blockt Schüsse.
- **Vor dem Anpfiff:** Karten-Choreo, Einlaufen aus dem Tunnel mit Musik, beide Teams in einer Reihe. Überspringen mit Leertaste, Enter oder A/B/Start.
- **Zuschauer:** springen beim Tor auf und reißen die Arme hoch, Gästefans jubeln nur für ihr Team.
- **Torjubel nach Schönheit:** vom Abstauber bis zum Traumtor, mit passendem Ton und Spielerjubel.
- **Stadionkulisse:** Die Fans sind das ganze Spiel über zu hören und werden vor dem Tor lauter. Raunen bei Paraden, Pfiffe bei Anstoß, Halbzeit und Abpfiff.
- **Einstellungen:** Musik, Stadiongeräusche und Einlaufen sind abschaltbar. Alle Einstellungen bleiben gespeichert.
- **Behoben:** Ball über der Latte zählte teils als Tor oder blieb hinter dem Tor liegen; Tore zählten schon auf der Linie; ein simulierter Spieltag konnte doppelt gewertet werden; Teams konnten ohne Torwart antreten.

Eigene Musik und Geräusche: Dateien in `assets/audio/` ablegen und das Projekt einmal im Godot-Editor öffnen. Gesucht werden `einlaufmusik`, `jubel1` bis `jubel4` (1 = Abstauber, 4 = Traumtor), `kulisse` (Dauergeräusch), `raunen` (Parade, knapp vorbei) und `pfiff` als `.mp3`, `.ogg` oder `.wav`. Fehlen sie, spielen die `standard_`-Dateien. Die Lautstärke gleicht das Spiel selbst an.

Test: `godot --headless --fixed-fps 60 --path . -s res://tests/verify_match_v17.gd`

## Gameplay 1.6 – Ballbesitz statt Balljagd

- Grundtempo ca. 24 % geringer, langsamere Beschleunigung, weichere Drehung und Kamera.
- Genau ein Ballbesitzer; physikalische Führung in Fußnähe, auch beim Drehen und Anhalten. Pass und Schuss lösen den Ballbesitz auf.
- Gezielter Zweikampf (F/L bzw. X): Distanz, Blickrichtung, Ballzugang, Abschirmen und kurze Erholungszeit. Keine automatischen Impulse durch fremde Spieler.
- Pro Mannschaft höchstens ein ausgewählter Pressingspieler; bei eigenem Ballbesitz halten Mitspieler ihre Formation. Passwahl berücksichtigt freie Passwege und Abstand zum Gegner.
- KI trägt den Ball bewusst, reagiert auf Druck und sucht bei Pässen einen Empfänger; keine sofortigen automatischen Torschüsse bei jedem Kontakt.
- HUD zeigt den aktuellen Besitzer bzw. freien Ball.
- Steuerung, Regeln, Karriere, Grafik und Speicherpfad wie in v1.5.
- Tests: verify_possession_v16.gd und verify_ai_flow_v16.gd sowie bisherige Regressionen.
- Einschränkungen: Dribbling ist ein physikalisches Spielsystem, noch keine individuelle Fußkontakt-Animation. Die Zweikampflogik ist noch kein vollständiges Foul-/Schiedsrichtersystem. Menschliche Spieltests sind weiterhin erforderlich.

## Version 2.0 – Pokal, zwei Ligen, Abseits, Wetter, Training, Kommentator

- **Pokal:** vier Runden zwischen den Spieltagen, bei Unentschieden Verlängerung und Elfmeterschießen, Finale im eigenen Finalstadion, Pokalübergabe. Auch im Freundschaftsspiel wählbar („Unentschieden: Verlängerung + Elfmeter“).
- **Zwei Ligen** mit je acht Vereinen, zwei Auf- und zwei Absteiger. Alte Karrieren werden übernommen: Verein, Kader und Geld bleiben, die Saison beginnt neu.
- **Abseits** mit eingeblendeter Linie, abschaltbar. Die Abwehr verteidigt als Kette, Stürmer lauern auf ihrer Höhe.
- **Angeschnittene Schüsse** (`X`) und **Lupfer** (`V`).
- **Trainingsplatz:** freies Üben, Torschuss, Pässe dosieren, Freistöße, Elfmeter, Ecken.
- **Wetter:** Im Regen rutscht der Ball weiter, im Schnee bleibt er eher liegen.
- **Schwierigkeit:** Leicht, Normal, Schwer.
- **Statistik** in der Halbzeit und nach dem Spiel, mit Spieler des Spiels.
- **Kommentator:** Stimme und Text, nur Text oder aus. Eigene Aufnahmen: MP3-Dateien mit gleichem Namen nach `assets/audio/kommentar` legen, zum Beispiel `tor_traum_1.mp3`, und das Projekt einmal im Godot-Editor öffnen.
- **Spielernamen** sind frei erfunden.

## Version 2.1 – Begrüßung im Kameraflug und neue Stimme

- **Begrüßung:** Der Kommentator beginnt schon beim Flug über das Stadion, passend zu Liga, Pokal, Finale oder Freundschaftsspiel. Er stellt beide Vereine vor und erzählt eine kleine (erfundene) Geschichte. Im Rückspiel nennt er den tatsächlichen Ausgang des Hinspiels. Mit Leertaste, Enter oder A/B/Start überspringbar.
- **Neue Stimme:** 172 Sätze mit Gefühl, erzeugt mit ElevenLabs (KI-Stimme). Musik und Jubel werden leiser, solange er spricht.
- **Behoben:** Manche Rückspiele fanden im selben Stadion wie das Hinspiel statt.

## Version 2.2 – Torwart spielen, 16 eigene Stadien, Menümusik

- **Torwart:** Hat er den Ball, steuerst du ihn sofort. `E` Abwurf (genau, bis 25 m), `R` Abschlag (hoch, bis 50 m), `X` Dropkick (flach und fest, bis 38 m), `F` Ball ablegen und mit dem Fuß weiterspielen. Halten bestimmt die Weite, Linie und Kreis zeigen das Ziel. Controller: A, B, LT + B, X. Nach zehn Sekunden muss der Ball weg, Rückpässe darf er nicht aufnehmen. Auch den Abstoß führst du selbst aus.
- **Stadien:** Jeder der 16 Vereine hat ein eigenes Gebäude und eine eigene Umgebung mit Wahrzeichen, dazu kommt ein Finalstadion. Die Entwürfe greifen den Charakter der Städte auf, sind aber keine Nachbauten echter Stadien. Gebaut werden sie in `scripts/stadium_builder.gd`.
- **Musik im Menü:** abschaltbar über „Musik“ in den Einstellungen. Eigene Musik: `assets/audio/menuemusik.mp3`.

## Version 2.3 – Zu zweit an einem PC, Fernsehanzeige, Einführung

- **Fernsehanzeige:** Vereinskürzel, Spielstand und Uhr, Karte mit allen Spielern, Name und Kraft deines Spielers. `F1` zeigt die Tasten.
- **Einwurf:** Du wirfst selbst. Richtung mit der Laufsteuerung, Pass-Taste flach, Schuss-Taste weit und hoch, halten = weiter. Nach zehn Sekunden wird automatisch geworfen.
- **Zu zweit an diesem PC:** gegeneinander oder in einer Mannschaft. Mit zwei Controllern hat jeder einen, mit einem spielt Spieler 1 auf der Tastatur, ohne Controller teilen sich beide die Tastatur (Spieler 2: Pfeiltasten laufen, `Enter` Sprint, `,` Pass, `.` Schuss, `M` angeschnitten, `N` Lupfer, `-` Zweikampf, `H` Kopfball, `B` Wechsel).
- **Tasten ändern:** Einstellungen → „Tasten und Controller ändern“. Für beide Tastaturspieler und den Controller, mit Zurücksetzen.
- **Einführung:** acht kurze Übungen vom Laufen bis zum Abwurf des Torwarts.
- **Torjägerliste:** für beide Ligen unter „Tabelle & Spielplan“, dazu der Torschützenkönig im Saisonrückblick.
- **Kommentator nennt Namen:** 250 Spielernamen beim Tor, bei Chancen und Paraden (`assets/audio/namen/`, KI-Stimme von ElevenLabs).
- **Fangesänge:** ein eigener für jeden Verein (`assets/audio/fans/`), dazu Klatschen. Lautstärke über „Lautstärke der Fans“.
- **Vermittlungsserver:** Anleitung für Debian 12 und Prüfprogramm im Ordner `server/`.
- **Behoben:** Ein neues Spiel mitten im Torjubel oder Einlaufen ließ den Ball eingefroren zurück.

Test: `verify_match_v23.gd`

## Version 2.4 – Spieler entwickeln sich

- **Junge werden besser:** bis etwa 24, mit viel Spielzeit schneller. Jeder hat eine Obergrenze, im Kader steht zum Beispiel „68 (bis 81)“.
- **Alte lassen nach:** ab 31 zuerst Tempo und Ausdauer. Zwischen 33 und 37 hören Feldspieler auf, Torhüter vier Jahre später.
- **Talente kommen nach:** Für jeden, der aufhört, rückt jemand aus der Jugend nach. Dein Verein bekommt jeden Sommer ein weiteres Talent (Kader höchstens 18), selten ist ein Riesentalent dabei.
- **Kader-News:** nach jedem Saisonwechsel und unter „Tabelle & Spielplan“: wer besser wurde, wer aufhört, wer neu ist.
- **Transfermarkt:** wechselt jeden Sommer einen Teil der Angebote.
- **Namen:** 310 aufgenommene Nachnamen. Hört ein Spieler auf, pausiert sein Name einige Jahre und kommt dann mit einem neuen Spieler wieder.
- Karrieren aus 2.3 laufen weiter. Einmalig werden die Altersangaben neu verteilt, die Stärken bleiben.
- **Marktwerte:** Spitzenspieler kosten jetzt deutlich mehr, junge Talente zusätzlich.
- **Internetspiel ohne Einrichten:** Der Vermittlungsserver ist fest eingetragen, eine andere Adresse lässt sich weiter eintippen.
- **Vermittlungsserver als Paket für Debian 12:** `packaging/build_server_deb.sh`, Anleitung in `server/ANLEITUNG.md`.

Test: `verify_match_v24.gd`

### 2.4.1 – Neuer Elfmeter

- Die Kamera steht hinter dem Schützen, ein Ring zeigt das Ziel im Tor. Bewegt wird er mit der Laufsteuerung.
- Schuss halten lädt die Kraft, im grünen Bereich loslassen. Zu schwach: Der Torwart hat Zeit. Zu fest: Der Ball streut und geht oft drüber, der Ring wächst mit.
- Angeschnitten täuscht den Torwart öfter, ist aber ungenauer. Der Lupfer lebt davon, dass er springt.
- Gilt im Spiel, im Elfmeterschießen, beim Training, zu zweit und im Netzspiel (beide brauchen dieselbe Version).

Test: `verify_match_v241.gd`

### 2.5.3 – Weniger Verletzte, volle Bank

- Verletzungen sind viermal seltener, meist nur für ein Spiel, und höchstens zwei Spieler je Mannschaft fallen gleichzeitig verletzt aus.
- Wird der Kader dünn, rücken Jugendspieler nach: möglichst fünf Mann auf der Bank, dabei ein Torwart. Gilt auch für laufende Karrieren.

Test: `tests/verify_bench.gd`

### 2.5.2 – Regelwerk

- **Zweite Berührung:** Wer Anstoß, Einwurf, Ecke, Freistoß, Abstoß oder Elfmeter ausführt, darf erst wieder an den Ball, wenn ihn ein anderer berührt hat. Der Anstoß wird gepasst, nicht losgedribbelt.
- **Kein Tor** direkt aus Einwurf oder indirektem Freistoß (nach Abseits) und kein Eigentor direkt aus einem Standard.
- **Torwart:** keine Hand bei Rückpässen und außerhalb des Strafraums, höchstens acht Sekunden Ball in der Hand, beim Elfmeter auf der Linie.
- **Freistoß:** Gegner im vollen Abstand; bei Freistößen aus dem eigenen Strafraum warten sie außerhalb.
- **Nachspielzeit** für Tore, Wechsel, Karten und Verletzungen; kein Abpfiff, solange ein Elfmeter oder Schuss unterwegs ist.
- **Wechsel** nur bei Unterbrechungen, in der Verlängerung einer mehr. Jede fünfte Gelbe Karte kostet ein Spiel.
- **Elfmeterschießen:** Alle schießen einmal, bevor jemand zum zweiten Mal antritt.
- **Farben:** Torhüter und Schiedsrichter heben sich von beiden Mannschaften ab.

Test: `tests/verify_rules.gd`

### 2.5.1 – Anstoß und Schwierigkeit

- **Anstoß:** Kein Gegner im Mittelkreis und alle in der eigenen Hälfte, bis der Ball gespielt ist. Die Uhr beginnt mit dem Ball.
- **Schwierigkeit:** In der Karriere spielt der Computer von der Regionalliga bis zur 1. Liga und Königsklasse immer besser, zusätzlich zur Einstellung Leicht/Normal/Schwer. Im Pokal zählt die Liga des Gegners.

Test: `tests/verify_match_v251.gd`

### 2.5.0 – Von der Regionalliga in die Königsklasse

- **Neue Grafik:** Spieler mit echtem Körperbau, Gesichtern, Frisuren und Faltenwurf, Trikots mit Muster, Wappen, Sponsor, Name und Nummer. Fotografierte Oberflächen und Himmel rund ums Stadion.
- **Neue Bewegungen:** natürliches Laufen und Sprinten, Seit- und Rückwärtsschritte, Salto, Tänze und Siegerfaust; jeder Spieler jubelt auf seine Art.
- **Grafik: Automatisch** beginnt passend zur Grafikkarte und schaltet von selbst zurück, wenn das Spiel ruckelt. Fest einstellbar in den Einstellungen.
- **Neue Karriere mit Vereinswahl:** Jeder der 32 deutschen Vereine ist wählbar. Er startet auf Wunsch ganz unten in der Regionalliga mit einer passenden kleinen Mannschaft oder in seiner eigenen Liga.
- **Vier Ligen:** 1. Liga, 2. Liga, 3. Liga und Regionalliga mit je acht Vereinen, zwei steigen auf, zwei steigen ab.
- **Pokal mit 32 Vereinen** und fünf Runden.
- **Königsklasse:** Die zwei Besten der 1. Liga treten gegen 14 erfundene Vereine aus Europa an, erst in Vierergruppen, dann im K.-o.-System.
- **Dreifache Belastung:** Spiele unter der Woche stecken in den Beinen. Die Kraft steht im Kader, wer nicht wechselt, geht müde ins Spiel.
- **Abstoß nach Regel:** Erst wenn alle den Strafraum verlassen haben, darf der Torwart abstoßen.
- **Saisonform:** Wer gut in Form ist, ist es in Liga und Pokal. Ein Absteiger holt nicht mehr nebenbei den Pokal.
- **Fünf Spielweisen:** Mauern, Kontern, Ausgewogen, Offensiv, Alles nach vorn. Einstellbar vor dem Spiel, beim Trainer und während des Spiels mit G oder dem linken Stick (drücken). Bei Ballbesitz rücken jetzt auch Mittelfeld und Außenverteidiger auf und laufen sich frei.
- **30 neue Vereine mit eigenem Stadion**, vom Heidesportplatz bis zum Estadio Corona.
- **Transfermarkt, Preise und Einnahmen** passen zur Liga.
- **Der Gastgeber steht immer vorn**, auch wenn du auswärts spielst: auf der Anzeige, im Vorspann, in der Halbzeit und in der Statistik.
- **Die Torwiederholung kommt immer.** Überspringen lässt sie sich erst, wenn sie läuft.
- Laufende Karrieren gehen weiter: Verein, Tabelle und Geld bleiben, die Königsklasse kommt mit der nächsten Saison dazu.

### 2.4.3 – Ball abnehmen, Torwart beim Elfmeter, alles mit dem Controller

- **Ball abnehmen:** Die Zweikampf-Taste ist jetzt ein kurzer Einsatz zum Ball statt eines einzigen Augenblicks. Von vorn und von der Seite klappt es aus gut zwei Metern, nur direkt von hinten schirmt der Gegner den Ball ab. Ein Fehlversuch kostet weniger als eine Sekunde.
- **Du spielst immer den Mann am Ball.** Holt ein Mitspieler den Ball, steuerst du ihn sofort.
- **Torwart beim Elfmeter:** Beim Elfmeter gegen dich bist du der Torwart. Erst tanzt du auf der Linie, dann pfeift der Schiedsrichter den Ball frei, dann springst du: Ecke halten und Schuss oder Zweikampf drücken. Wer sich auf eine Seite stellt, lockt den Schützen in die andere, viel Bewegung macht ihn nervös. Gilt auch im Elfmeterschießen und zu zweit.
- **Alle Menüs mit dem Controller:** Stick oder Steuerkreuz gehen dorthin, wo sie hinzeigen, LB und RB durch alles der Reihe nach, A geht vom Spieler weiter zur Bank und zum Auswechseln, B einen Schritt zurück, Start pfeift an. Ein heller Rahmen zeigt, wo du bist. Auch der Code fürs Netzspiel lässt sich mit dem Stick schreiben.
- **Abseits mit Standbild:** Nach dem Pfiff zeigt das Bild den Moment des Passes mit Linie, rotem Ring und Abstand. Bis zu 40 Zentimeter gelten jetzt als gleiche Höhe.
- **Neue Übungen** auf dem Trainingsplatz: „Ball abnehmen“ und „Elfmeter halten“.
- **Große Bildschirme:** Menüs und Anzeigen wachsen mit dem Fenster und bleiben in der Mitte.
- Fürs Netzspiel brauchen beide 2.4.3.

### 2.4.2 – Torschuss mit Kraftbalken, Fehler beim Elfmeter behoben

- **Torschuss mit Kraftbalken:** Kurz tippen schießt wie bisher, halten lädt den Balken, schneller als beim Pass. Bis etwa drei Viertel bleibt der Schuss sicher, ganz voll geht er meist drüber. Gilt auch für angeschnittene Schüsse und Freistöße.
- Nach verwandelten Elfmetern im Training und im Elfmeterschießen sagte der Kommentator manchmal, der Ball sei knapp vorbei.
- Sehr harte Schüsse ins Tor konnten im Training als „Daneben“ zählen.
- Verschossene Elfmeter fliegen sichtbar weiter, dazu steht „DRÜBER!“ oder „VORBEI!“ im Bild. Das Tornetz hat jetzt auch oben einen Widerstand.
