# Neuronen

Ein Netz aus Nervenzellen wächst im Raum: Dendriten verzweigen sich, Axone suchen andere Zellen und bilden Synapsen. Danach laufen Signale hindurch und hinterlassen Lichtspuren. Gedacht vor allem als Druckgrafik.

![Vier Beispiele: Fluoreszenz, Cajal, Regenbogen, Glut](docs/beispiele.png)

![Neun Würfe mit der Taste Z](docs/vielfalt.png)

## Starten

Processing 4 (Java-Modus), keine Bibliotheken nötig. Der Ordner muss `Neuronen` heißen, dann `Neuronen.pde` öffnen.

Für PNG und TIFF in A2 bei 360 dpi in den Processing-Einstellungen den maximalen Speicher auf 2048 MB setzen.

## Bedienung

Ziehen mit der Maus dreht das Netz, das Mausrad zoomt. In Bewegung zeichnet der Sketch vereinfacht, angehalten in voller Qualität.

| Taste | Funktion |
|---|---|
| Leertaste | Anhalten / weiter; angehalten in voller Qualität |
| Z | Überraschung: Seed, Aufbau, Zelltyp, Palette und Regler würfeln |
| N | Neues Netz mit denselben Reglern |
| R | Dasselbe Netz neu wachsen lassen |
| D | Aufbau: Wolke, Hirnrinde, Kugel, Ring, Helix, Ebenen |
| C | Zelltyp: Pyramiden, Sterne, Purkinje, gemischt |
| P | Palette: Fluoreszenz, Cajal, Golgi, Regenbogen, Porzellan, Glut, Zufall (hängt am Seed) |
| S | Signale an / aus |
| O | Dornen auf den Dendriten an / aus |
| K | Kamerafahrt an / aus |
| 1 / 2 / 3 | Export des aktuellen Moments als PNG / TIFF / SVG nach `export/`, dazu eine Textdatei mit allen Einstellungen |
| V | Einzelbilder nach `video/`, für den Movie Maker |

| Regler | Wirkung |
|---|---|
| Zellen, Größe, Verzweigung, Verbindungen | verändern das Netz selbst |
| Nachleuchten | Länge der Lichtspuren; für Drucke eher höher |
| Reiz | wie oft Zellen von selbst feuern |
| Drehung, Neigung, Zoom | Blick auf das Netz |
| Tiefennebel, Tiefenunschärfe | räumliche Wirkung |

Druckformat, Start-Seed und Wachstumsdauer stehen oben im Sketch (`DRUCK_MM_B`, `DRUCK_DPI`, `startSeed`, `WACHSTUM_BILDER`).

## Modell

- Dendriten wachsen durch Raumbesiedlung (space colonization), jeder Zelltyp mit eigener Punktwolke
- Axone verbinden sich mit Dendriten naher Zellen; im Aufbau „Ebenen“ nur mit der jeweils nächsten Ebene
- Feuermodell: ankommende Reize summieren sich und klingen ab; über der Schwelle feuert die Zelle, danach ruht sie kurz
- Im SVG sind die scharfen Äste Vektoren; Hintergrund, unscharfe Ebenen und Lichtschein sind als Bilder eingebettet
