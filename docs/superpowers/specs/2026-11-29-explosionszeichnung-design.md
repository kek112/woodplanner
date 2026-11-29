# Explosionszeichnung – Design

Stand: 2026-11-29. Ergänzt `2026-11-29-woodplanner-design.md`. Dort war die
Explosionszeichnung für Version 1 ein Nicht-Ziel; der Nutzer hat sie jetzt angefragt.

## Absicht

Beim **Zusammenbauen** sehen, welches Teil wohin kommt. Die App zeigt zu jedem
Projekt eine Explosionszeichnung: das Möbel schräg von vorn oben (isometrisch),
die Teile leicht auseinandergezogen. Jedes Teil trägt eine Nummer, die auch in der
Stückliste steht. Die Zeichnung folgt den eingegebenen Maßen und funktioniert für
jeden Projekttyp, auch für KI-erzeugte.

## Ziele

- Neuer Tab **„Zeichnung“** im Ergebnis (als erster Tab, vor „Bauteile“).
- **Nummern:** Jede Stücklisten-Zeile bekommt eine Nummer 1…n in Stücklisten-
  Reihenfolge. Die gleiche Nummer steht in der Zeichnung auf jedem Exemplar des
  Teils und vor dem Namen in der Stückliste.
- **Antippen:** Teil in der Zeichnung antippen → Teil hervorgehoben, darunter Name
  und Maße; die zugehörige Zeile ist im Tab „Bauteile“ markiert. Zeile in „Bauteile“
  antippen → zur Zeichnung wechseln, Teil hervorgehoben.
- **Regler „Abstand“** (0 = zusammengebaut, Standard 0,4, max. 1): wie weit die
  Teile auseinandergezogen sind.
- **Zoom und Verschieben** mit zwei Fingern bzw. Mausrad (Flutter `InteractiveViewer`).
- Format um **Positionen** erweitert. Eingebaute Typen, Prompt und Prüfung angepasst.
- Vorbereitung für spätere **Bauschritte**: optionales Feld `step` pro Teil wird
  gelesen und gespeichert, aber in Version 1 noch nicht angezeigt.

## Nicht-Ziele

- Freies Drehen, echte 3D-Ansicht, Licht/Schatten.
- Bauschritte als Bildfolge (später, siehe `step`).
- Verbindungen (Schrauben, Dübel) einzeichnen.
- Zeichnung drucken oder exportieren.
- Kollisionsfreie Explosion (Teile dürfen sich in der Explosion optisch überdecken).

## Anti-Ziele

- Zeichnung und Stückliste widersprechen sich (andere Maße, falsche Nummer).
- Eine fehlerhafte Position aus einer KI-Definition fällt niemandem auf.

## Ansätze

| Ansatz | Bewertung |
|---|---|
| **A: Eigene isometrische Zeichnung** (Kern berechnet Quader, App zeichnet mit `CustomPainter`) | **Gewählt.** Keine Zusatzbibliothek, gleich auf Android und Web, offline, Geometrie im Kern testbar. |
| B: Echte 3D-Ansicht (WebGL/three.js bzw. 3D-Viewer) | Drehbar, aber schwer, plattformabhängig, offline heikel; für „was kommt wohin“ nicht nötig. |
| C: Vorgezeichnete Bilder je Möbel | Passt sich nicht an Maße an; KI-Typen ohne Zeichnung. |

Nutzerentscheidungen: Zweck = Zusammenbau; Gesamtbild (A) reicht vorerst; Ansatz A.

## Koordinaten und Format

Koordinatensystem in mm: **x** = Breite (links → rechts), **y** = Höhe
(unten → oben), **z** = Tiefe (hinten → vorne). Ursprung = hintere linke untere
Ecke des Möbelkorpus (ohne aufgesetzte Rückwand, die bei negativem z liegt).

Neue optionale Felder in `parts[]`:

```json
{ "name": "Seitenwand", "count": "2", "length": "hk", "width": "T", "material": "s",
  "pos": { "x": "i * (B - s)", "y": "sockel", "z": "0" },
  "orient": "yzx",
  "step": 1 }
```

- `pos`: Formeln für die **kleinste Ecke** des Teil-Quaders (x, y, z). Alle drei Pflicht,
  wenn `pos` angegeben ist.
- **`i`**: in `pos` verfügbare Variable, die laufende Nummer des Exemplars
  (0 … Anzahl − 1). Nur in `pos` erlaubt; anderswo ist `i` eine unbekannte Variable.
- `orient`: drei Buchstaben, eine Permutation von `x`, `y`, `z`. Sie geben an, in
  welche Richtung **Länge**, **Breite** und **Stärke** zeigen. Beispiel `yzx`: Länge
  nach oben, Breite in die Tiefe, Stärke nach rechts (eine stehende Seitenwand).
  Standard ohne Angabe: `xzy` (liegendes Brett: Länge nach rechts, Breite in die
  Tiefe, Stärke nach oben).
- `step`: optionale ganze Zahl ≥ 1 für spätere Bauschritte; wird nur validiert.
- Teile **ohne `pos`** werden nicht gezeichnet. Die Zeichnung listet sie unten als
  „Nicht in der Zeichnung: …“. Für eingebaute Typen hat jedes Teil eine Position.
