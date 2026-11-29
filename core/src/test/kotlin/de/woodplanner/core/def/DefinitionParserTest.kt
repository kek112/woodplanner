package de.woodplanner.core.def

import org.junit.jupiter.api.Test
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue

inline fun <reified T> assertIs(v: Any?): T {
    org.junit.jupiter.api.Assertions.assertTrue(v is T) { "Erwartet ${T::class.simpleName}, war $v" }
    return v as T
}

class DefinitionParserTest {
    private fun def(
        format: String = "1",
        name: String? = "\"Test\"",
        partLength: String? = "\"B\"",
        extraTop: String = "",
        joints: String = "[]",
    ): String {
        val nameField = if (name != null) "\"name\": $name," else ""
        val lengthField = if (partLength != null) ", \"length\": $partLength" else ""
        return """
        {"format": $format, "id": "test", $nameField "version": 1,
         "parameters": [{"key":"B","label":"Breite","type":"length","default":450,"min":200,"max":1200}],
         "joinTypes": ["schrauben"],
         "parts": [{"name":"Brett","count":"2"$lengthField,"width":"100","thickness":"18"}],
         "joints": $joints $extraTop}
        """.trimIndent()
    }

    private fun ok(json: String) = assertIs<ParseResult.Ok>(DefinitionParser.parse(json)).def
    private fun errors(json: String) = assertIs<ParseResult.Failed>(DefinitionParser.parse(json)).errors

    @Test fun minimalValid() {
        val json = def()
        val d = ok(json)
        assertEquals("B", d.parts[0].length.src)
        assertEquals(json, d.sourceJson)
        assertIs<LengthParam>(d.parameters[0])
        assertEquals("", d.description)
    }

    @Test fun missingNameAndLength() {
        val e = errors(def(name = null, partLength = null))
        assertEquals(setOf("name", "parts[0].length"), e.map { it.path }.toSet())
        assertEquals(2, e.size)
    }

    @Test fun formulaError() {
        val e = errors(def(partLength = "\"B -\""))
        assertEquals(1, e.size)
        assertEquals("parts[0].length", e[0].path)
        assertTrue("Formelfehler" in e[0].message)
    }

    @Test fun numberFormula() {
        val d = ok(def(partLength = "2.5"))
        assertEquals("2.5", d.parts[0].length.src)
    }

    @Test fun unsupportedFormat() {
        val e = errors(def(format = "2"))
        assertTrue(e.any { "nicht unterstützt" in it.message })
    }

    @Test fun fixedJoin() {
        val d = ok(def(joints = """[{"name":"R","count":"1","length":"B","join":{"consumable":"Schraube 3 × 16","spacing":150}}]"""))
        val m = assertIs<JoinMode.Fixed>(d.joints[0].mode)
        assertEquals(JoinMode.Fixed("Schraube 3 × 16", 150, 2, null), m)
    }

    @Test fun fixedJoinWithoutSpacingOrPerJoint() {
        val e = errors(def(joints = """[{"name":"R","count":"1","length":"B","join":{"consumable":"X"}}]"""))
        assertEquals(listOf("joints[0].join"), e.map { it.path })
    }

    @Test fun chosenJoinNeedsStockAndThickness() {
        val e = errors(def(joints = """[{"name":"R","count":"1","length":"B","join":"chosen"}]"""))
        assertEquals(setOf("joints[0].stock", "joints[0].thickness"), e.map { it.path }.toSet())
        val d = ok(def(joints = """[{"name":"R","count":"1","length":"B","join":"chosen","stock":"platte","thickness":"18"}]"""))
        assertEquals(JoinMode.Chosen, d.joints[0].mode)
    }

    @Test fun invalidJson() {
        val e = errors("das ist {kein json")
        assertEquals(1, e.size)
        assertEquals("$", e[0].path)
    }

    @Test fun fullFeatures() {
        val json = """
        {"format":1,"id":"x-1","name":"X","version":2,"description":"d",
         "parameters":[
          {"key":"n","label":"N","type":"int","default":1,"min":0,"max":6},
          {"key":"t","label":"T","type":"choice","default":1,"options":[0,1,2]},
          {"key":"b","label":"B","type":"bool","default":true},
          {"key":"s","label":"S","type":"material","kind":"platte","default":"multiplex-18"}],
         "joinTypes":["schrauben","duebel"],
         "derived":{"a":"n+1","c":"a*2"},
         "parts":[{"name":"P","count":1,"length":"n","note":"hinweis","when":"b","material":"s"}],
         "consumables":[{"name":"Topfband","count":"2","when":"t > 0"}],
         "tools":[{"id":"saege"},{"name":"Freies","when":"b"}],
         "warnings":[{"text":"w","when":"n<1"}],
         "notes":[{"text":"n"}],
         "example":{"inputs":{"n":1,"s":"multiplex-18","b":true},"joinType":"duebel",
           "expectedParts":[{"name":"P","count":1,"length":1,"width":2,"thickness":3}]}}
        """.trimIndent()
        val d = ok(json)
        assertEquals(listOf("a", "c"), d.derived.keys.toList())
        assertEquals("Stk", d.consumables[0].unit)
        assertEquals("1", d.parts[0].count.src)
        assertEquals(null, d.parts[0].width)
        assertEquals("b", d.parts[0].whenCond?.src)
        assertEquals("saege", d.tools[0].id)
        assertEquals("Freies", d.tools[1].name)
        assertEquals(listOf(0, 1, 2), (d.parameters[1] as ChoiceParam).options)
        assertEquals(true, (d.parameters[2] as BoolParam).default)
        assertEquals(1, d.warnings.size)
        assertEquals(1, d.notes.size)
        assertEquals("duebel", d.example?.joinType)
        assertEquals(3, d.example?.expectedParts?.get(0)?.thickness)
        assertEquals(3, d.example?.inputs?.size)
    }

    @Test fun badIdAndEmptyLists() {
        val e = errors("""{"format":1,"id":"Bad Id","name":"n","version":0,"parameters":[],"joinTypes":[],"parts":[]}""")
        assertEquals(setOf("id", "version", "parameters", "joinTypes", "parts"), e.map { it.path }.toSet())
    }

    @Test fun parameterErrors() {
        val e = errors("""{"format":1,"id":"a","name":"n","version":1,
          "parameters":[{"key":"B","label":"L","type":"length","default":1}, {"key":"s","label":"S","type":"material","kind":"zzz","default":"x"}],
          "joinTypes":["a"],"parts":[{"name":"P","count":"1","length":"1"}]}""")
        assertEquals(setOf("parameters[0].min", "parameters[0].max", "parameters[1].kind"), e.map { it.path }.toSet())
    }
}
