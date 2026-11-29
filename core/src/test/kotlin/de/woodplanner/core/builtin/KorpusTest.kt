package de.woodplanner.core.builtin

import de.woodplanner.core.calc.CalcResult
import de.woodplanner.core.calc.Calculator
import de.woodplanner.core.calc.ParamValue
import de.woodplanner.core.calc.defaults
import de.woodplanner.core.validate.Validator
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class KorpusTest {
    private fun calc(id: String, join: String? = null, vararg v: Pair<String, Int>): CalcResult {
        val def = BuiltinTypes.get(id)!!
        val d = defaults(def)
        return Calculator.calculate(
            def,
            d.copy(
                joinType = join ?: d.joinType,
                values = d.values + v.map { (k, n) -> k to ParamValue.Num(n) },
            ),
        )
    }

    private fun CalcResult.part(name: String) = parts.first { it.name == name }
    private fun CalcResult.dims(name: String) = part(name).let { "${it.count}× ${it.lengthMm}×${it.widthMm}×${it.thicknessMm}" }
    private fun CalcResult.cons(name: String) = consumables.firstOrNull { it.name == name }?.count

    @Test fun sideboardDefaults() {
        val r = calc("sideboard")
        assertEquals(
            listOf("Seitenwand", "Boden/Deckel", "Fachboden", "Rückwand", "Tür"),
            r.parts.map { it.name },
        )
        assertEquals("2× 800×400×18", r.dims("Seitenwand"))
        assertEquals("2× 1564×400×18", r.dims("Boden/Deckel"))
        assertEquals("1× 1562×380×18", r.dims("Fachboden"))
        assertEquals("1× 800×1600×3", r.dims("Rückwand"))
        assertEquals("HDF 3 mm", r.part("Rückwand").material)
        assertEquals("2× 796×796×18", r.dims("Tür"))
        assertEquals(12, r.cons("Spanplattenschraube 4 × 40"))
        assertEquals(33, r.cons("Schraube 3 × 16"))
        assertEquals(4, r.cons("Bodenträger"))
        assertEquals(4, r.cons("Topfband mit Montageplatte"))
        assertEquals(16, r.cons("Schraube 3,5 × 16"))
        assertEquals(2, r.cons("Griff"))
        val tools = r.tools.map { it.name }
        assertTrue("Forstnerbohrer 35 mm" in tools)
        assertTrue("Holzbohrer 5 mm" in tools)
        assertEquals(emptyList<String>(), r.warnings)
        assertEquals(listOf("Gesamttiefe = T + Rückwandstärke (Rückwand aufgesetzt)"), r.notes)
    }

    @Test fun sideboardMitSockel() {
        val r = calc("sideboard", null, "sockel" to 100)
        assertEquals(700, r.part("Seitenwand").lengthMm)
        assertEquals("1× 700×1600×3", r.dims("Rückwand"))
        assertEquals("2× 696×796×18", r.dims("Tür"))
        assertEquals("2× 1600×100×18", r.dims("Sockelblende vorn/hinten"))
        assertEquals("2× 364×100×18", r.dims("Sockelblende seitlich"))
        assertEquals(20, r.cons("Spanplattenschraube 4 × 40"))
        assertEquals(8, r.cons("Schraube 4 × 30"))
        assertEquals(31, r.cons("Schraube 3 × 16"))
    }

    @Test fun nachtschrankDefaults() {
        val r = calc("nachtschrank")
        assertEquals("2× 550×400×18", r.dims("Seitenwand"))
        assertEquals("2× 414×400×18", r.dims("Boden/Deckel"))
        assertEquals("1× 412×380×18", r.dims("Fachboden"))
        assertEquals("1× 550×450×3", r.dims("Rückwand"))
        assertEquals("1× 546×446×18", r.dims("Tür"))
        assertEquals(2, r.cons("Topfband mit Montageplatte"))
    }

    @Test fun nachtschrankMitDuebeln() {
        val r = calc("nachtschrank", "duebel")
        assertEquals(12, r.cons("Holzdübel 8 × 40"))
        assertEquals(1, r.cons("Holzleim (1 Flasche)"))
    }

    @Test fun ohneTuerenKeineTuerteile() {
        val r = calc("sideboard", null, "tueren" to 0)
        assertFalse(r.parts.any { it.name == "Tür" })
        assertFalse(r.tools.any { it.name == "Forstnerbohrer 35 mm" })
    }

    @Test fun definitionenSindValide() {
        for (id in listOf("sideboard", "nachtschrank")) {
            val json = BuiltinTypes::class.java.getResource("/projecttypes/$id.json")!!.readText()
            val rep = Validator.validate(json, emptySet())
            assertEquals(emptyList<Any>(), rep.errors, id)
            assertEquals(emptyList<Any>(), rep.exampleDiffs, id)
            assertFalse(rep.exampleMissing, id)
        }
    }

    @Test fun fachabstandWarnung() {
        assertFalse(calc("nachtschrank").warnings.contains("Fachabstand unter 100 mm"))
        assertTrue(calc("nachtschrank", null, "n" to 4).warnings.contains("Fachabstand unter 100 mm"))
    }

    @Test fun topfbandStufen() {
        assertEquals(6, calc("sideboard", null, "H" to 1200).cons("Topfband mit Montageplatte"))
        assertEquals(8, calc("sideboard", null, "H" to 1800).cons("Topfband mit Montageplatte"))
    }

    @Test fun registry() {
        assertEquals(setOf("sideboard", "nachtschrank", "werkbank"), BuiltinTypes.ids)
        assertEquals(null, BuiltinTypes.get("gibtsnicht"))
    }
}
