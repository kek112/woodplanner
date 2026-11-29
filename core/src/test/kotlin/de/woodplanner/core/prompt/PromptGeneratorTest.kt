package de.woodplanner.core.prompt

import de.woodplanner.core.builtin.BuiltinTypes
import de.woodplanner.core.catalog.Catalog
import de.woodplanner.core.def.JsonExtract
import de.woodplanner.core.validate.Validator
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class PromptGeneratorTest {
    private val prompt = PromptGenerator.generate()

    @Test fun containsAllCatalogIds() {
        for (m in Catalog.materials) assertTrue("- ${m.id} – ${m.name}" in prompt, m.id)
        for (t in Catalog.tools.filter { it.id != "bohrer-duebel" }) assertTrue("- ${t.id} – ${t.name}" in prompt, t.id)
        for (j in Catalog.joinTypes.keys) assertTrue("- $j – " in prompt, j)
        assertTrue("- schrauben – Verschrauben (platte, kantholz)" in prompt)
        assertTrue("- multiplex-18 – Multiplex 18 mm (platte, 18 mm)" in prompt)
        assertFalse("bohrer-duebel" in prompt)
    }

    @Test fun containsFormulaLanguage() {
        assertTrue("if(Bedingung, a, b)" in prompt)
        assertTrue("min, max, floor, ceil, round, if" in prompt)
        for (v in listOf("join_schrauben", "join_taschenloch", "join_duebel")) assertTrue(v in prompt)
    }

    @Test fun exampleIsNachtschrankAndValid() {
        val json = JsonExtract.extract(prompt)!!
        assertEquals(BuiltinTypes.get("nachtschrank")!!.sourceJson.trim(), json)
        val report = Validator.validate(json, emptySet())
        assertTrue(report.errors.isEmpty(), report.errors.toString())
        assertEquals(1, Regex("```json\n").findAll(prompt).count())
    }

    @Test fun jointDropRule() {
        assertFalse("`length` 0 oder kleiner" in prompt)
        assertTrue("Um eine Verbindungsstelle abzuschalten" in prompt)
    }

    @Test fun rulesAndEnding() {
        assertTrue("Antworte ausschließlich mit genau einem ```json-Codeblock, ohne weiteren Text." in prompt)
        assertTrue(prompt.endsWith("\nMein Werkstück: "))
        assertEquals(prompt, PromptGenerator.generate())
    }
}
