# OpenFootball3D (Version 0.1)

Ein eigenständiges, freies 3D-Fußballspiel in **Godot 4.3 (GDScript)**, das langfristig ein vollständiges Fußballspiel mit Karrieremodus (inspiriert vom Spielprinzip moderner Fußballsimulationen, jedoch 100 % frei von fremden oder urheberrechtlich geschützten Assets) werden soll.

---

## Projektstruktur

```text
/workspaces/OpenFootball3D/
├── project.godot                # Godot 4.3 Projektkonfiguration (v0.1.0)
├── icon.svg                     # Freies Projekt-Icon (SVG)
├── scenes/
│   └── main.tscn                # Hauptszene (Spielfeld, Tore, Ball, Spieler, Kamera, HUD)
├── scripts/
│   ├── main.gd                  # GameManager (Spielstand, Anstoß-Reset, HUD)
│   ├── pitch.gd                 # Prozedurales 3D-Spielfeld (60x40 m), Linien, Banden & 2 Tore
│   ├── ball.gd                  # RigidBody3D-Fußball mit PhysikMaterial, Impuls & Reset
│   ├── player.gd                # CharacterBody3D-Spieler (Bewegung, Dribbling, Pass, Schuss)
│   ├── follow_camera.gd         # Dynamische Verfolgerkamera (Smooth-Follow)
│   └── goal_detector.gd         # Area3D-basierte Torerkennung für Heim- und Auswärtstor
└── tests/
    └── verify_v01.gd            # Automatisierte Headless-Testsuite für Version 0.1
```

---

## Implementierte Features in Version 0.1

1. **3D-Fußballfeld & Tore (`scripts/pitch.gd`)**
   - Rasenfläche (60 m × 40 m plus Außenbereich) mit Seiten-, Tor- und Mittellinien.
   - Unsichtbare Außenbanden, damit der Ball im Testbetrieb nicht ins Bodenlose fällt.
   - Zwei 3D-Tore (`GoalLeft` bei `X = -30 m`, `GoalRight` bei `X = +30 m`) mit Pfosten, Querlatte und Rücknetz-Kollision.
2. **Fußball mit Ballphysik (`scripts/ball.gd`)**
   - `RigidBody3D` mit kontinuierlicher Kollisionserkennung (`continuous_cd = true`), realistischer Masse (`0.43 kg`), Elastizität (`bounce = 0.65`), Reibung und Dämpfung.
   - Unterstützt gezielte Kraftimpulse (`kick()`) sowie sofortiges Zurücksetzen auf den Anstoßpunkt (`reset_ball()`).
3. **Steuerbarer Spieler (`scripts/player.gd`)**
   - `CharacterBody3D` mit Beschleunigung, Richtungsdrehung, Sprint-Unterstützung und leichtem Dribbling-Ballkontakt beim Laufen gegen den Ball.
   - **Steuerung**:
     - `W`, `A`, `S`, `D` oder Pfeiltasten: Bewegen
     - `Shift`: Sprinten
     - `J` oder `Leertaste`: Flachpass (`perform_pass()`)
     - `K` oder `Enter`: Kraftvoller Torschuss mit leichtem Höhenwinkel (`perform_shoot()`)
4. **Torerkennung & Spielstand (`scripts/goal_detector.gd`, `scripts/main.gd`)**
   - `Area3D`-Sensoren (`GoalLeftDetector`, `GoalRightDetector`) prüfen, ob der Ball die Torlinie vollständig überschreitet.
   - Aktualisiert automatisch das HUD (`HOME X : Y AWAY`) und setzt Ball sowie Spieler auf die Anstoßposition zurück.
5. **Verfolgerkamera (`scripts/follow_camera.gd`)**
   - Sanft interpolierte TV-/Verfolgerperspektive (`lerp`), die dem gesteuerten Spieler folgt.

---

## Ausführen & Testen (Headless im GitHub Codespace)

Godot 4.3 (`4.3.stable.official`) ist unter `~/.local/bin/godot4` (bzw. `~/.local/bin/godot`) installiert.

### Automatisierter Headless-Testlauf
```bash
~/.local/bin/godot4 --headless --path /workspaces/OpenFootball3D -s res://tests/verify_v01.gd
```

---

## Dokumentation der Umgebung & Einschränkungen (v0.1)

1. **Cloud-/Codespace-Umgebung (Headless)**:
   - Der GitHub Codespace läuft unter **Ubuntu 24.04.5 LTS (x86_64)** ohne physisches Display / GPU-Anzeige.
   - Godot 4 kann im Codespace uneingeschränkt im `--headless`-Modus für Physik-, Logik- und Szenentests sowie für Export-Builds genutzt werden. Für eine interaktive 3D-Fensteransicht ist entweder ein lokaler Checkout, ein Web-Export (HTML5/WebAssembly) oder ein virtueller X11-Desktop (z. B. Xvfb + noVNC) erforderlich.
   - Die harmlose Systemmeldung `Fontconfig error: "/etc/fonts/fonts.conf"...` beim Start von Godot im Container hat keinen Einfluss auf Engine, Physik oder Ausführung.
2. **Umfang von Version 0.1**:
   - Aktuell existiert ein einzelner steuerbarer Feldspieler ohne KI-Mitspieler, Gegenspieler oder Torwart.
   - Spieler und Stadion nutzen prozedurale 3D-Primitiven (Kapsel, Kugel, Zylinder, Boxen) ohne externe 3D-Modelle oder Animationen.
   - Noch keine Spielzeit-Uhr, Aus-Erkennung (Einwurf/Ecke/Abstoß) oder Karrieremodus-Menüs (geplant für spätere Meilensteine).
