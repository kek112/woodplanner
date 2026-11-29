# Explosionszeichnung Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ein Tab „Zeichnung“ zeigt jedes Projekt als nummerierte isometrische Explosionszeichnung, berechnet aus neuen Positionsangaben in den Projekttyp-Definitionen.

**Architecture:** Das Format bekommt pro Teil die optionalen Felder `pos`/`orient`/`step`. Die Rechenmaschine wertet die Positionen im selben Durchlauf aus wie die Stückliste und liefert Quader (`Assembly.layout`). Der Validator warnt bei Überlappung und fehlender Position. Die App zeichnet die Quader per `CustomPainter` und berechnet die Explosion selbst.

**Tech Stack:** Dart-Kern `packages/woodplanner_core`, Flutter 3.50.0 (Imports über `package:material_ui/material_ui.dart` wie im bestehenden Code), keine neuen Abhängigkeiten.

**Spec:** `docs/superpowers/specs/2026-11-29-explosionszeichnung-design.md` (ergänzt `docs/superpowers/specs/2026-11-29-woodplanner-design.md`)

## Global Constraints

- Koordinaten in mm: x = Breite (links → rechts), y = Höhe (unten → oben), z = Tiefe (hinten → vorne). Der Ursprung ist die hintere linke untere Ecke des Korpus.
- `pos` = kleinste Ecke des Quaders, Formeln für x, y, z (alle drei Pflicht, wenn `pos` angegeben ist). `i` = laufende Exemplarnummer 0…Anzahl−1, nur in `pos` erlaubt.
- `orient` = Permutation von `x`, `y`, `z` für Länge, Breite, Stärke. Standard `xzy`.
- `step`: optionale ganze Zahl ≥ 1, wird nur validiert und gespeichert.
- `format` bleibt 1, alte Definitionen bleiben gültig.
- Maße der Quader = exakt die Werte der Stücklisten-Zeile (gleiche Auswertung, gleiche Rundung `floor(x + 1e-9)`).
- `partNumber` = Index der Zeile in `CalcResult.parts` + 1.
- Explosion in der App: Versatz = (Quadermitte − Mitte der Gesamt-Hülle) × Abstand. Abstand 0…1, Standard 0,4.
- Texte (exakt):
  - „Zeichnung“, „Abstand“
  - „Nicht in der Zeichnung: …“
  - „Teile überlappen: <A> (<n>) und <B> (<m>)“
  - „Ohne Position (nicht in der Zeichnung): <Name>, …“
  - „Formel in parts[k].pos.x: …“
- Befehle: `export PATH=/opt/flutter/bin:$PATH ANDROID_HOME=/opt/android-sdk`; Kern `cd packages/woodplanner_core && dart test`; App `flutter test`, `flutter analyze`.
- Die byte-genau gesperrten Raw-Strings (`*_json.dart`, `format_md.dart`) werden in diesem Plan bewusst geändert. Die Tests, die `sourceJson == <id>Json` prüfen, bleiben bestehen.

## Review Focus

1. **Teil mit `when`, das entfällt (z. B. 0 Fachböden, 2 statt 1 Tür)** → keine Nummernlücke, keine Quader für das entfallene Teil, die Nummern passen weiter zur Stückliste (Test in E1).
2. **Formelfehler oder Division durch 0 in `pos`** → kein Absturz, das Teil steht unter „Nicht in der Zeichnung“, Warnung (Test in E1).
3. **Sehr flache oder sehr große Möbel** (z. B. Sideboard 3000 × 200) → die Zeichnung passt in die Fläche, nichts läuft außerhalb (Test in E4: Skalierung der Hülle auf die Größe).
4. **KI-Definition ohne `pos`** → Speichern geht, Warnung „Ohne Position …“, der Tab zeigt den Hinweis statt einer leeren Fläche (Tests in E2 und E4).
5. **Stückliste und Zeichnung widersprechen sich nach einer Maßänderung** → die Zeichnung wird bei jeder Eingabe neu berechnet (Test in E4: nach `onText('B','1200')` hat der Quader von Teil 2 die Breite 1164).

---

## File Structure

