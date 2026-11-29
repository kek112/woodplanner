# Woodplanner (Flutter) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Woodplanner als Flutter-App für Android und Web: aus Projekttyp-Definitionen (JSON) und Parametern werden Stückliste, Werkzeug und Verbrauchsmaterial berechnet. Neue Typen kommen per KI-Prompt hinzu, ohne dass die App selbst eine KI-Anbindung hat.

**Architecture:** Reines Dart-Paket `packages/woodplanner_core`, eine 1:1-Portierung des fertigen und geprüften Kotlin-Kerns (`core/` im Repo, dient bis F5 als Referenz). Die Flutter-App im Repo-Root nutzt nur dessen öffentliche API und speichert mit sembast (Android-Datei bzw. IndexedDB im Web).

**Tech Stack:** Flutter 3.50.0 stable (Dart 3.14), `package:test`, `package:lints`; App: sembast, sembast_web, path_provider, file_picker, share_plus, package:web. Versionen per `flutter pub add` (neueste kompatible), `pubspec.lock` wird committet.

**Spec:** `docs/superpowers/specs/2026-11-29-woodplanner-design.md`. Der ersetzte Kotlin-Plan `docs/superpowers/plans/2026-11-29-woodplanner.md` enthält die exakten Werte der Kern-Tasks 2–10. Die Kotlin-Tests unter `core/src/test` sind die Referenz für jede Portierung.

## Global Constraints

- Plattformen: Android (applicationId `de.woodplanner`, minSdk 26) und Web. Kein iOS/Desktop-Ordner.
- Offline: Das Release-APK darf **keine** `android.permission.INTERNET` anfordern (CI prüft mit `aapt dump permissions`). Es gibt keine Netzwerk-Pakete (http, dio …).
- Alle Maße intern ganze Millimeter (`int`). Teilemaße und Anzahlen werden mit `floor(x + 1e-9)` abgerundet. Zählregel: `max(min, floor(Länge / spacing) + 1)`.
- UI-Texte nur Deutsch.
- `woodplanner_core` hängt nicht von Flutter ab (nur dart:core/dart:convert/dart:math).
- **Portierungs-Regel:** Dart-API-Namen entsprechen den Kotlin-Namen in lowerCamelCase/UpperCamelCase. Jeder Kotlin-Test wird mit gleichem Namen und **identischen Erwartungswerten** portiert. Weicht ein Wert ab, ist der Dart-Code falsch, nicht der Test.
- Fehlermeldungen, Warnungstexte, Katalognamen, JSON-Definitionen und `format.md` werden **zeichengenau** übernommen.
- Formeln: max. 500 Zeichen, Tiefe max. 50. Keine Codeausführung aus Definitionen.
- Flutter/Dart-Befehle: `export PATH=/opt/flutter/bin:$PATH ANDROID_HOME=/opt/android-sdk`.

## Review Focus

