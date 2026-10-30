# OpenFootball3D (Version 1.0 – inkl. v0.2 bis v1.0 Roadmap)

Ein eigenständiges, freies 3D-Fußballspiel mit Karrieremodus in **Godot 4 (GDScript)** – komplett ohne kostenpflichtige Dienste oder urheberrechtlich geschützte Fremd-Assets und speziell für ältere/integrierte Intel-Grafikchips unter Linux (Kubuntu) optimiert.

---

## Projektstruktur

```text
/workspaces/OpenFootball3D/
├── project.godot                # Godot 4 Projektkonfiguration (v1.0.0, GL Compatibility, Intel-GPU optimiert)
├── icon.svg                     # Freies Projekt-Icon (SVG)
├── scenes/
│   ├── main.tscn                # Hauptszene (Stadion, 22 Spieler, Ball, TV-Kamera, Torsensoren, HUD & Karrieremenü)
│   └── player.tscn              # Wiederverwendbare 3D-Spielerszene (CharacterBody3D + HumanoidVisual)
├── scripts/
│   ├── main.gd                  # GameManager (11v11 Match-Loop, Halbzeit/Spielende, Regeln, Spielerwechsel, HUD)
│   ├── humanoid_visual.gd       # Prozedurale humanoide 3D-Figur (Kopf, Torso, Arme, Beine, Trikot, Hose, Stutzen, Schuhe & Animationen)
│   ├── player.gd                # Spieler-Steuerung & Positions-KI (GK, DEF, MID, ST), Attribute, Ausdauer, Pass/Schuss/Zweikampf
│   ├── player_data.gd           # Spielerattribute (Tempo, Ausdauer, Schusskraft, Passgenauigkeit, Ballkontrolle), Marktwert & Training
│   ├── team_data.gd             # Mannschaftsdatenstruktur (11er-Kader, 4-3-3 Taktikpositionen, Trikotfarben, Tabellenstatistik)
│   ├── career_manager.gd        # Karrieremodus (6 Vereine, Spielplan, Liga-Tabelle, Transfers, Verträge, Training & JSON-Save)
│   ├── career_menu_ui.gd        # In-Game-Karriere- & Liga-Menü ([ESC] / [M])
│   ├── pitch.gd                 # 3D-Spielfeld (60x40 m), Rasenstreifen, Strafräume, 2 Tore & Hintergrundtribünen
│   ├── ball.gd                  # RigidBody3D-Fußball mit Ballphysik & Ballbesitz-Tracking
│   ├── follow_camera.gd         # Klassische Fußball-TV-Kamera (kombinierter Spieler-/Ball-Fokus mit sanftem Schwenk)
│   └── goal_detector.gd         # Area3D-basierte Torerkennung für Heim- und Auswärtstor
└── tests/
    └── verify_v01.gd            # Automatisierte Headless-Testsuite für alle Features von v0.2 bis v1.0
```

---

## Implementierte Features (v0.2 bis v1.0 Gesamtpaket)

1. **Humanoide 3D-Spieler & Ausrüstung (`scripts/humanoid_visual.gd`, `scenes/player.tscn`)**
   - Ersetzt die alte Kapsel durch eine gegliederte 3D-Figur mit Kopf, Haarschopf, Oberkörper, beweglichen Armen und Beinen.
   - Vollständige Fußballausrüstung: **Trikot** (inkl. Kragen und Rückennummer per `Label3D`), **Hose**, **Stutzen** und **Fußballschuhe** sowie ein gelber Auswahlring unter dem aktiv gesteuerten Spieler.
   - **Prozedurale 3D-Animationen**: Stand-Animation (`IDLE` mit leichter Atembewegung), geschwindigkeitsabhängige Laufanimation (`RUN` mit gegenläufigem Arm-/Beinschwung), Pass-Animation (`PASS`) und Schuss-Animation (`SHOOT`).
2. **Spielerattribute & Mannschaftsdaten (`scripts/player_data.gd`, `scripts/team_data.gd`)**
   - Jeder Spieler besitzt individuelle Attribute (Skala 30–99): **Geschwindigkeit (`speed`)**, **Ausdauer (`stamina`)**, **Schusskraft (`shot_power`)**, **Passgenauigkeit (`pass_accuracy`)** und **Ballkontrolle (`ball_control`)**.
   - Die Attribute wirken sich direkt auf Lauf-/Sprinttempo, Ausdauerverbrauch, Passschärfe, Schusshärte und enge Ballführung aus.
   - Zwei klar unterscheidbare Standard-Trikotsets (z. B. **FC Berlin Blau** in Blau/Weiß gegen **SC München Rot** in Rot/Anthrazit sowie abgesetzte Torwart-Trikots).
3. **11 gegen 11 (22 Spieler), KI, Spielerwechsel & Torhüter (`scripts/player.gd`, `scripts/main.gd`)**
   - Beide Mannschaften laufen mit je **11 Spielern** in einer taktischen **4-3-3 Formation** (`GK`, `DEF`, `MID`, `ST`) auf.
   - **Positions-KI**: Torhüter bewegen sich auf der Torlinie mit dem Ball mit und klären Bälle im Strafraum; der ballnächste Feldspieler attackiert den Ballträger, während Mitspieler ihre Formation dynamisch verschieben, auf freie Mitspieler passen oder in Tornähe abschließen.
   - **Spielerwechsel (`Q` oder `Tab`)**: Wechselt jederzeit auf den dem Ball am nächsten stehenden eigenen Feldspieler.
