package de.woodplanner.core.calc

import de.woodplanner.core.catalog.MaterialKind
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class CalculatorTest {
    private val B = """{"key":"B","label":"Breite","type":"length","default":1600,"min":200,"max":3000}"""
    private val S = """{"key":"s","label":"Material","type":"material","kind":"platte","default":"multiplex-18"}"""
    private val X = """{"key":"x","label":"X","type":"int","default":2,"min":0,"max":9}"""
    private val Q = """{"key":"q","label":"Kantholz","type":"material","kind":"kantholz","default":"kantholz-70"}"""
    private val BRETT = """{"name":"Brett","count":"2","length":"B","width":"300","thickness":"s","material":"s"}"""

    private fun plattenJoint(count: String = "4", length: String = "400") =
        """{"name":"J","count":"$count","length":"$length","join":"chosen","stock":"platte","thickness":"s"}"""

    private fun plattenDef(joints: String = plattenJoint(), parts: String = BRETT, extra: String = "") =
        testDef(params = "$B,$S,$X", parts = parts, joints = joints, consumables = extra)

    private fun calc(def: de.woodplanner.core.def.ProjectTypeDef, join: String = "schrauben", vararg v: Pair<String, ParamValue>) =
        Calculator.calculate(def, defaults(def).let { it.copy(joinType = join, values = it.values + v) })

    @Test fun schraubenOnPlatte() {
        val r = calc(plattenDef())
        assertEquals(listOf(ConsumableLine("Spanplattenschraube 4 × 40", 12, "Stk")), r.consumables)
        val names = r.tools.map { it.name }
        assertEquals(
            listOf("Maßband/Zollstock", "Anschlagwinkel", "Bleistift", "Handkreissäge mit Führungsschiene", "Schleifpapier/Schleifer"),
            names.take(5),
        )
        assertTrue(names.containsAll(listOf("Akkuschrauber", "Holzbohrer 3 mm", "Senker")))
        assertEquals("oder Zuschnitt im Baumarkt", r.tools[3].note)
        assertTrue(r.tools.all { it.inCatalog })
        assertEquals(emptyList<String>(), r.warnings)
    }

    @Test fun duebelOnPlatte() {
        val r = calc(plattenDef(), "duebel")
        assertEquals(
            listOf(ConsumableLine("Holzdübel 8 × 40", 12, "Stk"), ConsumableLine("Holzleim (1 Flasche)", 1, "Stk")),
            r.consumables,
        )
        val names = r.tools.map { it.name }
        assertTrue("Holzbohrer 8 mm" in names)
        assertFalse("Holzbohrer 6 mm" in names)
        assertEquals(names.size, names.toSet().size)
    }

    @Test fun extrasAppearOnlyOnce() {
        val r = calc(plattenDef(joints = plattenJoint() + "," + plattenJoint()), "duebel")
        assertEquals(1, r.consumables.count { it.name == "Holzleim (1 Flasche)" })
        assertEquals(24, r.consumables.first { it.name == "Holzdübel 8 × 40" }.count)
    }

    @Test fun fixedSpacing() {
        val j = """{"name":"R","count":"1","length":"4800","join":{"consumable":"Schraube 3 × 16","spacing":150}}"""
        val r = calc(plattenDef(joints = j))
        assertEquals(listOf(ConsumableLine("Schraube 3 × 16", 33, "Stk")), r.consumables)
    }

    @Test fun fixedPerJointWinsOverSpacing() {
        val j = """{"name":"R","count":"3","length":"4800","join":{"consumable":"Nagel","spacing":150,"perJoint":2}}"""
        assertEquals(listOf(ConsumableLine("Nagel", 6, "Stk")), calc(plattenDef(joints = j)).consumables)
    }

    @Test fun kantholzSchrauben() {
        val d = testDef(
            params = Q,
            joinTypes = """["schrauben","duebel"]""",
            parts = """{"name":"Bein","count":"4","length":"800","material":"q"}""",
            joints = """{"name":"Z","count":"16","length":"70","join":"chosen","stock":"kantholz","thickness":"q"}""",
        )
        val r = calc(d)
        assertEquals(listOf(ConsumableLine("Konstruktionsschraube 6 × 120", 32, "Stk")), r.consumables)
        assertTrue("Holzbohrer 4 mm" in r.tools.map { it.name })
        assertEquals(PartLine("Bein", 4, 800, 70, 70, "Kantholz 70×70", null), r.parts.single())
    }

    @Test fun kantholzDuebelDrillFromSize() {
        val d = testDef(
            params = Q,
            joinTypes = """["schrauben","duebel"]""",
            parts = """{"name":"Bein","count":"4","length":"800","material":"q"}""",
            joints = """{"name":"Z","count":"16","length":"70","join":"chosen","stock":"kantholz","thickness":"q"}""",
        )
        val r = calc(d, "duebel")
        assertTrue("Holzbohrer 10 mm" in r.tools.map { it.name })
        assertEquals(32, r.consumables.first { it.name == "Holzdübel 10 × 60" }.count)
    }

    @Test fun thicknessWithoutStandardSize() {
        val r = calc(plattenDef(), "schrauben", "s" to ParamValue.Mat(null, 35, MaterialKind.PLATTE))
        assertEquals(listOf(ConsumableLine("Spanplattenschraube passend zu 35 mm wählen", 12, "Stk")), r.consumables)
        assertTrue(r.warnings.any { "35 mm" in it })
        assertEquals("Für 35 mm gibt es keine Standardgröße (Spanplattenschraube)", r.warnings.single())
    }

    @Test fun joinNotAvailableForStock() {
        val d = testDef(
            params = Q,
            joinTypes = """["taschenloch"]""",
            parts = """{"name":"Bein","count":"4","length":"800","material":"q"}""",
            joints = """{"name":"Z","count":"4","length":"70","join":"chosen","stock":"kantholz","thickness":"q"}""",
        )
        val r = calc(d, "taschenloch")
        assertEquals(listOf("Verbindungsart taschenloch ist für kantholz nicht verfügbar"), r.warnings)
        assertTrue(r.consumables.isEmpty())
    }

    @Test fun rangeWarningAndPartsStillComputed() {
        val r = calc(plattenDef(), "schrauben", "B" to ParamValue.Num(50))
        assertEquals(listOf("Breite liegt außerhalb 200–3000 mm"), r.warnings)
        assertEquals(1, r.parts.size)
        assertEquals(50, r.parts[0].lengthMm)
    }

    @Test fun intRangeWarningHasNoUnit() {
        val r = calc(plattenDef(), "schrauben", "x" to ParamValue.Num(20))
        assertEquals(listOf("X liegt außerhalb 0–9"), r.warnings)
    }

    @Test fun divisionByZeroDoesNotThrow() {
        val d = testDef(
            params = "$B,${X.replace("\"default\":2", "\"default\":0")}",
            parts = """{"name":"Teil","count":"1","length":"B / x","width":"10","thickness":"18"}""",
        )
        val r = calc(d)
        assertTrue(r.parts.isEmpty())
        assertTrue(r.warnings.single().startsWith("Formel in parts[0].length"), r.warnings.toString())
    }

    @Test fun failedDerivedMakesDependentsFailSeparately() {
        val d = testDef(
            params = "$B,${X.replace("\"default\":2", "\"default\":0")}",
            derived = """{"a":"B / x"}""",
            parts = """{"name":"Teil","count":"1","length":"a","width":"10","thickness":"18"}""",
        )
        val r = calc(d)
        assertTrue(r.parts.isEmpty())
        assertEquals(2, r.warnings.size)
        assertTrue(r.warnings[0].startsWith("Formel in derived.a"))
        assertTrue(r.warnings[1].startsWith("Formel in parts[0].length"))
    }

    @Test fun customThickness() {
        val r = calc(plattenDef(), "schrauben", "s" to ParamValue.Mat(null, 17, MaterialKind.PLATTE))
        assertEquals(PartLine("Brett", 2, 1600, 300, 17, "Platte 17 mm (eigene Stärke)", null), r.parts.single())
    }

    @Test fun catalogMaterialLabel() {
        assertEquals("Multiplex 18 mm", calc(plattenDef()).parts.single().material)
    }

    @Test fun consumablesWithSameNameAreSummed() {
        val c = """{"name":"Schraube","count":"3","unit":"Stk"},{"name":"Schraube","count":"4.9","unit":"Stk"},{"name":"Leim","count":"0","unit":"Stk"}"""
        val r = calc(plattenDef(joints = "", extra = c))
        assertEquals(listOf(ConsumableLine("Schraube", 7, "Stk")), r.consumables)
    }

    @Test fun whenFalseDropsEntryAndZeroCountDropsPart() {
        val parts = """{"name":"A","count":"1","length":"10","width":"10","thickness":"5","when":"x > 5"},
            {"name":"B","count":"0","length":"10","width":"10","thickness":"5"},
            {"name":"C","count":"1","length":"10","width":"10","thickness":"5","when":"x == 2","note":"Hinweis"}"""
        val r = calc(plattenDef(joints = "", parts = parts))
        assertEquals(listOf("C"), r.parts.map { it.name })
        assertEquals("Hinweis", r.parts[0].note)
        assertEquals("", r.parts[0].material)
    }

    @Test fun nonPositiveDimensionKeepsPartWithWarning() {
        val parts = """{"name":"Boden","count":"1","length":"B - 2000","width":"10","thickness":"5"}"""
        val r = calc(plattenDef(joints = "", parts = parts))
        assertEquals(1, r.parts.size)
        assertEquals("Boden: Maß ≤ 0 mm", r.warnings.single())
    }

    @Test fun derivedUsedInOrderAndJoinFlags() {
        val d = testDef(
            params = "$B,$S",
            derived = """{"c":"b2 + 1","b2":"B - 2*s"}""",
            parts = """{"name":"Boden","count":"1","length":"c","width":"10","thickness":"s","material":"s"}""",
            warnings = """{"when":"join_duebel and s < 20","text":"Dübel dünn"},{"when":"join_schrauben","text":"Schrauben"}""",
            notes = """{"text":"Gesamttiefe"},{"text":"nie","when":"0"}""",
        )
        val r = calc(d, "duebel")
        assertEquals(1565, r.parts.single().lengthMm)
        assertEquals(listOf("Dübel dünn"), r.warnings)
        assertEquals(listOf("Gesamttiefe"), r.notes)
    }

    @Test fun toolOrderAndDedupe() {
        val d = testDef(
            params = "$B,$S",
            parts = BRETT,
            joints = plattenJoint(),
            tools = """{"id":"bohrer-5"},{"id":"akkuschrauber"},{"name":"Japansäge"},{"name":"Japansäge"},{"id":"zwingen","when":"B > 5000"},{"id":"massband"}""",
        )
        val r = calc(d)
        assertEquals(
            listOf(
                "Maßband/Zollstock", "Anschlagwinkel", "Bleistift", "Handkreissäge mit Führungsschiene", "Schleifpapier/Schleifer",
                "Holzbohrer 5 mm", "Akkuschrauber", "Japansäge", "Holzbohrer 3 mm", "Senker",
            ),
            r.tools.map { it.name },
        )
        assertEquals(ToolLine("Japansäge", null, false), r.tools[7])
    }

    @Test fun incompleteInputUsesDefaults() {
        val d = plattenDef()
        val r = Calculator.calculate(d, ProjectInput(emptyMap(), "unbekannt"))
        assertEquals(1600, r.parts.single().lengthMm)
        assertEquals(12, r.consumables.single().count)
    }

    @Test fun wrongTypedValueUsesDefault() {
        val r = Calculator.calculate(plattenDef(), ProjectInput(mapOf("B" to ParamValue.Mat("hdf-3", null, MaterialKind.RUECKWAND)), "schrauben"))
        assertEquals(1600, r.parts.single().lengthMm)
    }
}
