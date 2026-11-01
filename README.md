# OpenFootball3D (Version 1.1)

Ein eigenständiges, freies 3D-Fußballspiel mit Karrieremodus in **Godot 4 (GDScript)** – 100 % frei von kostenpflichtigen Diensten oder urheberrechtlich geschützten Fremd-Assets und für ältere/integrierte Intel-Grafikchips unter Linux (Kubuntu) optimiert.

Detaillierte Entwicklungs- und Testberichte befinden sich in:
- [PROGRESS.md](file:///workspaces/OpenFootball3D/PROGRESS.md) – Fehleranalyse, durchgeführte Reparaturen in v1.1 und Testergebnisse.
- [ROADMAP.md](file:///workspaces/OpenFootball3D/ROADMAP.md) – Abgeschlossene Meilensteine (v0.1–v1.1) und Ausblick auf v1.2+.

---

## Projektstruktur

```text
/workspaces/OpenFootball3D/
├── project.godot                # Godot 4 Projektkonfiguration (v1.1.0, GL Compatibility, Intel-GPU optimiert)
├── PROGRESS.md                  # Verifizierter Stand, Ursachenanalyse & Testbericht v1.1
├── ROADMAP.md                   # Meilenstein-Planung (v0.1 bis v1.4)
├── README.md                    # Bedienungs- & Projektübersicht
├── scenes/
│   ├── main.tscn                # Hauptszene (Stadion, 22 Spieler, Ball, TV-Kamera, Torsensoren, HUD & Menüs)
│   └── player.tscn              # Wiederverwendbare 3D-Spielerszene (CharacterBody3D + HumanoidVisual)
├── scripts/
│   ├── main.gd                  # GameManager & MatchState-Maschine (PLAYING, THROW_IN, CORNER, GOAL_KICK, KICK_OFF, HALF_TIME, FULL_TIME)
│   ├── humanoid_visual.gd       # 3D-Figur (Kopf, Torso, Arme, Kniegelenk-Beine, Trikotnummern vorn/hinten, Auswahlring & Overhead-Name)
│   ├── player.gd                # Steuerung, Positions-KI, strikte Spielfeldbegrenzung & kontrollierte Sprungphysik
│   ├── player_data.gd           # Spielerattribute, Marktwert, Gehalt, Vertrag & Training
│   ├── team_data.gd             # 15er-Kader (11 Startelf + 4 Bank), Formationen (4-3-3, 4-4-2, 3-5-2), Trikots & Statistik
│   ├── career_manager.gd        # Karrieremodus (Liga, Spielplan, Transfers Kaufen/Verkaufen, Aufstellung, Save/Load JSON)
│   ├── career_menu_ui.gd        # Hauptmenü, Karriere-Zentrale & Intel-GPU-Grafikeinstellungen ([ESC] / [M])
│   ├── pitch.gd                 # 3D-Spielfeld (60x40 m), Rasenstreifen, Mittelkreis, Strafräume, sichtbare Tornetze & Tribünen
│   ├── ball.gd                  # RigidBody3D-Fußball (Layer 2) mit Ballphysik & Ballbesitz-Tracking
│   ├── follow_camera.gd         # Dynamische TV-Broadcast-Kamera mit Zoom-Stufen
│   └── goal_detector.gd         # Area3D-basierte Torerkennung (Layer-Maske 1 & 2)
└── tests/
    └── verify_v01.gd            # Automatisierte Headless-Regressions- & Karrieretestsuite (7 Testblöcke)
```

---

## Steuerung im Spiel

| Taste | Aktion |
| :--- | :--- |
| **`W`, `A`, `S`, `D`** oder **Pfeiltasten** | Aktiven Spieler bewegen |
| **`Shift`** | Sprinten (verbraucht Ausdauer) |
| **`J`** oder **`Leertaste`** | Flachpass (mit Zielhilfe zum freien Mitspieler) |
| **`K`** oder **`Enter`** | Torschuss |
| **`L`** | Zweikampf / Balleroberung (Tackle) |
| **`C`** | Kontrollierter Sprung / Kopfball-Sprung (mit Doppelsprung-Sperre) |
| **`Tab`** | Spielerwechsel zum **ballnächsten** geeigneten Feldspieler |
| **`Q`** | Spielerwechsel zum **nächsten geeigneten** Mitspieler (Rotation) |
| **`ESC`** oder **`M`** | Hauptmenü / Karrieremodus / Einstellungen öffnen & schließen |

---

## Automatisierte Headless-Prüfung ausführen

```bash
~/.local/bin/godot4 --headless --path /workspaces/OpenFootball3D -s res://tests/verify_v01.gd
```
