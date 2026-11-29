package de.woodplanner.core.builtin

import de.woodplanner.core.catalog.MaterialKind
import de.woodplanner.core.calc.CalcResult
import de.woodplanner.core.calc.Calculator
import de.woodplanner.core.calc.ParamValue
import de.woodplanner.core.calc.defaults
import de.woodplanner.core.validate.Validator
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class WerkbankTest {
    private fun run(join: String? = null, vararg v: Pair<String, ParamValue>): CalcResult {
        val def = BuiltinTypes.get("werkbank")!!
        val d = defaults(def)
        return Calculator.calculate(def, d.copy(joinType = join ?: d.joinType, values = d.values + v))
    }

    private fun CalcResult.part(name: String) = parts.first { it.name == name }
    private fun CalcResult.dims(name: String) = part(name).let { "${it.count}× ${it.lengthMm}×${it.widthMm}×${it.thicknessMm}" }
    private fun CalcResult.cons(name: String) = consumables.firstOrNull { it.name == name }?.count

    @Test fun defaults() {
        val r = run()
        assertEquals("4× 873×70×70", r.dims("Bein"))
        assertEquals("Kantholz 70×70", r.part("Bein").material)
        assertEquals("2× 1560×70×70", r.dims("Längszarge oben"))
        assertEquals("2× 460×70×70", r.dims("Querzarge oben"))
        assertEquals("2× 1560×70×70", r.dims("Längszarge unten"))
        assertEquals("2× 460×70×70", r.dims("Querzarge unten"))
        assertEquals("1× 1800×700×27", r.dims("Arbeitsplatte"))
        assertEquals("1× 1700×600×18", r.dims("Ablageplatte"))
        assertEquals(32, r.cons("Konstruktionsschraube 6 × 120"))
        assertEquals(16, r.cons("Schraube 4 × 40"))
        assertEquals(8, r.cons("Stahlwinkel mit Langloch"))
        assertEquals(32, r.cons("Schraube 4 × 20"))
        assertEquals(emptyList<String>(), r.warnings)
        assertEquals(
            listOf(
                "Untere Zarge auf der eingestellten Höhe montieren",
                "Platte mit Langlochwinkeln befestigen, damit das Holz arbeiten kann",
            ),
            r.notes,
        )
    }

    @Test fun ohneAblage() {
        val r = run(null, "ablage" to ParamValue.Num(0))
        assertFalse(r.parts.any { it.name in setOf("Längszarge unten", "Querzarge unten", "Ablageplatte") })
        assertEquals(16, r.cons("Konstruktionsschraube 6 × 120"))
        assertEquals(null, r.cons("Schraube 4 × 40"))
        assertEquals(listOf("Platte mit Langlochwinkeln befestigen, damit das Holz arbeiten kann"), r.notes)
    }

    @Test fun mitDuebeln() {
        val r = run("duebel")
        assertEquals(32, r.cons("Holzdübel 10 × 60"))
        assertTrue(r.tools.any { it.name == "Holzbohrer 10 mm" })
    }

    @Test fun duennesKantholz() {
        val r = run(null, "q" to ParamValue.Mat("kantholz-45", null, MaterialKind.KANTHOLZ))
        assertEquals(32, r.cons("Konstruktionsschraube 6 × 100"))
    }

    @Test fun zuKleinWarnt() {
        val r = run(null, "B" to ParamValue.Num(400), "ue" to ParamValue.Num(200))
        assertTrue(r.warnings.contains("Gestell zu klein für Kantholz und Überstand"))
    }

    @Test fun definitionIstValide() {
        val json = BuiltinTypes::class.java.getResource("/projecttypes/werkbank.json")!!.readText()
        val rep = Validator.validate(json, emptySet())
        assertEquals(emptyList<Any>(), rep.errors)
        assertEquals(emptyList<Any>(), rep.exampleDiffs)
        assertFalse(rep.exampleMissing)
    }
}
