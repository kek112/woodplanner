package de.woodplanner.core.def

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class StaticChecksTest {
    private fun def(
        id: String = "test",
        params: String = """{"key":"B","label":"Breite","type":"length","default":450,"min":200,"max":1200}""",
        joinTypes: String = """["schrauben"]""",
        derived: String = "{}",
        part: String = """{"name":"Brett","count":"2","length":"B","width":"100","thickness":"18"}""",
        joints: String = "[]",
        tools: String = "[]",
        warnings: String = "[]",
        example: String? = null,
    ): ProjectTypeDef {
        val ex = if (example != null) ""","example":$example""" else ""
        val json = """{"format":1,"id":"$id","name":"T","version":1,
            "parameters":[$params],"joinTypes":$joinTypes,"derived":$derived,
            "parts":[$part],"joints":$joints,"tools":$tools,"warnings":$warnings$ex}"""
        return when (val r = DefinitionParser.parse(json)) {
            is ParseResult.Ok -> r.def
            is ParseResult.Failed -> error("Parser: ${r.errors}")
        }
    }

    private fun check(d: ProjectTypeDef, reserved: Set<String> = emptySet()) = StaticChecks.check(d, reserved)

    @Test fun validMinimal() = assertEquals(emptyList<DefError>(), check(def()))

    @Test fun unknownVariable() {
        val e = check(def(part = """{"name":"Brett","count":"2","length":"Hoehe - 4","width":"100","thickness":"18"}"""))
        assertEquals(listOf(DefError("parts[0].length", "unbekannte Variable \"Hoehe\"")), e)
    }

    @Test fun joinVariablesAndDerivedAreKnown() {
        val d = def(
            derived = """{"innen":"B - 2"}""",
            part = """{"name":"Brett","count":"join_schrauben + 1","length":"innen","width":"100","thickness":"18"}""",
        )
        assertEquals(emptyList<DefError>(), check(d))
    }

    @Test fun unknownVariableInWarningAndDerived() {
        val e = check(def(derived = """{"x":"Q"}""", warnings = """[{"text":"w","when":"Z > 1"}]"""))
        assertEquals(setOf("derived.x", "warnings[0].when"), e.map { it.path }.toSet())
    }

    @Test fun duplicateParamKeys() {
        val p = """{"key":"B","label":"a","type":"length","default":450,"min":200,"max":1200}"""
        assertTrue(check(def(params = "$p,$p")).any { it.path == "parameters[1].key" && "doppelt" in it.message })
    }

    @Test fun cycle() {
        val e = check(def(derived = """{"a":"b+1","b":"a+1"}"""))
        assertEquals(1, e.count { "Zyklus" in it.message })
        assertTrue(e.any { "Zyklus: a → b → a" == it.message })
    }

    @Test fun derivedOrderDependenciesFirst() {
        val d = def(derived = """{"a":"b+1","b":"B+1","c":"a+b"}""")
        assertEquals(listOf("b", "a", "c"), StaticChecks.derivedOrder(d))
    }

    @Test fun derivedOrderWithCycle() {
        val d = def(derived = """{"a":"b+1","b":"a+1","c":"B"}""")
        assertEquals(listOf("c", "a", "b"), StaticChecks.derivedOrder(d))
    }

    @Test fun unknownMaterialParamDefaultAndKind() {
        val m = """{"key":"M","label":"Mat","type":"material","kind":"platte","default":"%s"}"""
        val b = """{"key":"B","label":"B","type":"length","default":450,"min":200,"max":1200},"""
        val e1 = check(def(params = b + m.format("gold-1")))
        assertEquals(listOf("parameters[1].default"), e1.map { it.path })
        val e2 = check(def(params = b + m.format("kantholz-45")))
        assertEquals(listOf("parameters[1].default"), e2.map { it.path })
        assertEquals(emptyList<DefError>(), check(def(params = b + m.format("multiplex-18"))))
    }

    @Test fun partMaterial() {
        val e = check(def(part = """{"name":"Brett","count":"2","length":"B","width":"100","thickness":"18","material":"gold"}"""))
        assertEquals(listOf("parts[0].material"), e.map { it.path })
        val m = """{"key":"M","label":"Mat","type":"material","kind":"platte","default":"multiplex-18"}"""
        val ok = check(def(params = """{"key":"B","label":"B","type":"length","default":450,"min":200,"max":1200},$m""",
            part = """{"name":"Brett","count":"2","length":"B","width":"100","thickness":"18","material":"M"}"""))
        assertEquals(emptyList<DefError>(), ok)
    }

    @Test fun missingWidthNeedsKantholz() {
        val e = check(def(part = """{"name":"Latte","count":"2","length":"B","material":"multiplex-18"}"""))
        assertEquals(listOf("parts[0].width"), e.map { it.path })
        assertEquals("Breite darf nur bei Kantholz fehlen", e.single().message)
        assertEquals(emptyList<DefError>(), check(def(part = """{"name":"Latte","count":"2","length":"B","material":"kantholz-45"}""")))
        val m = """{"key":"M","label":"Mat","type":"material","kind":"kantholz","default":"kantholz-60"}"""
        val viaParam = check(def(params = """{"key":"B","label":"B","type":"length","default":450,"min":200,"max":1200},$m""",
            part = """{"name":"Latte","count":"2","length":"B","material":"M"}"""))
        assertEquals(emptyList<DefError>(), viaParam)
    }

    @Test fun thicknessFromMaterial() {
        val ok = check(def(part = """{"name":"Brett","count":"2","length":"B","width":"100","material":"multiplex-18"}"""))
        assertEquals(emptyList<DefError>(), ok)
        val e = check(def(part = """{"name":"Brett","count":"2","length":"B","width":"100"}"""))
        assertEquals(listOf("parts[0].thickness"), e.map { it.path })
        assertEquals("Dicke fehlt (oder Material angeben)", e.single().message)
    }

    @Test fun unknownTool() {
        val e = check(def(tools = """[{"id":"laser"}]"""))
        assertEquals(listOf("tools[0].id"), e.map { it.path })
    }

    @Test fun unknownJoinType() {
        val e = check(def(joinTypes = """["klebeband"]"""))
        assertEquals(listOf("joinTypes[0]"), e.map { it.path })
    }

    @Test fun chosenJointWithoutSpec() {
        val j = """[{"name":"R","count":"1","length":"B","join":"chosen","stock":"kantholz","thickness":"45"}]"""
        val e = check(def(joinTypes = """["taschenloch"]""", joints = j))
        assertEquals(listOf("joints[0].stock"), e.map { it.path })
        assertEquals(emptyList<DefError>(), check(def(joinTypes = """["schrauben"]""", joints = j)))
    }

    @Test fun paramRanges() {
        val e = check(def(params = """{"key":"B","label":"B","type":"length","default":100,"min":200,"max":1200}"""))
        assertEquals(listOf("parameters[0].default"), e.map { it.path })
        val c = check(def(params = """{"key":"B","label":"B","type":"choice","default":5,"options":[1,2]}"""))
        assertEquals(listOf("parameters[0].default"), c.map { it.path })
    }

    @Test fun reservedId() {
        val e = check(def(id = "sideboard"), setOf("sideboard"))
        assertEquals(listOf(DefError("id", "ID ist bereits durch einen eingebauten Typ belegt")), e)
    }

    @Test fun exampleChecks() {
        val e = check(def(example = """{"inputs":{"B":500,"X":1},"joinType":"duebel","expectedParts":[]}"""))
        assertTrue(e.any { it.path == "example.inputs.X" })
        assertTrue(e.any { it.path == "example.joinType" })
    }
}
