# Woodplanner – Design

Stand: 2026-11-29

## Absicht

Eine App für Android und den Browser, die komplett lokal läuft: offline, ohne Server für Daten und ohne Konto.
Der Nutzer wählt einen **Projekttyp** (z. B. Sideboard), gibt **Außenmaße und
wenige Optionen** ein, und die App **berechnet** daraus:

1. die **Stückliste**: jedes Bauteil mit Anzahl und Maßen (Länge × Breite × Stärke),
2. die **Werkzeugliste**, passend zur gewählten Verbindungsart,
3. das **Verbrauchsmaterial** (Schrauben, Dübel, Leim, Topfbänder …) mit Stückzahl.

Die Projekte werden gespeichert und können jederzeit geändert werden. Ändert
sich ein Maß oder die Materialstärke, werden alle Bauteile neu berechnet.

Die ersten echten Projekte des Nutzers sind ein Sideboard, ein Nachtschrank
und eine Werkbank. Das Holz ist noch nicht festgelegt, deshalb sind Material
und Stärke wählbar.

## Ziele (Version 1)

- Drei Projekttypen: **Sideboard**, **Nachtschrank**, **Werkbank**.
- Drei Verbindungsarten pro Projekt wählbar: **Verschrauben**, **Taschenlöcher**,
  **Holzdübel mit Bohrschablone**.
- Material und Stärke pro Projekt wählbar (Plattenmaterial bzw. Kantholz-Querschnitt).
- Korpusmöbel: Fachböden und Türen (0, 1 oder 2).
- Projekte lokal anlegen, umbenennen, bearbeiten, löschen.
- Ergebnis gut lesbar in der Werkstatt: große Schrift, Maße in mm.
- **Erweiterbar ohne Programmieren:** Neue Projekttypen werden als
  Textdefinition (JSON) beschrieben und in die App eingefügt. Die drei
  eingebauten Typen sind im selben Format geschrieben.
- **KI-Hilfe ohne KI-Anbindung:** Die App erzeugt einen fertigen Prompt. Der
  Nutzer fügt ihn bei einer beliebigen KI (ChatGPT, Claude …) ein, beschreibt
  sein Werkstück und kopiert die Antwort zurück in die App. Die App prüft die
  Definition, bevor sie gespeichert wird.
- Projekttypen als Datei exportieren und importieren (teilen, sichern).

## Nicht-Ziele (Version 1)

- **Schubladen**: kommen in Version 2.
- Zeichnungen, 3D-Ansicht, Explosionszeichnung.
- Zuschnittoptimierung (wie man die Teile aus einer Platte schneidet).
- Preise, Einkaufsliste mit Shop-Anbindung.
- Cloud-Sync, Konten, iOS (technisch später mit Flutter möglich, aber nicht Teil von Version 1).
- Projekte, bei denen der Nutzer Teile einzeln von Hand eingibt (Variante A).
- **Jede direkte KI-Anbindung**: keine API, kein Netzwerkzugriff, keine API-Schlüssel.
- Ausführbarer Code in Definitionen (Skripte). Formeln sind reine Rechenausdrücke.
- Ein Editor für Definitionen in der App. Bearbeitet wird der Text, zum Beispiel
  über die KI.
- Mehrsprachigkeit: nur Deutsch.

## Anti-Ziele (wäre ein Fehlschlag, auch wenn es technisch läuft)

- **Falsche Maße.** Wenn die zugeschnittenen Teile nicht zusammenpassen, ist die
  App wertlos. Jede Formel ist durch Unit-Tests mit nachgerechneten Beispielen
  abgesichert.
- Die App braucht Internet oder verlangt ein Konto.
- Die Eingabe ist so umständlich, dass Zettel und Taschenrechner schneller sind.
- Eine fehlerhafte KI-Definition wird ohne Warnung gespeichert und liefert
  unbemerkt falsche Maße.

## Vorgaben

- Läuft auf **Android** (APK) und im **Browser** (Flutter Web, als GitHub Pages veröffentlicht).
- Offline: Android ohne Netzwerk-Berechtigung im Release-Manifest. Im Browser wird die App einmal geladen und läuft danach über den Service Worker auch offline. Alle Daten bleiben im Browser (IndexedDB) bzw. auf dem Gerät.
- Alle Maße intern in **ganzen Millimetern** (Int). Gerundet wird nur bei
  Divisionen, und zwar abrunden (lieber 1 mm Luft als 1 mm zu viel).

