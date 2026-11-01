# OpenFootball3D – PROGRESS.md (Stand: Version 1.1)

## 1. Bestandsaufnahme & Sicherung vor Weiterarbeit

- **Projektpfad & Repository:** `/workspaces/OpenFootball3D` (`https://github.com/jogy147/OpenFootball3D`, Branch `main`).
- **Ausgangs-Commit vor Sitzungsfortsetzung:** `01b9986` (`feat: implement OpenFootball3D v0.2 to v1.0 ...`, getaggt als `v1.0-pre-fix`).
- **Vorgefundener Zustand:** In der vorherigen Sitzung waren 6 Dateien (`scripts/ball.gd`, `scripts/goal_detector.gd`, `scripts/humanoid_visual.gd`, `scripts/pitch.gd`, `scripts/player.gd`, `scripts/team_data.gd`) bereits für v1.1 modifiziert, jedoch noch nicht in `scripts/main.gd`, `scripts/career_manager.gd`, `scripts/career_menu_ui.gd` und `tests/verify_v01.gd` zusammengeführt.
- **Datierte Sicherung außerhalb des Projektordners:**
  - Pfad: `/home/codespace/.gemini/antigravity-cli/brain/13f5751c-5d66-49d5-b38e-725de3e46b1f/scratch/backup_20261101_1633_commit_01b9986/`
  - Enthält `BASE_COMMIT.txt` (`01b9986`), `GIT_STATUS.txt`, `working_tree.patch` sowie das Komplettarchiv `OpenFootball3D_snapshot_20261101_1633.tar.gz`.

---

## 2. Fehleranalyse & Durchgeführte Korrekturen (Version 1.1)

### Fehler 1: KI-Spieler verlassen das Spielfeld und laufen bis auf die Stadiontribünen
- **Ursache:**
  1. In Version 1.0 lagen die unsichtbaren Kollisionswände erst bei `pitch_length/2 + boundary_margin` (`X = ±34 m`, `Z = ±24 m`), während die Spielfeldlinien bei `X = ±30 m` und `Z = ±20 m` endeten.
  2. Wenn der Ball über die Seiten- oder Torlinie rollte, liefen die KI-Spieler dem Ball ungebremst hinterher und drückten sich gegenseitig in den Tribünenbereich.
- **Durchgeführte Korrektur:**
  - In `scripts/player.gd` wurde `_enforce_navigation_bounds()` implementiert: Jeder Spieler wird nach `move_and_slide()` strikt auf den gültigen Navigationsbereich `X ∈ [-30.75 m, +30.75 m]` und `Z ∈ [-20.75 m, +20.75 m]` begrenzt (bzw. `±1.40 m` Toleranz ausschließlich für den ausführenden Spieler während eines Einwurfs/Eckballs über `allow_out_of_bounds_for_set_piece`).
  - Da die Nordtribüne erst bei `Z = -24.5 m` und die Hintertortribünen bei `X = ±35.2 m` beginnen, kann kein Spieler mehr auf die Ränge gelangen.
  - Zusätzlich begrenzt `_compute_ai_movement_and_actions()` die KI-Zielkoordinaten strikt auf das Innere des Spielfelds (`±29.7 m` / `±19.7 m`).

### Fehler 2: Einwurf funktioniert nicht / Fehlende Zustandsmaschine für Spielunterbrechungen
- **Ursache:**
  - In Version 1.0 setzte `_check_out_of_bounds_rules()` lediglich den Ball zurück (`ball.reset_ball()`), ohne das Spiel zu unterbrechen, ohne die letzte Ballberührung (`ball.last_touch_team`) für Seitenaus auszuwerten und ohne einen Einwerfer sowie Mitspieler zu positionieren.
- **Durchgeführte Korrektur:**
  - In `scripts/main.gd` wurde die vollständige Zustandsmaschine `MatchState` implementiert:
    `PLAYING`, `THROW_IN`, `CORNER`, `GOAL_KICK`, `KICK_OFF`, `HALF_TIME`, `FULL_TIME`.
  - Überschreitet der Ball die Seitenlinie (`abs(ball.z) > half_w + ball.radius`), wird das Spiel unterbrochen (`MatchState.THROW_IN`), anhand von `ball.last_touch_team` die gegnerische Mannschaft als einwurfberechtigt ermittelt, der Ball an der Seitenlinie platziert, der nächste Feldspieler dieser Mannschaft als Einwerfer an die Seitenlinie gestellt, ein Mitspieler als Anspielstation positioniert, Gegner auf Mindestabstand (5 m) gehalten und der Einwurf kontrolliert ins Feld ausgeführt, bevor auf `PLAYING` zurückgeschaltet wird.
  - Analog wurden `CORNER` (Eckball), `GOAL_KICK` (Abstoß), `KICK_OFF` (Anstoß nach Tor/Halbzeit), `HALF_TIME` und `FULL_TIME` über dieselbe Zustandsmaschine angebunden.

