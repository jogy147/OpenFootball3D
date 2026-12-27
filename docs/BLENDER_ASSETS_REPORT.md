# OpenFootball3D – 3D-Grafikproduktion mit Blender (Abschlussbericht)

**Branch:** `art/blender-assets`  
**Erzeugungs-Pipeline:** Blender 5.0.1 (Headless Python 3.14.8 + Pillow)  
**Ziel-Engine & Verifikation:** Godot 4.7.2 (GL Compatibility / OpenGL 3.3+, kompatibel mit Godot 4.3+)  
**Ziel-Hardware (getestet):** Intel Corporation Kaby Lake-U GT2 (**Intel HD Graphics 620**), 4 CPU-Kerne, 16 GB RAM, Linux  
**Lizenz / Herkunft:** 100 % eigenständig prozedural erstellte Original-Assets (keine fremden Modelle, Markennamen oder urheberrechtlich geschützten Grafiken).

---

## 1. Kurzüberblick & Status

Alle sechs Aufgabenpakete (Stadion, Spielfeld & Tore & Ball, geriggte Spieler, 18 wiederverwendbare Animationen, 3 Detailstufen LOW/MEDIUM/HIGH sowie Godot-Integration inkl. Testszene und automatisierter Prüfung) wurden vollständig umgesetzt, in Godot importiert, automatisiert verifiziert (**186/186 Checks bestanden**) und live über OpenGL 3 auf der Intel HD Graphics 620 gerendert und visuell geprüft.

| Bereich | GLB-Modelle | Kanonische Texturen | Gesamtgröße | Status |
| :--- | ---: | ---: | ---: | :---: |
| Spielfeld, Tore, Eckfahnen, Ball (`assets/pitch/`) | 12 | 16 | 15,85 MB GLB | PASS |
| Stadien Small/Medium/Large (`assets/stadium/`) | 9 | 18 | 18,06 MB GLB | PASS |
| Modulare Stadion-Props (`assets/stadium/`) | 15 | *(Atlas geteilt)* | 11,46 MB GLB | PASS |
| Geriggte Spieler-Varianten (`assets/players/`) | 18 | 21 | 5,06 MB GLB | PASS |
| Animationsbibliothek (`assets/animations/`) | 1 (18 Clips) | – | 0,40 MB GLB | PASS |
| **Gesamt** | **55 GLBs** | **55 PNGs (16,37 MB)** | **50,83 MB GLB** | **186/186 PASS** |

---

## 2. Git-Branch & Hinweis zum GitHub-Repository

> [!IMPORTANT]
> Beim Start war `/home/jogy/projekte/fussball-spiel` leer und das Remote-Repository `https://github.com/jogy147/OpenFootball3D` lieferte auf diesem Host `HTTP 404` bzw. via SSH `Permission denied (publickey)` (privates Repository ohne aktive GitHub-Zugangsdaten/SSH-Key auf dem Server).
>
> Um die autonome Produktion ohne Wartezeit vollständig durchzuführen, wurde das lokale Git-Repository direkt auf dem gewünschten Branch **`art/blender-assets`** mit konfiguriertem Remote `origin` (`https://github.com/jogy147/OpenFootball3D.git`) angelegt. Der `main`-Branch und bestehende Gameplay-Skripte wurden zu keinem Zeitpunkt verändert.

### Zusammenführen mit dem bestehenden OpenFootball3D-Repository (nach GitHub-Anmeldung)
Alle neuen Dateien liegen streng additiv in getrennten Verzeichnissen (`assets/`, `tools/blender/`, `scenes/graphics_showcase.tscn`, `scripts/graphics_showcase.gd`, `tests/verify_blender_assets.gd`, `docs/`):

```bash
# Im vorhandenen OpenFootball3D-Klon (auf einem neuen Branch ab main):
git checkout main
git checkout -b art/blender-assets

# Alle Grafik-Assets, Blender-Skripte, Showcase-Szene & Tests übernehmen
# (project.godot aus main beibehalten!):
rsync -av --exclude='.git' --exclude='.godot' --exclude='project.godot' --exclude='renders' \
  /home/jogy/projekte/fussball-spiel/ ./

git add assets tools/blender scenes/graphics_showcase.tscn scripts/graphics_showcase.gd \
        tests/verify_blender_assets.gd docs/BLENDER_ASSETS_REPORT.md
git commit -m "feat(art): add Blender 5.0 3D stadium, pitch, rigged players and 18-clip animation library"
git push -u origin art/blender-assets
```