```
packages/woodplanner_core/lib/src/def/project_type_def.dart   PartDef + PosDef, orient, step
packages/woodplanner_core/lib/src/def/definition_parser.dart  Felder parsen
packages/woodplanner_core/lib/src/def/static_checks.dart      pos/orient/step prüfen, i nur in pos
packages/woodplanner_core/lib/src/calc/assembly.dart          PartBox, AssemblyResult, Assembly.layout (neu)
packages/woodplanner_core/lib/src/calc/calculator.dart        gemeinsamer Durchlauf liefert Quader mit
packages/woodplanner_core/lib/src/validate/validator.dart     Überlappung, ohne Position
packages/woodplanner_core/lib/src/builtin/*_json.dart         pos/orient für alle Teile
packages/woodplanner_core/lib/src/prompt/format_md.dart       Format-Doku erweitert
lib/ui/projects/drawing/{iso_projection.dart, drawing_painter.dart, drawing_view.dart}
lib/ui/projects/result_screen.dart                            Tab „Zeichnung“, Nummern, Auswahl
```

---

### Task E1: Format, Prüfung und Layout im Kern

**Files:**
- Modify: `project_type_def.dart`, `definition_parser.dart`, `static_checks.dart`, `calculator.dart`, `lib/woodplanner_core.dart` (Export)
- Create: `packages/woodplanner_core/lib/src/calc/assembly.dart`
- Test: `test/def/position_parse_test.dart`, `test/calc/assembly_test.dart`

**Interfaces:**
- Produces:
  - `final class PosDef { final Cond x, y, z; }`
  - Neue Felder an `PartDef`: `final PosDef? pos; final String orient /* Standard 'xzy' */; final int? step;`. Neue Konstruktor-Parameter als **benannte optionale** Parameter, damit bestehende Aufrufe unverändert bleiben.
  - `final class PartBox { final int partNumber; final String name; final int instance; final int x, y, z, dx, dy, dz; }` mit `==`/`hashCode`/`toString`
  - `final class AssemblyResult { final List<PartBox> boxes; final List<String> unplaced /* Teilnamen in Stücklisten-Reihenfolge */; final List<String> warnings; }`
  - `abstract final class Assembly { static AssemblyResult layout(ProjectTypeDef def, ProjectInput input); }`