### Fehler 3: Spieler fliegen unkontrolliert in die Luft / Sprungphysik
- **Ursache:**
  - In Version 1.0 lagen alle 22 `CharacterBody3D`-Spieler und der `RigidBody3D`-Ball auf demselben Standard-Kollisionslayer (`Layer 1`). Wenn mehrere Spieler gleichzeitig zum Ball liefen, verkeilten sich die Kapsel-Collider mit dem Ball bzw. untereinander; Godots `move_and_slide()`-Depenetration katapultierte Spieler mit enormer positiver `velocity.y` nach oben.
- **Durchgeführte Korrektur:**
  - Saubere Physik-Layer-Trennung:
    - `Pitch` (Boden & Außenbanden): `collision_layer = 1`
    - `Ball` (`RigidBody3D`): `collision_layer = 2`, `collision_mask = 1`
    - `Player` (`CharacterBody3D`): `collision_layer = 4`, `collision_mask = 1` (`motion_mode = MOTION_MODE_GROUNDED`, `floor_block_on_wall = true`)
    - `GoalDetector` (`Area3D`): `collision_mask = 3` (erkennt den Ball auf Layer 2 zuverlässig)
  - Horizontale Spieler-Abstandshaltung (`_apply_horizontal_player_separation()`) und Ballführung funktionieren rein horizontal ohne vertikale Kollisions-Impulse.
  - Zusätzlich wurde eine kontrollierte Sprungmechanik (`perform_jump()` auf Taste `C`) mit nachvollziehbarer Schwerkraft, strikter Maximalhöhe (`max_jump_height = 1.15 m`), Sperre gegen Mehrfach-/Luftsprünge (`is_jumping`, `jump_cooldown`) und sicherer Landung auf `Y = 0.02 m` implementiert.

### Fehler 4: Spielerwechsel (Q und Tab) funktioniert nicht zuverlässig
- **Ursache:**
  1. In Version 1.0 wurden `KEY_Q` und `KEY_TAB` in `_unhandled_input()` abgefragt. Sobald ein UI-Control im HUD Fokus hatte, schluckte Godots GUI-System die `Tab`-Taste (`ui_focus_next`), bevor `_unhandled_input()` erreicht wurde.
  2. Zudem gab `switch_to_closest_home_player()` häufig denselben Spieler zurück, wenn dieser bereits am nächsten zum Ball stand (der `0.5 m`-Bias war zu klein).
- **Durchgeführte Korrektur:**
  - `scripts/main.gd` verarbeitet `KEY_Q`, `KEY_TAB` und `KEY_ESCAPE` jetzt direkt in `_input(event)` und markiert das Event via `get_viewport().set_input_as_handled()`.
  - **`Tab` (`switch_to_closest_home_player(true)`)**: Wählt zuverlässig den ballnächsten Feldspieler; ist der aktuell gesteuerte Spieler bereits der nächste, wird garantiert zum zweitnächsten Mitspieler gewechselt.
  - **`Q` (`switch_to_next_suitable_home_player()`)**: Rotiert deterministisch durch die 4 ballnächsten Feldspieler.
  - Beim Wechsel wird `is_human_controlled` exklusiv auf den neuen Spieler gesetzt, der vorherige Spieler kehrt sofort in die KI-Steuerung zurück, die Kamera (`camera.target`) schwenkt auf den neuen Spieler, und der aktive Spieler erhält sowohl den gelben Boden-Markierungsring (`TorusMesh`) als auch eine eingeblendete Namens-/Rückennummer-Markierung (`▼ #Nr Name`) über dem Kopf.

---

## 3. Karrieremodus & Hauptmenü (Teil 2) sowie Grafik-Verbesserungen (Teil 3)

- **Hauptmenü (`scripts/career_menu_ui.gd`)** mit allen 5 geforderten Punkten:
  1. **Freundschaftsspiel** (inkl. freier Heim-/Auswärts-Vereinsauswahl)
  2. **Neue Karriere** (mit Vereinsauswahl)
  3. **Karriere fortsetzen** (lädt gespeicherten Spielstand aus `user://career_save_v1_1.json`)
  4. **Einstellungen** (Intel-GPU-Grafikoptionen: Stadiontribünen ein/aus, Echtzeit-Schatten ein/aus, TV-Kamera-Zoom)
  5. **Spiel beenden**
