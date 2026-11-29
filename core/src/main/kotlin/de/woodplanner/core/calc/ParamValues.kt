package de.woodplanner.core.calc

import de.woodplanner.core.catalog.Catalog
import de.woodplanner.core.catalog.MaterialKind
import de.woodplanner.core.def.BoolParam
import de.woodplanner.core.def.ChoiceParam
import de.woodplanner.core.def.IntParam
import de.woodplanner.core.def.LengthParam
import de.woodplanner.core.def.MaterialParam
import de.woodplanner.core.def.ParamDef
import de.woodplanner.core.def.ProjectTypeDef
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.int
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

sealed interface ParamValue {
    /** Zahl; Bool als 0/1, Auswahl als gewählter Wert. */
    data class Num(val value: Int) : ParamValue

    /** Material aus dem Katalog (materialId) oder eigene Stärke (customMm). */
    data class Mat(val materialId: String?, val customMm: Int?, val kind: MaterialKind) : ParamValue
}

data class ProjectInput(val values: Map<String, ParamValue>, val joinType: String)

object ParamValuesCodec {
    fun encode(input: ProjectInput): String {
        val values = JsonObject(
            input.values.mapValues { (_, v) ->
                when (v) {
                    is ParamValue.Num -> JsonPrimitive(v.value)
                    is ParamValue.Mat ->
                        if (v.materialId != null) JsonObject(mapOf("material" to JsonPrimitive(v.materialId)))
                        else JsonObject(
                            mapOf(
                                "customMm" to (v.customMm?.let { JsonPrimitive(it) } ?: JsonNull),
                                "kind" to JsonPrimitive(v.kind.jsonName),
                            ),
                        )
                }
            },
        )
        return JsonObject(mapOf("joinType" to JsonPrimitive(input.joinType), "values" to values)).toString()
    }

    /** Wirft IllegalArgumentException bei kaputtem JSON; inhaltliche Abweichungen behandelt [reconcile]. */
    fun decode(json: String): ProjectInput {
        try {
            val root = Json.parseToJsonElement(json).jsonObject
            val joinType = root["joinType"]?.jsonPrimitive?.content ?: ""
            val values = LinkedHashMap<String, ParamValue>()
            for ((k, e) in (root["values"]?.jsonObject ?: JsonObject(emptyMap()))) {
                values[k] = decodeValue(e)
            }
            return ProjectInput(values, joinType)
        } catch (e: IllegalArgumentException) {
            throw e
        } catch (e: Exception) {
            throw IllegalArgumentException("Ungültige Parameterwerte: ${e.message}", e)
        }
    }

    private fun decodeValue(e: JsonElement): ParamValue {
        if (e is JsonPrimitive) return ParamValue.Num(e.int)
        val o = e.jsonObject
        val id = o["material"]?.jsonPrimitive?.takeIf { it !is JsonNull }?.content
        val kind = o["kind"]?.jsonPrimitive?.content?.let { MaterialKind.fromJson(it) }
        if (id != null) {
            return ParamValue.Mat(id, null, kind ?: Catalog.material(id)?.kind ?: MaterialKind.PLATTE)
        }
        val mm = o["customMm"]?.jsonPrimitive?.intOrNull
        return ParamValue.Mat(null, mm, kind ?: MaterialKind.PLATTE)
    }
}

internal fun defaultValue(p: ParamDef): ParamValue = when (p) {
    is LengthParam -> ParamValue.Num(p.default)
    is IntParam -> ParamValue.Num(p.default)
    is BoolParam -> ParamValue.Num(if (p.default) 1 else 0)
    is ChoiceParam -> ParamValue.Num(p.default)
    is MaterialParam -> ParamValue.Mat(p.default, null, p.kind)
}

fun defaults(def: ProjectTypeDef): ProjectInput =
    ProjectInput(
        def.parameters.associate { it.key to defaultValue(it) },
        def.joinTypes.firstOrNull() ?: "",
    )

/** Passt gespeicherte Werte an die (ggf. geänderte) Definition an. */
fun reconcile(def: ProjectTypeDef, stored: ProjectInput): ProjectInput {
    val values = LinkedHashMap<String, ParamValue>()
    for (p in def.parameters) {
        val v = stored.values[p.key]
        values[p.key] = if (v != null && fits(p, v)) v else defaultValue(p)
    }
    val jt = if (stored.joinType in def.joinTypes) stored.joinType else (def.joinTypes.firstOrNull() ?: "")
    return ProjectInput(values, jt)
}

private fun fits(p: ParamDef, v: ParamValue): Boolean = when (p) {
    is LengthParam, is IntParam -> v is ParamValue.Num
    is BoolParam -> v is ParamValue.Num && (v.value == 0 || v.value == 1)
    is ChoiceParam -> v is ParamValue.Num && v.value in p.options
    is MaterialParam -> v is ParamValue.Mat && v.kind == p.kind && when {
        v.materialId != null -> Catalog.material(v.materialId)?.kind == p.kind
        else -> (v.customMm ?: 0) > 0
    }
}
