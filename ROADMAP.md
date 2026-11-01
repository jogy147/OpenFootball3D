# OpenFootball3D – ROADMAP.md

## Abgeschlossene Meilensteine

- **Version 0.1:** Grundlegendes 3D-Spielfeld, 2 Tore, Ballphysik (`RigidBody3D`), 1 steuerbarer Spieler (`CharacterBody3D`), Passen, Schießen, Torerkennung, Verfolgerkamera.
- **Version 0.2 – 1.0 (Basis-Gesamtpaket):** Humanoide 3D-Spieler mit Trikots/Hosen/Stutzen/Schuhen, Lauf-/Pass-/Schussanimationen, 22 Spieler (11v11), Positions-KI, Stadiontribünen, TV-Kamera, Grundgerüst Karrieremodus.
- **Version 1.1 (Aktuelle Version – Gameplay-Reparatur & Karrieremodus-Ausbau):**
  - **Behoben (Bug #1):** Strikte Spielfeldbegrenzung für alle 22 Spieler; kein Überlaufen auf Stadiontribünen mehr möglich.
  - **Behoben (Bug #2):** Vollständige Match-Zustandsmaschine (`PLAYING`, `THROW_IN`, `CORNER`, `GOAL_KICK`, `KICK_OFF`, `HALF_TIME`, `FULL_TIME`) mit korrekter Zuweisung nach letzter Ballberührung und automatischer Ausführung von Einwürfen, Ecken und Abstößen.
  - **Behoben (Bug #3):** Physik-Layer-Trennung zwischen Spielern und Ball verhindert vertikale Katapult-Bugs; kontrollierte Sprungphysik (`C`-Taste) mit Schwerkraft, Höhenbegrenzung und Doppelsprung-Sperre.
  - **Behoben (Bug #4):** Zuverlässiger Spielerwechsel per `Tab` (ballnächster Mitspieler) und `Q` (nächster geeigneter Spieler) auf Root-Input-Ebene inkl. Auswahlring und Overhead-Spielername.
  - **Karrieremodus & Hauptmenü v1.1:** Hauptmenü (Freundschaftsspiel, Neue Karriere, Karriere fortsetzen, Einstellungen, Beenden), 15er-Kader mit Startelf/Bank-Tausch, Formationswahl (`4-3-3`, `4-4-2`, `3-5-2`), Spieler kaufen & verkaufen, Gehaltsabrechnung, Mehr-Spieltags-Simulation und persistentes Speichern/Laden (`user://career_save_v1_1.json`).
  - **Grafik v1.1:** Artikuliertere Lauf-/Schussanimationen mit Kniegelenken, sichtbare Tornetze, Mittelkreis & Strafraum-Markierungen, Intel-GPU-Grafikoptionen.

---

## Geplante Meilensteine (Architektur in `CareerManager` & `TeamData` bereits vorbereitet)

### Version 1.2 – Erweiterte Wettbewerbe (Ligen-Pyramide & Pokale)
- **Aufstieg & Abstieg (1. & 2. Liga):** Vollständige Aktivierung von `second_division_clubs` (`division_tier = 2`) am Saisonende (letzte 2 Teams steigen ab, Top 2 steigen auf).
- **Nationaler Pokalwettbewerb (`national_cup_state`):** Spielbare K.-o.-Runden (Viertelfinale, Halbfinale, Finale) zwischen den Ligaspieltagen inklusive Elfmeterschießen bei Unentschieden.
- **Internationaler Vereinswettbewerb (`international_cup_state`):** Gruppen-/Ligaphase und anschließende K.-o.-Runde für die Top-3-Vereine der Vorsaison.

### Version 1.3 – Jugendakademie, Scouting & Vertragsverhandlungen
- **Jugendakademie (`youth_academy_prospects`):** U19-Talente fördern und in den Profikader hochziehen.
- **Scouting-System (`scouting_reports`):** Gezielte Suche nach Spielern nach Position, Alter und Attributprofil.
- **Interaktive Vertragsverhandlungen:** Gehaltsforderungen, Handgeld, Ausstiegsklauseln und Moral-System.

### Version 1.4 – Erweiterte Match-Präsentation & Nationalmannschaften
- **Schiedsrichter, Fouls & Karten:** Freistöße, Elfmeter sowie Gelbe/Rote Karten bei überharten Zweikämpfen.
- **Auswechslungen während des laufenden Spiels:** Erschöpfte Spieler im Pausenmenü gegen Bankspieler auswechseln.
- **Nationalmannschaften & Turniere:** Berufung von Top-Spielern in fiktive Länderspiel-Turniere am Saisonende.