## Ansätze

| Ansatz | Bewertung |
|---|---|
| A: Native Kotlin + Jetpack Compose + Room | Ursprünglich gewählt und bis zum Rechenkern umgesetzt. Läuft nur auf Android. |
| **B: Flutter (Dart)** | **Gewählt (Änderung am 2026-11-29).** Der Nutzer will die App auch im Browser nutzen. Eine Codebasis für Android und Web. Der Kotlin-Kern wird nach Dart portiert, mit denselben Tests und JSON-Definitionen. |
| C: Offline-Web-App (PWA) | Fühlt sich nicht wie eine App an, lokale Speicherung weniger zuverlässig. |

Für die Erweiterbarkeit:

| Ansatz | Bewertung |
|---|---|
| **A: Alle Projekttypen als Definition (JSON) mit eigenem, sicherem Formelrechner** | **Gewählt.** Nur ein Rechenweg. Die eingebauten Typen beweisen, dass das Format ausreicht. |
| B: Eingebaute Typen fest im Code, nur neue als JSON | Zwei Systeme, das Format hinkt hinterher. |
| C: Definitionen als Skript (JS/Lua) | Fremden Code ausführen ist riskant, schwer prüfbar und für Maßberechnungen unnötig. |

Grundsatzentscheidung des Nutzers: **Variante B.** Projekte entstehen aus
Projekttyp und Parametern und werden berechnet, nicht von Hand Teil für Teil
eingegeben.

## Architektur

Ein Flutter-Projekt im Repository-Wurzelverzeichnis plus ein reines Dart-Paket:

- **`packages/woodplanner_core`**: reines Dart, ohne Flutter-Abhängigkeit,
  vollständig mit `package:test` getestet. Es ist eine 1:1-Portierung des fertigen
  Kotlin-Kerns. Die JSON-Definitionen und `format.md` werden unverändert übernommen,
  die Tests mit denselben Erwartungswerten portiert. Enthält:
  - **Formelrechner**: Parser und Auswerter für die Formelsprache (siehe unten).
  - **Definitions-Lader**: JSON → geprüftes Modell, mit verständlichen
    Fehlermeldungen samt Pfad (z. B. `parts[2].length: unbekannte Variable "Hoehe"`).
  - **Validator**: Prüfungen beim Import (siehe unten).
  - **Rechenmaschine**: `calculate(definition, parameterwerte) ->
    Result(parts, tools, consumables, warnings, notes)`.
  - **Kataloge**: Materialien, Werkzeuge, Verbindungsarten mit Größentabellen.
  - **Eingebaute Definitionen** als JSON (`lib/src/builtin/*.json` als Dart-Strings
    oder Assets, damit sie auch im Browser ohne Dateisystem verfügbar sind).
  - **Prompt-Generator**.
- **App (`lib/`)**: Flutter, Material 3, Plattformen Android und Web.
  Speicherung mit **sembast** (Android: Datei im App-Verzeichnis; Web: IndexedDB über
  `sembast_web`), Zwischenablage über `Clipboard`, Datei-Import über `file_picker`,
  Export über das Teilen-Menü (Android) bzw. Datei-Download (Web).

Gespeichert wird in sembast (zwei Stores):

- **Projekt**: Name, Typ-ID, Parameterwerte als JSON, Erstell- und Änderungsdatum.
  Stückliste, Werkzeug und Material werden bei jeder Anzeige neu berechnet.
- **Eigener Projekttyp**: ID, JSON-Text, Importdatum. Eingebaute Typen liegen
  nicht in der Datenbank.

Eine neue Version eines eigenen Typs (gleiche ID, höhere `version`) ersetzt die
alte. Bestehende Projekte werden dann mit der neuen Definition gerechnet.
Parameter, die es nicht mehr gibt, fallen weg, neue bekommen ihren Standardwert.
Ein eigener Typ, zu dem noch Projekte existieren, kann erst gelöscht werden, wenn
der Nutzer bestätigt, dass diese Projekte mitgelöscht werden. Eine ID, die schon
ein eingebauter Typ trägt, wird beim Import abgelehnt.