---

## 3. Erzeugte Blender-Skripte (`tools/blender/`)

Die komplette Grafikproduktion ist zu 100 % reproduzierbar und läuft vollautomatisch im Headless-Modus:

| Skript | Aufgabe |
| :--- | :--- |
| `tools/blender/common_utils.py` | Gemeinsame Blender-5.0-Utilities: Szenen-Reset, PBR-Materialbuilder (`Principled BSDF`), Sobel-Normal-Map-Generator (`height_to_normal_image`), Box-UV, konsistenter GLB-Exporter (`export_yup=True`), Manifest-Writer sowie automatischer Python-3.14-`numpy`-Fallback für `io_scene_gltf2`. |
| `tools/blender/player_rig.py` | Einheitliche Single-Source-of-Truth-Definition für das 23-Bone-Skelett **`FootballPlayerRig`** inkl. exakter Knochenachsen (`align_roll`) und zonengetrenntem Smooth-Skinning (max. 4 Einflüsse/Vertex). |
| `tools/blender/generate_pitch_assets.py` | Erzeugt Rasentexturen (12 Mähstreifen + Normal/Roughness), hexagonale Alpha-Clip-Tornetztextur, 32-Panel-Fußballtexturen (`OF3D PRO MATCH`), Eckfahnentextur sowie alle 12 Pitch/Tor/Fahnen/Ball-GLBs (LOW/MEDIUM/HIGH). |
| `tools/blender/generate_stadium_assets.py` | Erzeugt fiktive LED-Werbebanden-Atlanten (8 Originalsponsoren), Anzeigetafel-Display, Zuschauer-/Sitzplatz-Atlas, Beton-/Stahl-/PTFE-Dach-Atlas, 15 modulare Props und 9 Komplettstadien (`small`, `medium`, `large` × LOW/MEDIUM/HIGH) inkl. automatischer BVH-Raycast-Sichtlinien- und Spielfeldfreiraum-Prüfung. |
| `tools/blender/generate_player_assets.py` | Erzeugt 21 austauschbare Spielertexturen (4 Hauttöne/Gesichter mit Bartvarianten, Heim-/Auswärts-/TW-Trikots mit nicht-gespiegelten Rückennummern, Blanko-Trikotvorlage, Shorts, Stutzen, Schuhe, Torwarthandschuhe, Stoff-Normal-Map) sowie 18 geriggte Spieler-GLBs (6 Varianten × 5 Frisuren × LOW/MEDIUM/HIGH). |
| `tools/blender/generate_animations.py` | Erzeugt alle 18 biomechanisch geprüften Fußball-Animationen (30 FPS) auf `FootballPlayerRig`, exportiert `football_animations_library.glb` sowie `animations_metadata.json` und prüft die GLB-Struktur per Roundtrip-Import. |
| `tools/blender/build_all_assets.py` | Master-Skript zum vollständigen Neubau aller 55 Assets und Zusammenführen von `assets/asset_manifest.json`. |

**Kompletter Neubau mit einem Befehl:**
```bash
python3 tools/blender/build_all_assets.py
```

---

## 4. Vollständige Asset-Übersicht & Leistungsdaten (LOW / MEDIUM / HIGH)

### 4.1 Spielfeld, Tore, Eckfahnen & Fußball (`assets/pitch/`)
- **Kompatibilität mit 60 × 40 m Spielfeld:** Spielfläche exakt `X ∈ [-30.0, +30.0]`, `Z ∈ [-20.0, +20.0]` auf `Y = 0.0` (inkl. umlaufendem Rasenvorfeld bis `±36 m × ±26 m`).
- **Markierungen:** Sauber angehoben auf `Y = 0.008 m` (0,12 m Linienbreite, kein Z-Fighting): Außenlinien, Mittellinie, Mittelkreis (`r = 5,5 m`), Anstoßpunkt, Strafräume (`12,5 × 25,0 m`), Torräume (`4,5 × 13,0 m`), Elfmeterpunkte + Strafraumteilkreise, 4 Eckviertelkreise (`r = 1,0 m`).
- **Tore:** Innenmaß `7,32 m × 2,44 m`, Öffnung Richtung `+X`, Netz bis `-2,07 m` (linkes Tor bei `X = -30,0 m`, rechtes Tor bei `X = +30,0 m` um 180° um Y gedreht). Leichtgewichtiges, beidseitiges Alpha-Clip-Hexagonalnetz (`alphaMode: MASK`).
- **Fußball:** Exakter FIFA-Größe-5-Durchmesser `0,220 m` (Radius `0,110 m`), zentriert bei `(0, 0, 0)`.

