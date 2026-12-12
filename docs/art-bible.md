# Art-Bible (Stand 12.12.2026)

Ziel: wirkt gewollt und aus einem Guss. Referenzen: Palia, Sea of Thieves, Valheim-Licht, Tiny Glade. Nicht fotorealistisch.

## Regeln
1. **Palette:** wenige, wenig gesättigte Grundtöne (Ocker, Moosgrün, Holzbraun, Ziegelrot, Kalkweiß). Akzentfarben nur für Interaktives. Schatten kühl, Licht warm. Keine Foto-Texturen.
2. **Formen:** weiche Silhouetten, Detail über Form und Farbverlauf statt Texturrauschen. Requisiten in Gruppen mit Geschichte, nicht gleichmäßig verstreut.
3. **Licht:** ein Hauptlicht je Tageszeit mit klarer Farbtemperatur; Werte in `data/art/light_curve.json` (Himmel, Horizont, Nebel, Sonne, Sättigung je Stunde, weich gemischt in `scenery3d._look`).

## Asset-Familie
- Quaternius (CC0): Dorf, Natur, Tiere. Ziel: auch Figuren (Universal Base Characters + Modular Outfits Fantasy), ersetzt MakeHuman. **Noch offen: Download-Freigabe.**
- Mixamo ausgeschlossen (Bedingungen verbieten KI-Nutzung).
- Verworfen: `TwistedTree_*` (rote Laubtextur), Poly-Haven-Fototexturen und -Requisiten im Bild (ersetzt durch Rausch-Texturen und Baukasten-Teile).

## Technik
- Eigene Shader/Materialien vor Plugins. SDFGI aus (Lecks, Kosten), Himmel-Ambient + SSAO.
- Ziel: 60 FPS und Spiel < 1,5 GB Grafikspeicher, auch während KI-Anfragen (noch zu messen).
- Abnahme je Etappe: `tests/screenshot_tour.tscn` (feste Kamerapunkte) vorher/nachher.

## Etappen (Plan des Beraters)
A Ein Stil (Art-Bible, Licht, Figuren, Fototexturen raus) · B Boden und Bewegung (Gelände-Shader, Gras mit Wind, MultiMesh) · C Menschen, die leben (Animationsblending, Gesten, Tagesabläufe) · D Fühlt sich fertig an (UI-Theme, Audio nach Untergrund) · E Ort mit Seele (Dorf verdichten, Wasser, Gerüchte-Effekte, Menü-Kulisse). Nach A: echter Spieltest.