## Projekttyp-Format

Ein Projekttyp ist ein JSON-Dokument:

```json
{
  "format": 1,
  "id": "nachtschrank",
  "name": "Nachtschrank",
  "version": 1,
  "description": "Korpus mit Fachböden und Tür",
  "parameters": [
    { "key": "B", "label": "Breite", "type": "length", "default": 450, "min": 200, "max": 1200 },
    { "key": "n", "label": "Fachböden", "type": "int", "default": 1, "min": 0, "max": 6 },
    { "key": "tueren", "label": "Türen", "type": "choice", "default": 1, "options": [0, 1, 2] },
    { "key": "s", "label": "Material", "type": "material", "kind": "platte", "default": "multiplex-18" }
  ],
  "joinTypes": ["schrauben", "taschenloch", "duebel"],
  "derived": { "innenB": "B - 2*s" },
  "parts": [
    { "name": "Seitenwand", "count": "2", "length": "H - sockel", "width": "T", "thickness": "s" },
    { "name": "Tür", "when": "tueren == 1", "count": "1", "length": "H - sockel - 4", "width": "B - 4", "thickness": "s" }
  ],
  "joints": [
    { "name": "Boden/Deckel an Seitenwand", "count": "4", "length": "T", "join": "chosen", "stock": "platte", "thickness": "s" }
  ],
  "consumables": [
    { "name": "Topfband mit Montageplatte", "count": "tueren * if(H - sockel - 4 <= 900, 2, 3)", "unit": "Stk" }
  ],
  "tools": [
    { "id": "forstner-35", "when": "tueren > 0" }
  ],
  "warnings": [
    { "when": "innenB <= 0", "text": "Breite zu klein für die Materialstärke" }
  ],
  "example": {
    "inputs": { "B": 450, "n": 1, "tueren": 1, "s": "multiplex-18" },
    "expectedParts": [ { "name": "Seitenwand", "count": 2, "length": 550, "width": 400, "thickness": 18 } ]
  }
}
```

Das Beispiel ist gekürzt. Die vollständigen Regeln sind die aus dem Abschnitt
„Rechenregeln“.

**Parametertypen:**
- `length`: Ganzzahl in mm, mit min und max.
- `int`: Ganzzahl, mit min und max.
- `bool`: in Formeln 1 oder 0.
- `choice`: Liste von Zahlen.
- `material`: ID aus dem Materialkatalog, `kind` ist `platte`, `rueckwand` oder
  `kantholz`. In Formeln steht der Schlüssel für die Stärke in mm, bei Kantholz
  für die Kantenlänge des quadratischen Querschnitts.

**Felder:**
- `derived`: benannte Zwischenwerte, die sich gegenseitig verwenden dürfen (ohne Zyklen).
- `when`: optional bei Teilen, Verbindungsstellen, Verbrauchsmaterial, Werkzeugen
  und Warnungen. Ist das Ergebnis 0, entfällt der Eintrag.
- `joints[].join`:
  - `"chosen"`: Es gilt die vom Nutzer gewählte Verbindungsart. Größe und Anzahl
    der Verbindungsmittel kommen aus dem Verbindungskatalog (Tabelle nach `stock`
    und `thickness`) und der Regel max(2, Länge / 150 + 1).
  - Alternativ ein festes Verbindungsmittel:
    `{ "consumable": "Schraube 3 × 16", "spacing": 150 }` oder
    `{ "consumable": "...", "perJoint": 2 }`.
- `joinTypes`: welche Verbindungsarten der Typ anbietet (Auswahl beim Projekt).
  Die Werkzeuge der gewählten Verbindungsart kommen automatisch dazu.
- `tools[]`:
  - `id` aus dem Werkzeugkatalog,
  - oder `name` als freier Text. Freie Werkzeuge werden in der Ergebnisliste als
    „nicht im Katalog“ markiert.

**Formelsprache** (Ausdrücke als Strings):
- Zahlen, Parameter- und `derived`-Schlüssel
- `+ - * /` und Klammern
- `== != < <= > >=`, `and`, `or`, `not`
- `min(a,b)`, `max(a,b)`, `floor(x)`, `ceil(x)`, `round(x)`, `if(Bedingung, a, b)`