4. **Spielregeln, Halbzeit & Spielende (`scripts/main.gd`)**
   - **Match-Uhr**: Simuliert 90 Spielminuten (1. Halbzeit `00:00–45:00`, Seiten-/Anstoß-Reset zur **Halbzeit**, 2. Halbzeit `45:00–90:00` bis zum **Abpfiff**).
   - **Regelwerk**: Automatische Erkennung von **Toren**, **Einwurf** (Seitenaus), **Eckball** und **Abstoß** (Toraus je nach letzter Ballberührung `last_touch_team`).
5. **Stadionumgebung & Klassische TV-Kamera (`scripts/pitch.gd`, `scripts/follow_camera.gd`)**
   - Spielfeld mit gemähten Rasenstreifen, Mittellinie, Strafräumen, Seitennetzen an den Toren, Werbebande sowie mehrstufiger **Haupttribüne (mit Dach)** im Hintergrund und Hintertortribünen.
   - **TV-Broadcast-Kamera**: Kombiniert die Position des aktiven Spielers und des Balls (`ball_weight = 0.62`) mit weichem Schwenk und Winkelbegrenzung, sodass Spielfeld und Nordtribüne wie bei einer TV-Übertragung im Bild bleiben.
6. **Karrieremodus mit Liga, Tabelle, Training, Verträgen & Transfers (`scripts/career_manager.gd`, `scripts/career_menu_ui.gd`)**
   - Über **`ESC`** oder **`M`** lässt sich jederzeit die Karriere-Zentrale öffnen:
     - **Liga & Spielplan**: 6 Vereine im Doppelrunden-Modus (10 Spieltage) mit vollständiger Tabelle (Spiele, Siege, Unentschieden, Niederlagen, Tore, Differenz, Punkte) und Vereinsauswahl.
     - **Training & Spielerentwicklung**: Gezieltes Attribut-Training (`Tempo`, `Schuss`, `Team-Drill`) steigert die Spielerwerte und den Gesamt-OVR.
     - **Verträge & Transfermarkt**: Spieler auf dem Transfermarkt kaufen (gegen Vereinsbudget) oder auslaufende Verträge verlängern.
7. **Optimierung für ältere Intel-Grafikchips**
   - `gl_compatibility`-Renderer (OpenGL ES 3 / OpenGL 3.3), deaktivierte Echtzeit-Schatten (`shadow_enabled = false`), `msaa_3d = 0` und ressourcenschonende Low-Poly-Geometrie mit geteilten Standardmaterialien für flüssige Bildraten auf integrierten Intel-HD/UHD-GPUs.

---

## Steuerung auf dem Kubuntu-Laptop

| Taste | Aktion |
| :--- | :--- |
| **`W`, `A`, `S`, `D`** oder **Pfeiltasten** | Spieler bewegen |
| **`Shift`** | Sprinten (verbraucht Ausdauer) |
| **`J`** oder **`Leertaste`** | Flachpass (mit Zielhilfe zum freien Mitspieler) |
| **`K`** oder **`Enter`** | Torschuss |
| **`L`** | Zweikampf / Balleroberung (Tackle) |
| **`Q`** oder **`Tab`** | Spielerwechsel zum ballnächsten Mitspieler |
| **`ESC`** oder **`M`** | Karrieremodus- & Liga-Menü öffnen / schließen |

---

## Qualitätskontrolle: Was auf dem Kubuntu-Laptop noch grafisch getestet werden sollte

Alle Szenen, 22 Spieler-Instanzen, Animationen, Physik-Kollisionen, Tor-/Regelerkennungen und der Karrieremodus wurden im GitHub Codespace automatisiert im Headless-Modus getestet (`~/.local/bin/godot4 --headless --path /workspaces/OpenFootball3D -s res://tests/verify_v01.gd`).

Da der Cloud-Codespace kein physisches Display besitzt, sollten auf deinem **Kubuntu-Laptop mit Godot 4.7.2** folgende visuelle Punkte kurz geprüft werden:
1. **Kamerawinkel & Übersicht**: Prüfen, ob die TV-Kamera (`offset = Vector3(0, 14.5, 19.5)`) auf deiner Bildschirmauflösung angenehm weit herauszoomt und die Nordtribüne im Hintergrund gut sichtbar ist.
2. **Lesbarkeit der Rückennummern (`Label3D`)**: Prüfen, ob Schriftgröße und Kontrast der Trikotnummern aus der TV-Perspektive gut erkennbar sind.
3. **Karrieremenü-Layout (`ESC`)**: Prüfen, ob das 3-Spalten-Layout (Tabelle, Kader/Training, Transfermarkt) bei Fenstergrößenänderung sauber skaliert.
4. **Performance auf dem Intel-Grafikchip**: Prüfen, ob die 22 gleichzeitig animierten 3D-Spieler konstant mit 60 FPS laufen.
