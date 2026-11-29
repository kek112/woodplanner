package de.woodplanner.core.validate

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class ValidatorTest {
    private fun json(
        warnings: String = "",
        example: String = "",
        length: String = "B - 300",
        extraParams: String = "",
        joinTypes: String = """["schrauben"]""",
    ) = """{"format":1,"id":"kiste","name":"Kiste","version":1,"description":"d",
        "parameters":[{"key":"B","type":"length","label":"Breite","default":400,"min":200,"max":800}$extraParams],
        "joinTypes":$joinTypes,"derived":{},
        "parts":[{"name":"Seite","count":2,"length":"$length","width":"400","thickness":"18"}],
        "joints":[],"consumables":[],"tools":[],
        "warnings":[$warnings],"notes":[]$example}"""

    private fun ex(len: Int) = ""","example":{"inputs":{"B":700},"expectedParts":[{"name":"Seite","count":2,"length":$len,"width":400,"thickness":18}]}"""

    @Test fun noJson() {
        val r = Validator.validate("nur Text", emptySet())
        assertEquals("$", r.errors.single().path)
        assertEquals("Kein JSON gefunden", r.errors.single().message)
        assertFalse(r.canSave)
    }

    @Test fun probeFindsNonPositive() {
        val r = Validator.validate(json(), emptySet())
        val e = r.errors.single { it.path == "probe" }
        assertTrue(e.message.contains("B=200"), e.message)
        assertTrue(e.message.startsWith("Seite: Maß ≤ 0"), e.message)
        assertEquals(1, r.errors.size)
        assertNotNull(r.def)
    }

    @Test fun definitionWarningSuppressesProbeError() {
        val r = Validator.validate(json(warnings = """{"text":"Zu schmal","when":"B < 300"}"""), emptySet())
        assertTrue(r.errors.none { it.path == "probe" }, r.errors.toString())
    }

    @Test fun exampleMismatchNeedsConfirmation() {
        val r = Validator.validate(json(warnings = """{"text":"x","when":"B < 300"}""", example = ex(999)), emptySet())
        assertEquals(1, r.exampleDiffs.size)
        assertTrue(r.canSave)
        assertTrue(r.needsConfirmation)
        assertTrue(r.toAiFeedback().contains("- Beispiel, Teil \"Seite\": erwartet 2× 999×400×18, berechnet 2× 400×400×18"))
    }

    @Test fun exampleMatches() {
        val r = Validator.validate(json(warnings = """{"text":"x","when":"B < 300"}""", example = ex(400)), emptySet())
        assertTrue(r.exampleDiffs.isEmpty())
        assertFalse(r.exampleMissing)
        assertFalse(r.needsConfirmation)
    }

    @Test fun exampleMissing() {
        val r = Validator.validate(json(length = "B"), emptySet())
        assertTrue(r.exampleMissing)
        assertTrue(r.canSave)
        assertTrue(r.needsConfirmation)
        assertTrue(r.toAiFeedback().contains("- Das Feld example fehlt."))
    }

    @Test fun feedbackListsErrors() {
        val r = Validator.validate(json(), emptySet())
        val fb = r.toAiFeedback()
        assertTrue(fb.startsWith("Die App hat beim Prüfen deiner Definition folgende Probleme gefunden."))
        r.errors.forEach { assertTrue(fb.contains("- ${it.path}: ${it.message}")) }
    }

    @Test fun proseAroundCodeBlock() {
        val text = "Hier:\n```json\n${json(length = "B")}\n```\nViel Spaß"
        val r = Validator.validate(text, emptySet())
        assertTrue(r.errors.isEmpty(), r.errors.toString())
        assertNotNull(r.def)
    }

    @Test fun reservedIdSkipsProbe() {
        val r = Validator.validate(json(), setOf("kiste"))
        assertEquals("id", r.errors.single().path)
        assertNotNull(r.def)
    }

    @Test fun manyLengthParamsReduced() {
        val extra = (1..9).joinToString("") { n -> """,{"key":"P$n","type":"length","label":"p","default":100,"min":50,"max":200}""" }
        val r = Validator.validate(json(length = "B", extraParams = extra), emptySet())
        assertTrue(r.warnings.any { it.contains("einzeln") }, r.toString())
    }

    @Test fun exampleComparedDespiteProbeError() {
        val r = Validator.validate(json(example = ex(999)), emptySet())
        assertTrue(r.errors.any { it.path == "probe" })
        assertEquals(1, r.exampleDiffs.size)
        assertFalse(r.canSave)
    }

    @Test fun oneProbeErrorPerPart() {
        val extra = """,{"key":"H","type":"length","label":"h","default":100,"min":50,"max":200},{"key":"T","type":"length","label":"t","default":100,"min":50,"max":200}"""
        val r = Validator.validate(json(extraParams = extra), emptySet())
        val probe = r.errors.filter { it.path == "probe" }
        assertEquals(1, probe.size, probe.toString())
        assertTrue(probe.single().message.startsWith("Seite: Maß ≤ 0 bei B=200"), probe.single().message)
    }

    @Test fun formulaErrorIsProbeError() {
        val r = Validator.validate(json(length = "B / (B - B)"), emptySet())
        val probe = r.errors.filter { it.path == "probe" }
        assertEquals(1, probe.size, r.toString())
        assertTrue(probe.single().message.startsWith("Formel in "), probe.single().message)
        assertTrue(probe.single().message.contains(" bei B="), probe.single().message)
    }

    @Test fun joinTypeSuffixWhenSeveral() {
        val r = Validator.validate(json(joinTypes = """["schrauben","duebel"]"""), emptySet())
        assertTrue(r.errors.single { it.path == "probe" }.message.endsWith(", Verbindung=schrauben"), r.toString())
    }

    @Test fun feedbackMissingAndExtraLines() {
        val e = ""","example":{"inputs":{"B":700},"expectedParts":[{"name":"Boden","count":1,"length":10,"width":10,"thickness":10}]}"""
        val r = Validator.validate(json(length = "B", example = e), emptySet())
        val fb = r.toAiFeedback()
        assertTrue(fb.contains("- Beispiel, Teil \"Boden\": berechnet: fehlt"), fb)
        assertTrue(fb.contains("- Beispiel, Teil \"Seite\": erwartet: nicht im Beispiel"), fb)
    }
}
