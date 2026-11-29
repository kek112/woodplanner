const formatMd = r'''## Format eines Projekttyps

Ein Projekttyp ist genau ein JSON-Objekt. Alle Texte sind Strings, alle Maße
Ganzzahlen in Millimetern. Unbekannte zusätzliche Felder werden ignoriert, fehlende
Pflichtfelder sind Fehler.

### Oberste Ebene

- `format` (Pflicht): immer die Zahl `1`.
- `id` (Pflicht): nur Kleinbuchstaben, Ziffern und Bindestrich, z. B. `"gartenbank"`.
  Die IDs `sideboard`, `nachtschrank` und `werkbank` sind vergeben, nimm eine andere.
- `name` (Pflicht): Anzeigename. `version` (Pflicht): Ganzzahl, mindestens 1.
- `description`: ein Satz Beschreibung.
- `parameters` (Pflicht, nicht leer): die Eingaben des Nutzers, siehe unten.
- `joinTypes` (Pflicht, nicht leer): die angebotenen Verbindungsarten, IDs aus dem
  Katalog, z. B. `["schrauben", "taschenloch", "duebel"]`. Der Nutzer wählt eine davon
  beim Projekt. Die Werkzeuge der gewählten Verbindungsart kommen automatisch dazu.
- `derived`: Objekt mit benannten Zwischenwerten, z. B. `"innenB": "B - 2*s"`. Sie
  dürfen sich gegenseitig verwenden, aber keine Zyklen bilden.
- `parts` (Pflicht, nicht leer): die Stückliste, siehe unten.
- `joints`: Verbindungsstellen (liefern Schrauben, Dübel usw.).
- `consumables`: weiteres Verbrauchsmaterial (Beschläge, Leim, Griffe).
- `tools`: zusätzliche Werkzeuge.
- `warnings`: Warnungen, die nur unter einer Bedingung erscheinen.
- `notes`: reine Hinweise (kein Bestätigen nötig).
- `example` (Pflicht für dich, siehe Regeln): hand nachgerechnetes Beispiel.

### Parameter

Jeder Parameter hat `key`, `label` (Beschriftung für den Nutzer), `type` und je nach
Typ weitere Felder. Der `key` darf nur aus Buchstaben, Ziffern und Unterstrich
bestehen, nicht mit einer Ziffer beginnen und nur einmal vorkommen. Er ist in Formeln
der Variablenname. Nicht erlaubt als Key sind `and`, `or`, `not`, die Funktionsnamen
und `join_...`.

- `length`: Ganzzahl in mm mit `default`, `min` und `max` (`min <= default <= max`).
- `int`: Ganzzahl (z. B. Anzahl Fachböden) mit `default`, `min`, `max`.
- `bool`: `default` ist `true` oder `false`. In Formeln ist der Wert 1 oder 0.
- `choice`: `default` und `options`, eine nicht leere Liste von Ganzzahlen. Der
  `default` muss in `options` stehen. In Formeln steht die gewählte Zahl.
- `material`: `kind` (`platte`, `rueckwand` oder `kantholz`) und `default`, eine
  Material-ID aus dem Katalog, deren Art zu `kind` passt. In Formeln steht der Key für
  die Stärke in mm, bei Kantholz für die Kantenlänge des quadratischen Querschnitts.

Als Parameter nur Außenmaße und echte Wahlmöglichkeiten anbieten (Breite, Höhe,
Tiefe, Anzahl, Material), alles andere ergibt sich per Formel.

### Formelsprache

Formeln stehen in Strings (reine Zahlen wie `2` sind auch als JSON-Zahl erlaubt) in
den Feldern `count`, `length`, `width`, `thickness`, `when`, `derived`-Werte und
`joints[].thickness`.

- Zahlen (auch mit Dezimalpunkt), Parameter-Keys, `derived`-Keys
- Rechnen: `+ - * /` und Klammern, auch ein Minus vor einem Wert
- Vergleiche: `==  !=  <  <=  >  >=`. Ein Vergleich darf nicht mit einem weiteren
  Vergleich verkettet werden, nimm dafür `and` oder `or`.
- Logik: `and`, `or`, `not`. Das Ergebnis eines Vergleichs ist 1 (wahr) oder 0 (falsch).
- Funktionen, genau so viele Argumente wie angegeben: `min(a, b)`, `max(a, b)`,
  `floor(x)`, `ceil(x)`, `round(x)`, `if(Bedingung, a, b)`
  (die komplette Funktionsliste: min, max, floor, ceil, round, if)
- Variablen für die gewählte Verbindungsart: `join_schrauben`, `join_taschenloch`,
  `join_duebel`. Die gewählte ist 1, die anderen sind 0, z. B.
  `"when": "join_duebel and s < 12"`.

Es gibt keine Schleifen, keine Zuweisungen und keine anderen Funktionen, keine
Potenzen, kein `%`, keine Texte in Formeln. Eine Formel ist höchstens 500 Zeichen lang.
Gerechnet wird mit Kommazahlen. Maße und Anzahlen werden am Ende abgerundet
(`floor`). Teilen durch 0 ist ein Fehler. Soll gerundet werden, schreibe `round(...)`
oder `ceil(...)` ausdrücklich.

### Teile (`parts`)

Jedes Teil hat:
- `name` und `count` (Anzahl, Formel). Ist die Anzahl 0 oder kleiner, entfällt das Teil.
- `length` (Formel): die Länge in mm.
- `width` (Formel): die Breite in mm. Darf nur bei Kantholz fehlen.
- `material`: entweder der Key eines Material-Parameters (z. B. `"s"`) oder eine feste
  Katalog-ID (z. B. `"multiplex-18"`). Die Stärke ergibt sich dann daraus, `thickness`
  darf entfallen. Bei Kantholz ergeben sich Breite und Stärke aus dem Querschnitt,
  dann dürfen `width` und `thickness` entfallen.
- `thickness` (Formel): nur nötig, wenn kein `material` angegeben ist.
- `when` (Formel, optional): Ist das Ergebnis 0, entfällt das Teil.
- `note` (Text, optional): Hinweis zu diesem Teil.

Teile mit gleichem Namen (z. B. „Tür“ für 1 Tür und für 2 Türen mit unterschiedlichem
`when`) sind erlaubt.

### Verbindungsstellen (`joints`)

Eine Stelle ist eine Kante oder Fuge, an der Teile verbunden werden. Sie hat `name`,
`count` (Anzahl gleicher Stellen, Formel), `length` (Länge der Stelle in mm, Formel),
optional `when` und `join`:

- `"join": "chosen"`: Es gilt die vom Nutzer gewählte Verbindungsart. Dann sind
  `stock` (`platte` oder `kantholz`) und `thickness` (Formel: Stärke des Teils in mm,
  das die Schrauben bzw. Dübel aufnimmt, meist der Material-Key) Pflicht. Größe und
  Art des Verbindungsmittels kommen aus dem Verbindungskatalog (Tabelle nach `stock`
  und Stärke), ebenso die Werkzeuge. Jede Verbindungsart in `joinTypes` muss für den
  `stock` im Katalog vorkommen. Platte: Stärken von 12 bis 30 mm. Kantholz: 20 bis
  120 mm. Außerhalb davon erscheint „passend wählen“ mit einer Warnung, es ist aber
  kein Fehler.
- Festes Verbindungsmittel: `"join": { "consumable": "Schraube 3 × 16", "spacing": 150 }`
  oder `"join": { "consumable": "Schraube 4 × 30", "perJoint": 8 }`. Eines von
  `spacing` und `perJoint` ist Pflicht. Optional `min` (Standard 2).

**Zählregel:** Anzahl je Stelle = max(min, floor(Länge / spacing) + 1). Die Gesamtzahl
ist Anzahl der Stellen mal Anzahl je Stelle. `perJoint` ersetzt die Regel durch eine
feste Zahl je Stelle. Beim Katalog gilt für Platte spacing 150 und min 2, für Kantholz
perJoint 2. Ist `count` 0 oder kleiner, entfällt die Stelle. Um eine Verbindungsstelle abzuschalten, `when` verwenden.

### Verbindungen mit Lage (`parts`, `hinges`, `labels`)

Mit `parts` kennt die App die Lage jeder Verbindung und erstellt daraus den Bohrplan
(Bohrungen mit Abstand von den Kanten). Dafür brauchen die beteiligten Teile `pos`.

- `parts` an einer Verbindungsstelle: genau zwei Teilnamen aus `parts[].name`.
  `count` und `length` entfallen, sie werden ignoriert. Anzahl und Länge ergeben sich
  aus den Berührungsflächen der zusammengebauten Teile (sie berühren sich, wenn sie an
  genau einer Fläche aneinanderliegen). Verbindungen ohne `parts` zählen wie oben
  beschrieben, haben aber keine Lage.
  `{ "name": "Boden an Seitenwand", "parts": ["Seitenwand", "Boden"], "join": "chosen", "stock": "platte", "thickness": "s" }`
- **Verteilregel:** Je Berührungsfläche gilt die Zählregel mit der längeren Seite der
  Fläche als Länge. Lage entlang der Länge: ein Stück in der Mitte, sonst das erste und
  letzte 50 mm vom Ende und die übrigen gleichmäßig dazwischen. Ist die Fläche kürzer
  als 100 mm oder gilt (Länge − 100) < (n − 1) · 25 (n = Anzahl), werden die Stücke
  gleichmäßig im Abstand Länge / (n + 1) verteilt. Quer dazu sitzen sie in der Mitte
  der Breite.
- **Stirnholz-Regel:** Stirnholz-Teil ist das Teil, dessen Länge in die Fläche zeigt
  (Boden zwischen Seitenwänden, Zarge am Bein), das andere ist das Flächen-Teil. Bei
  Fläche auf Fläche (Rückwand, Ablage) ist Flächen-Teil das Teil, dessen Stärke entlang
  der Flächen-Normalen zeigt, nur bei Gleichstand das zuerst genannte. Schrauben:
  Durchgangsbohrung im Flächen-Teil, Bohrer und Senkung aus dem Katalog, bei fester
  Verbindung „… d × L“ Ø d − 1. Dübel d × L: Bohrungen Ø d in beiden Teilen, Tiefe aus
  der Dübellänge L (im Flächen-Teil max(8, min(Stärke − 6, L / 2)), im Stirnholz-Teil
  der Rest + 2 mm). Taschenloch: Markierung auf dem Stirnholz-Teil.
- **Kreuzende Bohrungen:** Würde eine Bohrung (auch der Weg einer Schraube im zweiten
  Teil) eine Bohrung einer früher definierten Verbindung im selben Teil treffen, wird
  die spätere Reihe um Ø + 4 mm verschoben. Geht das nicht, warnt die App „Bohrungen
  kreuzen sich: <Teil>“.
- `hinges` an einem Teil (Tür) setzt Topfbänder:
  `"hinges": { "count": "topf", "side": "if(tueren == 1, anschlag, i)", "mount": "Seitenwand" }`.
  `count` ist die Anzahl Bänder je Tür (Formel), `side` die Anschlagseite (0 links,
  1 rechts, Formel mit `i`) und `mount` der Name des Teils, an dem die Montageplatten
  sitzen. Die Tür bekommt eine Bohrung Ø 35 mm, die Montageplatte eine Markierung.
- `labels` an einem `choice`-Parameter: Liste von Texten, genau so viele wie `options`,
  die die App statt der Zahlen anzeigt:
  `{ "key": "anschlag", "label": "Türanschlag (bei 1 Tür)", "type": "choice", "default": 0, "options": [0, 1], "labels": ["links", "rechts"] }`.

### Verbrauchsmaterial, Werkzeuge, Warnungen, Hinweise

- `consumables[]`: `name`, `count` (Formel), `unit` (Standard `"Stk"`), optional `when`.
  Gleiche Namen werden zusammengezählt.
- `tools[]`: `{ "id": "forstner-35" }` mit ID aus dem Werkzeugkatalog, oder
  `{ "name": "Freier Text" }` für etwas, das nicht im Katalog steht. Optional `when`.
  Die Grundwerkzeuge (Maßband, Winkel, Bleistift, Säge, Schleifer) stehen immer in der
  Liste, nenne sie nicht. Die Werkzeuge der Verbindungsart kommen automatisch dazu.
- `warnings[]`: `{ "when": "...", "text": "..." }`. Erscheint, wenn die Formel nicht 0 ergibt.
- `notes[]`: `{ "text": "...", "when": "..." }` (`when` optional). Reine Information.

### Position für die Explosionszeichnung

Koordinaten in mm: x = Breite (links → rechts), y = Höhe (unten → oben), z = Tiefe
(hinten → vorne). Der Ursprung ist die hintere linke untere Ecke des Korpus.

- `pos` (je Teil): `{ "x": "...", "y": "...", "z": "..." }`, alle drei sind Formeln. Sie
  geben die hintere linke untere Ecke des Teils an. `i` ist die laufende Nummer des
  Exemplars (0, 1, …) und nur in `pos` verfügbar. Zwei Seitenwände:
  `"pos": { "x": "i * (B - s)", "y": 0, "z": 0 }`.
- `orient` (optional, Standard `"xzy"`): drei Buchstaben, auf welcher Achse `length`,
  `width` und `thickness` liegen. Beispiele:
  - liegendes Brett (Boden, Deckel): `"xzy"`
  - stehende Seitenwand: `"yzx"`
  - Rückwand oder Tür: `"yxz"`
- `step` (optional): Nummer des Bauschritts. Kann weggelassen werden.

Jedes Teil bekommt `pos`. Teile dürfen sich im zusammengebauten Zustand nicht überlappen
(Berührung ist erlaubt).

### Beispiel (`example`) und Probe-Rechnung

`example` hat `inputs` (Objekt: Parameter-Key → Wert; Zahlen für `length`, `int` und
`choice`, `true`/`false` für `bool`, Material-ID als Text für `material`), optional
`joinType` (einer aus `joinTypes`) und `expectedParts`: je berechnetem Teil ein Eintrag
mit `name`, `count`, `length`, `width`, `thickness` (alles Ganzzahlen in mm). Parameter,
die in `inputs` fehlen, nehmen den `default`. Die App rechnet mit diesen Eingaben
und vergleicht Teil für Teil mit deinen `expectedParts`, auch die Reihenfolge innerhalb
gleichnamiger Teile. Rechne die Werte selbst sorgfältig von Hand nach und schreibe sie
nicht aus der Formel ab. Teile mit `when` = 0 kommen nicht vor.

Beim Import rechnet die App den Typ außerdem mit den Standardwerten und mit allen
Kombinationen aus `min` und `max` der Längenparameter. Dabei darf kein Teilmaß
(Länge, Breite, Stärke) 0 oder kleiner werden und keine Formel einen Fehler (z. B.
Teilen durch 0) liefern. Ein Teilmaß ≤ 0 bei einer Kombination braucht eine
Warnung in `warnings`, deren `when` genau dann greift, zum Beispiel
`"when": "innenB <= 0"` für ein Teil mit der Länge `innenB`. Prüfe jede Subtraktion in
`length` und `width` gegen die kleinsten Werte, und lege die Wertebereiche der
Parameter so, dass das nicht vorkommt, wo es sich vermeiden lässt. Formelfehler wie
Teilen durch 0 unterdrückt keine Warnung: Vermeide sie über die Wertebereiche der
Parameter oder mit Absicherungen in der Formel, z. B. `if(n > 0, x / n, 0)`.
''';
