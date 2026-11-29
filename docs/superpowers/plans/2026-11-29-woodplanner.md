# Woodplanner Implementation Plan

> **Ersetzt (2026-11-29):** Nach Task 11 auf Flutter umgestellt. Siehe `2026-11-29-woodplanner-flutter.md`. Tasks 1–10 (Kotlin-Kern) dienen als Referenz für die Portierung.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Offline-Android-App, die aus Projekttyp-Definitionen (JSON) und Nutzerparametern Stückliste, Werkzeug und Verbrauchsmaterial berechnet; neue Typen kommen per KI-Prompt (ohne KI-Anbindung) hinzu.

**Architecture:** Reines Kotlin-Modul `core` (Formelrechner, Definitions-Lader, Validator, Kataloge, Rechenmaschine, Prompt-Generator, eingebaute Definitionen als JSON-Ressourcen). Android-Modul `app` (Compose, Room) nutzt nur die öffentliche API von `core`. Gespeichert werden nur Typ-ID, Parameterwerte und Verbindungsart; alles andere wird bei Anzeige berechnet.

**Tech Stack:** Kotlin 2.0.21, Gradle 8.14.3 (Wrapper), JDK 21 (Toolchain 17 für Android), kotlinx-serialization-json 1.7.3 (nur JSON-Baum `JsonElement`), JUnit 5.11.3; Android: AGP 8.7.3, compileSdk 35, minSdk 26, Compose BOM 2024.12.01, Material 3, navigation-compose 2.8.5, lifecycle 2.8.7, activity-compose 1.9.3, Room 2.6.1 + KSP 2.0.21-1.0.28, Robolectric 4.14.1.

**Spec:** `docs/superpowers/specs/2026-11-29-woodplanner-design.md`

## Global Constraints

- Läuft komplett offline: **keine** `INTERNET`-Berechtigung im Manifest, keine Netzwerk-Bibliothek.
- Alle Maße intern ganze Millimeter (`Int`); Teilemaße und Anzahlen werden abgerundet (`floor`), außer die Zählregel sagt etwas anderes.
- Zählregel für Verbindungsstellen: `max(min, floor(Länge / spacing) + 1)`, `min` Standard 2.
- UI-Texte nur Deutsch.
- `core` hat keine Android-Abhängigkeit.
- Paketnamen: `de.woodplanner.core…`, `de.woodplanner.app…`. applicationId `de.woodplanner`.
- `:app` wird nur eingebunden, wenn ein Android SDK gefunden wird (`ANDROID_HOME`/`ANDROID_SDK_ROOT` gesetzt oder `local.properties` vorhanden), damit `./gradlew :core:test` überall läuft.
- Keine Ausführung von Code aus Definitionen; Formeln max. 500 Zeichen, Verschachtelungstiefe max. 50.

## Review Focus

1. **Eingabe „18,5“, leeres Feld oder Buchstaben** im Parameterformular → kein Absturz; Feld zeigt „Bitte ganze Millimeter eingeben“, Berechnung nutzt den letzten gültigen Wert (Test in Task 13).
2. **Wert außerhalb min/max** (z. B. Breite 50 bei min 200) → Berechnung läuft, Warnung „Breite liegt außerhalb 200–3000 mm“ (Test in Task 6).
3. **KI-Antwort mit Erklärtext, mehreren Codeblöcken oder ohne Codezaun** → das erste ```json-Block bzw. das äußerste `{…}` wird genommen (Test in Task 4).
4. **Division durch 0 bei echten Nutzerwerten** (nicht nur in der Probe) → kein Absturz; Warnung „Formel in parts[i].length: Division durch 0“, Teil entfällt (Test in Task 6).
5. **Projekt eines eigenen Typs, der durch eine neue Version mit umbenannten Parametern / entfernten Material-IDs ersetzt wurde** → Projekt öffnet, fehlende Werte bekommen Standardwerte, unbekannte fallen weg (Test in Task 6, `reconcile`).

---

## File Structure

```
settings.gradle.kts, build.gradle.kts, gradle/libs.versions.toml, gradlew…
.github/workflows/ci.yml
core/build.gradle.kts
core/src/main/kotlin/de/woodplanner/core/
  expr/Expr.kt, expr/ExprParser.kt               Formelsprache
  catalog/Catalog.kt                             Materialien, Werkzeuge, Verbindungskatalog
  def/ProjectTypeDef.kt                          Modell der Definition
  def/DefinitionParser.kt, def/JsonExtract.kt    JSON-Text → Modell (+ Pfad-Fehler)
  def/StaticChecks.kt                            Formeln, Variablen, Zyklen, IDs
  calc/ParamValues.kt                            Werte, Codec, reconcile
  calc/Calculator.kt, calc/CalcResult.kt         Rechenmaschine
  validate/Validator.kt                          Probe-Rechnung, Beispiel-Abgleich, KI-Feedback
  builtin/BuiltinTypes.kt                        lädt Ressourcen
  prompt/PromptGenerator.kt