Es gibt keine Schleifen, keine Zuweisungen und keine Zugriffe nach außen.
Gerechnet wird mit Gleitkommazahlen. Maße und Anzahlen werden am Ende abgerundet
(Anzahlen von Verbindungsmitteln aufgerundet, wo die Regel es sagt). Teilen durch
0 ist ein Fehler.

### Präzisierungen zum Format

- **Gewählte Verbindungsart in Formeln:** Es gibt die Variablen `join_schrauben`,
  `join_taschenloch` und `join_duebel`. Die gewählte ist 1, die anderen 0. So geht
  z. B. die Warnung `{"when": "join_duebel and s < 12", ...}`.
- **Material pro Teil:** `parts[].material` ist entweder der Schlüssel eines
  Material-Parameters (z. B. `"s"`) oder eine feste Katalog-ID (z. B.
  `"multiplex-18"` für die Ablage der Werkbank). Die Stärke ergibt sich daraus,
  `thickness` entfällt dann. Bei Kantholz ergeben sich Breite und Stärke aus dem
  Querschnitt. Die Stückliste zeigt eine Spalte **Material**. Eine frei eingegebene
  Stärke erscheint als „Platte 17 mm (eigene Stärke)“.
- **Hinweise:** Neues Feld `notes: [{ "text": "...", "when": "..." }]` auf oberster
  Ebene und `parts[].note` für einzelne Teile. Hinweise sind reine Information und
  müssen nicht bestätigt werden. Beispiele: „Gesamttiefe = T + Rückwand“, „Ablage an
  den Beinen ausklinken“. Der Hinweis „Zuschnitt im Baumarkt möglich“ zur Säge kommt
  aus dem Werkzeugkatalog.
- **Eine Zählregel für alle Verbindungsstellen:**
  **Anzahl je Stelle = max(min, floor(Länge / spacing) + 1)**.
  - Bei festen Verbindungen stehen `spacing` und `min` in der Definition, `min` ist
    standardmäßig 2. `perJoint` ersetzt die Regel durch eine feste Zahl.
  - Rückwand: eine Stelle mit Länge 2·(H − Sockel) + 2·B, spacing 150.
  - Ablage der Werkbank: 4 Stellen (je Zarge), spacing 300.
- **Verbindungskatalog nach Verbindungsart und `stock`:** Jeder Eintrag enthält
  die Größentabelle nach Stärke, die Zählregel (Platte: spacing 150, min 2;
  Kantholz: perJoint 2) und die Werkzeuge. Beim Kantholz wird also mit 4 mm
  vorgebohrt, ohne Senker. Liegt die Stärke außerhalb der Tabelle, erscheint das
  Verbindungsmittel als „Schraube passend zu 35 mm wählen“ und dazu eine Warnung.
  Die Rechnung bricht nicht ab. Die Probe-Rechnung beim Import zeigt dieselbe Warnung.

## Import und KI-Prompt

**Ablauf in der App:** „Neuer Projekttyp“ → **Prompt kopieren** → (der Nutzer
geht zur KI seiner Wahl) → Antwort kopieren → **Einfügen** → Prüfung → Vorschau → Speichern.

**Der Prompt** (in der App erzeugt, auf Deutsch) enthält:
1. die Aufgabe: Aus der Beschreibung des Nutzers einen Projekttyp in diesem
   Format erstellen,
2. die vollständige Formatbeschreibung und die Formelsprache,
3. alle gültigen IDs aus den Katalogen (Materialien, Werkzeuge, Verbindungsarten),
4. die eingebaute Nachtschrank-Definition als vollständiges Beispiel,
5. die Regeln: Maße in mm, nur Außenmaße als Parameter, Materialstärke beachten,
   **`example` mit von Hand nachgerechneten Werten ist Pflicht**, Antwort nur als
   ein JSON-Codeblock,
6. einen Platzhalter am Ende: „Mein Werkstück: …“.

**Einfügen:** Die App nimmt den Text aus der Zwischenablage oder einem
Textfeld, entfernt Markdown-Codezäune und Text um das JSON herum und lädt es.

**Prüfungen (Validator)**, in dieser Reihenfolge:
1. JSON gültig, Pflichtfelder vorhanden, `format` unterstützt.
2. Alle Formeln lassen sich parsen und verwenden nur bekannte Schlüssel. `derived`
   hat keine Zyklen. Katalog-IDs existieren.