| Asset | LOW (Tris / KB) | MEDIUM (Tris / KB) | HIGH (Tris / KB) | Godot-Größe (m) |
| :--- | ---: | ---: | ---: | :--- |
| `pitch_60x40_{lod}.glb` | 284 / 284 KB | 588 / 2.619 KB | 1.316 / 10.176 KB | `72,0 × 0,008 × 52,0` |
| `goal_{lod}.glb` | 444 / 47 KB | 1.424 / 67 KB | 2.960 / 107 KB | `2,07 × 2,56 × 7,58` |
| `corner_flag_{lod}.glb` | 156 / 49 KB | 320 / 54 KB | 708 / 66 KB | `0,45 × 1,55 × 0,06` |
| `football_{lod}.glb` | 352 / 151 KB | 1.216 / 753 KB | 3.920 / 1.850 KB | `0,22 × 0,22 × 0,22` |

### 4.2 Stadien & Modulare Arena-Props (`assets/stadium/`)
- **Fiktive Originalsponsoren (8 LED-Banden-Motive):** `NORDSTROM ENERGIE`, `VELOFORM SPORT`, `KRONBERG BANK`, `ALPENQUELL`, `SOLARIS TECH`, `AEROSTEP`, `VERDE MOBILITY`, `OPENFOOTBALL 3D`.
- **Physik- & Navigationsfreiraum (v1.1/v1.2-kompatibel):**
  - Spielfeld- und Standard-Schutzzone (`|X| ≤ 31,5 m`, `|Z| ≤ 21,5 m`): **0 Vertices** (BVH-geprüft).
  - Trainerbänke (Heim/Auswärts) auf der Nordseite bei `X = ±8,0 m, Z = -22,8 m`; Spielertunnel mittig Nord bei `X = 0,0 m, Z = -24,8 m`.
  - Werbebanden bei `|Z| = 23,2 m` (mit sauberer Aussparung vor Tunnel & Bänken) und `|X| = 33,4 m`.
  - Tribünen beginnen ab `|Z| = 25,2 m` (`> 24,5 m`) und `|X| = 35,8 m` (`> 35,2 m`).
  - **TV-Kamera-Sichtlinien:** 0 blockierte Strahlen von typischen Broadcast-Positionen (`(0, 24, 34)`, `(0, 22, 34)`, `(0, 17, 28)`) auf das gesamte Spielfeld.
- **Zuschauer-Optimierung:** Keine Einzelphysik oder tausende Einzelmeshes — gestufte Zuschauerränge nutzen einen nahtlosen, gekachelten Crowd-&-Seats-Atlas mit gebackener Reihen-AO (nur **2 Mesh-Objekte & 10 Materialien** pro Komplettstadion!).

| Stadion / Prop | LOW (Tris / KB) | MEDIUM (Tris / KB) | HIGH (Tris / KB) | Besonderheit |
| :--- | ---: | ---: | ---: | :--- |
| `stadium_small_{lod}.glb` | 3.408 / 529 KB | 8.764 / 1.390 KB | 22.424 / 3.392 KB | ~8.000 Plätze, überdachte Nord-Haupttribüne, offene Südtribüne, 4 Flutlichtmasten |
| `stadium_medium_{lod}.glb` | 4.608 / 611 KB | 12.444 / 1.642 KB | 30.048 / 3.913 KB | ~25.000 Plätze, geschlossene 4-Seiten-Schüssel, VIP-Logen, Dachbinder, 2 Scoreboards |
| `stadium_large_{lod}.glb` | 6.362 / 731 KB | 16.370 / 1.910 KB | 36.810 / 4.375 KB | ~55.000 Plätze, Doppelrang-Bowl, LED-Mittelband, Dachbögen, Außenkolonnade |
| `team_bench_{lod}.glb` | 432 / 210 KB | 846 / 579 KB | 1.384 / 1.457 KB | Gewölbte Polycarbonat-Kabine mit 6 Sportsitzen |
| `player_tunnel_{lod}.glb` | 384 / 206 KB | 824 / 579 KB | 2.236 / 1.516 KB | Moderner Bogentunnel mit Stahlrippen & Oberlicht |
| `floodlight_tower_{lod}.glb` | 106 / 187 KB | 336 / 544 KB | 1.908 / 1.493 KB | 26 m Flutlichtmast mit angewinkeltem LED-Strahlerkopf |
| `scoreboard_{lod}.glb` | 110 / 210 KB | 374 / 593 KB | 518 / 1.444 KB | 12 × 5,2 m LED-Anzeigetafel auf Stahlfachwerk |
| `ad_boards_ring_{lod}.glb` | 232 / 231 KB | 1.012 / 712 KB | 2.512 / 1.779 KB | Kompletter LED-Bandenring passend für 60 × 40 m |