core/src/main/resources/projecttypes/{sideboard,nachtschrank,werkbank}.json
core/src/main/resources/prompt/format.md
core/src/test/kotlin/de/woodplanner/core/...     je Datei ein Test
app/… (Task 11–14)
```

---

### Task 1: Gradle-Gerüst und CI für `core`

**Files:**
- Create: `settings.gradle.kts`, `build.gradle.kts`, `gradle/libs.versions.toml`, Gradle-Wrapper (`gradle wrapper --gradle-version 8.14.3`), `core/build.gradle.kts`, `.gitignore`, `.github/workflows/ci.yml`
- Test: `core/src/test/kotlin/de/woodplanner/core/SmokeTest.kt`

**Interfaces:**
- Produces: Modul `:core` (kotlin-jvm, `kotlinx-serialization-json`, JUnit 5); Version-Catalog mit allen Versionen aus dem Tech Stack.

- [ ] **Step 1:** `settings.gradle.kts`: `include(":core")`; `:app` nur, wenn `System.getenv("ANDROID_HOME") ?: System.getenv("ANDROID_SDK_ROOT")` nicht null oder `file("local.properties").exists()`.
- [ ] **Step 2:** `SmokeTest` mit `assertEquals(2, 1 + 1)`.
- [ ] **Step 3:** Run: `./gradlew :core:test` → Expected: `BUILD SUCCESSFUL`, 1 Test.
- [ ] **Step 4:** `ci.yml`: Job `core` (ubuntu, temurin 21, `./gradlew :core:test`). Job `app` kommt in Task 11.
- [ ] **Step 5:** Commit `build: gradle skeleton with core module and CI`.

---

### Task 2: Formelsprache

**Files:**
- Create: `core/src/main/kotlin/de/woodplanner/core/expr/Expr.kt`, `expr/ExprParser.kt`
- Test: `core/src/test/kotlin/de/woodplanner/core/expr/ExprParserTest.kt`

**Interfaces:**
- Produces:
  - `sealed interface Expr { fun eval(env: Map<String, Double>): Double; fun variables(): Set<String> }`
  - `object ExprParser { fun parse(src: String): Expr }` wirft `ExprParseException(message: String, position: Int)`
  - `class EvalException(message: String) : RuntimeException` (unbekannte Variable, Division durch 0)

Grammatik (niedrigste zuerst): `or` < `and` < `not` < Vergleich (`== != < <= > >=`, nicht verkettet) < `+ -` < `* /` < unäres `-` < Primär (Zahl mit `.`, Bezeichner `[A-Za-z_][A-Za-z0-9_]*`, Funktionsaufruf, Klammern). Wahrheitswerte: Ergebnis 1.0/0.0; wahr = `!= 0.0`. Funktionen: `min(a,b)`, `max(a,b)`, `floor(x)`, `ceil(x)`, `round(x)` (kaufmännisch, `Math.round`), `if(c,a,b)` (wertet nur den gewählten Zweig aus). Falsche Argumentzahl / unbekannte Funktion → `ExprParseException`. Länge > 500 oder Tiefe > 50 → `ExprParseException("Formel zu lang/zu tief verschachtelt")`.

- [ ] **Step 1: Failing tests**

```kotlin
@Test fun arithmetic() = assertEquals(1564.0, ExprParser.parse("B - 2*s").eval(mapOf("B" to 1600.0, "s" to 18.0)))
@Test fun precedence() = assertEquals(7.0, ExprParser.parse("1 + 2 * 3").eval(emptyMap()))
@Test fun ifIsLazy() = assertEquals(2.0, ExprParser.parse("if(x <= 900, 2, 1/0)").eval(mapOf("x" to 796.0)))
@Test fun logic() = assertEquals(1.0, ExprParser.parse("not a and (b > 1 or c == 3)").eval(mapOf("a" to 0.0, "b" to 0.0, "c" to 3.0)))
@Test fun functions() = assertEquals(796.0, ExprParser.parse("floor((1600 - 7) / 2)").eval(emptyMap()))
@Test fun variables() = assertEquals(setOf("H", "sockel"), ExprParser.parse("H - sockel - 4").variables())
@Test fun divByZero() { assertThrows<EvalException> { ExprParser.parse("1 / x").eval(mapOf("x" to 0.0)) } }
@Test fun unknownVariable() { assertThrows<EvalException> { ExprParser.parse("y").eval(emptyMap()) } }
@Test fun syntaxErrorHasPosition() { val e = assertThrows<ExprParseException> { ExprParser.parse("B - * 2") }; assertEquals(4, e.position) }
@Test fun unknownFunction() { assertThrows<ExprParseException> { ExprParser.parse("sqrt(4)") } }
@Test fun tooDeep() { assertThrows<ExprParseException> { ExprParser.parse("(".repeat(60) + "1" + ")".repeat(60)) } }
```

- [ ] **Step 2:** Run `./gradlew :core:test --tests '*ExprParserTest'` → FAIL (unresolved reference).
- [ ] **Step 3:** Implement rekursiven Abstiegsparser mit eigenem Tokenizer.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(core): formula language`.

---

### Task 3: Kataloge

**Files:**
- Create: `core/src/main/kotlin/de/woodplanner/core/catalog/Catalog.kt`
- Test: `core/src/test/kotlin/de/woodplanner/core/catalog/CatalogTest.kt`

**Interfaces:**
- Produces:
  - `enum class MaterialKind { PLATTE, RUECKWAND, KANTHOLZ }` (JSON: `platte`, `rueckwand`, `kantholz`)
  - `data class Material(val id: String, val name: String, val kind: MaterialKind, val thicknessMm: Int)`
  - `data class Tool(val id: String, val name: String, val note: String? = null)`
  - `enum class Stock { PLATTE, KANTHOLZ }`
  - `data class SizeRow(val minMm: Int, val maxMm: Int, val consumable: String)`
  - `data class JoinSpec(val joinType: String, val stock: Stock, val sizes: List<SizeRow>, val spacing: Int?, val min: Int, val perJoint: Int?, val toolIds: List<String>, val extras: List<String>)` — `extras` = pauschale Positionen wie `"Holzleim (1 Flasche)"`
  - `object Catalog { val materials: List<Material>; val tools: List<Tool>; val joinTypes: Map<String, String> /* id → Anzeigename */; val joinSpecs: List<JoinSpec>; val baseToolIds: List<String>; fun material(id: String): Material?; fun tool(id: String): Tool?; fun joinSpec(joinType: String, stock: Stock): JoinSpec? }`

Werte (aus der Spec):
- Materialien (`id` → Name, Stärke): `multiplex-12/15/18/21` „Multiplex“, `leimholz-18/19/27` „Leimholz“, `mdf-16/19`, `span-16/19` „Spanplatte“ (alle PLATTE); `hdf-3` „HDF“, `sperrholz-4` (RUECKWAND); `kantholz-45/60/70/80` (KANTHOLZ, Stärke = Kantenlänge). Name in Anzeige: `"Multiplex 18 mm"` bzw. `"Kantholz 70×70"`.
- Werkzeuge: `massband` Maßband/Zollstock, `winkel` Anschlagwinkel, `bleistift` Bleistift, `saege` Handkreissäge mit Führungsschiene (note „oder Zuschnitt im Baumarkt“), `schleifer` Schleifpapier/Schleifer, `akkuschrauber` Akkuschrauber, `bohrer-3`, `bohrer-4`, `bohrer-5`, `bohrer-6`, `bohrer-8`, `bohrer-10` („Holzbohrer X mm“), `senker` Senker, `taschenlochlehre` Taschenlochbohrlehre mit Stufenbohrer, `duebellehre` Dübellehre/Bohrschablone, `tiefenstopp` Tiefenstopp, `zwingen` Zwingen, `gummihammer` Gummihammer, `forstner-35` Forstnerbohrer 35 mm, `lochreihenschablone` Lochreihenschablone oder Abstandsklotz.
- `baseToolIds` = `massband, winkel, bleistift, saege, schleifer`.
- Join-Typen: `schrauben` „Verschrauben“, `taschenloch` „Taschenlöcher“, `duebel` „Holzdübel mit Bohrschablone“.
- JoinSpecs PLATTE (spacing 150, min 2):
  - schrauben: 12–15 `Spanplattenschraube 3,5 × 30`, 16–19 `4 × 40`, 20–24 `4 × 50`, 25–30 `5 × 60`; Tools akkuschrauber, bohrer-3, senker.
  - taschenloch: 12–15 `Taschenlochschraube 25 mm`, 16–24 `32 mm`, 25–30 `38 mm`; Tools taschenlochlehre, akkuschrauber, zwingen; extras Holzleim.
  - duebel: 12–15 `Holzdübel 6 × 30`, 16–24 `8 × 40`, 25–30 `10 × 50`; Tools duebellehre, `bohrer-duebel` (Platzhalter, siehe unten), tiefenstopp, akkuschrauber, zwingen, gummihammer; extras Holzleim.
