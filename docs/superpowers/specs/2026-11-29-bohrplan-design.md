# Verbindungen und Bohrplan – Design

Stand: 2026-11-29. Ergänzt `2026-11-29-woodplanner-design.md` und
`2026-11-29-explosionszeichnung-design.md`.

## Absicht

Beim Zusammenbauen soll klar sein, **wo genau** Schrauben bzw. Dübel und die
Topfbänder (Scharniere) sitzen, damit man sie anzeichnen und bohren kann. Dafür gibt es:

1. **Markierungen in der Explosionszeichnung**: Schraub- bzw. Dübelpunkte und
   Topfbänder.
2. Ein neuer Tab **„Bohrplan“**: pro Teil die Flächen mit Bohrungen, gezeichnet und
   bemaßt, dazu eine Tabelle.

Alles wird aus den Teile-Positionen berechnet und passt deshalb immer zu Maßen,
Stückliste und Zeichnung.

## Ziele

- Verbindungsstellen nennen ihre **zwei Teile**. Der Kern findet die
  Berührungsflächen selbst und verteilt die Verbindungsmittel nach einer festen Regel.
- Pro Verbindungsmittel werden die **Bohrungen** abgeleitet: welches Teil, welche
  Fläche, Ø, Tiefe, Abstände zu zwei Kanten.
- **Topfbänder** an Tür-Teilen: Lage aus Türhöhe, Anzahl und **Türanschlag**.
- Neuer Parameter **„Türanschlag“** (links/rechts) bei Sideboard und Nachtschrank,
  wirksam bei einer Tür. Bei zwei Türen schlägt die linke links an, die rechte rechts.
- Zeichnung: Schalter „Verbindungen“ blendet die Markierungen ein und aus.
- Tab „Bohrplan“ nach „Zeichnung“.
- KI-Prompt und Validator kennen die neuen Felder.

## Nicht-Ziele

- Bodenträger-Lochreihen, Griffbohrungen, Stahlwinkel der Werkbank-Platte
  (sie bleiben reines Verbrauchsmaterial ohne Lage).
- Bohrschablonen ausdrucken, Export als PDF.
- Bohrungen in schräger Richtung exakt darstellen: Taschenlöcher werden als
  Markierung auf der Fläche gezeigt, nicht als Winkelbohrung.
- Herstellerspezifische Maße der Topfband-Montageplatten. Es wird nur die
  Position markiert („Schrauben laut Hersteller“).

## Anti-Ziele

- Stückliste, Zeichnung und Bohrplan nennen unterschiedliche Anzahlen von
  Schrauben oder Dübeln.
- Eine Bohrung liegt außerhalb des Teils oder zu nah an der Kante, ohne dass es
  eine Warnung gibt.

## Ansätze

| Ansatz | Bewertung |
|---|---|
| **A: Automatisch aus der Berührungsfläche** | **Gewählt.** Immer konsistent mit Maßen; für KI-Definitionen reichen zwei Teilnamen pro Verbindung. |
| B: Jede Bohrung als eigene Formel | Volle Kontrolle, aber viel Schreibarbeit und fehleranfällig (besonders für KI). |
| C: Bohrplan nur als Tabelle | Weniger Arbeit, hilft beim Anreißen weniger. |

Nutzerentscheidungen: beides (Markierungen und Bohrplan), Ansatz A, gezeichnete
Fläche pro Teil, Türanschlag links/rechts.

## Format-Erweiterungen

### Verbindungsstellen

```json
{ "name": "Boden/Deckel an Seitenwand", "parts": ["Seitenwand", "Boden/Deckel"],
  "join": "chosen", "stock": "platte", "thickness": "s" }
```

- `parts`: genau zwei Teilnamen (Namen aus `parts[].name`). Ist `parts` gesetzt,
  werden `count` und `length` **nicht** mehr benötigt und ignoriert. Anzahl und Länge
  der Stellen kommen aus den Berührungsflächen.
