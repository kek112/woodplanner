package de.woodplanner.core.def

import de.woodplanner.core.catalog.MaterialKind
import de.woodplanner.core.catalog.Stock
import de.woodplanner.core.expr.ExprParseException
import de.woodplanner.core.expr.ExprParser
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

sealed interface ParseResult {
    data class Ok(val def: ProjectTypeDef) : ParseResult
    data class Failed(val errors: List<DefError>) : ParseResult
}

object DefinitionParser {
    fun parse(json: String): ParseResult {
        val root = try {
            Json.parseToJsonElement(json)
        } catch (e: Exception) {
            return ParseResult.Failed(listOf(DefError("$", "Kein gültiges JSON: ${e.message?.lineSequence()?.firstOrNull() ?: "Syntaxfehler"}")))
        }
        val p = Parser()
        val def = p.top(root, json)
        return if (p.errors.isEmpty() && def != null) ParseResult.Ok(def) else ParseResult.Failed(p.errors.toList())
    }

    private class Parser {
        val errors = mutableListOf<DefError>()
        private val idPattern = Regex("[a-z0-9-]+")

        fun err(path: String, msg: String) {
            errors += DefError(path, msg)
        }

        private fun sub(path: String, key: String) = if (path.isEmpty()) key else "$path.$key"

        // ---- primitives ----

        private fun obj(e: JsonElement?, path: String): JsonObject? {
            if (e is JsonObject) return e
            err(path, "Objekt erwartet")
            return null
        }

        private fun str(o: JsonObject, key: String, path: String, required: Boolean = true): String? {
            val e = o[key]
            if (e == null || e is JsonNull) {
                if (required) err(sub(path, key), "Pflichtfeld fehlt")
                return null
            }
            if (e !is JsonPrimitive || !e.isString) {
                err(sub(path, key), "Text erwartet")
                return null
            }
            if (required && e.content.isBlank()) {
                err(sub(path, key), "Darf nicht leer sein")
                return null
            }
            return e.content
        }

        private fun intOf(e: JsonElement?): Int? {
            if (e !is JsonPrimitive || e.isString) return null
            e.content.toIntOrNull()?.let { return it }
            val d = e.content.toDoubleOrNull() ?: return null
            return if (d == Math.floor(d) && d >= Int.MIN_VALUE && d <= Int.MAX_VALUE) d.toInt() else null
        }

        private fun int(o: JsonObject, key: String, path: String, required: Boolean = true): Int? {
            val e = o[key]
            if (e == null || e is JsonNull) {
                if (required) err(sub(path, key), "Pflichtfeld fehlt")
                return null
            }
            return intOf(e) ?: run { err(sub(path, key), "Ganzzahl erwartet"); null }
        }

        private fun array(o: JsonObject, key: String, required: Boolean): JsonArray? {
            val e = o[key]
            if (e == null || e is JsonNull) {
                if (required) err(key, "Pflichtfeld fehlt")
                return null
            }
            if (e !is JsonArray) {
                err(key, "Liste erwartet")
                return null
            }
            if (required && e.isEmpty()) {
                err(key, "Darf nicht leer sein")
                return null
            }
            return e
        }

        // ---- formulas ----

        private fun formulaText(e: JsonElement): String? {
            if (e !is JsonPrimitive) return null
            if (e.isString) return e.content
            val d = e.content.toDoubleOrNull() ?: return null
            return if (d == Math.floor(d) && Math.abs(d) < 1e15) d.toLong().toString() else e.content
        }

        private fun cond(o: JsonObject, key: String, path: String, required: Boolean): Cond? {
            val e = o[key]
            val p = sub(path, key)
            if (e == null || e is JsonNull) {
                if (required) err(p, "Pflichtfeld fehlt")
                return null
            }
            val src = formulaText(e)
            if (src == null) {
                err(p, "Formel (Text oder Zahl) erwartet")
                return null
            }
            return condOf(src, p)
        }

        private fun condOf(src: String, path: String): Cond? = try {
            Cond(src, ExprParser.parse(src))
        } catch (ex: ExprParseException) {
            err(path, "Formelfehler an Stelle ${ex.position}: ${ex.message}")
            null
        }

        // ---- top level ----