- JoinSpecs KANTHOLZ (perJoint 2):
  - schrauben: 20–39 `Konstruktionsschraube 6 × 80`, 40–59 `6 × 100`, 60–79 `6 × 120`, 80–99 `6 × 140`, 100–120 `6 × 160`; Tools akkuschrauber, bohrer-4.
  - duebel: 20–59 `Holzdübel 8 × 40`, 60–120 `Holzdübel 10 × 60`; Tools duebellehre, `bohrer-duebel`, tiefenstopp, zwingen, gummihammer; extras Holzleim.
  - kein taschenloch.

Dübelbohrer-Regel: Tool-Liste eines Dübel-JoinSpecs enthält den Platzhalter `"bohrer-duebel"`; der Rechner ersetzt ihn durch `bohrer-<Ø>` aus der gewählten Dübelgröße (Ø = Zahl vor „ד).

- [ ] **Step 1: Failing tests:** `Catalog.material("multiplex-18")!!.thicknessMm == 18`; `Catalog.joinSpec("schrauben", Stock.KANTHOLZ)!!.sizes.first { 70 in it.minMm..it.maxMm }.consumable == "Konstruktionsschraube 6 × 120"`; `Catalog.joinSpec("taschenloch", Stock.KANTHOLZ) == null`; alle `toolIds` in allen JoinSpecs (außer `bohrer-duebel`) und `baseToolIds` existieren in `Catalog.tools`; IDs eindeutig.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(core): material, tool and join catalogs`.

---

### Task 4: Definitionsmodell, JSON-Parser, JSON-Extraktion

**Files:**
- Create: `def/ProjectTypeDef.kt`, `def/DefinitionParser.kt`, `def/JsonExtract.kt`
- Test: `def/DefinitionParserTest.kt`, `def/JsonExtractTest.kt`

**Interfaces:**
- Produces:
  - `data class DefError(val path: String, val message: String)` (Pfad wie `parts[2].length`)
  - `sealed interface ParamDef { val key: String; val label: String }` mit `LengthParam(key,label,default:Int,min:Int,max:Int)`, `IntParam(…gleich…)`, `BoolParam(key,label,default:Boolean)`, `ChoiceParam(key,label,default:Int,options:List<Int>)`, `MaterialParam(key,label,kind:MaterialKind,default:String)`
  - `data class Cond(val src: String, val expr: Expr)` – geparste Formel samt Quelltext; `null` bei fehlendem `when`
  - `data class PartDef(name, count: Cond, length: Cond, width: Cond?, thickness: Cond?, material: String?, note: String?, whenCond: Cond?)`  (`width`/`thickness` dürfen fehlen, wenn `material` ein Kantholz liefert)
  - `sealed interface JoinMode { object Chosen; data class Fixed(consumable: String, spacing: Int?, min: Int, perJoint: Int?) }`
  - `data class JointDef(name, count: Cond, length: Cond, mode: JoinMode, stock: Stock?, thickness: Cond?, whenCond: Cond?)` (`stock`/`thickness` Pflicht bei `Chosen`)
  - `data class ConsumableDef(name, count: Cond, unit: String /* Standard "Stk" */, whenCond: Cond?)`
  - `data class ToolRef(id: String?, name: String?, whenCond: Cond?)`
  - `data class TextDef(text: String, whenCond: Cond?)` für warnings und notes
  - `data class ExampleDef(inputs: Map<String, JsonPrimitive>, joinType: String?, expectedParts: List<ExpectedPart>)`, `data class ExpectedPart(name, count:Int, length:Int, width:Int, thickness:Int)`
  - `data class ProjectTypeDef(format:Int, id, name, version:Int, description, parameters: List<ParamDef>, joinTypes: List<String>, derived: Map<String, Cond> /* Reihenfolge erhalten */, parts, joints, consumables, tools: List<ToolRef>, warnings: List<TextDef>, notes: List<TextDef>, example: ExampleDef?, sourceJson: String)`
  - `object DefinitionParser { fun parse(json: String): ParseResult }`; `sealed interface ParseResult { data class Ok(val def: ProjectTypeDef); data class Failed(val errors: List<DefError>) }`
  - `object JsonExtract { fun extract(text: String): String? }`

Parser liest per `Json.parseToJsonElement` den Baum und sammelt **alle** Fehler (nicht beim ersten abbrechen). Pflichtfelder: `format` (nur 1 unterstützt → sonst Fehler „Format X wird nicht unterstützt“), `id` (`[a-z0-9-]+`), `name`, `version` ≥ 1, `parameters` (≥1), `joinTypes` (≥1), `parts` (≥1). Formeln werden hier schon mit `ExprParser` geparst; Parse-Fehler → `DefError(path, "Formelfehler an Stelle N: …")`. Ungültiges JSON → ein Fehler mit Pfad `$`. `joints[].join`: String `"chosen"` oder Objekt `{consumable, spacing?|perJoint?, min?}`; beides fehlt/falsch → Fehler.

`JsonExtract.extract`: 1) erster Block ```` ```json … ``` ```` (oder ```` ``` ```` ohne Sprache), dessen Inhalt mit `{` beginnt; 2) sonst Text vom ersten `{` bis zum letzten `}`; 3) sonst `null`.