- Ohne `parts` bleibt alles wie bisher (Zählung aus `count`/`length`, keine Lage). Diese
  Verbindungen erscheinen im Bohrplan unter „Ohne Lage: …“.
- **Single Source of Truth:** Mit `parts` werden auch die **Stücklisten-Mengen**
  aus den Berührungsflächen berechnet (pro Fläche die bisherige Zählregel mit
  Länge = längere Seite der Fläche).

### Türen und Topfbänder

```json
{ "name": "Tür", "...": "...",
  "hinges": { "count": "topf", "side": "if(tueren == 1, anschlag, i)", "mount": "Seitenwand" } }
```

- `hinges.count`: Anzahl Topfbänder pro Tür (Formel).
- `hinges.side`: 0 = Anschlag links, 1 = rechts (Formel, `i` erlaubt).
- `hinges.mount`: Name des Teils, an dem die Montageplatten sitzen. Gewählt wird
  das Exemplar, dessen Fläche der Anschlagkante am nächsten liegt.

### Auswahl mit Beschriftung

`choice`-Parameter bekommen optional `labels`, z. B.
`{"key": "anschlag", "label": "Türanschlag (bei 1 Tür)", "type": "choice",
"default": 0, "options": [0, 1], "labels": ["links", "rechts"]}`. Die App zeigt die
Beschriftungen statt der Zahlen.

## Regeln

### Berührungsflächen

Zwei Quader (ein Exemplar von Teil A, eines von Teil B, zusammengebaut) berühren
sich, wenn sie sich auf einer Achse genau an einer Fläche treffen (max von A =
min von B oder umgekehrt) und sich auf den beiden anderen Achsen mit einer Fläche
> 0 überschneiden. Die Schnittfläche ist die **Verbindungsfläche**. Ihre längere
Seite ist die **Verbindungslänge**, die kürzere die **Breite**. Bei Gleichstand gilt
die y-Achse als Länge, sonst x.

### Verteilung der Verbindungsmittel

Anzahl n pro Fläche nach der bisherigen Regel (`perJoint` oder
`max(min, floor(Länge / spacing) + 1)`). Lage entlang der Länge:
- n = 1: Mitte.
- Länge ≥ 100 mm: das erste und das letzte Verbindungsmittel 50 mm vom Ende, die übrigen
  gleichmäßig dazwischen.
- Länge < 100 mm: gleichmäßig verteilt (Abstand Länge / (n + 1)).
- Quer zur Länge: Mitte der Breite (bei 18 mm Platte also 9 mm).

### Welches Teil wird gebohrt

- **Stirnholz-Teil** = das Teil, dessen **Länge** entlang der Flächen-Normalen
  zeigt (z. B. Boden zwischen Seitenwänden, Zarge am Bein). Das andere ist das
  **Flächen-Teil**.
- Zeigt bei keinem Teil die Länge entlang der Normalen (Fläche auf Fläche, z. B.
  Rückwand, Ablage): Flächen-Teil ist das Teil, dessen Stärke entlang der Normalen
  zeigt. Ist das bei beiden so, gilt das zuerst genannte Teil.

| Verbindungsart | Bohrungen |
|---|---|
| Schrauben (Katalog) | Flächen-Teil: Durchgangsbohrung Ø = Bohrer aus dem Verbindungskatalog (3 mm bei Platte, 4 mm bei Kantholz), Tiefe „durch“, bei Platte mit Senkung |
| Feste Verbindung „… d × L“ | Flächen-Teil: Durchgangsbohrung Ø = d − 1 (mindestens 2), Tiefe „durch“ |
| Dübel d × L | beide Teile: Ø = d. Tiefe im Flächen-Teil = min(Stärke − 6, L / 2), mindestens 8. Tiefe im Stirnholz-Teil = L − Tiefe Flächen-Teil + 2 |
| Taschenloch | Stirnholz-Teil: Markierung „Taschenloch“ auf der Fläche, die nach unten zeigt (bei liegenden Teilen) bzw. zur Mitte des Möbels (bei stehenden), an der Kante zur Verbindungsfläche, an den verteilten Positionen |