3. Probe-Rechnung mit den Standardwerten und mit allen Kombinationen aus min und
   max der Längenparameter: Kein Teilmaß darf ≤ 0 sein (außer eine Warnung greift),
   keine Division durch 0.
4. **Beispiel-Abgleich:** Mit `example.inputs` rechnen und mit `expectedParts`
   vergleichen. Abweichungen werden Teil für Teil angezeigt.

Fehler aus Schritt 1 bis 3 verhindern das Speichern. Die Meldungen sind so
formuliert, dass der Nutzer sie der KI zurückgeben kann. Dafür gibt es einen
Knopf „Fehler für KI kopieren“. Eine Abweichung in Schritt 4 erlaubt das Speichern
nur nach ausdrücklicher Bestätigung. Ein fehlendes `example` ist eine Warnung, die
ebenfalls bestätigt werden muss.

**Vorschau:** Vor dem Speichern sieht der Nutzer die berechnete Stückliste mit
den Standardwerten. Eigene Typen tragen in der App das Kennzeichen „Eigener Typ“.

**Export/Import als Datei:** Jeder Typ (auch ein eingebauter, als Vorlage) kann
als `<id>.woodtype.json` geteilt oder gespeichert werden. Beim Datei-Import laufen
dieselben Prüfungen.

## Bildschirme

1. **Projektliste**: gespeicherte Projekte und „+ Neues Projekt“.
2. **Typ wählen**: Sideboard, Nachtschrank, Werkbank.
3. **Parameter**: Eingabefelder mit Standardwerten, Auswahl von Material und
   Verbindungsart. Die Ergebnis-Zusammenfassung aktualisiert sich live.
4. **Ergebnis** mit drei Tabs: **Bauteile**, **Werkzeug**, **Material**.
5. **Projekttypen verwalten**: Liste aller Typen (eingebaut und eigene).
   Aktionen: neuer Typ per KI-Prompt, Einfügen, Datei-Import, Export, eigenen Typ löschen.
6. **Import-Prüfung**: Fehler und Warnungen, Beispiel-Abgleich, Vorschau,
   Speichern.

```
┌ Sideboard Wohnzimmer ─────────┐
│ [Bauteile] Werkzeug  Material │
│ Seitenwand    2×  800×400×18  │
│ Boden/Deckel  2×  1564×400×18 │
│ Fachboden     1×  1564×380×18 │
│ Tür           2×  ...         │
│ Rückwand      1×  ...×3       │
└───────────────────────────────┘
```

## Rechenregeln

Diese Regeln werden als eingebaute Definitionen im Projekttyp-Format
geschrieben. Die Maschine selbst kennt keine Möbel. Jede eingebaute Definition
bekommt Unit-Tests mit von Hand nachgerechneten Beispielen.

Bezeichnungen: B = Breite, H = Höhe, T = Tiefe (Außenmaße), s = Plattenstärke.

### Korpus (Sideboard und Nachtschrank)

Gemeinsame Rechenlogik, unterschiedliche Standardwerte:

| Parameter | Sideboard | Nachtschrank |
|---|---|---|
| Breite | 1600 | 450 |
| Höhe | 800 | 550 |
| Tiefe | 400 | 400 |
| Fachböden | 1 | 1 |
| Türen | 2 | 1 |
| Sockelhöhe | 0 | 0 |

Weitere Parameter: Material/Stärke s (Standard Multiplex 18 mm),
Rückwandstärke (Standard HDF 3 mm), Verbindungsart.

Aufbau: Seitenwände laufen durch, Boden und Deckel liegen **zwischen** den
Seitenwänden, die Rückwand ist hinten **aufgesetzt** (geschraubt oder genagelt,
keine Nut, damit keine Oberfräse nötig ist).

| Bauteil | Anzahl | Länge | Breite | Stärke |
|---|---|---|---|---|
| Seitenwand | 2 | H − Sockel | T | s |
| Boden, Deckel | 2 | B − 2s | T | s |
| Fachboden | n | B − 2s − 2 (Luft) | T − 20 | s |
| Rückwand | 1 | H − Sockel | B | Rückwandstärke |
| Sockelblende (wenn Sockel > 0) | 2 vorn/hinten + 2 seitlich | B bzw. T − 2s | Sockel | s |

