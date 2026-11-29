# Woodplanner – Design

Stand: 2026-11-29

## Absicht

Eine Android-App, die komplett lokal (offline, ohne Server, ohne Konto) läuft.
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

## Nicht-Ziele (Version 1)

- **Schubladen**: kommen in Version 2.
- Zeichnungen, 3D-Ansicht, Explosionszeichnung.
- Zuschnittoptimierung (wie man die Teile aus einer Platte schneidet).
- Preise, Einkaufsliste mit Shop-Anbindung.
- Cloud-Sync, Konten, iOS.
- Frei definierbare Projekttypen durch den Nutzer (Variante A).
- Mehrsprachigkeit: nur Deutsch.

## Anti-Ziele (wäre ein Fehlschlag, auch wenn es technisch läuft)

- **Falsche Maße.** Wenn die zugeschnittenen Teile nicht zusammenpassen, ist die
  App wertlos. Jede Formel ist durch Unit-Tests mit nachgerechneten Beispielen
  abgesichert.
- Die App braucht Internet oder verlangt ein Konto.
- Die Eingabe ist so umständlich, dass Zettel und Taschenrechner schneller sind.

## Vorgaben

- Android, läuft offline. Keine Netzwerk-Berechtigung.
- Alle Maße intern in **ganzen Millimetern** (Int). Gerundet wird nur bei
  Divisionen, und zwar abrunden (lieber 1 mm Luft als 1 mm zu viel).

## Ansätze

| Ansatz | Bewertung |
|---|---|
| **A: Native Kotlin + Jetpack Compose + Room** | **Gewählt.** Der Standard für Android, läuft offline, gut testbar. |
| B: Flutter | Plattformübergreifend, hier aber nur Zusatzaufwand ohne Gewinn. |
| C: Offline-Web-App (PWA) | Fühlt sich nicht wie eine App an, lokale Speicherung weniger zuverlässig. |

Grundsatzentscheidung des Nutzers: **Variante B.** Projekte entstehen aus
Projekttyp und Parametern und werden berechnet, nicht von Hand Teil für Teil
eingegeben.

## Architektur

Zwei Gradle-Module:

- **`core`**: reines Kotlin/JVM, ohne Android-Abhängigkeit. Enthält das Modell
  (Projekttyp, Parameter, Bauteil, Werkzeug, Verbrauchsmaterial) und die
  Rechenregeln. Vollständig mit JUnit getestet. Hier entsteht der eigentliche Wert.
- **`app`**: Android, Jetpack Compose (Material 3), Room, ViewModels.

Der Kern ist eine reine Funktion:

```
calculate(projectType, parameters) -> Result(parts, tools, consumables, warnings)
```

**Gespeichert werden nur der Projekttyp und die Parameter** (Name, Typ,
Parameter als JSON, Erstell- und Änderungsdatum). Stückliste und Werkzeug werden
bei jeder Anzeige neu berechnet. Wird eine Formel verbessert, profitieren so
auch bestehende Projekte davon.

Jeder Projekttyp ist eine eigene Klasse mit gemeinsamer Schnittstelle:
Parameterbeschreibung (Name, Einheit, Standardwert, Min/Max) plus
Berechnung. Die Eingabemaske wird aus der Parameterbeschreibung erzeugt, sodass
ein neuer Projekttyp keine neue Oberfläche braucht.

## Bildschirme

1. **Projektliste**: gespeicherte Projekte und „+ Neues Projekt“.
2. **Typ wählen**: Sideboard, Nachtschrank, Werkbank.
3. **Parameter**: Eingabefelder mit Standardwerten, Auswahl von Material und
   Verbindungsart. Die Ergebnis-Zusammenfassung aktualisiert sich live.
4. **Ergebnis** mit drei Tabs: **Bauteile**, **Werkzeug**, **Material**.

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

Die Größe der Verbindungsmittel kommt aus einer **Nachschlagetabelle** im `core`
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

**Werkbank (Kantholz):** Taschenlöcher werden **nicht** angeboten, weil normale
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

- Exakte Bibliotheksversionen, Navigation (Compose Navigation), DI (manuell oder Hilt).
- Visuelles Design im Rahmen von Material 3, App-Icon.
- Wie die Parameter im JSON abgelegt werden und wie Room-Migrationen aussehen.
- CI (z. B. GitHub Actions: Build und Unit-Tests).
- Min-SDK: Vorschlag API 26.

## Ausblick Version 2

Schubladen (Korpus mit Auszügen, Luft je nach Auszugsart), Teilen bzw. Export
der Stückliste als Text/PDF, Zuschnittoptimierung, weitere Projekttypen.