        fun top(root: JsonElement, source: String): ProjectTypeDef? {
            val o = root as? JsonObject ?: run { err("$", "JSON-Objekt erwartet"); return null }

            val format = int(o, "format", "")
            if (format != null && format != 1) err("format", "Format $format wird nicht unterstützt")
            val id = str(o, "id", "")
            if (id != null && !idPattern.matches(id)) err("id", "Nur Kleinbuchstaben, Ziffern und Bindestrich erlaubt")
            val name = str(o, "name", "")
            val version = int(o, "version", "")
            if (version != null && version < 1) err("version", "Muss mindestens 1 sein")
            val description = str(o, "description", "", required = false) ?: ""

            val params = array(o, "parameters", true)?.mapIndexedNotNull { i, e -> param(e, "parameters[$i]") } ?: emptyList()
            val joinTypes = array(o, "joinTypes", true)?.mapIndexedNotNull { i, e ->
                if (e is JsonPrimitive && e.isString && e.content.isNotBlank()) e.content
                else { err("joinTypes[$i]", "Text erwartet"); null }
            } ?: emptyList()

            val derived = LinkedHashMap<String, Cond>()
            o["derived"]?.takeIf { it !is JsonNull }?.let { d ->
                if (d !is JsonObject) err("derived", "Objekt erwartet")
                else for ((k, v) in d) {
                    val src = formulaText(v)
                    if (src == null) err("derived.$k", "Formel (Text oder Zahl) erwartet")
                    else condOf(src, "derived.$k")?.let { derived[k] = it }
                }
            }

            val parts = array(o, "parts", true)?.mapIndexedNotNull { i, e -> part(e, "parts[$i]") } ?: emptyList()
            val joints = array(o, "joints", false)?.mapIndexedNotNull { i, e -> joint(e, "joints[$i]") } ?: emptyList()
            val consumables = array(o, "consumables", false)?.mapIndexedNotNull { i, e -> consumable(e, "consumables[$i]") } ?: emptyList()
            val tools = array(o, "tools", false)?.mapIndexedNotNull { i, e -> tool(e, "tools[$i]") } ?: emptyList()
            val warnings = array(o, "warnings", false)?.mapIndexedNotNull { i, e -> text(e, "warnings[$i]") } ?: emptyList()
            val notes = array(o, "notes", false)?.mapIndexedNotNull { i, e -> text(e, "notes[$i]") } ?: emptyList()
            val example = o["example"]?.takeIf { it !is JsonNull }?.let { example(it, "example") }

            if (errors.isNotEmpty() || format == null || id == null || name == null || version == null) return null
            return ProjectTypeDef(
                format, id, name, version, description, params, joinTypes, derived,
                parts, joints, consumables, tools, warnings, notes, example, source,
            )
        }

        private fun param(e: JsonElement, path: String): ParamDef? {
            val o = obj(e, path) ?: return null
            val key = str(o, "key", path)
            val label = str(o, "label", path)
            val type = str(o, "type", path)
            return when (type) {
                null -> null
                "length", "int" -> {
                    val d = int(o, "default", path)
                    val mn = int(o, "min", path)
                    val mx = int(o, "max", path)
                    if (key == null || label == null || d == null || mn == null || mx == null) null
                    else if (type == "length") LengthParam(key, label, d, mn, mx) else IntParam(key, label, d, mn, mx)
                }
                "bool" -> {
                    val de = o["default"]
                    val d = when {
                        de is JsonPrimitive && !de.isString && de.content == "true" -> true
                        de is JsonPrimitive && !de.isString && de.content == "false" -> false
                        intOf(de) == 1 -> true
                        intOf(de) == 0 -> false
                        else -> { err(sub(path, "default"), if (de == null) "Pflichtfeld fehlt" else "true oder false erwartet"); null }
                    }
                    if (key == null || label == null || d == null) null else BoolParam(key, label, d)
                }
                "choice" -> {
                    val d = int(o, "default", path)
                    var opts: List<Int>? = null
                    val oe = o["options"]
                    if (oe == null || oe is JsonNull) err(sub(path, "options"), "Pflichtfeld fehlt")
                    else if (oe !is JsonArray || oe.isEmpty()) err(sub(path, "options"), "Nichtleere Liste von Zahlen erwartet")
                    else {
                        val list = oe.mapIndexed { i, x -> intOf(x).also { if (it == null) err("${sub(path, "options")}[$i]", "Ganzzahl erwartet") } }
                        if (list.all { it != null }) opts = list.filterNotNull()
                    }
                    if (key == null || label == null || d == null || opts == null) null else ChoiceParam(key, label, d, opts)
                }
                "material" -> {
                    val kindName = str(o, "kind", path)
                    val kind = kindName?.let {
                        MaterialKind.fromJson(it) ?: run { err(sub(path, "kind"), "Unbekannte Materialart '$it' (platte, rueckwand oder kantholz)"); null }
                    }
                    val d = str(o, "default", path)
                    if (key == null || label == null || kind == null || d == null) null else MaterialParam(key, label, kind, d)
                }
                else -> { err(sub(path, "type"), "Unbekannter Typ '$type' (length, int, bool, choice oder material)"); null }
            }
        }

        private fun part(e: JsonElement, path: String): PartDef? {
            val o = obj(e, path) ?: return null
            val name = str(o, "name", path)
            val count = cond(o, "count", path, true)
            val length = cond(o, "length", path, true)
            val width = cond(o, "width", path, false)
            val thickness = cond(o, "thickness", path, false)
            val material = str(o, "material", path, false)
            val note = str(o, "note", path, false)
            val w = cond(o, "when", path, false)
            if (name == null || count == null || length == null) return null
            if (errors.any { it.path.startsWith("$path.") }) return null
            return PartDef(name, count, length, width, thickness, material, note, w)
        }