### Topfbänder

- Pro Tür `hinges.count` Bänder.
- **Höhe:** 100 mm von oben und unten; ab 3 Bändern gleichmäßig dazwischen.
- **Tür:** Bohrung Ø 35 mm, Tiefe 13 mm, auf der Rückseite der Tür, Mitte 22,5 mm von
  der Anschlagkante.
- **Montageplatte:** Markierung auf der Innenseite des `mount`-Teils, gleiche Höhe wie
  das Band, Mitte 37 mm hinter der Vorderkante des `mount`-Teils, mit dem Hinweis
  „Schrauben laut Hersteller“.

## Kern-Ausgabe

`Assembly.layout` liefert zusätzlich:
- `fasteners: List<Fastener>`: Art (Schraube, Dübel, Taschenloch, Topfband,
  Montageplatte), Weltpunkt (x, y, z), Verbindungsname.
- `holes: List<Hole>`: Teilnummer, Exemplar, Fläche (oben, unten, links, rechts,
  vorne, hinten), Ø, Tiefe (mm oder „durch“), Senkung ja/nein, Lage auf der Fläche
  als Abstand zu den zwei nächstliegenden Kanten (mit Kantenname), Art.
- `unlocated: List<String>`: Verbindungen ohne `parts`.
- Warnungen:
  - „Verbindung <Name>: <A> und <B> berühren sich nicht“, wenn die beiden Teile keine
    gemeinsame Fläche haben.
  - „Bohrung zu nah am Rand: <Teil>“, wenn der Abstand Bohrungsmitte zu Kante
    kleiner als Ø/2 + 2 mm ist.

Die Stückliste nutzt dieselben Berührungsflächen für die Mengen.

## Eingebaute Typen

- **Sideboard und Nachtschrank:**
  - Parameter „Türanschlag (bei 1 Tür)“ kommt dazu.
  - Alle Verbindungen bekommen `parts`:
    - Boden/Deckel an Seitenwand
    - Sockelecken (Sockelblende vorn/hinten ↔ Sockelblende seitlich)
    - Sockel an Boden (Sockelblende vorn/hinten ↔ Boden/Deckel, fest „Schraube 4 × 30“, spacing 300)
    - Rückwand (Rückwand ↔ Seitenwand und Rückwand ↔ Boden/Deckel, als zwei Verbindungen)
  - Die Tür bekommt `hinges` mit `mount: "Seitenwand"`.
- **Werkbank:**
  - Längs- und Querzargen oben bzw. unten an Bein, als vier Verbindungen.
  - Ablage auf Längs- bzw. Querzarge.
- **Geänderte Mengen** (bewusst, durch kantengenaue Zählung):
  - Sideboard-Rückwand 34 statt 33 Schrauben 3 × 16. Grund: 2 × 6 an den Seitenwänden, 2 × 11 an Boden/Deckel.
  - Sockel an Boden 12 statt 8 Schrauben 4 × 30. Grund: 2 Flächen à 1564 mm, spacing 300.
  - Alle anderen Mengen bleiben gleich.
  - Die Beispiele (`example`) und Tests werden entsprechend nachgerechnet.

## App

- **Zeichnung:**
  - Schraub- und Dübelpunkte als kleine dunkle Punkte, Taschenlöcher als kleine Rechtecke.
  - Topfbänder als Kreise, Montageplatten als kleine Rechtecke.
  - Die Markierungen liegen leicht durchscheinend über den Teilen.
  - Ein Chip „Verbindungen“ (an/aus) steht neben den Teile-Schaltern.
  - Markierungen ausgeblendeter Teile werden nicht gezeichnet.
