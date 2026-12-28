# OpenFootball3D

Ein freies 3D-Fußballspiel mit Karrieremodus für **Linux** und **Windows**, gebaut mit Godot 4.7.

![Spielszene](docs/bilder/spiel.jpg)

**[Aktuelle Version herunterladen](https://github.com/jogy147/OpenFootball3D/releases/latest)** · **[Fehler melden](https://github.com/jogy147/OpenFootball3D/issues)**

## Was drin ist

- **Karriere:** freie Vereinswahl, vier Ligen von der Regionalliga bis zur 1. Liga, Pokal und Königsklasse. Die Gegner werden von Liga zu Liga stärker.
- **Spielregeln:** Abseits mit Standbild, Fouls, Karten, Sperren, Elfmeter, Nachspielzeit, Verlängerung und Elfmeterschießen.
- **Trainer:** Aufstellung, Wechsel und fünf Spielweisen von defensiv bis offensiv. Spieler entwickeln sich, hören auf, Talente rücken nach.
- **Zu zweit:** an einem PC, im Heimnetz oder über das Internet mit Code.
- **Stimmung:** Kommentator, Fangesänge, eigene Stadien, Torwiederholungen, Wetter.
- Tastatur oder Xbox-Controller, Trainingsplatz und Einführung.

| | |
| --- | --- |
| ![Übersicht](docs/bilder/uebersicht.jpg) | ![Stadion](docs/bilder/stadion.jpg) |

## Installieren

**Linux (Ubuntu, Kubuntu, Mint, Debian; 64 Bit):** DEB herunterladen, dann im Download-Ordner

```bash
sudo apt install ./openfootball3d_*_amd64.deb
```

**Windows 10/11 (64 Bit):** ZIP vollständig entpacken und `OpenFootball3D.exe` starten. Das Paket ist nicht signiert, Windows zeigt deshalb eventuell eine Warnung. Auf einem echten Windows-PC wurde es noch nicht getestet, Rückmeldungen sind willkommen.

Benötigt wird eine Grafikkarte mit OpenGL 3.3. Die Bildqualität passt sich dem Rechner an.

## Steuerung

| Taste | Xbox-Controller | Aktion |
| --- | --- | --- |
| `W` `A` `S` `D` | linker Stick | laufen |
| `E` | A | Pass, halten = weiter |
| `R` | B | Schuss, halten = fester |
| `X` / `V` | LT + B / LT + A | angeschnittener Schuss / Lupfer |
| `T` | rechten Stick drücken | Trainer |
| `G` | linken Stick drücken | Spielweise |
| `Esc` | | Menü |

Alle Tasten lassen sich in den Einstellungen ändern und stehen dort vollständig.

## Selbst bauen

Projekt mit Godot 4.7 öffnen und starten. Tests: `godot --headless --fixed-fps 60 --path . -s tests/verify_rules.gd` (weitere in `tests/`). Was sich von Version zu Version geändert hat, steht in der [Entwicklungsgeschichte](docs/ENTWICKLUNG.md).

## Rechte

- Texturen und Himmel: [Poly Haven](https://polyhaven.com), Körper der Spieler: [MakeHuman](http://www.makehumancommunity.org), Bewegungen: [Mesh2Motion](https://mesh2motion.org), alle CC0.
- Stimmen, Gesänge und Musik sind mit ElevenLabs erzeugt (KI).
- Vereine, Spieler, Wettbewerbe und Sponsoren sind erfunden.
- Für den eigenen Programmcode ist bisher keine Open-Source-Lizenz festgelegt. Einzelheiten in [packaging/copyright](packaging/copyright).