### 4.3 Geriggte Spieler-Modelle (`assets/players/`)
- **Einheitliches Skelett (`FootballPlayerRig`):** Exakt 23 Bones (`Root`, `Hips`, `Spine`, `Spine1`, `Chest`, `Neck`, `Head`, `Shoulder/UpperArm/ForeArm/Hand_{L,R}`, `UpperLeg/LowerLeg/Foot/Toe_{L,R}`), max. 4 Bone-Gewichte/Vertex, Fußsohlen exakt bei `Y = 0,000 m`, Gesamthöhe `1,81–1,84 m`, Blickrichtung `+Z` in Godot.
- **Laufzeit-Austauschbare Material-Slots:**
  - Feldspieler (6 Slots): `[0] Mat_Skin`, `[1] Mat_Hair`, `[2] Mat_Jersey`, `[3] Mat_Shorts`, `[4] Mat_Socks`, `[5] Mat_Boots`
  - Torwart (7 Slots): zusätzlich `[6] Mat_GK_Gloves` (gepolsterte Torwarthandschuhe + Langarm-Trikot)

| Modell | Nr. | Team / Rolle | Hautton / Frisur | LOW Tris | MEDIUM Tris | HIGH Tris |
| :--- | :---: | :--- | :--- | ---: | ---: | ---: |
| `player_base_{lod}.glb` | #7 | Heim / Basis | `skin_medium` (Bartstoppeln) / `short_fade` | 1.908 | 4.602 | 8.902 |
| `player_home_striker_{lod}.glb` | #9 | Heim / Stürmer | `skin_light` / `medium_swept` | 1.908 | 4.602 | 8.902 |
| `player_home_midfielder_{lod}.glb` | #10 | Heim / Mittelfeld | `skin_dark` / `curly_afro` | 1.908 | 4.602 | 8.902 |
| `player_away_defender_{lod}.glb` | #4 | Auswärts / Abwehr | `skin_tan` (Vollbart) / `buzz_cut` | 1.908 | 4.602 | 8.902 |
| `player_away_winger_{lod}.glb` | #11 | Auswärts / Flügel | `skin_medium` / `top_knot` | 1.964 | 4.734 | 9.078 |
| `player_goalkeeper_{lod}.glb` | #1 | Torwart (Langarm + Handschuhe) | `skin_light` / `short_fade` | 1.892 | 4.530 | 8.794 |

*Für 22 gleichzeitige Spieler auf dem Spielfeld bedeutet das lediglich ~42.000 Tris auf LOW bzw. ~101.000 Tris auf MEDIUM.*

### 4.4 Wiederverwendbare Animationsbibliothek (`assets/animations/football_animations_library.glb`)
Eine einzige 408 KB große GLB-Datei liefert alle **18 benannten Animationen (30 FPS, 23 Bone-Tracks je Clip)** für sämtliche Spieler-Modelle:

| Kategorie | Animationen (Dauer / Loop) |
| :--- | :--- |
| **Fortbewegung** | `idle` (2,00 s, Loop), `walk` (1,07 s, Loop), `jog` (0,80 s, Loop), `sprint` (0,60 s, Loop), `turn_left` (0,73 s), `turn_right` (0,73 s) |
| **Spielaktionen** | `pass_short` (0,80 s), `shoot_power` (1,00 s), `cross_corner` (1,07 s), `throw_in` (1,20 s), `tackle_slide` (1,20 s), `header_jump` (1,07 s) |
| **Torwart** | `gk_save_dive_left` (1,20 s), `gk_save_dive_right` (1,20 s), `gk_catch_high` (1,07 s) |
| **Emotionen / Jubel** | `celebrate_knee_slide` (1,60 s), `celebrate_fist_pump` (1,50 s), `disappointment` (1,67 s) |