1. **Eingabe „18,5“, leer, Buchstaben, „-5“** im Maßfeld → kein Absturz, Hinweis „Bitte ganze Millimeter eingeben“, letzter gültiger Wert bleibt (Test in F7).
2. **Wert außerhalb min/max** → Berechnung läuft, Warnung „Breite liegt außerhalb 200–3000 mm“ (portierter Test in F4).
3. **KI-Antwort mit Prosa, mehreren Codeblöcken, ohne Codezaun** → erster ```json-Block bzw. äußerstes `{…}` (portierter Test in F3).
4. **Division durch 0 bei Nutzerwerten** → Warnung „Formel in parts[0].length: …“, kein Absturz (portierter Test in F4).
5. **Gespeicherte Daten kaputt oder Typ geändert/gelöscht** (ungültiges JSON, umbenannter Parameter, gelöschter eigener Typ) → Projekt öffnet mit Standardwerten bzw. wird als „Typ fehlt“ angezeigt, kein Absturz (Test in F6).

---

## File Structure

```
pubspec.yaml, analysis_options.yaml, lib/, test/, android/, web/   Flutter-App
packages/woodplanner_core/
  pubspec.yaml
  lib/woodplanner_core.dart                 öffentliche Exporte
  lib/src/expr/{expr.dart, expr_parser.dart}
  lib/src/catalog/catalog.dart
  lib/src/def/{project_type_def.dart, definition_parser.dart, json_extract.dart, static_checks.dart}
  lib/src/calc/{param_values.dart, calc_result.dart, calculator.dart}
  lib/src/validate/validator.dart
  lib/src/builtin/{builtin_types.dart, sideboard_json.dart, nachtschrank_json.dart, werkbank_json.dart}
  lib/src/prompt/{prompt_generator.dart, format_md.dart}
  test/<gleiche Unterordner>/*_test.dart
lib/
  main.dart, app.dart (MaterialApp, Theme), services.dart (AppServices InheritedWidget)
  data/{project_store.dart, type_store.dart, db_factory.dart, db_factory_io.dart, db_factory_web.dart}
  ui/projects/{project_list_screen.dart, type_picker_screen.dart, params_screen.dart, params_controller.dart, result_screen.dart, mm_input.dart}
  ui/types/{types_screen.dart, import_screen.dart, import_controller.dart}
  platform/{file_export.dart, file_export_io.dart, file_export_web.dart}
.github/workflows/{ci.yml, release.yml, pages.yml}
```

---

### Task F1: Flutter-Gerüst, Core-Paket, CI; Kotlin-App entfernen

**Files:**
- Delete: `app/`, `build.gradle.kts`, `settings.gradle.kts`, `gradle/`, `gradlew`, `gradlew.bat`, `gradle.properties`. `core/` bleibt als Referenz bis F5.
- Create: Flutter-Projekt per `flutter create --org de --project-name woodplanner --platforms android,web .`, `packages/woodplanner_core/` (`dart create -t package`, Beispielcode entfernen), `.github/workflows/ci.yml` (ersetzt den alten).
- Modify: `.gitignore` (Flutter-Einträge ergänzen, `.superpowers/` bleibt drin)
- Test: `packages/woodplanner_core/test/smoke_test.dart`, `test/widget_test.dart`

**Interfaces:**
- Produces: `woodplanner_core` als Path-Dependency der App (`woodplanner_core: {path: packages/woodplanner_core}`); App startet mit `MaterialApp(title: 'Woodplanner')` und Startseite „Projekte“ (Platzhalter).

Android: `android/app/build.gradle(.kts)`: `applicationId "de.woodplanner"`, `minSdk 26`, App-Label „Woodplanner“. Theme in `lib/app.dart`: Material 3, `ColorScheme.fromSeed(seedColor: Color(0xFF8B5A2B))` hell und dunkel, `bodyLarge` ≥ 18. Web: `web/manifest.json` name/short_name „Woodplanner“, theme_color `#8B5A2B`. Launcher-Icon: schlichtes Vektor-/PNG-Icon (Brett/Säge) für Android-mipmaps und web/icons.

- [ ] **Step 1:** Smoke-Tests schreiben: Core `test('smoke', () => expect(1 + 1, 2))`; App-Widget-Test pumpt die App und findet den Text „Projekte“.
- [ ] **Step 2:** Run `cd packages/woodplanner_core && dart test` und `flutter test` → FAIL (Projekt fehlt).
- [ ] **Step 3:** Gerüst anlegen, Kotlin-App/Gradle entfernen.
- [ ] **Step 4:** Run: `(cd packages/woodplanner_core && dart test)`, `flutter test`, `flutter build apk --release`, `flutter build web --release` → alles erfolgreich. `$ANDROID_HOME/build-tools/35.0.0/aapt dump permissions build/app/outputs/flutter-apk/app-release.apk` listet **kein** `android.permission.INTERNET`.
- [ ] **Step 5:** `ci.yml`: Job `test` (ubuntu, `subosito/flutter-action@v2` mit `flutter-version: 3.50.0`, `channel: stable`, `cache: true`; `flutter pub get`; `flutter analyze`; `(cd packages/woodplanner_core && dart test)`; `flutter test`). Job `android` (needs test; temurin 17, Flutter wie oben; `flutter build apk --release`; INTERNET-Prüfung mit dem aapt des Runners (`$ANDROID_HOME/build-tools/*/aapt`, neueste Version); Artefakt `woodplanner-apk`). Job `web` (needs test; `flutter build web --release --base-href /woodplanner/`; Artefakt `woodplanner-web`). Kein `android-actions/setup-android` (das SDK ist auf ubuntu-latest vorinstalliert; die Aktion schlug wegen des entfernten Pakets „tools“ fehl).
- [ ] **Step 6:** Commit `build: flutter skeleton with core package; remove kotlin app`.

---

### Task F2: Formelsprache und Kataloge portieren

**Files:**
- Create: `packages/woodplanner_core/lib/src/expr/{expr.dart, expr_parser.dart}`, `lib/src/catalog/catalog.dart`
- Test: `test/expr/expr_parser_test.dart`, `test/catalog/catalog_test.dart`
- Referenz: `core/src/main/kotlin/de/woodplanner/core/{expr,catalog}/*`, `core/src/test/kotlin/de/woodplanner/core/{expr,catalog}/*`

**Interfaces:**
- Produces: `sealed class Expr { double eval(Map<String, double> env); Set<String> variables(); }`; `class ExprParser { static Expr parse(String src); }`; `class ExprParseException implements Exception { final String message; final int position; }`; `class EvalException implements Exception { final String message; }`. Catalog: `enum MaterialKind { platte, rueckwand, kantholz }` (mit `jsonName`, `static MaterialKind? fromJson(String)`), `enum Stock { platte, kantholz }` (gleich), `Material(id, name, kind, thicknessMm)`, `Tool(id, name, note)`, `SizeRow(minMm, maxMm, consumable)`, `JoinSpec(joinType, stock, sizes, spacing, min, perJoint, toolIds, extras)`, `abstract final class Catalog { static List<Material> materials; static List<Tool> tools; static Map<String,String> joinTypes; static List<JoinSpec> joinSpecs; static List<String> baseToolIds; static Material? material(String id); static Tool? tool(String id); static JoinSpec? joinSpec(String joinType, Stock stock); }`. Value-Klassen mit `==`/`hashCode`.

Werte und Verhalten exakt wie im Kotlin-Code (Grammatik, Positionen, Grenzen, alle Katalogeinträge und Strings, Platzhalter `bohrer-duebel`).

- [ ] **Step 1:** Alle Tests aus `ExprParserTest.kt` und `CatalogTest.kt` 1:1 nach Dart portieren.
- [ ] **Step 2:** Run `dart test` (im Paket) → FAIL (fehlende Typen).
- [ ] **Step 3:** Implementieren durch Portierung.
- [ ] **Step 4:** Run `dart test` → PASS, gleiche Testanzahl wie die Kotlin-Dateien.
- [ ] **Step 5:** Commit `feat(core-dart): formula language and catalogs`.

---

### Task F3: Definitionsmodell, Parser, JSON-Extraktion, statische Prüfungen portieren

**Files:**
- Create: `lib/src/def/{project_type_def.dart, definition_parser.dart, json_extract.dart, static_checks.dart}`
- Test: `test/def/{definition_parser_test.dart, json_extract_test.dart, static_checks_test.dart}`
- Referenz: Kotlin `def/*` und deren Tests

**Interfaces:**
- Consumes: F2.
- Produces: `DefError(path, message)`, `sealed class ParamDef` mit `LengthParam`, `IntParam`, `BoolParam`, `ChoiceParam`, `MaterialParam` (Felder wie Kotlin), `Cond(src, expr)`, `PartDef`, `sealed class JoinMode` (`Chosen`, `Fixed(consumable, spacing, min, perJoint)`), `JointDef`, `ConsumableDef`, `ToolRef`, `TextDef`, `ExampleDef(inputs: Map<String, Object?>, joinType, expectedParts)`, `ExpectedPart`, `ProjectTypeDef(... sourceJson)`; `sealed class ParseResult` mit `ParseOk(def)` / `ParseFailed(errors)`; `abstract final class DefinitionParser { static ParseResult parse(String json); }`; `abstract final class JsonExtract { static String? extract(String text); }`; `abstract final class StaticChecks { static List<DefError> check(ProjectTypeDef def, {Set<String> reservedIds = const {}}); static List<String> derivedOrder(ProjectTypeDef def); }`. `derived` behält die Reihenfolge (LinkedHashMap, Dart-Standard).

Verhalten exakt wie Kotlin, einschließlich der späteren Fixes: Bei Material darf `thickness` fehlen, `width` nur bei Kantholz. Meldungen „Breite darf nur bei Kantholz fehlen“ und „Dicke fehlt (oder Material angeben)“. Formelfelder dürfen Zahlen sein. Alle Fehler werden gesammelt.

- [ ] **Step 1:** Alle Tests aus `DefinitionParserTest.kt`, `JsonExtractTest.kt`, `StaticChecksTest.kt` portieren.
- [ ] **Step 2–4:** FAIL → portieren → PASS.
- [ ] **Step 5:** Commit `feat(core-dart): definition parser and static checks`.

---

### Task F4: Parameterwerte und Rechenmaschine portieren

**Files:**
- Create: `lib/src/calc/{param_values.dart, calc_result.dart, calculator.dart}`
- Test: `test/calc/{param_values_test.dart, calculator_test.dart, test_defs.dart}`
- Referenz: Kotlin `calc/*` und Tests (inkl. `TestDefs.kt`)

**Interfaces:**
- Consumes: F2, F3.
- Produces: `sealed class ParamValue` mit `NumValue(int value)` und `MatValue(String? materialId, int? customMm, MaterialKind kind)`; `ProjectInput(Map<String, ParamValue> values, String joinType)`; `abstract final class ParamValuesCodec { static String encode(ProjectInput); static ProjectInput decode(String) /* wirft FormatException bei kaputtem JSON */; }`; Top-Level `ProjectInput defaults(ProjectTypeDef)`, `ProjectInput reconcile(ProjectTypeDef, ProjectInput)`; `PartLine`, `ToolLine`, `ConsumableLine`, `CalcResult(parts, tools, consumables, warnings, notes)`; `abstract final class Calculator { static CalcResult calculate(ProjectTypeDef def, ProjectInput input); }` (wirft nie). Alle Value-Klassen mit `==`/`hashCode`/`toString`.

JSON-Form des Codecs wie Kotlin: `{"joinType":"schrauben","values":{"B":1600,"s":{"material":"multiplex-18"},"t":{"customMm":17,"kind":"platte"}}}`. Alle Regeln wie Kotlin (Ledger-Entscheidungen: perJoint vor spacing, Dübelbohrer aus Größe, Extras einmal, Produktwort-Fallback, Bereichswarnungen mit „–“, Formelfehler-Warnungen, Werkzeug-Reihenfolge und -Dedupe, Materialbezeichnungen inkl. „(eigene Stärke)“).

- [ ] **Step 1:** Alle Tests aus `ParamValuesTest.kt` und `CalculatorTest.kt` portieren.
- [ ] **Step 2–4:** FAIL → portieren → PASS.
- [ ] **Step 5:** Commit `feat(core-dart): calculator and parameter values`.

---

### Task F5: Validator, eingebaute Typen, Prompt-Generator portieren; Kotlin-Kern entfernen

**Files:**
- Create: `lib/src/validate/validator.dart`, `lib/src/builtin/{builtin_types.dart, sideboard_json.dart, nachtschrank_json.dart, werkbank_json.dart}`, `lib/src/prompt/{prompt_generator.dart, format_md.dart}`, `lib/woodplanner_core.dart` (Exporte aller öffentlichen Typen aus F2–F5)
- Test: `test/validate/validator_test.dart`, `test/builtin/{korpus_test.dart, werkbank_test.dart}`, `test/prompt/prompt_generator_test.dart`
- Delete (am Ende des Tasks): `core/`
- Referenz: Kotlin `validate/*`, `builtin/*`, `prompt/*`, `core/src/main/resources/**`

**Interfaces:**
- Consumes: F2–F4.
- Produces: `PartDiff`, `ValidationReport(def, errors, warnings, exampleDiffs, exampleMissing)` mit `canSave`, `needsConfirmation`, `toAiFeedback()`; `abstract final class Validator { static ValidationReport validate(String text, {Set<String> reservedIds = const {}}); }`; `abstract final class BuiltinTypes { static List<ProjectTypeDef> get all; static Set<String> get ids; static ProjectTypeDef? get(String id); }`; `abstract final class PromptGenerator { static String generate(); }`.

Die JSON-Dateien und `format.md` werden **byte-genau** als Dart-Raw-Strings übernommen (`const sideboardJson = r'''…''';`), damit sie auch im Web ohne Dateisystem verfügbar sind. Ein Test vergleicht jeden String vor dem Löschen von `core/` mit der Originaldatei. Danach bleibt als Absicherung ein Test, der prüft, dass `BuiltinTypes.get(id)!.sourceJson == <id>Json` gilt.

- [ ] **Step 1:** Alle Tests aus `ValidatorTest.kt`, `KorpusTest.kt`, `WerkbankTest.kt`, `PromptGeneratorTest.kt` portieren. Zusätzlich ein Test, der jeden Raw-String mit der Datei unter `core/src/main/resources/` vergleicht (`File('../../core/src/main/resources/projecttypes/sideboard.json').readAsStringSync()`).
- [ ] **Step 2–4:** FAIL → portieren → PASS.
- [ ] **Step 5:** Den Datei-Vergleichstest und `core/` entfernen. Run `dart test` → PASS. Die Gesamtzahl der Tests im Paket ist ≥ der Kotlin-Testzahl (125).
- [ ] **Step 6:** Commit `feat(core-dart): validator, built-in types and prompt; remove kotlin core`.

---

### Task F6: Datenhaltung (sembast) und Stores

**Files:**
- Create: `lib/data/{db_factory.dart, db_factory_io.dart, db_factory_web.dart, project_store.dart, type_store.dart}`, `lib/services.dart`
- Test: `test/data/stores_test.dart`

**Interfaces:**
- Consumes: `BuiltinTypes`, `DefinitionParser`, `Validator`, `ParamValuesCodec`, `defaults`, `reconcile`.
- Produces:
  - `Future<Database> openAppDatabase()`: Conditional Import. IO: `databaseFactoryIo` in `getApplicationDocumentsDirectory()/woodplanner.db`. Web: `databaseFactoryWeb` mit Name `woodplanner`.
  - `class StoredProject { int id; String name; String typeId; String inputJson; int createdAt; int updatedAt; }`
  - `class TypeEntry { ProjectTypeDef def; bool builtin; }`
  - `class TypeStore { TypeStore(Database db, {int Function() clock}); Stream<List<TypeEntry>> watchTypes(); Future<TypeEntry?> get(String id); Future<void> save(ValidationReport report); Future<int> projectCount(String typeId); Future<void> delete(String typeId); }`
  - `class ProjectStore { ProjectStore(Database db, TypeStore types, {int Function() clock}); Stream<List<StoredProject>> watchProjects(); Future<int> create(String name, String typeId); Future<(ProjectTypeDef, ProjectInput)?> load(int id); Future<void> update(int id, ProjectInput input); Future<void> rename(int id, String name); Future<void> delete(int id); }`
  - `class AppServices extends InheritedWidget { final ProjectStore projects; final TypeStore types; static AppServices of(BuildContext); }`

Regeln (aus dem abgebrochenen Kotlin-Task 12 übernommen):
- Stores `projects` (int-Keys, auto) und `custom_types` (String-Key = Typ-ID, Wert `{json, version, importedAt}`).
- `watchTypes`: erst die eingebauten Typen in `BuiltinTypes.all`-Reihenfolge, dann die eigenen nach Name. Eigene Einträge, die nicht mehr parsen, werden übersprungen.
- `save`: Ist `!canSave` oder `def == null`, wird `ArgumentError` geworfen, ebenso bei einer eingebauten ID. Eine gleiche ID ersetzt den vorhandenen Eintrag.
- `delete(typeId)`: löscht Typ und dessen Projekte in einer Transaktion. Bei eingebauter ID wird `ArgumentError` geworfen.
- `watchProjects`: sortiert nach `updatedAt` absteigend.
- `load`: Fehlt der Typ, ist das Ergebnis `null`. Wirft `decode` eine `FormatException`, wird `defaults(def)` verwendet. Danach immer `reconcile`.
- `create`: speichert `defaults`.

- [ ] **Step 1: Failing tests** mit `databaseFactoryMemory` und einer Fake-Uhr:
  - create → load liefert Defaults
  - update/load Round-Trip
  - eigenen Typ speichern, Projekt anlegen, neue Version mit umbenanntem Parameter speichern → load liefert den abgeglichenen Input
  - kaputtes `inputJson` (direkt in den Store geschrieben) → load liefert Defaults
  - eigenen Typ löschen → Projekte weg, load liefert null
  - `watchTypes().first` listet 3 eingebaute + eigene
  - `save` mit ID `sideboard` → `ArgumentError`
- [ ] **Step 2–4:** FAIL → Implement → PASS (`flutter test test/data`).
- [ ] **Step 5:** Commit `feat(app): local storage with sembast`.

---

### Task F7: Projekt-Screens (Liste, Typwahl, Maße, Ergebnis)

**Files:**
- Create: `lib/ui/projects/{project_list_screen.dart, type_picker_screen.dart, params_screen.dart, params_controller.dart, result_screen.dart, mm_input.dart}`
- Modify: `lib/app.dart`, `lib/main.dart` (DB öffnen, `AppServices` bereitstellen)
- Test: `test/ui/{mm_input_test.dart, params_controller_test.dart, project_flow_test.dart}`

**Interfaces:**
- Consumes: F6, `Calculator`, `Catalog`.
- Produces: `int? parseMm(String text)`; `class ParamsController extends ChangeNotifier { ParamsController(ProjectStore store, int projectId); Future<void> load(); ProjectTypeDef def; Map<String,String> texts; Map<String,String> fieldErrors; ProjectInput input; CalcResult result; void onText(String key, String text); void onMaterial(String key, MatValue v); void onJoinType(String id); }`.

Verhalten wie im Kotlin-Plan Task 13:
- **Formular** aus `def.parameters`:
  - Length/Int: Zahlenfeld mit Suffix „mm“ bzw. ohne Suffix.
  - Bool: Switch.
  - Choice: SegmentedButton.
  - Material: Dropdown mit passendem `kind` plus „Eigene Stärke…“, das ein Zahlenfeld öffnet.
  - Verbindungsart: nur `def.joinTypes`, mit Anzeigename aus `Catalog.joinTypes`.
- **Eingabe:** Ungültige Eingabe → `fieldErrors[key] = 'Bitte ganze Millimeter eingeben'`, der letzte gültige Wert bleibt. Gültige Eingabe → neu rechnen und `store.update` (300 ms entprellt).
- **Zusammenfassung:** live unter dem Formular „N Bauteile · M Warnungen“, mit Knopf „Ergebnis“.
- **Ergebnis-Screen:** Tabs Bauteile / Werkzeug / Material.
  - Zeile: `Name  Anzahl×  L × B × S mm  Material`, die Note klein darunter.
  - Warnungen oben in Fehlerfarbe, Hinweise neutral.
  - Werkzeuge mit `inCatalog=false` tragen den Zusatz „(nicht im Katalog)“.
- **Projektliste:** Name, Typname, Datum. FAB „Neues Projekt“ → Typwahl (eigene Typen mit Chip „Eigener Typ“) → Namensdialog (Standard = Typname) → Maße.
- **Menü:** Umbenennen und Löschen, Löschen nur mit Bestätigung. In der AppBar ein Knopf zu „Projekttypen“ (F8).
- **Layout:** responsiv. Ab 900 px Breite (Web) stehen Formular und Ergebnis nebeneinander.

- [ ] **Step 1: Failing tests:** `parseMm('18,5') == null`, `parseMm(' 450 ') == 450`, `parseMm('') == null`, `parseMm('-5') == null`; Controller mit In-Memory-Store und Sideboard: `onText('B','abc')` → fieldErrors-Text, `input.values['B'] == NumValue(1600)`; `onText('B','1200')` → Teil „Boden/Deckel“ hat Länge 1164; `onJoinType('duebel')` → Verbrauch enthält „Holzdübel 8 × 40“. Widget-Test: Neues Projekt → Sideboard → OK → Maße-Screen zeigt „Breite“; Ergebnis-Tab Bauteile zeigt „Seitenwand“.
- [ ] **Step 2–4:** FAIL → Implement → PASS (`flutter test`).
- [ ] **Step 5:** Commit `feat(app): project screens`.

---

### Task F8: Projekttypen verwalten, KI-Import, Export/Import als Datei

**Files:**
- Create: `lib/ui/types/{types_screen.dart, import_screen.dart, import_controller.dart}`, `lib/platform/{file_export.dart, file_export_io.dart, file_export_web.dart}`
- Test: `test/ui/{import_controller_test.dart, types_screen_test.dart}`

**Interfaces:**
- Consumes: `PromptGenerator`, `Validator`, `TypeStore`, `BuiltinTypes.ids`, `Calculator`, `defaults`.
- Produces: `class ImportController extends ChangeNotifier { ImportController(TypeStore store); String text; ValidationReport? report; CalcResult? preview; bool saved; void setText(String); void validate(); Future<bool> confirmAndSave(); String aiFeedback(); String? replaceInfo; }`; `Future<void> exportTextFile(String fileName, String content)` (Conditional Import. IO: Datei ins Temp-Verzeichnis schreiben und per `share_plus` teilen. Web: Download per `package:web`-Anchor mit Blob).

Verhalten wie im Kotlin-Plan Task 14:
- **Typen-Screen:**
  - „Prompt kopieren“: `Clipboard.setData`, dazu die Snackbar „Prompt kopiert – füge ihn bei deiner KI ein“.
  - „Einfügen“: öffnet den Import-Screen mit dem Inhalt der Zwischenablage. Ist die Zwischenablage leer oder nicht lesbar (Web), bleibt das Feld leer, mit dem Hinweis „Text hier einfügen“.
  - „Datei importieren“: `file_picker`, `withData: true`, Endungen json/txt. Danach öffnet sich der Import-Screen.
  - Pro Typ: „Exportieren“ als `<id>.woodtype.json` mit `sourceJson`, „Löschen“ nur für eigene Typen.
  - Gibt es Projekte zum Typ, erscheint vor dem Löschen der Dialog „Zu diesem Typ gibt es N Projekte. Sie werden mitgelöscht.“
- **Import-Screen:**
  - Textfeld und Knopf „Prüfen“.
  - Fehler als Pfad und Meldung, dazu „Fehler für KI kopieren“ (`toAiFeedback()`).
  - Warnungen und Beispiel-Abweichungen als Tabelle erwartet/berechnet.
  - Vorschau-Stückliste mit den Standardwerten.
  - „Speichern“ nur bei `canSave`. Bei `needsConfirmation` erst der Dialog „Das Beispiel der KI stimmt nicht mit der Berechnung überein (oder fehlt). Trotzdem speichern?“.
  - Ist die ID schon ein eigener Typ: `replaceInfo = 'Ersetzt Version X durch Version Y'`.
  - `reservedIds = BuiltinTypes.ids`.

- [ ] **Step 1: Failing tests:**
  - Prosa + Codeblock einer gültigen Definition → nach `validate()` ist `canSave` wahr und `preview != null`.
  - ID `sideboard` → `canSave == false`, die Fehlermeldung enthält „eingebauten Typ“.
  - Falsches Beispiel → `needsConfirmation`; danach `confirmAndSave()` → `true`, `saved`, `store.get(id) != null`.
  - `aiFeedback()` beginnt mit „Die App hat beim Prüfen“.
  - Widget-Test: Typen-Screen listet „Sideboard“, „Nachtschrank“, „Werkbank“ mit Chip „Eingebaut“.
- [ ] **Step 2–4:** FAIL → Implement → PASS.
- [ ] **Step 5:** Run `flutter build web --release` und `flutter build apk --release` → erfolgreich (Conditional Imports kompilieren auf beiden Plattformen).
- [ ] **Step 6:** Commit `feat(app): project type management and AI import`.

---

### Task F9: GitHub Pages, Release-Workflow, README

**Files:**
- Create: `.github/workflows/pages.yml`, `.github/workflows/release.yml` (ersetzt die Kotlin-Version), `README.md`

`pages.yml`:
- Auslöser: Push auf `ccr-96ef682d-bxxvll` und `main` sowie `workflow_dispatch`. `permissions: contents: write`.
- Schritte: Flutter 3.50.0, Tests, `flutter build web --release --base-href /woodplanner/`, dann `peaceiris/actions-gh-pages@v4` mit `publish_dir: build/web` auf den Branch `gh-pages`.
- Grund: Die Pages-API ist aus dieser Umgebung nicht erreichbar. Ein `gh-pages`-Branch aktiviert Pages für das Repo in der Regel automatisch. Falls nicht, genügt ein Klick unter Settings → Pages → „Deploy from branch: gh-pages“.
- Zusätzlich `web/404.html` als Kopie von `index.html`.

`release.yml`:
- `workflow_dispatch` mit Pflicht-Eingabe `tag`, `contents: write`.
- Tests, dann `flutter build apk --release`. Signieren mit den Secrets `KEYSTORE_BASE64`/`KEYSTORE_PASSWORD`/`KEY_ALIAS`/`KEY_PASSWORD`, falls vorhanden: `android/key.properties` aus den Env-Werten in `$RUNNER_TEMP` erzeugen, `signingConfigs.release` liest sie nur, wenn die Datei existiert. Sonst bleibt die Debug-Signatur des Flutter-Templates.
- `Woodplanner-<tag>.apk` per `softprops/action-gh-release@v2` veröffentlichen, mit leerem Body.
- Der Tag wird über `env: TAG` übergeben, nie per Inline-Interpolation im Shell-Code.

README (Deutsch):
- Was die App kann.
- Web-Link `https://kek112.github.io/woodplanner/`.
- APK aus den Releases bzw. dem CI-Artefakt.
- Entwickeln: `flutter test`, `(cd packages/woodplanner_core && dart test)`.
- „Neuen Projekttyp mit KI erstellen“ in 5 Schritten.
- Verweis auf die Spec.

- [ ] **Step 1:** Workflows und README schreiben. `web/404.html` ergänzen.
- [ ] **Step 2:** Run: `python3 -c "import yaml,sys; [yaml.safe_load(open(f)) for f in sys.argv[1:]]" .github/workflows/*.yml` → ohne Fehler. Lokal `flutter build web --release --base-href /woodplanner/` → erfolgreich.
- [ ] **Step 3:** Commit `ci: github pages deploy, release workflow, README`.
