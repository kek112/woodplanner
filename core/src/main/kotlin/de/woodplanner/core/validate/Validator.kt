package de.woodplanner.core.validate

import de.woodplanner.core.calc.Calculator
import de.woodplanner.core.calc.ParamValue
import de.woodplanner.core.calc.PartLine
import de.woodplanner.core.calc.ProjectInput
import de.woodplanner.core.calc.defaults
import de.woodplanner.core.def.DefError
import de.woodplanner.core.def.DefinitionParser
import de.woodplanner.core.def.ExpectedPart
import de.woodplanner.core.def.JsonExtract
import de.woodplanner.core.def.LengthParam
import de.woodplanner.core.def.MaterialParam
import de.woodplanner.core.def.ParamDef
import de.woodplanner.core.def.ParseResult
import de.woodplanner.core.def.ProjectTypeDef
import de.woodplanner.core.def.StaticChecks
import kotlinx.serialization.json.JsonPrimitive

/** Abweichung zwischen Beispiel und Rechnung; ein Feld null = fehlt bzw. zusätzlich. */
data class PartDiff(val name: String, val expected: ExpectedPart?, val actual: PartLine?)

data class ValidationReport(
    val def: ProjectTypeDef?,
    val errors: List<DefError>,
    val warnings: List<String>,
    val exampleDiffs: List<PartDiff>,
    val exampleMissing: Boolean,
) {
    val canSave: Boolean get() = errors.isEmpty()
    val needsConfirmation: Boolean get() = exampleMissing || exampleDiffs.isNotEmpty()

    fun toAiFeedback(): String = buildString {
        append("Die App hat beim Prüfen deiner Definition folgende Probleme gefunden. Bitte korrigiere sie und gib die komplette Definition erneut als einen JSON-Codeblock aus:")
        errors.forEach { append("\n- ${it.path}: ${it.message}") }
        warnings.forEach { append("\n- Warnung: $it") }
        exampleDiffs.forEach { d ->
            val e = d.expected?.let { "${it.count}× ${it.length}×${it.width}×${it.thickness}" } ?: "nicht im Beispiel"
            val a = d.actual?.let { "${it.count}× ${it.lengthMm}×${it.widthMm}×${it.thicknessMm}" } ?: "fehlt"
            val line = if (d.expected == null) "erwartet: $e" else if (d.actual == null) "berechnet: $a" else "erwartet $e, berechnet $a"
            append("\n- Beispiel, Teil \"${d.name}\": $line")
        }
        if (exampleMissing) append("\n- Das Feld example fehlt. Bitte ein von Hand nachgerechnetes Beispiel ergänzen.")
    }
}

object Validator {
    private const val MAX_FULL_COMBINATIONS = 8

    fun validate(text: String, reservedIds: Set<String>): ValidationReport {
        val json = JsonExtract.extract(text)
            ?: return ValidationReport(null, listOf(DefError("$", "Kein JSON gefunden")), emptyList(), emptyList(), false)
        val def = when (val r = DefinitionParser.parse(json)) {
            is ParseResult.Ok -> r.def
            is ParseResult.Failed -> return ValidationReport(null, r.errors, emptyList(), emptyList(), false)
        }
        val staticErrors = StaticChecks.check(def, reservedIds)
        if (staticErrors.isNotEmpty()) return ValidationReport(def, staticErrors, emptyList(), emptyList(), false)

        val warnings = mutableListOf<String>()
        val errors = probe(def, warnings)
        val ex = def.example
        val diffs = if (ex != null) compareExample(def, ex) else emptyList()
        return ValidationReport(def, errors, warnings, diffs, ex == null)
    }

    private fun probe(def: ProjectTypeDef, warnings: MutableList<String>): List<DefError> {
        val base = defaults(def)
        val lengths = def.parameters.filterIsInstance<LengthParam>()
        val combos = mutableListOf<Map<String, ParamValue>>(base.values)
        if (lengths.size <= MAX_FULL_COMBINATIONS) {
            for (mask in 0 until (1 shl lengths.size)) {
                combos += base.values + lengths.mapIndexed { i, p ->
                    p.key to ParamValue.Num(if (mask and (1 shl i) != 0) p.max else p.min)
                }
            }
        } else {
            warnings += "Probe-Rechnung nur einzeln je Parameter (mehr als $MAX_FULL_COMBINATIONS Längenparameter)"
            for (p in lengths) {
                combos += base.values + (p.key to ParamValue.Num(p.min))
                combos += base.values + (p.key to ParamValue.Num(p.max))
            }
        }
        val defWarnTexts = def.warnings.map { it.text }.toSet()
        val joinTypes = def.joinTypes.ifEmpty { listOf("") }
        val messages = LinkedHashMap<String, String>()
        for (values in combos) for (jt in joinTypes) {
            val result = Calculator.calculate(def, ProjectInput(values, jt))
            val defWarnFired = result.warnings.any { it in defWarnTexts }
            val suffix = " bei " + (
                lengths.map { p -> "${p.key}=${(values[p.key] as ParamValue.Num).value}" } +
                    if (def.joinTypes.size > 1) listOf("Verbindung=$jt") else emptyList()
                ).joinToString(", ")
            for (w in result.warnings) {
                if (w.startsWith("Formel in ")) messages.putIfAbsent(w, w + suffix)
                else if (w.endsWith(": Maß ≤ 0 mm") && !defWarnFired) messages.putIfAbsent(w, w.removeSuffix(" mm") + suffix)
            }
        }
        return messages.values.map { DefError("probe", it) }
    }

    private fun compareExample(def: ProjectTypeDef, ex: de.woodplanner.core.def.ExampleDef): List<PartDiff> {
        val base = defaults(def)
        val values = LinkedHashMap(base.values)
        for (p in def.parameters) {
            val v = ex.inputs[p.key] ?: continue
            convert(p, v)?.let { values[p.key] = it }
        }
        val jt = ex.joinType ?: base.joinType
        val result = Calculator.calculate(def, ProjectInput(values, jt))
        val actualByName = result.parts.groupBy { it.name }.mapValues { it.value.toMutableList() }
        val diffs = mutableListOf<PartDiff>()
        for (e in ex.expectedParts) {
            val a = actualByName[e.name]?.takeIf { it.isNotEmpty() }?.removeAt(0)
            if (a == null || a.count != e.count || a.lengthMm != e.length || a.widthMm != e.width || a.thicknessMm != e.thickness)
                diffs += PartDiff(e.name, e, a)
        }
        for ((name, rest) in actualByName) for (a in rest) diffs += PartDiff(name, null, a)
        return diffs
    }

    private fun convert(p: ParamDef, v: JsonPrimitive): ParamValue? {
        if (p is MaterialParam) return if (v.isString) ParamValue.Mat(v.content, null, p.kind) else null
        if (v.isString) return null
        val c = v.content
        return when (c) {
            "true" -> ParamValue.Num(1)
            "false" -> ParamValue.Num(0)
            else -> c.toDoubleOrNull()?.let { ParamValue.Num(Math.round(it).toInt()) }
        }
    }
}