---

## 5. Godot-Integration, Tests & Qualitäts-Iterationen

### 5.1 Eigenständige Godot-Grafik-Testszene
- Szene: `scenes/graphics_showcase.tscn` + `scripts/graphics_showcase.gd`
- Steuerung: `[1/2/3]` Detailstufe (LOW/MEDIUM/HIGH), `[F1/F2/F3]` Stadiongröße (Small/Medium/Large), `[C]` 7 Kamera-Presets (Broadcast TV, Spieler Front/Rückennummern, Tor & Netz, Luftbild-Bowl, Tunnel & Bänke, Ball-Makro), `[N/P/Space]` 18 Animationen durchschalten, `[L]` Tag-/Flutlicht-Beleuchtung, `[R]` Turntable.
- **Startbefehl:**
  ```bash
  godot --rendering-driver opengl3 --path /home/jogy/projekte/fussball-spiel
  ```

### 5.2 Automatisierte Headless-Verifikation (`tests/verify_blender_assets.gd`)
```bash
godot --headless --path /home/jogy/projekte/fussball-spiel -s res://tests/verify_blender_assets.gd
```
**Ergebnis: `186 PASSED, 0 FAILED` (Exit-Code 0):**
- Alle 55 GLB-Dateien fehlerfrei in Godot 4.7.2 importiert und instanziiert.
- Alle Meshes, Oberflächen und Materialien vorhanden.
- Exakte Bounding-Boxes und Skalierungen bestätigt (60 × 40 m Feld, 7,32 × 2,44 m Tore, 0,22 m Fußball, ~1,82 m Spieler auf `Y = 0,000 m`, Stadien umschließen Spielfeld sauber).
- Exakte 23-Bone-Übereinstimmung (`FootballPlayerRig`) über alle 18 Spieler-GLBs und die Animationsbibliothek.
- **Live-Wiederverwendungstest bestanden:** `AnimationLibrary` aus `football_animations_library.glb` wurde zur Laufzeit auf `player_home_striker_medium.glb`, `player_away_defender_medium.glb` und `player_goalkeeper_medium.glb` gebunden und treibt die Knochen der jeweiligen Clips (`shoot_power`, `sprint`, `gk_save_dive_left`) ohne Fehler an.

### 5.3 Visuelle OpenGL-3-Prüfung (Intel HD Graphics 620) & Durchgeführte Nachbesserungen
Alle 11 Showcase-Ansichten wurden live auf der Intel HD Graphics 620 (Mesa OpenGL 4.6 Compatibility) gerendert (`renders/01_*.png` bis `11_*.png`) und visuell überprüft:
1. **Gefunden & behoben – Nordtribünen-Zuschauerränge (LOW/MEDIUM):** `bmesh.ops.recalc_face_normals()` kippte offene Zuschauer-Quads auf der Nordtribüne nach unten. Fix: `double_sided=True` für `Mat_CrowdSeats` sowie explizite `+Z`-Normalenausrichtung für alle Zuschauerflächen in `generate_stadium_assets.py`. Ergebnis: lückenlose, voll besetzte Ränge auf allen LODs.
2. **Gefunden & behoben – Hautkontrast & Beleuchtungskalibrierung:** Unter starkem Sonnenlicht wirkten helle Hauttöne leicht überbelichtet. Fix: wärmere Haut-/Augenbrauenkontraste in `generate_player_assets.py` sowie ausbalancierte Broadcast-Beleuchtung (`sun = 1.15`, `ambient = 0.42`) in `graphics_showcase.gd`.
3. **Gefunden & behoben – Tornetz-Sichtbarkeit auf TV-Distanz:** Maschenstärke in `goal_net_alpha.png` um ~25 % erhöht für kristallklare Netzzeichnung aus Nah- und Broadcast-Perspektive.
4. **Gefunden & behoben – Luftbild-Kamera für Großstadion:** Kameraposition angepasst, sodass das 55.000er Stadion komplett inklusive Dachbögen, Außenkolonnade und LED-Anzeigetafel im Bild liegt.
5. **Gemessene Intel-HD-620-VRAM-Werte:** LOW-Preset **54,4 MB VRAM** (~55k Tris), MEDIUM-Preset **111,6 MB VRAM** (~99k Tris), HIGH-Preset **234,0 MB VRAM** (~172k–259k Tris).