- [ ] **Step 1: Failing tests**
  - `JsonExtractTest`: Text `"Hier ist dein Typ:\n```json\n{\"a\":1}\n```\nViel Spaß"` → `{"a":1}`; zwei Blöcke → erster; ohne Zaun `"bla {\"a\":{\"b\":2}} bla"` → `{"a":{"b":2}}`; `"kein json"` → `null`.
  - `DefinitionParserTest`: minimale gültige Definition (1 LengthParam, 1 Part) → `Ok`, `def.parts[0].length.src == "B"`; fehlendes `name` und Part ohne `length` → `Failed` mit genau den Pfaden `name` und `parts[0].length`; Formel `"B -"` → Fehler mit Pfad `parts[0].length` und Text enthält `"Formelfehler"`; `"format": 2` → Fehler enthält `"nicht unterstützt"`; `"join": {"consumable":"Schraube 3 × 16","spacing":150}` → `JoinMode.Fixed(…, spacing=150, min=2, perJoint=null)`; kein gültiges JSON → `Failed([DefError("$", …)])`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(core): project type definition parser`.

---

### Task 5: Statische Prüfungen

**Files:**
- Create: `def/StaticChecks.kt`
- Test: `def/StaticChecksTest.kt`

**Interfaces:**
- Consumes: `ProjectTypeDef`, `Catalog`, `Expr.variables()`
- Produces: `object StaticChecks { fun check(def: ProjectTypeDef, reservedIds: Set<String> = emptySet()): List<DefError>; fun derivedOrder(def: ProjectTypeDef): List<String> /* topologisch, wirft bei Zyklus nicht – Zyklus wird in check gemeldet */ }`

Bekannte Variablen = Parameter-Keys ∪ derived-Keys ∪ `join_schrauben, join_taschenloch, join_duebel`. Prüft: unbekannte Variablen (Pfad + Name), doppelte Parameter-Keys, Zyklen in `derived` („Zyklus: a → b → a“), unbekannte Material-IDs (MaterialParam.default, PartDef.material wenn kein Parameter-Key), MaterialParam.default passt zu `kind`, unbekannte Tool-IDs, unbekannte joinTypes, `Chosen`-Joint mit `stock` ohne JoinSpec für einen der angebotenen joinTypes, LengthParam min ≤ default ≤ max, ChoiceParam default ∈ options, `id ∈ reservedIds` → „ID ist bereits durch einen eingebauten Typ belegt“, Part ohne width/thickness und material ist kein Kantholz → Fehler.

- [ ] **Step 1: Failing tests:** je ein Test pro Prüfung mit erwartetem Pfad, z. B. Formel `"Hoehe - 4"` → `DefError("parts[0].length", "unbekannte Variable \"Hoehe\"")`; derived `a="b+1", b="a+1"` → Fehler mit `"Zyklus"`; Tool `"laser"` → Pfad `tools[0].id`; `id="sideboard"` mit `reservedIds=setOf("sideboard")` → Fehler; `joinTypes=["taschenloch"]` + Joint `stock: kantholz` → Fehler. Gültige Minimal-Definition → leere Liste.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(core): static definition checks`.

---

### Task 6: Parameterwerte und Rechenmaschine

**Files:**
- Create: `calc/ParamValues.kt`, `calc/CalcResult.kt`, `calc/Calculator.kt`
- Test: `calc/ParamValuesTest.kt`, `calc/CalculatorTest.kt`

**Interfaces:**
- Consumes: Tasks 2–5.
- Produces:
  - `sealed interface ParamValue { data class Num(val value: Int); data class Mat(val materialId: String?, val customMm: Int?, val kind: MaterialKind) }` (Bool → Num 0/1, Choice → Num)
  - `data class ProjectInput(val values: Map<String, ParamValue>, val joinType: String)`
  - `object ParamValuesCodec { fun encode(input: ProjectInput): String; fun decode(json: String): ProjectInput }`
  - `fun defaults(def: ProjectTypeDef): ProjectInput` (joinType = `def.joinTypes.first()`)
  - `fun reconcile(def: ProjectTypeDef, stored: ProjectInput): ProjectInput` — unbekannte Keys weg, fehlende/typfremde → Default, Material-ID unbekannt → Default, joinType nicht angeboten → erster
  - `data class PartLine(val name: String, val count: Int, val lengthMm: Int, val widthMm: Int, val thicknessMm: Int, val material: String, val note: String?)`
  - `data class ToolLine(val name: String, val note: String?, val inCatalog: Boolean)`
  - `data class ConsumableLine(val name: String, val count: Int, val unit: String)`
  - `data class CalcResult(val parts: List<PartLine>, val tools: List<ToolLine>, val consumables: List<ConsumableLine>, val warnings: List<String>, val notes: List<String>)`
  - `object Calculator { fun calculate(def: ProjectTypeDef, input: ProjectInput): CalcResult }` — wirft nie

Ablauf: Env aus Werten (Material → Stärke), `join_*`-Flags, derived in `derivedOrder`. Pro Eintrag: `when` auswerten (Fehler → Warnung, Eintrag entfällt). Teile: count/length/width/thickness `floor`; `material`: Parameter-Key → dessen Material, sonst Katalog-ID; Kantholz ohne width/thickness → beide = Kantenlänge; Materialtext = Katalogname bzw. `"Platte 17 mm (eigene Stärke)"`. Teile mit count 0 entfallen. Teilmaß ≤ 0 → Teil bleibt, Warnung `"<Teil>: Maß ≤ 0 mm"`. Joints: Anzahl Stellen `floor(count)`, Länge `floor(length)`; Chosen → JoinSpec(joinType, stock), Größe per thickness aus `sizes`; nicht gefunden → Verbrauchsmaterial `"<Joinname> passend zu X mm wählen"` + Warnung `"Für X mm gibt es keine Standardgröße (<Joinname>)"`; Stückzahl je Stelle per `perJoint` oder Zählregel; Tools + extras des JoinSpecs dazu (extras nur einmal, Anzahl 1). Fixed → gleiche Zählregel mit eigenem spacing/min/perJoint. Verbrauchsmaterial gleichen Namens wird summiert; Reihenfolge = erstes Auftreten. Tools: erst baseToolIds, dann Definition, dann Join-Tools; Duplikate (gleiche ID bzw. Name) entfernt; freie Namen `inCatalog=false`. Bereichswarnung für Length/Int außerhalb min/max: `"<Label> liegt außerhalb <min>–<max> mm"` (bei IntParam ohne „mm“). Eval-Fehler in Formeln → Warnung `"Formel in <Pfad>: <Meldung>"`, Eintrag entfällt. warnings/notes mit wahrem `when` (oder ohne) → Texte.

- [ ] **Step 1: Failing tests** (mit Test-Definitionen als JSON-Strings im Test)
  - `ParamValuesTest`: encode/decode Round-Trip; `reconcile` mit Key `"Hoehe"` (umbenannt) → entfernt, `"H"` bekommt Default; `Mat("eiche-99")` → Default-Material; joinType `"taschenloch"` bei `joinTypes=["schrauben","duebel"]` → `"schrauben"`.
  - `CalculatorTest`:
    - Platte 18, Chosen schrauben, 4 Stellen à 400 → Verbrauch `ConsumableLine("Spanplattenschraube 4 × 40", 12, "Stk")`, Tools enthalten Akkuschrauber, Holzbohrer 3 mm, Senker und beginnen mit den 5 Grundwerkzeugen.
    - gleich mit duebel → `Holzdübel 8 × 40` × 12, `Holzleim (1 Flasche)` × 1, Tool „Holzbohrer 8 mm“, kein „Holzbohrer 6 mm“.
    - Fixed `spacing 150` Länge 4800 → 33.
    - Kantholz 70, schrauben, 16 Stellen → `Konstruktionsschraube 6 × 120` × 32.
    - Stärke 35 Platte → Verbrauch `"… passend zu 35 mm wählen"` + Warnung enthält `"35 mm"`.
    - Breite 50 bei min 200 → Warnung `"Breite liegt außerhalb 200–3000 mm"`, Teile trotzdem berechnet.
    - Formel `"B / x"` mit x = 0 → kein Throw, Warnung beginnt mit `"Formel in parts[0].length"`, Teil fehlt.
    - eigene Stärke `Mat(null, 17, PLATTE)` → Teilmaterial `"Platte 17 mm (eigene Stärke)"`, Dicke 17.
    - zwei Verbrauchspositionen gleichen Namens werden summiert.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(core): calculator and parameter values`.

---

### Task 7: Validator (Probe-Rechnung, Beispiel-Abgleich, KI-Feedback)

**Files:**
- Create: `validate/Validator.kt`
- Test: `validate/ValidatorTest.kt`

**Interfaces:**
- Consumes: `DefinitionParser`, `StaticChecks`, `Calculator`, `defaults`
- Produces:
  - `data class PartDiff(val name: String, val expected: ExpectedPart?, val actual: PartLine?)` (ein Feld null = fehlt/zusätzlich)
  - `data class ValidationReport(val def: ProjectTypeDef?, val errors: List<DefError>, val warnings: List<String>, val exampleDiffs: List<PartDiff>, val exampleMissing: Boolean) { val canSave: Boolean /* errors leer */; val needsConfirmation: Boolean /* exampleMissing || exampleDiffs nicht leer */; fun toAiFeedback(): String }`
  - `object Validator { fun validate(text: String, reservedIds: Set<String>): ValidationReport }`

Schritte: `JsonExtract` (null → Fehler `$`: „Kein JSON gefunden“) → `DefinitionParser` → `StaticChecks` → Probe: Defaults, dann alle min/max-Kombinationen der LengthParams (bei mehr als 8 LengthParams stattdessen jeder einzeln auf min und max, Rest Default), je für jeden joinType. Probe-Fehler = Teilmaß ≤ 0 **ohne** dass in dieser Kombination eine Definitions-Warnung (`warnings`) greift, oder eine „Formel in …“-Warnung → `DefError("probe", "<Teil>: Maß ≤ 0 bei B=…, H=…")` (gleiche Meldung nur einmal). Beispiel: `example.inputs` als Werte (fehlende = Default), Abgleich per Teilname, alle vier Zahlen. `toAiFeedback()`: Text beginnt `"Die App hat beim Prüfen deiner Definition folgende Probleme gefunden. Bitte korrigiere sie und gib die komplette Definition erneut als einen JSON-Codeblock aus:"`, danach jede Zeile `- <pfad>: <meldung>` und Beispiel-Abweichungen `- Beispiel, Teil "<name>": erwartet 2× 550×400×18, berechnet 2× 532×400×18`.

- [ ] **Step 1: Failing tests:** Definition mit Teil `length: "B - 300"`, B min 200 → `errors` enthält Eintrag mit Pfad `probe` und `"B=200"`; gleiche Definition mit Warnung `when: "B < 300"` → kein Probe-Fehler; falsches `expectedParts`-Maß → `exampleDiffs.size == 1`, `canSave == true`, `needsConfirmation == true`; fehlendes example → `exampleMissing`; `toAiFeedback()` enthält Pfad und Meldung jedes Fehlers; Text mit Prosa + Codeblock wird geprüft wie reines JSON.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(core): import validator`.

---

### Task 8: Eingebaute Definitionen Sideboard und Nachtschrank

**Files:**
- Create: `core/src/main/resources/projecttypes/sideboard.json`, `nachtschrank.json`, `builtin/BuiltinTypes.kt`
- Test: `builtin/KorpusTest.kt`

**Interfaces:**
- Produces: `object BuiltinTypes { val all: List<ProjectTypeDef>; val ids: Set<String>; fun get(id: String): ProjectTypeDef? }` (lädt `projecttypes/*.json` per Classloader; Liste der Dateinamen fest im Code: `sideboard`, `nachtschrank`, `werkbank` – fehlende Datei wird übersprungen, bis Task 9 sie liefert)

Beide Dateien gleich aufgebaut (Regeln Spec „Korpus“), nur Defaults verschieden (Sideboard B1600 H800 T400 n1 tueren2; Nachtschrank B450 H550 T400 n1 tueren1; beide sockel 0, s `multiplex-18`, r `hdf-3`). Parameter-Keys: `B`, `H`, `T` (length), `n` (int 0–6), `tueren` (choice 0/1/2), `sockel` (length 0–200), `s` (material platte), `r` (material rueckwand). min/max: B 200–3000, H 200–2400, T 150–800. joinTypes `["schrauben","taschenloch","duebel"]`. derived: `hk = H - sockel` (Korpushöhe), `innenB = B - 2*s`, `th = hk - 4` (Türhöhe), `topf = if(th <= 900, 2, if(th <= 1600, 3, 4))`. Teile: Seitenwand, Boden/Deckel, Fachboden (`when n > 0`), Rückwand (material `r`, Länge `hk`, Breite `B`), Tür (1 Tür: Breite `B - 4`; 2 Türen: `floor((B - 7) / 2)`; via zwei Teile mit `when`), Sockelblende vorn/hinten (`B`×`sockel`, 2), Sockelblende seitlich (`T - 2*s`×`sockel`, 2) jeweils `when sockel > 0`. Joints: Boden/Deckel an Seitenwand (4 × T, chosen, platte, s); Sockelecken (4 × sockel, chosen, `when sockel > 0`); Rückwand (1 × `2*hk + 2*B`, fixed `Schraube 3 × 16`, spacing 150); Sockel an Boden (fixed `Schraube 4 × 30`, perJoint 8, count 1, `when sockel > 0`). Verbrauch: Bodenträger `4*n`, Topfband mit Montageplatte `tueren*topf`, Schraube 3,5 × 16 `tueren*topf*4`, Griff `tueren`. Tools: forstner-35 (`tueren > 0`), bohrer-5 + lochreihenschablone (`n > 0`). Warnungen: `innenB <= 0` „Breite zu klein für die Materialstärke“; `n > 0 and (hk - 2*s) / (n + 1) < 100` „Fachabstand unter 100 mm“; `join_duebel and s < 12` „Platte zu dünn für Dübel“. Notes: „Gesamttiefe = T + Rückwandstärke (Rückwand aufgesetzt)“. example = die Testwerte unten.

- [ ] **Step 1: Failing tests** (`Calculator.calculate(BuiltinTypes.get("sideboard")!!, defaults(it))`):
  - Sideboard Defaults → Teile genau: `Seitenwand 2× 800×400×18`, `Boden/Deckel 2× 1564×400×18`, `Fachboden 1× 1562×380×18`, `Rückwand 1× 800×1600×3` (Material „HDF 3 mm“), `Tür 2× 796×796×18`. Verbrauch: `Spanplattenschraube 4 × 40` 12, `Schraube 3 × 16` 33, `Bodenträger` 4, `Topfband mit Montageplatte` 4, `Schraube 3,5 × 16` 16, `Griff` 2. Tools enthalten Forstnerbohrer 35 mm, Holzbohrer 5 mm.
  - Sideboard mit sockel 100 → Seitenwand 700, Rückwand 700×1600, Tür 696×796, `Sockelblende vorn/hinten 2× 1600×100×18`, `Sockelblende seitlich 2× 364×100×18`; Verbrauch Schrauben 4 × 40 = 12 + 8 = 20, `Schraube 4 × 30` 8, Rückwand `floor((1400+3200)/150)+1 = 31`.
  - Nachtschrank Defaults → `Seitenwand 2× 550×400×18`, `Boden/Deckel 2× 414×400×18`, `Fachboden 1× 412×380×18`, `Rückwand 1× 550×450×3`, `Tür 1× 546×446×18`, Topfband 2.
  - Nachtschrank mit duebel → `Holzdübel 8 × 40` 12 und `Holzleim (1 Flasche)`.
  - `Validator.validate(json, emptySet())` für beide Dateien: `errors` leer, `exampleDiffs` leer, `exampleMissing == false`.
- [ ] **Step 2:** Run → FAIL. **Step 3:** JSON-Dateien und `BuiltinTypes` schreiben. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(core): built-in sideboard and nightstand`.

---

### Task 9: Eingebaute Definition Werkbank

**Files:**
- Create: `core/src/main/resources/projecttypes/werkbank.json`
- Test: `builtin/WerkbankTest.kt`

Parameter: `L` 1800 (600–3000), `B` 700 (400–1200), `H` 900 (600–1100), `q` material kantholz default `kantholz-70`, `p` material platte default `leimholz-27`, `ue` 50 (0–200), `ablage` bool true, `zu` length 150 (50–400, „Höhe untere Zarge“). joinTypes `["schrauben","duebel"]`. derived `lz = L - 2*ue - 2*q`, `qz = B - 2*ue - 2*q`. Teile: Bein 4 (`H - p`, material q), Längszarge oben 2 (`lz`), Querzarge oben 2 (`qz`), Längszarge unten 2 / Querzarge unten 2 (`when ablage`), Arbeitsplatte 1 (`L`×`B`, material p), Ablageplatte 1 (`L - 2*ue`×`B - 2*ue`, material `multiplex-18`, note „an den Beinen ausklinken“, `when ablage`). Joints: Zargen oben an Bein (8 × q, chosen, kantholz, q), unten (8 × q, `when ablage`). Fixed: Ablage auf Längszarge (2 × lz, `Schraube 4 × 40`, spacing 300, `when ablage`), auf Querzarge (2 × qz, gleich). Verbrauch: `Stahlwinkel mit Langloch` 8, `Schraube 4 × 20` 32. Warnungen: `lz <= 0 or qz <= 0` „Gestell zu klein für Kantholz und Überstand“. Notes: „Untere Zarge auf <zu> mm Höhe montieren“ – Notes sind Festtext; daher Text „Untere Zarge auf der eingestellten Höhe montieren“ (`when ablage`), „Platte mit Langlochwinkeln befestigen, damit das Holz arbeiten kann“.

- [ ] **Step 1: Failing tests:** Defaults → `Bein 4× 873×70×70` (Material „Kantholz 70×70“), `Längszarge oben 2× 1560×70×70`, `Querzarge oben 2× 460×70×70`, `Längszarge unten 2× 1560`, `Querzarge unten 2× 460`, `Arbeitsplatte 1× 1800×700×27`, `Ablageplatte 1× 1700×600×18`; Verbrauch `Konstruktionsschraube 6 × 120` 32, `Schraube 4 × 40` 16 (2×6 + 2×2), `Stahlwinkel mit Langloch` 8, `Schraube 4 × 20` 32. `ablage=false` → keine unteren Zargen, Konstruktionsschrauben 16, keine `Schraube 4 × 40`. duebel → `Holzdübel 10 × 60` 32, Tool „Holzbohrer 10 mm“. `kantholz-45` → `Konstruktionsschraube 6 × 100`. Validator ohne Fehler und Abweichungen.
- [ ] **Step 2–4:** FAIL → JSON schreiben → PASS.
- [ ] **Step 5:** Commit `feat(core): built-in workbench`.

---

### Task 10: Prompt-Generator

**Files:**
- Create: `prompt/PromptGenerator.kt`, `core/src/main/resources/prompt/format.md`
- Test: `prompt/PromptGeneratorTest.kt`

**Interfaces:**
- Produces: `object PromptGenerator { fun generate(): String }`

Aufbau (Deutsch, in dieser Reihenfolge): Aufgabe („Du erstellst eine Projekttyp-Definition für die App Woodplanner …“); Inhalt von `format.md` (Felder, Parametertypen, Formelsprache, Zählregel, join-Varianten, `join_*`-Variablen, Rundung – inhaltlich = Spec-Abschnitte „Projekttyp-Format“ und „Präzisierungen“); Kataloge als Listen `id – Name` (Materialien mit Art und Stärke, Werkzeuge, Verbindungsarten mit erlaubtem stock); Regeln: Maße in mm, Außenmaße als Parameter, Materialstärke abziehen, `example` mit von Hand nachgerechneten Werten **Pflicht**, Antwort **nur** ein ```json-Codeblock; vollständiges `nachtschrank.json` als Beispiel; letzte Zeile genau `Mein Werkstück: `.

- [ ] **Step 1: Failing tests:** enthält jede `Catalog.materials`-ID, jede Tool-ID, jede joinType-ID; enthält `"if(Bedingung, a, b)"` bzw. Funktionsliste `min, max, floor, ceil, round, if`; `JsonExtract.extract(prompt)` liefert das Nachtschrank-JSON und `Validator.validate(it, emptySet()).errors` ist leer; `prompt.endsWith("Mein Werkstück: ")`.
- [ ] **Step 2–4:** FAIL → Implement → PASS.
- [ ] **Step 5:** Commit `feat(core): AI prompt generator`.

---

### Task 11: Android-App-Gerüst und CI-Build

**Files:**
- Create: `app/build.gradle.kts`, `app/src/main/AndroidManifest.xml`, `app/src/main/kotlin/de/woodplanner/app/MainActivity.kt`, `ui/theme/Theme.kt`, `ui/Nav.kt`, `app/src/main/res/values/strings.xml`, Icon (Vektor, Säge/Brett schlicht)
- Modify: `.github/workflows/ci.yml` (Job `app`)
- Test: CI-Schritt

**Interfaces:**
- Produces: Navigationsrouten `projects`, `typePicker`, `params/{projectId}`, `result/{projectId}`, `types`, `import` (Composable-Funktionen kommen in Tasks 13–14; hier Platzhalter-Screens mit Titel).

Manifest: kein `<uses-permission>`. `app` hängt von `project(":core")` ab. Material 3, große Typografie (bodyLarge ≥ 18 sp) für Werkstattlesbarkeit.

- [ ] **Step 1:** CI-Job `app`: `actions/setup-java` 17, `android-actions/setup-android@v3`, dann `./gradlew :app:assembleDebug :app:testDebugUnitTest`, danach Schritt, der fehlschlägt, wenn `app/build/intermediates/merged_manifest/debug/**/AndroidManifest.xml` `android.permission.INTERNET` enthält (`! grep -r INTERNET …`). APK als Artefakt hochladen.
- [ ] **Step 2:** Gerüst schreiben.
- [ ] **Step 3:** Lokal: `./gradlew :core:test` → PASS (app wird ohne SDK nicht eingebunden). Push; CI-Job `app` → grün. (Lokal mit SDK: `./gradlew :app:assembleDebug` → `BUILD SUCCESSFUL`.)
- [ ] **Step 4:** Commit `feat(app): android skeleton and CI build`.

---

### Task 12: Datenhaltung (Room + Repositories)

**Files:**
- Create: `app/src/main/kotlin/de/woodplanner/app/data/{ProjectEntity.kt, CustomTypeEntity.kt, Daos.kt, AppDatabase.kt, ProjectRepository.kt, ProjectTypeRepository.kt}`
- Test: `app/src/test/kotlin/de/woodplanner/app/data/RepositoryTest.kt` (Robolectric, In-Memory-DB)

**Interfaces:**
- Consumes: `BuiltinTypes`, `DefinitionParser`, `Validator`, `ParamValuesCodec`, `defaults`, `reconcile`
- Produces:
  - `ProjectEntity(id: Long = 0 @PrimaryKey(autoGenerate), name: String, typeId: String, inputJson: String, createdAt: Long, updatedAt: Long)`
  - `CustomTypeEntity(id: String @PrimaryKey, json: String, version: Int, importedAt: Long)`
  - `data class TypeEntry(val def: ProjectTypeDef, val builtin: Boolean)`
  - `class ProjectTypeRepository(dao) { fun types(): Flow<List<TypeEntry>> /* eingebaute zuerst, dann eigene nach Name */; suspend fun get(id: String): TypeEntry?; suspend fun save(report: ValidationReport) /* nur wenn canSave; gleiche ID ersetzt */; suspend fun projectCount(typeId: String): Int; suspend fun delete(typeId: String) /* löscht Projekte mit */ }`
  - `class ProjectRepository(dao, types) { fun projects(): Flow<List<ProjectEntity>> /* updatedAt absteigend */; suspend fun create(name: String, typeId: String): Long /* mit defaults */; suspend fun load(id: Long): Pair<ProjectTypeDef, ProjectInput>? /* reconcile angewendet */; suspend fun update(id: Long, input: ProjectInput); suspend fun rename(id: Long, name: String); suspend fun delete(id: Long) }`
  - App-weiter Zugriff: `class AppContainer(context)` in `WoodplannerApp : Application` (manuelle DI).

Eingebaute Typen werden nie in die DB geschrieben; `save` mit eingebauter ID ist durch `Validator(reservedIds = BuiltinTypes.ids)` ausgeschlossen. Eigene Typen werden beim Lesen mit `DefinitionParser` geparst; nicht parsebare Einträge werden übersprungen.

- [ ] **Step 1: Failing tests:** create → load liefert Defaults; update/load Round-Trip; eigenen Typ speichern, Projekt anlegen, neue Version mit umbenanntem Parameter speichern → `load` liefert reconciled Input ohne Absturz; `delete(typeId)` entfernt Typ und dessen Projekte; `types()` listet 3 eingebaute + eigene.
- [ ] **Step 2–4:** FAIL → Implement → PASS (CI `:app:testDebugUnitTest`).
- [ ] **Step 5:** Commit `feat(app): room storage and repositories`.

---

### Task 13: Projekt-Screens (Liste, Typwahl, Parameter, Ergebnis)

**Files:**
- Create: `app/src/main/kotlin/de/woodplanner/app/ui/projects/{ProjectListScreen.kt, TypePickerScreen.kt, ParamsScreen.kt, ParamsViewModel.kt, ResultScreen.kt}`, `ui/common/MmInput.kt`
- Test: `app/src/test/kotlin/de/woodplanner/app/ui/ParamsViewModelTest.kt`, `MmInputTest.kt`

**Interfaces:**
- Consumes: Repositories aus Task 12, `Calculator`, `Catalog`
- Produces:
  - `fun parseMm(text: String): Int?` (nur Ziffern, optional umgebende Leerzeichen; `"18,5"`, `""`, `"abc"`, `"-5"` → null)
  - `class ParamsViewModel(projectId, repos) { val state: StateFlow<ParamsState>; fun onText(key: String, text: String); fun onMaterial(key: String, value: ParamValue.Mat); fun onJoinType(id: String) }`, `data class ParamsState(val def: ProjectTypeDef, val texts: Map<String, String>, val fieldErrors: Map<String, String>, val input: ProjectInput, val result: CalcResult)`

Verhalten: Formular wird aus `def.parameters` erzeugt (Length/Int: Zahlenfeld mit „mm“; Bool: Schalter; Choice: Segment-Buttons; Material: Auswahl aus `Catalog.materials` passender `kind` plus „Eigene Stärke…“ mit Zahlenfeld), plus Auswahl Verbindungsart (nur `def.joinTypes`). Ungültige Eingabe → `fieldErrors[key] = "Bitte ganze Millimeter eingeben"`, `input` behält letzten gültigen Wert. Jede gültige Änderung → sofort `Calculator` + `ProjectRepository.update`. Live-Zusammenfassung unter dem Formular: „N Bauteile · M Warnungen“. Ergebnis-Screen: Tabs Bauteile / Werkzeug / Material; Bauteil-Zeile `Name  Anzahl×  Länge × Breite × Stärke  Material`, Note darunter klein; Warnungen oben in Fehlerfarbe, Hinweise darunter neutral; Werkzeuge mit `inCatalog=false` mit Zusatz „(nicht im Katalog)“. Projektliste: Name, Typname, Datum; „+ Neues Projekt“ → Typwahl → Name (Standard = Typname) → Parameter. Eigene Typen in Typwahl mit Kennzeichen „Eigener Typ“. Umbenennen/Löschen per Menü, Löschen mit Bestätigung.

- [ ] **Step 1: Failing tests:** `parseMm("18,5") == null`, `parseMm(" 450 ") == 450`, `parseMm("") == null`; ViewModel: `onText("B", "abc")` → `fieldErrors["B"] == "Bitte ganze Millimeter eingeben"` und `input.values["B"] == Num(1600)`; `onText("B", "1200")` → `result.parts.first { it.name == "Boden/Deckel" }.lengthMm == 1164`; `onJoinType("duebel")` → Verbrauch enthält „Holzdübel 8 × 40“.
- [ ] **Step 2–4:** FAIL → Implement → PASS.
- [ ] **Step 5:** Commit `feat(app): project screens`.

---

### Task 14: Projekttypen verwalten, KI-Import, Export

**Files:**
- Create: `app/src/main/kotlin/de/woodplanner/app/ui/types/{TypesScreen.kt, ImportScreen.kt, ImportViewModel.kt}`
- Test: `app/src/test/kotlin/de/woodplanner/app/ui/ImportViewModelTest.kt`

**Interfaces:**
- Consumes: `PromptGenerator`, `Validator`, `ProjectTypeRepository`, `BuiltinTypes.ids`, `Calculator`, `defaults`
- Produces: `class ImportViewModel(repo) { val state: StateFlow<ImportState>; fun onText(text: String); fun validate(); fun confirmAndSave(): Boolean; fun aiFeedback(): String }`, `data class ImportState(val text: String, val report: ValidationReport?, val preview: CalcResult?, val saved: Boolean)`

Verhalten:
- **Typen-Screen:** Liste aller Typen (Kennzeichen „Eingebaut“/„Eigener Typ“). Aktionen: „Prompt kopieren“ (`PromptGenerator.generate()` in die Zwischenablage, Snackbar „Prompt kopiert – füge ihn bei deiner KI ein“), „Einfügen“ (öffnet Import-Screen mit Zwischenablage-Inhalt), „Datei importieren“ (`ActivityResultContracts.OpenDocument`, MIME `application/json`, `*/*`) → Import-Screen mit Dateiinhalt, „Exportieren“ je Typ (`CreateDocument("application/json")`, Dateiname `<id>.woodtype.json`, Inhalt `sourceJson`) und „Teilen“ (`ACTION_SEND` text/plain), „Löschen“ nur für eigene Typen; bei `projectCount > 0` Dialog „Zu diesem Typ gibt es N Projekte. Sie werden mitgelöscht.“
- **Import-Screen:** Textfeld (vorbefüllt), „Prüfen“. Anzeige: Fehler (Pfad + Meldung) mit Knopf „Fehler für KI kopieren“ (`report.toAiFeedback()`), Warnungen, Beispiel-Abweichungen als Tabelle erwartet/berechnet, Vorschau-Stückliste (`Calculator` mit `defaults`). „Speichern“ nur bei `canSave`; bei `needsConfirmation` erst Dialog „Das Beispiel der KI stimmt nicht mit der Berechnung überein (oder fehlt). Trotzdem speichern?“. Gleiche ID wie vorhandener eigener Typ → Hinweis „Ersetzt Version X durch Version Y“.

- [ ] **Step 1: Failing tests:** Text = Prosa + Codeblock einer gültigen Definition → nach `validate()` `report.canSave` und `preview != null`; Definition mit `id: "sideboard"` → `canSave == false`, Fehler enthält „eingebauten Typ“; Beispiel falsch → `report.needsConfirmation == true`; anschließend `confirmAndSave()` (Aufruf nach dem Bestätigungsdialog) → `true`, `saved == true`, `repo.get(id) != null`; `aiFeedback()` beginnt mit „Die App hat beim Prüfen“.
- [ ] **Step 2–4:** FAIL → Implement → PASS.
- [ ] **Step 5:** Commit `feat(app): project type management and AI import`.

---

### Task 15: README und Abschlussprüfung

**Files:**
- Create: `README.md` (Deutsch: Was die App kann, Bauen mit `./gradlew :core:test` / `./gradlew :app:assembleDebug`, APK aus CI-Artefakt, Anleitung „Neuen Projekttyp mit KI erstellen“ in 5 Schritten, Verweis auf Spec)

- [ ] **Step 1:** README schreiben.
- [ ] **Step 2:** Run `./gradlew :core:test` → alle Tests PASS; CI beider Jobs grün.
- [ ] **Step 3:** Commit `docs: README`.