Hinweis: Seitenwand und Boden/Deckel werden **ohne** Abzug der Rückwand
berechnet, weil die Rückwand aufliegt. Das Gesamtmaß wird damit T + Rückwandstärke.
Die App zeigt das als Hinweis an.

**Türen** (aufschlagend, mit Topfbändern), Fuge 2 mm umlaufend, 3 mm Mittelfuge:

- 1 Tür: (H − Sockel − 4) × (B − 4)
- 2 Türen: (H − Sockel − 4) × ((B − 4 − 3) / 2)
- Topfbänder pro Tür: Türhöhe ≤ 900 → 2, ≤ 1600 → 3, darüber 4.
- Werkzeug: Forstnerbohrer 35 mm. Material: Topfbänder mit Montageplatten, Griffe.

Fachböden liegen auf **Bodenträgern** (4 pro Boden). Werkzeug: Bohrer 5 mm,
Lochreihenschablone oder Abstandsklotz.

### Werkbank

Parameter: Länge L (1800), Breite B (700), Höhe H (900), Kantholz q × q
(70 × 70), Plattenstärke p (Standard 27 mm Mehrschicht/Leimholz),
Überstand ü der Platte rundum (50), Ablage unten ja/nein (ja), Höhe der unteren
Zarge über dem Boden (150), Verbindungsart.

| Bauteil | Anzahl | Länge | Querschnitt/Breite |
|---|---|---|---|
| Bein | 4 | H − p | q × q |
| Längszarge oben | 2 | L − 2ü − 2q | q × q |
| Querzarge oben | 2 | B − 2ü − 2q | q × q |
| Längszarge unten (bei Ablage) | 2 | L − 2ü − 2q | q × q |
| Querzarge unten (bei Ablage) | 2 | B − 2ü − 2q | q × q |
| Arbeitsplatte | 1 | L | B × p |
| Ablageplatte (bei Ablage) | 1 | L − 2ü | B − 2ü (wird an den Beinen ausgeklinkt, Hinweis) × 18 |

Die Zargen sitzen **zwischen** den Beinen (stumpf gestoßen). Die Platte wird von
unten durch die oberen Zargen verschraubt, egal welche Verbindungsart gewählt ist.

### Verbindungsarten

Eine **Verbindungsstelle** ist eine Stoßkante zwischen zwei Teilen (z. B. Boden
an Seitenwand). Jeder Projekttyp liefert seine Liste von Verbindungsstellen mit
Länge und einer Kennzeichnung, ob dort die **gewählte** Verbindungsart gilt oder
eine **feste** (z. B. Rückwand). Jeder Projekttyp gibt außerdem an, welche
Verbindungsarten er anbietet.

**Anzahl pro Stelle = max(2, Länge / 150 + 1)** (ganzzahlig), Abstand ca. 150 mm.

Die Größe der Verbindungsmittel kommt aus dem **Verbindungskatalog** im `core`
abhängig von Verbindungsart und Stärke s, nicht aus einer freien Formel. Damit
erscheinen nur Größen, die man auch kaufen kann.

**Plattenmaterial (Korpus):**

| s (mm) | Schrauben (Spanplattenschraube) | Taschenlochschraube | Holzdübel |
|---|---|---|---|
| 12–15 | 3,5 × 30 | 25 mm | 6 × 30 |
| 16–19 | 4 × 40 | 32 mm | 8 × 40 |
| 20–24 | 4 × 50 | 32 mm | 8 × 40 |
| 25–30 | 5 × 60 | 38 mm | 10 × 50 |

| Verbindungsart | Verbrauchsmaterial | Werkzeug zusätzlich |
|---|---|---|
| Verschrauben | Schrauben laut Tabelle | Akkuschrauber, Holzbohrer 3 mm (vorbohren), Senker |
| Taschenlöcher | Taschenlochschrauben laut Tabelle, Holzleim | Taschenlochbohrlehre mit Stufenbohrer, Akkuschrauber, Zwingen |
| Holzdübel mit Bohrschablone | Dübel laut Tabelle, Holzleim | Dübellehre/Bohrschablone, Holzbohrer (Dübel-Ø) mit Tiefenstopp, Bohrmaschine/Akkuschrauber, Zwingen, Gummihammer |