---

## 6. Empfehlungen für die Integration in Gameplay v1.2

1. **LOD-Anbindung an das bestehende Einstellungsmenü:**
   - Standardprofil für Intel HD Graphics 620: **MEDIUM** (bzw. **LOW** für maximale 60-FPS-Reserve bei Schatten = Aus).
   - Stadiongröße direkt an Liga/Karriere-Stufe koppeln: Liga 3 -> `stadium_small`, Liga 2 -> `stadium_medium`, Liga 1 / Pokal -> `stadium_large`.
2. **Spieler-Visuals ersetzen (`scripts/humanoid_visual.gd` in v1.2):**
   - Statt prozeduraler Primitiven das passende `player_*_{lod}.glb` instanziieren und die einmalig geladene `AnimationLibrary` aus `football_animations_library.glb` anhängen.
   - **Trikot- & Nummernwechsel zur Laufzeit:** Material-Slot `[2]` (`Mat_Jersey`) per `set_surface_override_material(2, custom_mat)` überschreiben. Über `assets/textures/players/kit_template_blank.png` lassen sich beliebige Vereinsfarben und Rückennummern (1–99) dynamisch erzeugen.
   - **Orientierung beachten:** Importierte Spieler blicken in Godot entlang `+Z`. Falls v1.2-Spieler `look_at()` nutzen (blickt entlang `-Z`), das visuelle Kind-Node einfach einmalig um `rotation.y = PI` drehen.
3. **AnimationTree / StateMachine:**
   - Locomotion (`idle` -> `walk` -> `jog` -> `sprint`) über einen `AnimationNodeBlendSpace1D` (gesteuert durch `velocity.length()`) weich überblenden und Aktionen (`pass_short`, `shoot_power`, `tackle_slide`, `header_jump`, `throw_in`, `gk_save_dive_*`, `celebrate_*`, `disappointment`) als OneShot-Clips triggern. Loop-Flags können automatisch aus `assets/animations/animations_metadata.json` gelesen werden.
4. **Physik-Kompatibilität:**
   - Die bestehenden `CollisionShape3D`-Collider (`Pitch`, `Ball` Radius `0,11 m`, `GoalDetector`, `Player` Kapsel) unverändert lassen und die neuen GLBs ausschließlich als visuelle Mesh-Kinder einhängen — so bleibt die v1.1/v1.2-Spielphysik zu 100 % unangetastet.

---

## 7. Offene Punkte & Hinweise

- **GitHub-Push ausstehend:** Aufgrund fehlender GitHub-Authentifizierung auf dem Server ist `art/blender-assets` aktuell lokal im Workspace `/home/jogy/projekte/fussball-spiel` committet und bereit für Push/Merge (siehe Abschnitt 2).
- **Dateigrößen & Git LFS:** Die gesamte GLB-Sammlung beträgt 50,83 MB; die größte Einzeldatei ist `assets/pitch/pitch_60x40_high.glb` (10,1 MB, verursacht durch 3 eingebettete 2048×2048-PNG-Karten). Alle Dateien liegen deutlich unter dem GitHub-Limit von 100 MB. Für langfristiges Repository-Wachstum wird optional Git LFS für `*.glb` oder WebP-Export für HIGH-Texturen empfohlen.
- **Godot-4.7-Textur-Extraktion:** Beim lokalen Import extrahiert Godot 4.7 eingebettete GLB-Texturen als Hilfs-PNGs neben die GLBs. Diese sind in `.gitignore` sauber ausgeschlossen, sodass im Git-Branch ausschließlich die kanonischen Texturen unter `assets/textures/` und die `.glb`-Dateien versioniert werden.
- **Dynamische Scoreboard-Anzeige:** Das Stadion-Scoreboard nutzt aktuell eine statische Broadcast-Textur (`OPENFOOTBALL ARENA | HOME 0 - 0 AWAY`). In v1.2 kann optional ein kleines Godot-`SubViewportTexture`-Material auf Slot `Mat_Scoreboard` gelegt werden, um den echten Spielstand und die Matchuhr live auf der Stadionleinwand anzuzeigen.