Regeln:
- **Parser:**
  - `pos` ist ein Objekt mit `x`, `y`, `z` (String oder Zahl wie bei anderen Formeln). Fehlt eines → Fehler am Pfad `parts[k].pos.y` mit der Meldung „Pflichtfeld fehlt“.
  - `orient` ist ein String. Ist er keine Permutation von „xyz“ → Fehler `parts[k].orient`: „orient muss eine Anordnung von x, y und z sein (z. B. \"yzx\")“.
  - `step` ist eine ganze Zahl ≥ 1, sonst Fehler `parts[k].step`.
- **StaticChecks:**
  - In `pos`-Formeln sind die bekannten Variablen plus `i` erlaubt.
  - Kommt `i` in einer anderen Formel vor, lautet der Fehler weiterhin „unbekannte Variable \"i\"“, so wie heute.
- **Layout:**
  - Die Quader entstehen im selben internen Durchlauf wie die Stückliste. Den Auswertungscode für Teile nicht duplizieren: `Assembly.layout` ruft die Rechenmaschine auf, und diese gibt intern zu jeder ausgegebenen Teilzeile das zugehörige `PartDef` zurück.
  - Für jede Zeile mit `pos` und `count` Exemplaren werden die `pos`-Formeln mit `env + {'i': instance}` ausgewertet.
  - Die Maße der Quader: Länge, Breite und Stärke der Zeile werden laut `orient` auf dx/dy/dz verteilt (Buchstabe k von `orient` = Achse der k-ten Größe).
  - Formelfehler → Warnung `Formel in parts[k].pos.x: <Meldung>`. Das Teil kommt dann nach `unplaced`, ohne Quader.

- [ ] **Step 1: Failing tests**
  - `position_parse_test`:
    - `pos` mit Zahl und String wird geparst.
    - Fehlt `pos.y` → Pfad `parts[0].pos.y`.
    - `orient: "xxy"` → Fehler `parts[0].orient`.
    - `step: 0` → Fehler `parts[0].step`.
    - `i` in `length` → StaticChecks meldet „unbekannte Variable \"i\"“, in `pos.x` → kein Fehler.
  - `assembly_test`, mit einer Test-Definition: Korpus B=600, H=400, T=300, s=18, Seitenwand ×2 `pos {x: "i*(B-s)", y: 0, z: 0}`, `orient yzx`, Boden ×1 `pos {x: "s", y: 0, z: 0}`, ohne `orient`.
    - Quader `PartBox(1,'Seitenwand',0, 0,0,0, 18,400,300)` und `PartBox(1,'Seitenwand',1, 582,0,0, 18,400,300)`.
    - Boden `PartBox(2,'Boden',0, 18,0,0, 564,18,300)`.
    - Ein Teil mit `when: "0"` davor → Nummern unverändert 1 und 2.
    - Teil ohne `pos` → Name in `unplaced`.
    - `pos.x: "1/0"` → kein Throw, Warnung beginnt mit „Formel in parts[“, Teil in `unplaced`.
- [ ] **Step 2:** Run `dart test` (Paket) → FAIL.
- [ ] **Step 3:** Implementieren.
- [ ] **Step 4:** Run `dart test` → PASS. Alle bestehenden 129 Tests sind weiter grün.
- [ ] **Step 5:** Commit `feat(core): part positions and assembly layout`.

---

### Task E2: Validator-Warnungen und Format-Doku für die KI

**Files:**
- Modify: `validator.dart`, `prompt/format_md.dart`
- Test: `test/validate/assembly_warnings_test.dart`, `test/prompt/prompt_generator_test.dart` (ergänzen)

**Interfaces:**
- Consumes: `Assembly.layout`, `defaults`.
- Produces: zusätzliche Einträge in `ValidationReport.warnings`, die auch in `toAiFeedback()` erscheinen (bestehender Mechanismus „- Warnung: …“).

Regeln:
- Nur wenn Parser und StaticChecks fehlerfrei sind: `Assembly.layout(def, defaults(def))`.
- **Überlappung:** Für jedes Quaderpaar mit Schnittvolumen > 0 kommt eine Warnung „Teile überlappen: <nameA> (<nrA>) und <nameB> (<nrB>)“. Eine reine Berührung an Flächen zählt nicht. Jedes Paar aus Teilnummern wird nur einmal gemeldet. Zwei Exemplare desselben Teils, die sich überlappen, ergeben die Warnung mit gleichem Namen und gleicher Nummer.
- **Ohne Position:** Ist `unplaced` nicht leer, kommt eine Warnung „Ohne Position (nicht in der Zeichnung): A, B“.
- Layout-Warnungen (Formelfehler in `pos`) werden als Warnungen übernommen.
- **`format_md.dart`:** neuer Abschnitt „### Position für die Explosionszeichnung“ mit:
  - dem Koordinatensystem (Wortlaut aus Global Constraints),
  - `pos` mit `i`,
  - `orient` mit drei Beispielen: liegendes Brett `xzy`, stehende Seitenwand `yzx`, Rückwand/Tür `yxz`,
  - der Regel „Jedes Teil bekommt `pos`. Teile dürfen sich im zusammengebauten Zustand nicht überlappen (Berührung ist erlaubt).“,
  - dem Hinweis, dass `step` optional ist.
- Der Abschnitt steht vor dem Beispiel. Der übrige Text bleibt unverändert.

- [ ] **Step 1: Failing tests:**
  - Zwei Quader überlappen → genau eine Warnung „Teile überlappen: Seitenwand (1) und Boden (2)“.
  - Nur Berührung → keine Warnung.
  - Teil ohne `pos` → Warnung „Ohne Position (nicht in der Zeichnung): Boden“, und `canSave` bleibt `true`.
  - `toAiFeedback()` enthält „- Warnung: Teile überlappen“.
  - Der Prompt enthält „Position für die Explosionszeichnung“ und „orient“.
- [ ] **Step 2–4:** FAIL → Implement → PASS (`dart test`).
- [ ] **Step 5:** Commit `feat(core): overlap and missing-position warnings; document positions for AI`.

---

### Task E3: Positionen für Sideboard, Nachtschrank, Werkbank

**Files:**
- Modify: `packages/woodplanner_core/lib/src/builtin/{sideboard_json.dart, nachtschrank_json.dart, werkbank_json.dart}` (Raw-Strings; das Nachtschrank-JSON ist auch das Prompt-Beispiel)
- Test: `test/builtin/assembly_builtin_test.dart`

**Interfaces:**
- Consumes: `Assembly.layout`, `Validator.validate`, `BuiltinTypes`.

Positionen (Korpus; `hk = H - sockel`, `th = hk - 4`):

| Teil | orient | x | y | z |
|---|---|---|---|---|
| Seitenwand (×2) | `yzx` | `i * (B - s)` | `sockel` | `0` |
| Boden/Deckel (×2) | `xzy` | `s` | `sockel + i * (hk - s)` | `0` |
| Fachboden (×n) | `xzy` | `s + 1` | `sockel + s + (i + 1) * (hk - 2*s - n*s) / (n + 1) + i * s` | `0` |
| Rückwand | `yxz` | `0` | `sockel` | `-r` |
| Tür (1 Tür) | `yxz` | `2` | `sockel + 2` | `T` |
| Tür (2 Türen) | `yxz` | `2 + i * (floor((B - 7) / 2) + 3)` | `sockel + 2` | `T` |
| Sockelblende vorn/hinten (×2) | `xyz` | `0` | `0` | `i * (T - s)` |
| Sockelblende seitlich (×2) | `zyx` | `i * (B - s)` | `0` | `s` |

Werkbank (L entlang x, B entlang z, H entlang y). Die Beine stehen um `ue` eingerückt:

| Teil | orient | x | y | z |
|---|---|---|---|---|
| Bein (×4) | `yxz` | `ue + (i - 2*floor(i/2)) * (L - 2*ue - q)` | `0` | `ue + floor(i/2) * (B - 2*ue - q)` |
| Längszarge oben (×2) | `xyz` | `ue + q` | `H - p - q` | `ue + i * (B - 2*ue - q)` |
| Querzarge oben (×2) | `zyx` | `ue + i * (L - 2*ue - q)` | `H - p - q` | `ue + q` |
| Längszarge unten (×2) | `xyz` | `ue + q` | `zu` | `ue + i * (B - 2*ue - q)` |
| Querzarge unten (×2) | `zyx` | `ue + i * (L - 2*ue - q)` | `zu` | `ue + q` |
| Arbeitsplatte | `xzy` | `0` | `H - p` | `0` |
| Ablageplatte | `xzy` | `ue` | `zu + q` | `ue` |

(Damit bekommt `zu` eine geometrische Bedeutung, nämlich die Höhe der unteren Zarge.) Die Ablageplatte ist an den Beinen ausgeklinkt und hat volle Größe. Ihre Quader überlappen deshalb an den vier Ecken mit den Beinen. Diese Überlappung mit den Beinen ist real und wird als Warnung erwartet (Test lässt genau diese Paare zu). Der Hinweis „an den Beinen ausklinken“ besteht schon.

- [ ] **Step 1: Failing tests** (`Assembly.layout` mit `defaults`):
  - Sideboard: 8 Quader (2 Seitenwände, 2 Boden/Deckel, 1 Fachboden, 1 Rückwand, 2 Türen). `unplaced` ist leer. Keine Überlappungswarnung des Validators. Die rechte Seitenwand hat x = 1582. Der Deckel hat y = 782. Der Fachboden hat y = 18 + (764 − 18)/2 = 391. Die Türen haben z = 400 und x = 2 bzw. 801.
  - Sideboard mit `sockel 100`: Die Sockelblenden sind platziert, keine Überlappung.
  - Nachtschrank: `unplaced` ist leer, keine Überlappung.
  - Werkbank: `unplaced` ist leer. Die Beine stehen bei x ∈ {50, 1680}, z ∈ {50, 580}. Die Überlappungswarnungen betreffen nur Paare mit „Ablageplatte“ und „Bein“.
  - Alle drei: `Validator.validate(json).errors` ist leer, `exampleDiffs` ist leer.
  - Bestehende Tests (`sourceJson == <id>Json`, Stücklisten-Werte) bleiben grün.
- [ ] **Step 2–4:** FAIL → Positionen in die Raw-Strings eintragen → PASS. Eine Fehlplatzierung wird an den Positionen korrigiert, nicht an den Erwartungswerten.
- [ ] **Step 5:** Commit `feat(core): positions for built-in project types`.

---

### Task E4: Tab „Zeichnung“ in der App

**Files:**
- Create: `lib/ui/projects/drawing/iso_projection.dart`, `drawing_painter.dart`, `drawing_view.dart`
- Modify: `lib/ui/projects/result_screen.dart` (Tab, Nummern, gemeinsame Auswahl), `lib/ui/projects/params_screen.dart` bzw. Controller (Layout neu berechnen, sobald sich das Ergebnis ändert)
- Test: `test/ui/iso_projection_test.dart`, `test/ui/drawing_view_test.dart`

**Interfaces:**
- Consumes: `Assembly.layout`, `AssemblyResult`, `PartBox`, `CalcResult`.
- Produces:
  - `List<PartBox> explode(List<PartBox> boxes, double factor)`: nach der Formel aus den Global Constraints, Ergebnis gerundet auf int.
  - `Offset isoProject(double x, double y, double z)`: isometrisch 30°, screenX = (x − z)·cos30°, screenY = −y + (x + z)·sin30°.
  - `Rect isoBounds(List<PartBox> boxes)`.
  - `class DrawingView extends StatefulWidget { DrawingView({required AssemblyResult assembly, required int? selected, required ValueChanged<int?> onSelect}); }`
  - Der `ParamsController` bekommt `AssemblyResult assembly`. Es wird bei jedem Neuberechnen über `Assembly.layout(def, input)` aktualisiert.

Verhalten:
- **Tab-Reihenfolge:** Zeichnung, Bauteile, Werkzeug, Material. Die Nummer steht als kleiner Kreis vor jedem Teilnamen in „Bauteile“.
- **Zeichnen:** Die Quader werden von hinten nach vorn gezeichnet, sortiert aufsteigend nach (Mitte.x + Mitte.y + Mitte.z) der explodierten Quader. Je Quader drei Flächen (oben heller, vorne mittel, rechts dunkler) aus `colorScheme`-Tönen. Umriss dunkel. Die Nummer steht in einem Kreis auf der Mitte der Vorderfläche.
- **Skalierung:** Die Zeichnung wird so skaliert, dass `isoBounds` mit 16 px Rand in die Fläche passt. Um die Zeichnung liegt ein `InteractiveViewer` (minScale 0,5, maxScale 5).
- **Hervorheben:** Das ausgewählte Teil wird mit `colorScheme.primary` hervorgehoben, die anderen haben 40 % Deckkraft. Darunter steht eine Zeile „<n> <Name> · <Anzahl>× L × B × S mm“.
- **Antippen:** Tippen trifft den vordersten Quader, dessen projizierte Silhouette den Punkt enthält. Tippen ins Leere hebt die Auswahl auf.
- **Regler „Abstand“:** Bereich 0–1, Standard 0,4.
- **Unvollständige Definitionen:** Ist `unplaced` nicht leer, steht darunter „Nicht in der Zeichnung: A, B“. Gibt es keinen einzigen Quader, zeigt der Tab nur „Für diesen Projekttyp sind keine Positionen hinterlegt.“
- **Auswahl über die Stückliste:** Antippen einer Zeile in „Bauteile“ setzt die Auswahl und wechselt zum Tab „Zeichnung“.

- [ ] **Step 1: Failing tests:**
  - `isoProject(0,0,0) == Offset.zero`. `isoProject(100,0,0)` gibt dx ≈ 86,60, dy ≈ 50,0.
  - `explode([A at 0..100, B at 200..300 on x], 0.5)`: A wird um −75 verschoben, B um +75.
  - Faktor 0 → unverändert.
  - Widget-Test mit Sideboard-Defaults:
    - Die Tabs heißen „Zeichnung“ und „Bauteile“.
    - Tippen auf die Zeile „Seitenwand“ in „Bauteile“ → Tab „Zeichnung“ aktiv, Text „1 Seitenwand · 2× 800 × 400 × 18 mm“ sichtbar.
    - Nach `onText('B','1200')` hat `controller.assembly` einen Quader von Teil 2 mit `dx == 1164`.
    - Eine Definition ohne `pos` zeigt „Für diesen Projekttyp sind keine Positionen hinterlegt.“
    - Ein sehr breites Sideboard (B=3000, H=200) wirft beim Pumpen keinen Overflow-Fehler.
- [ ] **Step 2–4:** FAIL → Implement → PASS (`flutter test`). `flutter analyze` meldet keine Probleme. `flutter build web --release --no-web-resources-cdn --web-content-hash --base-href /woodplanner/` gelingt.
- [ ] **Step 5:** Commit `feat(app): exploded-view drawing tab`.