Leim wird als Position „Holzleim (1 Flasche)“ geführt, ohne Mengenberechnung.

**Feste Verbindungen beim Korpus** (unabhängig von der Wahl):

- **Rückwand:** Schrauben 3 × 16 rundum, Abstand 150 mm (Umfang / 150, aufgerundet).
- **Sockel** (wenn Sockelhöhe > 0): Die vier Sockelblenden bilden einen Rahmen.
  Die Ecken werden mit der gewählten Verbindungsart verbunden (4 Stellen, Länge =
  Sockelhöhe). Der Rahmen wird von innen mit 8 Schrauben 4 × 30 unter den Boden
  geschraubt.
- **Fachböden:** Bodenträger, keine Verbindungsmittel.
- **Türen:** Topfbänder (siehe oben), je Topfband 4 Schrauben 3,5 × 16, plus 1 Griff je Tür.

**Werkbank (Kantholz, `stock: kantholz`):** Taschenlöcher werden **nicht** angeboten (`joinTypes` ohne `taschenloch`), weil normale
Lehren nicht für 70er-Kantholz gemacht sind. Angeboten werden:

| Verbindungsart | je Zargenende (Stelle an einem Bein) | Werkzeug zusätzlich |
|---|---|---|
| Verschrauben | 2 Konstruktionsschrauben 6 × L, durch das Bein ins Hirnholz der Zarge. L = nächste Standardlänge ≤ q + 60 aus {80, 100, 120, 140, 160} | Akkuschrauber mit Bit, Holzbohrer 4 mm (vorbohren) |
| Holzdübel mit Bohrschablone | 2 Dübel, q < 60: 8 × 40, q ≥ 60: 10 × 60, plus Holzleim | Dübellehre, Holzbohrer 8/10 mm mit Tiefenstopp, Zwingen, Gummihammer |

Feste Verbindungen bei der Werkbank:

- **Arbeitsplatte:** 8 Stahlwinkel mit Langloch (2 je obere Zarge) und
  32 Schrauben 4 × 20. Die Langlöcher lassen dem Holz Platz zum Arbeiten.
- **Ablageplatte:** Sie liegt auf den unteren Zargen und wird von oben verschraubt,
  4 × 40, Abstand 300 mm entlang jeder Zarge.

### Grundwerkzeug (immer)

Maßband/Zollstock, Anschlagwinkel, Bleistift, Säge (Handkreissäge mit
Führungsschiene **oder** Zuschnitt im Baumarkt, als Hinweis), Schleifpapier/
Schleifer. Je nach Projekt kommt mehr hinzu (Forstnerbohrer, Bohrer 5 mm …).

Jedes Werkzeug erscheint nur einmal in der Liste, auch wenn es mehrfach gebraucht wird.

### Plausibilitätsprüfung

Die App warnt (blockiert aber nicht), wenn die Werte nicht zusammenpassen, z. B.
ein Maß ≤ 0 nach Abzug, die Tiefe kleiner als 100 mm, die Platte dünner als 12 mm
bei Dübeln oder mehr Fachböden, als in die Höhe passen.

## Materialauswahl (Vorgabewerte)

- Platten: Multiplex 12/15/18/21 mm, Leimholz 18/19/27 mm, MDF 16/19 mm,
  Spanplatte 16/19 mm, Rückwand HDF 3 mm / Sperrholz 4 mm.
- Kantholz: 45×45, 60×60, 70×70, 80×80.
- Zusätzlich frei eingebbare Stärke.

## Bewusst dem Umsetzenden überlassen

- Exakte Bibliotheksversionen, Navigation, State-Management (einfach halten).
- Visuelles Design im Rahmen von Material 3, App-Icon.
- Wie die Parameter im JSON abgelegt werden.
- CI (z. B. GitHub Actions: Build und Unit-Tests).
- Min-SDK: Vorschlag API 26.

## Ausblick Version 2

Schubladen (Korpus mit Auszügen, Luft je nach Auszugsart), Teilen bzw. Export
der Stückliste als Text/PDF, Zuschnittoptimierung, weitere Projekttypen.
