# Art-Bible (Stand 13.12.2026)

Ziel: wirkt gewollt und aus einem Guss. Referenzen: Palia, Sea of Thieves, Valheim-Licht, Tiny Glade. Nicht fotorealistisch.

## Regeln
1. **Palette:** wenige, wenig gesättigte Grundtöne (Ocker, Moosgrün, Holzbraun, Ziegelrot, Kalkweiß). Akzentfarben nur für Interaktives. Schatten kühl, Licht warm. Materialien im Maßstab der Figur und im Spiellicht prüfen.
2. **Formen:** weiche Silhouetten, Detail über Form und Farbverlauf statt Texturrauschen. Requisiten in Gruppen mit Geschichte, nicht gleichmäßig verstreut.
3. **Licht:** ein Hauptlicht je Tageszeit mit klarer Farbtemperatur; Werte in `data/art/light_curve.json` (Himmel, Horizont, Nebel, Sonne, Sättigung je Stunde, weich gemischt in `scenery3d._look`).

## Asset-Familie
- Quaternius UBC und Fantasy-Outfits sind lokal vorhanden. Eigene Dorfarchitektur und Vegetation, ausgewählte CC0-Requisiten.
- Mixamo ausgeschlossen (Bedingungen verbieten KI-Nutzung).
- Poly Haven liefert Holz-, Stein- und Putzoberflächen sowie ausgewählte Requisiten. Farbgebung über VillageMesh. Für Entscheidungen und Bildabnahme gilt der [Umsetzungsplan](studio-plan.md).

## Technik
- Eigene Shader/Materialien vor Plugins. SDFGI aus (Lecks, Kosten), Himmel-Ambient + SSAO.
- Ziel: 60 FPS und Spiel < 1,5 GB Grafikspeicher, auch während KI-Anfragen (noch zu messen).
- Abnahme je Etappe: `tests/screenshot_ui.tscn` (feste Kamerapunkte) vorher/nachher.
