# Herkunft und Lizenzen der Grafikdateien

Alle Dateien hier sind CC0 (Public Domain). Neu laden: `powershell -File tools/fetch_assets.ps1`

| Ordner | Quelle | Lizenz |
|---|---|---|
| `polyhaven/textures/` (1k: forrest_ground_01, rough_plaster_broken, weathered_planks, cobblestone_floor_01, aerial_grass_rock) | https://polyhaven.com | CC0, https://polyhaven.com/license |
| `polyhaven/models/` (1k glTF: tree_stump_01/02, dead_tree_trunk_02, boulder_01, rock_07, rock_09, rock_moss_set_01, stone_01, fern_02, wooden_barrels_01, wine_barrel_01, wooden_crate_01/02, wooden_bucket_01, wooden_lantern_01, painted_wooden_bench) | https://polyhaven.com | CC0 |
| `polyhaven/hdri/` (kloofendal_48d_partly_cloudy_puresky, 2k) | https://polyhaven.com | CC0 |
| `quaternius/ual1_standard/` (Universal Animation Library, Standard: Puppe und 46 Animationen) | https://quaternius.com/packs/universalanimationlibrary.html | CC0, siehe `License.txt` im Ordner |

Blender- und FBX-Dateien wurden entfernt (stören den Godot-Import, werden nicht gebraucht).

## Menschen (assets/characters/*.glb)

Erzeugt mit `tools/blender/make_characters.py` (Blender 5.3 + MPFB2/MakeHuman). Verwendet wurden nur CC0-Teile des Pakets
"MakeHuman system assets" (Körper, Haut, Augen, Augenbrauen, Haare, Kleidung, Schuhe), https://static.makehumancommunity.org/about/license.html.
Das Paket selbst liegt nicht im Repo; es wird nach `%APPDATA%\Blender Foundation\Blender\5.3\extensions\.user\blender_org\mpfb\data` entpackt.
Blender und MPFB2 sind nur Werkzeuge (GPL), ihre Lizenz gilt nicht für die erzeugten Figuren.
Kleidung zusätzlich aus den CC0-Paketen dress01, pants01, shirts01 (gleiche Quelle).
Die Skelett-Zuordnung zu den Quaternius-Animationen steht in den `.import`-Dateien (`tools/bonemap_*.tres`).

## Kampf-Politur (13.12.2026)
- **Wolf** (assets/animals/Wolf.gltf): Quaternius, "Ultimate Animated Animal Pack" (Juli 2021), CC0 1.0. Lizenztext: assets/animals/License_Quaternius.txt. Heruntergeladen von quaternius.com (vom Entwickler).
- **Kampf- und Schrittgeraeusche** (assets/audio/kenney_impact/): Kenney, "Impact Sounds" 1.0, CC0 1.0, kenney.nl. Verwendet: impactPunch_medium (Treffer), impactPunch_heavy (Schaden), impactSoft_heavy (Tod), footstep_grass (Schritte). Lizenztext liegt daneben.

## Quaternius – Medieval Village MegaKit (Standard) und Stylized Nature MegaKit (Standard)
- Dateien: `assets/village/` (Wände, Dächer, Türen, Fenster, Zaun, Kisten), `assets/nature/` (Bäume, Büsche, Gras, Steine)
- Quelle: https://quaternius.itch.io/medieval-village-megakit und https://quaternius.itch.io/stylized-nature-megakit
- Lizenz: CC0 1.0 (Public Domain), Lizenztexte liegen in den Ordnern (`License.txt`)

## Musik (OpenGameArt, RandomMind, CC0) und Umgebungsgeräusche (itch.io, Polar_34, CC0)
- `assets/audio/music/village_inn.mp3` = "Medieval: The Old Tower Inn" (https://opengameart.org/content/medieval-the-old-tower-inn), `valley_harvest.mp3` = "Medieval: Harvest Season" (https://opengameart.org/content/medieval-harvest-season), `combat_feast.mp3` = "Medieval: Kings Feast" (https://opengameart.org/content/medieval-kings-feast); Lizenz laut Seite: CC0
- `assets/audio/ambient/*.wav` = "Ambient SFX" (https://polar-34.itch.io/ambient-sfx); Asset-Lizenz laut Seite: CC0 1.0 (Code MIT)

## Quaternius Universal Base Characters [Standard] und Modular Character Outfits - Fantasy [Standard] (CC0)
- Quelle: https://quaternius.itch.io/universal-base-characters und https://quaternius.itch.io/modular-character-outfits-fantasy (12.12.2026 geladen)
- Lizenz: CC0 1.0 (Lizenztext der Outfits: `License_Standard.txt` im Paket)
- Im Projekt: `assets/chars2/` (Superhero-Basisfiguren, Peasant-Outfits), `assets/hair2/` (Frisuren, Augenbrauen, Bart). Knochen-Zuordnung `tools/bonemap_ubc.tres`. Zusammenbau in `scripts/art3d/figure3d.gd` (`LOOKS`)

## Alegreya und Alegreya Sans (SIL Open Font License 1.1)
- Quelle: https://github.com/google/fonts (ofl/alegreya, ofl/alegreyasans), 12.12.2026 geladen; Lizenztexte `assets/fonts/OFL-*.txt`
- Im Projekt: `assets/fonts/`, genutzt vom UI-Theme (`scripts/ui/ui_theme.gd`)