- **Erweiterter Karrieremodus (`scripts/career_manager.gd`, `scripts/team_data.gd`)**:
  - 15-Spieler-Kader pro Verein (11 Startelf + 4 Auswechselbank).
  - **Aufstellung bearbeiten**: Spieler zwischen Startelf (`START-11`) und Bank (`BANK`) tauschen (`swap_club_lineup`) sowie Taktik-Formation zwischen `4-3-3`, `4-4-2` und `3-5-2` umschalten.
  - **Transfers & Finanzen**: Spieler auf dem Transfermarkt kaufen (`buy_transfer_player`) und eigene Kaderspieler verkaufen (`sell_squad_player`), Wochengehälter-Abzug pro Spieltag, Vertragsverlängerung und Spezialtraining.
  - **Persistente Speicherung**: Automatische und manuelle JSON-Speicherung (`save_career()` / `load_career()`) des gesamten Karrierefortschritts inklusive Spielplan, Tabellenständen, Kadern, Aufstellungen und Transfermarkt.
- **Grafik & Präsentation (`scripts/humanoid_visual.gd`, `scripts/pitch.gd`, `scripts/follow_camera.gd`)**:
  - Verbesserte humanoide Körperproportionen (athletischer Oberkörper, Hals, artikulierte Kniegelenke bei Lauf- und Schussanimationen, Trikotnummern vorn und hinten, Overhead-Spielername).
  - Spielfeld mit 12 gemähten Rasenstreifen, Mittelkreis (`TorusMesh`), Anstoßpunkt, 16m-Strafraum, 5m-Torraum, Elfmeterpunkten und klar sichtbaren Tornetzen (inkl. Netzstreben).
  - Dynamische TV-Kamera mit leichtem Distanz-Zoom und übersichtlichem Broadcast-Scoreboard im HUD.

---

## 4. Testergebnisse (Headless-Prüfung vs. Grafische Prüfung auf Kubuntu)