        private fun joint(e: JsonElement, path: String): JointDef? {
            val o = obj(e, path) ?: return null
            val name = str(o, "name", path)
            val count = cond(o, "count", path, true)
            val length = cond(o, "length", path, true)
            val w = cond(o, "when", path, false)
            val joinPath = sub(path, "join")
            var mode: JoinMode? = null
            when (val j = o["join"]) {
                null, is JsonNull -> err(joinPath, "Pflichtfeld fehlt (\"chosen\" oder Objekt mit consumable)")
                is JsonPrimitive ->
                    if (j.isString && j.content == "chosen") mode = JoinMode.Chosen
                    else err(joinPath, "\"chosen\" oder Objekt mit consumable erwartet")
                is JsonObject -> {
                    val cons = str(j, "consumable", joinPath)
                    val spacing = int(j, "spacing", joinPath, false)
                    val perJoint = int(j, "perJoint", joinPath, false)
                    val min = int(j, "min", joinPath, false) ?: 2
                    if (j["spacing"].let { it == null || it is JsonNull } && j["perJoint"].let { it == null || it is JsonNull }) {
                        err(joinPath, "spacing oder perJoint fehlt")
                    } else if (cons != null && errors.none { it.path.startsWith(joinPath) }) {
                        mode = JoinMode.Fixed(cons, spacing, min, perJoint)
                    }
                }
                else -> err(joinPath, "\"chosen\" oder Objekt mit consumable erwartet")
            }
            val stockName = str(o, "stock", path, mode == JoinMode.Chosen)
            val stock = stockName?.let {
                Stock.fromJson(it) ?: run { err(sub(path, "stock"), "Unbekannte Stockart '$it' (platte oder kantholz)"); null }
            }
            val thickness = cond(o, "thickness", path, mode == JoinMode.Chosen)
            if (name == null || count == null || length == null || mode == null) return null
            if (errors.any { it.path.startsWith("$path.") }) return null
            return JointDef(name, count, length, mode, stock, thickness, w)
        }

        private fun consumable(e: JsonElement, path: String): ConsumableDef? {
            val o = obj(e, path) ?: return null
            val name = str(o, "name", path)
            val count = cond(o, "count", path, true)
            val unit = str(o, "unit", path, false) ?: "Stk"
            val w = cond(o, "when", path, false)
            if (name == null || count == null) return null
            if (errors.any { it.path.startsWith("$path.") }) return null
            return ConsumableDef(name, count, unit, w)
        }

        private fun tool(e: JsonElement, path: String): ToolRef? {
            val o = obj(e, path) ?: return null
            val id = str(o, "id", path, false)
            val name = str(o, "name", path, false)
            val w = cond(o, "when", path, false)
            if (id == null && name == null) { err(path, "id oder name fehlt"); return null }
            if (errors.any { it.path.startsWith("$path.") }) return null
            return ToolRef(id, name, w)
        }

        private fun text(e: JsonElement, path: String): TextDef? {
            val o = obj(e, path) ?: return null
            val t = str(o, "text", path)
            val w = cond(o, "when", path, false)
            if (t == null || errors.any { it.path.startsWith("$path.") }) return null
            return TextDef(t, w)
        }

        private fun example(e: JsonElement, path: String): ExampleDef? {
            val o = obj(e, path) ?: return null
            val inputs = LinkedHashMap<String, JsonPrimitive>()
            val ie = o["inputs"]
            if (ie == null || ie is JsonNull) err(sub(path, "inputs"), "Pflichtfeld fehlt")
            else if (ie !is JsonObject) err(sub(path, "inputs"), "Objekt erwartet")
            else for ((k, v) in ie) {
                if (v is JsonPrimitive && v !is JsonNull) inputs[k] = v
                else err("${sub(path, "inputs")}.$k", "Zahl, Text oder true/false erwartet")
            }
            val joinType = str(o, "joinType", path, false)
            val expected = mutableListOf<ExpectedPart>()
            val ee = o["expectedParts"]
            if (ee == null || ee is JsonNull) err(sub(path, "expectedParts"), "Pflichtfeld fehlt")
            else if (ee !is JsonArray) err(sub(path, "expectedParts"), "Liste erwartet")
            else ee.forEachIndexed { i, x ->
                val pp = "${sub(path, "expectedParts")}[$i]"
                val po = obj(x, pp) ?: return@forEachIndexed
                val n = str(po, "name", pp)
                val c = int(po, "count", pp)
                val l = int(po, "length", pp)
                val w = int(po, "width", pp)
                val t = int(po, "thickness", pp)
                if (n != null && c != null && l != null && w != null && t != null) expected += ExpectedPart(n, c, l, w, t)
            }
            if (errors.any { it.path.startsWith(path) }) return null
            return ExampleDef(inputs, joinType, expected)
        }
    }
}