- **Tab „Bohrplan“:** ein Abschnitt pro Teil mit Bohrungen. Sind die Bohrbilder der
  Exemplare gleich, steht „2×“ dabei. Sonst gibt es eigene Abschnitte, benannt nach
  ihrer Lage (links/rechts, oben/unten, vorne/hinten).
  - Pro Fläche mit Bohrungen eine maßstäbliche Draufsicht (Rechteck mit Kreisen),
    beschriftet mit Kantennamen und Abstandsmaßen.
  - Darunter eine Tabelle: Art, Ø, Tiefe, Senkung, „x mm von <Kante>, y mm von <Kante>“.
  - Ganz unten steht „Ohne Lage: …“ für Verbindungen ohne `parts`.
- Die Nummern sind dieselben wie in Stückliste und Zeichnung.

## Dem Umsetzenden überlassen

- Genaue Darstellung (Farben, Strichstärken, Schriftgrößen der Maße).
- Sortierung der Bohrungen in der Tabelle (z. B. nach Fläche, dann Abstand).
- Datenstrukturen im Detail, solange Stückliste und Bohrplan aus derselben
  Berührungsflächen-Berechnung stammen.

## Präzisierungen (nach Builder-Check, Entscheidungen von Claude)

1. **Flächen und Kanten in Weltrichtungen.** Flächen heißen oben/unten/links/rechts/
   vorne/hinten so, wie sie im zusammengebauten Möbel liegen. Eine Bohrung wird über
   die **zwei nächstliegenden Kanten** ihrer Fläche bemaßt, je eine pro Richtung in der
   Fläche, z. B. „9 mm von unten, 50 mm von hinten“.
2. **„2×“-Zusammenfassung:** Exemplare werden zusammengefasst, wenn ihre Bohrbilder
   gleich sind, **nach Spiegelung** an der Achse, in der sich die Exemplare
   unterscheiden. Der Hinweis lautet dann „2× (spiegelbildlich)“. Beispiel: linke und
   rechte Seitenwand. Sonst gibt es einzelne Abschnitte, benannt nach der Lage.
3. **Mengen:** Beim Nachtschrank (B = 450) ergibt „Sockel an Boden“ 2 Flächen à
   414 mm, also 4 statt 8 Schrauben. Das ist bewusst so, weil 8 Schrauben auf 414 mm zu
   viel waren. Tests prüfen Sockel-Fälle mit ausdrücklichem `sockel`-Wert.
4. **Sichtbare Bohrungen:** Die Regel bleibt, wie sie ist. Liegt eine Durchgangsbohrung
   auf einer Außenfläche, also einer Fläche, die von der Möbelmitte wegzeigt, zeigt der
   Bohrplan den Hinweis „sichtbar“ an. Beispiel: Sockelecken, verschraubt durch die
   vordere Blende.
5. **Taschenlöcher:** Bei liegenden Teilen (Stärke entlang y) kommt die Markierung
   auf die Unterseite. Bei allen anderen auf die Fläche, die zur Mitte der Gesamt-Hülle
   zeigt. Bei der Werkbank werden keine Taschenlöcher angeboten.
6. **„Stärke“** in den Bohrregeln (Dübeltiefe, Fläche-auf-Fläche-Regel) ist immer
   das Maß des Teils entlang der Flächen-Normalen.
7. **Topfband-Höhe** wird an der Tür gemessen. Ist die Tür niedriger als 235 mm
   (2 × 100 + 35), sitzen die Bänder bei ¼ und ¾ der Türhöhe, mit der Warnung
   „Tür zu niedrig für Standard-Bandabstand“.
8. **Berührung:** Positionen sind ganze mm, verglichen wird exakt. Die Warnung
   „berühren sich nicht“ kommt nur, wenn **kein** Exemplar-Paar sich berührt. Dass
   einzelne Paare sich nicht berühren, ist normal.
9. **Version:** Die eingebauten Typen bleiben bei `version` 1. Gespeicherte Projekte
   bekommen über den bestehenden Abgleich (`reconcile`) für `anschlag` den Standard
   0 (links).