### Im GitHub Codespace (Headless) erfolgreich geprüft (`tests/verify_v01.gd`):
- **[PASS] Test 1:** 3D-Spielfeld, sichtbare Tornetze, Kniegelenk-Pivots, Trikotnummern vorn/hinten, Markierungsring & Overhead-Spieleranzeige.
- **[PASS] Test 2 (Bug #4):** Mehrfacher Spielerwechsel per `Tab` (ballnächster Spieler) und `Q` (Rotation durch geeignete Mitspieler), exklusive Eingabehoheit (`human_count == 1`), Kamera-Nachführung.
- **[PASS] Test 3 (Bug #3):** Kontrollierter Sprung (`perform_jump()`), Blockierung von Doppelsprüngen in der Luft, Einhaltung der Maximalhöhe (`<= 1.15 m`) und saubere Landung auf `Y = 0.02 m`.
- **[PASS] Test 4 (Bug #2):** Zustandsmaschine für `THROW_IN` (Seitenaus Home -> Einwurf Away -> Pass ins Feld -> `PLAYING`), `CORNER` (Toraus durch Verteidiger -> Eckball) und `GOAL_KICK` (Toraus durch Angreifer -> Abstoß).
- **[PASS] Test 5 (Bug #1 & #3):** Langzeit-Simulation über 360 Physik-Frames mit allen 22 aktiven Spielern: Kein einziger Spieler verlässt die gültigen Spielfeldgrenzen (`Max |X| <= 30.8 m`, `Max |Z| <= 20.8 m`) oder hebt unkontrolliert ab.
- **[PASS] Test 6:** Torerkennung und Übergang über `KICK_OFF` zurück zu `PLAYING`.
- **[PASS] Test 7 (Karrieremodus):** Vereinsauswahl, Aufstellungstausch (`START-11 <-> BANK`), Formationswechsel (`4-4-2`), Spielerverkauf, Spielerkauf, Simulation über 3 Spieltage und vollständiger Save/Load-Zyklus (`save_career` / `load_career`).

### Was mangels Grafik-Umgebung im Codespace auf dem Kubuntu-Laptop (Godot 4.7.2) geprüft werden muss:
1. Subjektives Spielgefühl beim manuellen Drücken von `Q` und `Tab` im laufenden 3D-Match sowie Sichtbarkeit des gelben Auswahlrings und des Overhead-Spielernamens.
2. Optischer Eindruck der Einwurf-, Eckball- und Abstoß-Ausführung aus der TV-Kameraperspektive.
3. Bedienung des neuen Hauptmenüs, der Aufstellungs-Tauschfunktion und der Grafikeinstellungen per Maus auf dem Kubuntu-Desktop.


---

## 5. Debian-Paketierung (`openfootball3d_1.1.0-1_amd64.deb`), Grafische Xvfb-Tests & Engine-Analyse

### 5.1 Ursache & Nachweis zur Headless-Shutdown-Meldung `ERROR: Parameter "m" is null (mesh_get_surface_count)`
- **Beobachtung:** Beim Beenden von Godot 4.3 im reinen `--headless`-Modus (`--rendering-driver dummy`) erscheint nach `quit(0)` exakt eine Zeile:
  `ERROR: Parameter "m" is null. at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)`.
- **Technische Ursache & Nachweis:**
  1. Im Godot-4.3-Dummy-Renderer (`RendererDummy::MeshStorage`) legt `TextMesh` / `Label3D` (genutzt für die Trikotnummern auf den Spielern) intern einen Font-Glyph-Mesh-Cache an. Beim Prozess-Shutdown gibt der Dummy-MeshStorage zunächst die Dummy-Mesh-RIDs frei, bevor der globale TextServer seinen Glyph-Cache leert und dabei `mesh_get_surface_count()` auf dem bereits genullten Dummy-Mesh-Pointer aufruft.
  2. **Gegenprobe mit echtem OpenGL-3-Renderer (`--rendering-driver opengl3` unter Xvfb):** Beim Start und Beenden derselben kompilierten Spiel-Binary über `xvfb-run -a /usr/bin/openfootball3d --quit-after 120` sowie beim grafischen Smoke-Test (`--smoke-test-gui`) tritt dieser Fehler **nicht** auf (0 `mesh_get_surface_count`-Meldungen), weil der echte OpenGL-3-Renderer (`GLES3::MeshStorage`) die RID-Freigabereihenfolge beim Shutdown vollständig implementiert.
  3. Es handelt sich somit nachweislich um eine harmlose Shutdown-Eigenheit des `dummy`-Renderers von Godot 4.3.stable und nicht um einen Szenen- oder Spiellogikfehler.

### 5.2 Grafischer Xvfb-Test mit echten Eingabeereignissen (`InputEventMouseButton` & `InputEventKey`)
Um nicht nur programmgesteuerte Funktionsaufrufe zu testen, wurde das installierte Paket `/usr/bin/openfootball3d` in einem virtuellen X11-Server (`xvfb-run -a -s "-screen 0 1280x720x24"`) mit Mesa OpenGL (`Compatibility`-Renderer) und isoliertem `XDG_DATA_HOME` gestartet:
1. **Regulärer Spielstart ohne Spezial-Flags (`/usr/bin/openfootball3d --quit-after 120`):** Startet fehlerfrei ins Vollbild-Hauptmenü (1280×720) und beendet sich sauber mit Exit-Code `0`.
2. **Echte Mausklick-Events (`InputEventMouseButton` via `Viewport.push_input`):**
   - Klick auf die Bildschirmkoordinaten von `BtnNewCareer` im Hauptmenü wechselt zuverlässig in die 3-spaltige Karriere-Zentrale (`smoke_2_career_hub.png`).
   - Klick auf `BtnPlayMatch` startet das 3D-Match (`smoke_3_3d_match.png`).
3. **Echte Tastatur-Events (`InputEventKey` via `Viewport.push_input`):**
   - `KEY_TAB` wechselt im laufenden 3D-Spiel von `#9` auf den ballnächsten Mitspieler `#6`.
   - `KEY_Q` rotiert weiter auf Mitspieler `#11`.
   - `KEY_ESCAPE` öffnet und schließt das Haupt-/Karrieremenü während des laufenden Spiels.
4. **Isoliertes `XDG_DATA_HOME`:** Alle Spielstände (`career_save_v1_1.json`) werden unter `$XDG_DATA_HOME/OpenFootball3D` angelegt; `/usr` bleibt zu 100 % unverändert.

### 5.3 Reale Testgrenzen der Cloud-Umgebung
- **Getestet (Ubuntu 24.04.5 LTS Container mit Xvfb + Mesa llvmpipe OpenGL 4.5 / GL Compatibility):** Paketbau (`dpkg-deb`), Installation (`dpkg -i`), Deinstallation (`apt-get remove`), Reinstallation, `desktop-file-validate`, `ldd`-Abhängigkeiten, Xvfb-OpenGL-Rendering, echte Maus-/Tastatur-Events im Viewport und Save/Load-Persistenz.
- **Nicht in der Cloud-Umgebung testbar (auf dem Kubuntu-26.04-Laptop zu prüfen):**
  1. Echte Hardware-GPU-Beschleunigung auf dem physischen Intel/AMD-Grafikchip (im Container rendert Mesa über Software-`llvmpipe`).
  2. Physische Audio-Ausgabe über ALSA/PipeWire/PulseAudio-Lautsprecher.
  3. Sichtbarkeit und Klick-Start direkt aus dem echten KDE-Plasma-Startmenü (Kicker/Kickoff) unter Kubuntu 26.04.