- `format` bleibt 1. Die Felder sind optional, alte Definitionen bleiben gültig.

Die Rechenregeln der Teile (Maße, Anzahl) ändern sich nicht.

## Rechenkern

- Neue Funktion `Assembly.layout(def, input) → AssemblyResult(boxes, unplaced, warnings)`,
  getrennt von `Calculator`, damit die Stückliste unverändert bleibt.
- `PartBox(partNumber, name, instance, x, y, z, dx, dy, dz)` in ganzen mm
  (Maße aus derselben Auswertung wie die Stückliste: gleiche Rundung, gleiche Werte).
- `partNumber` = Position der Zeile in `CalcResult.parts` (1-basiert). Teile, die
  wegen `when`/Anzahl 0 entfallen, haben keine Nummer und keine Quader.
- Formelfehler in `pos` → Warnung „Formel in parts[k].pos.x: …“, Teil kommt in `unplaced`.
- **Explosion** wird in der App berechnet, nicht im Kern: Versatz eines Quaders =
  (Quadermitte − Mitte der Gesamt-Hülle) × Abstand. Die Gesamt-Hülle umfasst alle
  platzierten Quader im zusammengebauten Zustand.

## Prüfung (Validator) und Prompt

- `StaticChecks`: `pos`-Formeln parsen und auf bekannte Variablen prüfen (plus `i`),
  `orient` ist eine Permutation von x/y/z, `step` ≥ 1.
- Neue **Überlappungs-Warnung** (keine Fehler): Überschneiden sich zwei Quader im
  zusammengebauten Zustand mit einem Volumen > 0 (Berührung an Flächen ist erlaubt),
  meldet der Validator mit den Standardwerten:
  „Teile überlappen: Seitenwand (1) und Boden/Deckel (2)“. Diese Warnung geht auch
  in „Fehler für KI kopieren“. Sie verhindert das Speichern nicht.
- Fehlt bei Teilen `pos`: Warnung „Ohne Position (nicht in der Zeichnung): …“.
- `format.md` und Prompt: Koordinatensystem, `pos`, `orient` mit Beispielen, `i`,
  Hinweis „Teile dürfen sich nicht überlappen“. Das Nachtschrank-Beispiel im Prompt
  enthält die Positionen.

## Eingebaute Typen

Sideboard, Nachtschrank und Werkbank bekommen `pos` und `orient` für jedes Teil
gemäß dem Koordinatensystem oben (Rückwand bei z = −Rückwandstärke, Türen vor dem
Korpus bei z = T, Sockel unter dem Korpus, Werkbank: L entlang x, B entlang z,
H entlang y). Tests sichern für alle drei mit Standardwerten zu: keine Überlappung,
jedes Teil platziert, und die Lage stichprobenartig (z. B. Sideboard: rechte
Seitenwand bei x = B − s; Deckel bei y = sockel + hk − s).

## App

- Tab „Zeichnung“ im Ergebnis-Screen (bei breitem Layout ebenfalls als erster Tab).
- Zeichnung per `CustomPainter`: isometrische Projektion (30°), pro Quader die
  drei sichtbaren Flächen (oben, vorne, rechts) in drei Holztönen, dunkler Umriss,
  Nummer in einem Kreis auf der Mitte der Vorderfläche. Zeichenreihenfolge von
  hinten nach vorn (Painter's Algorithm); kleine Darstellungsfehler bei
  überdeckenden Explosionsteilen sind akzeptiert.
- Hervorgehobenes Teil in Primärfarbe, die anderen leicht ausgeblendet.
- Zeichnung skaliert auf die verfügbare Fläche; `InteractiveViewer` für Zoom.
- Regler „Abstand“ unter der Zeichnung.
- In der Stückliste steht die Nummer vor jedem Teilnamen.

## Dem Umsetzenden überlassen

- Genaue Farben (aus dem Theme abgeleitet), Kreisgröße der Nummern, Tiefensortier-Schlüssel.
- Hit-Test-Details (welche Fläche getroffen wird).
- Ob Kanten von Teilen hinter anderen durchscheinen (nein ist in Ordnung).

## Nachtrag: Teile ausblenden (2026-11-29, vom Nutzer freigegeben)

Anlass: Türen und Rückwand verdecken beim Zusammenbauen den Blick ins Innere.

- Über der Zeichnung eine umbrechende Reihe `FilterChip`s, eine pro Stücklisten-Zeile
  („<n> <Name>“), anfangs alle an. Aus → das Teil (alle Exemplare) wird nicht
  gezeichnet und ist nicht antippbar.
- Maßstab und Lage der Zeichnung bleiben unverändert (Hülle/Skalierung aus allen
  Quadern, nicht nur den sichtbaren), damit nichts springt.
- Auswahl eines ausgeblendeten Teils über die Stückliste blendet es wieder ein.
- Zustand nur für die geöffnete Ansicht, nicht gespeichert.
- Ansätze erwogen: Schalter (gewählt) vs. Türen halbtransparent zeichnen (verworfen:
  Nutzer will gezielt ausblenden).
