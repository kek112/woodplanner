package de.woodplanner.core.calc

import de.woodplanner.core.catalog.Catalog
import de.woodplanner.core.catalog.JoinSpec
import de.woodplanner.core.catalog.MaterialKind
import de.woodplanner.core.def.BoolParam
import de.woodplanner.core.def.ChoiceParam
import de.woodplanner.core.def.Cond
import de.woodplanner.core.def.IntParam
import de.woodplanner.core.def.JoinMode
import de.woodplanner.core.def.LengthParam
import de.woodplanner.core.def.MaterialParam
import de.woodplanner.core.def.PartDef
import de.woodplanner.core.def.ProjectTypeDef
import de.woodplanner.core.def.StaticChecks

object Calculator {
    /** Berechnet Stückliste, Werkzeuge, Verbrauchsmaterial und Hinweise. Wirft nie. */
    fun calculate(def: ProjectTypeDef, input: ProjectInput): CalcResult =
        try {
            Run(def, reconcile(def, input)).run()
        } catch (e: Exception) {
            CalcResult(emptyList(), emptyList(), emptyList(), listOf("Berechnung fehlgeschlagen: ${e.message}"), emptyList())
        }
}

private class Run(val def: ProjectTypeDef, val input: ProjectInput) {
    val warnings = ArrayList<String>()
    val env = HashMap<String, Double>()
    val parts = ArrayList<PartLine>()
    val consumables = LinkedHashMap<String, ConsumableLine>()
    val defTools = ArrayList<Pair<String, ToolLine>>()
    val joinTools = ArrayList<Pair<String, ToolLine>>()
    val notes = ArrayList<String>()
    val extrasAdded = HashSet<String>()

    fun run(): CalcResult {
        buildEnv()
        for (k in StaticChecks.derivedOrder(def)) {
            val v = evalOrNull(def.derived.getValue(k), "derived.$k")
            if (v != null) env[k] = v
        }
        def.parts.forEachIndexed { i, p -> part(i, p) }
        def.joints.forEachIndexed { i, j -> joint(i, j) }
        def.consumables.forEachIndexed { i, c ->
            if (!active(c.whenCond, "consumables[$i].when")) return@forEachIndexed
            val n = evalInt(c.count, "consumables[$i].count") ?: return@forEachIndexed
            addConsumable(c.name, n, c.unit)
        }
        def.tools.forEachIndexed { i, t ->
            if (!active(t.whenCond, "tools[$i].when")) return@forEachIndexed
            defTools += when {
                t.id != null -> toolEntry(t.id)
                t.name != null -> "name:${t.name}" to ToolLine(t.name, null, false)
                else -> return@forEachIndexed
            }
        }
        def.warnings.forEachIndexed { i, w -> if (active(w.whenCond, "warnings[$i].when")) warnings += w.text }
        def.notes.forEachIndexed { i, n -> if (active(n.whenCond, "notes[$i].when")) notes += n.text }

        val tools = LinkedHashMap<String, ToolLine>()
        for (id in Catalog.baseToolIds) tools.putIfAbsent("id:$id", toolLine(id))
        for ((key, t) in defTools + joinTools) tools.putIfAbsent(key, t)
        return CalcResult(parts, tools.values.toList(), consumables.values.toList(), warnings, notes)
    }

    private fun toolEntry(id: String): Pair<String, ToolLine> = "id:$id" to toolLine(id)

    private fun toolLine(id: String): ToolLine {
        val t = Catalog.tool(id) ?: return ToolLine(id, null, false)
        return ToolLine(t.name, t.note, true)
    }

    // ---- Umgebung -------------------------------------------------------

    private fun buildEnv() {
        for (p in def.parameters) {
            val v = input.values.getValue(p.key)
            when (p) {
                is LengthParam, is IntParam -> {
                    val n = (v as ParamValue.Num).value
                    env[p.key] = n.toDouble()
                    val range = if (p is LengthParam) Triple(p.label, p.min, p.max) else Triple(p.label, (p as IntParam).min, p.max)
                    if (n < range.second || n > range.third) {
                        val unit = if (p is LengthParam) " mm" else ""
                        warnings += "${range.first} liegt außerhalb ${range.second}–${range.third}$unit"
                    }
                }
                is BoolParam, is ChoiceParam -> env[p.key] = (v as ParamValue.Num).value.toDouble()
                is MaterialParam -> env[p.key] = materialThickness(v as ParamValue.Mat).toDouble()
            }
        }
        for (t in Catalog.joinTypes.keys) env["join_$t"] = if (t == input.joinType) 1.0 else 0.0
    }

    private fun materialThickness(m: ParamValue.Mat): Int =
        m.materialId?.let { Catalog.material(it)?.thicknessMm } ?: m.customMm ?: 0

    private fun materialLabel(m: ParamValue.Mat): String {
        m.materialId?.let { id -> Catalog.material(id)?.let { return it.name } }
        val mm = m.customMm ?: 0
        return when (m.kind) {
            MaterialKind.PLATTE -> "Platte $mm mm (eigene Stärke)"
            MaterialKind.RUECKWAND -> "Rückwand $mm mm (eigene Stärke)"
            MaterialKind.KANTHOLZ -> "Kantholz $mm×$mm (eigene Stärke)"
        }
    }

    // ---- Auswertung -----------------------------------------------------

    private fun evalOrNull(c: Cond, path: String): Double? =
        try {
            val v = c.expr.eval(env)
            if (v.isNaN() || v.isInfinite()) throw IllegalStateException("Ergebnis ist keine Zahl")
            v
        } catch (e: RuntimeException) {
            warnings += "Formel in $path: ${e.message ?: e.javaClass.simpleName}"
            null
        }

    private fun evalInt(c: Cond, path: String): Int? {
        val v = evalOrNull(c, path) ?: return null
        val f = Math.floor(v + 1e-9)
        if (f > Int.MAX_VALUE || f < Int.MIN_VALUE) {
            warnings += "Formel in $path: Wert außerhalb des Zahlenbereichs"
            return null
        }
        return f.toInt()
    }

    /** Fehlendes `when` heißt aktiv; Fehler in `when` lassen den Eintrag entfallen. */
    private fun active(c: Cond?, path: String): Boolean {
        c ?: return true
        val v = evalOrNull(c, path) ?: return false
        return v != 0.0
    }

    // ---- Teile ----------------------------------------------------------

    private fun part(i: Int, p: PartDef) {
        val b = "parts[$i]"
        if (!active(p.whenCond, "$b.when")) return
        val count = evalInt(p.count, "$b.count") ?: return
        val length = evalInt(p.length, "$b.length")
        val width = p.width?.let { evalInt(it, "$b.width") }
        val thicknessCalc = p.thickness?.let { evalInt(it, "$b.thickness") }
        if (length == null || (p.width != null && width == null) || (p.thickness != null && thicknessCalc == null)) return
        if (count <= 0) return

        var label = ""
        var matThickness: Int? = null
        var kind: MaterialKind? = null
        p.material?.let { key ->
            val param = def.parameters.firstOrNull { it.key == key } as? MaterialParam
            if (param != null) {
                val m = input.values.getValue(key) as ParamValue.Mat
                label = materialLabel(m); matThickness = materialThickness(m); kind = param.kind
            } else {
                Catalog.material(key)?.let { label = it.name; matThickness = it.thicknessMm; kind = it.kind }
            }
        }
        val edge = if (kind == MaterialKind.KANTHOLZ) matThickness else null
        val w = width ?: edge ?: 0
        val t = thicknessCalc ?: edge ?: matThickness ?: 0
        parts += PartLine(p.name, count, length, w, t, label, p.note)
        if (length <= 0 || w <= 0 || t <= 0) warnings += "${p.name}: Maß ≤ 0 mm"
    }

    // ---- Verbindungen ---------------------------------------------------

    private fun perPlace(length: Int, spacing: Int?, min: Int, perJoint: Int?): Int =
        perJoint ?: if (spacing != null && spacing > 0) maxOf(min, length / spacing + 1) else min

    private fun joint(i: Int, j: de.woodplanner.core.def.JointDef) {
        val b = "joints[$i]"
        if (!active(j.whenCond, "$b.when")) return
        val places = evalInt(j.count, "$b.count") ?: return
        val length = evalInt(j.length, "$b.length") ?: return
        if (places <= 0) return
        when (val mode = j.mode) {
            is JoinMode.Fixed -> {
                val n = places * perPlace(length, mode.spacing, mode.min, mode.perJoint)
                addConsumable(mode.consumable, n, "Stk")
            }
            JoinMode.Chosen -> chosen(b, j, places, length)
        }
    }

    private fun chosen(b: String, j: de.woodplanner.core.def.JointDef, places: Int, length: Int) {
        val stock = j.stock ?: return
        val thicknessCond = j.thickness ?: return
        val thickness = evalInt(thicknessCond, "$b.thickness") ?: return
        val spec: JoinSpec? = Catalog.joinSpec(input.joinType, stock)
        if (spec == null) {
            warnings += "Verbindungsart ${input.joinType} ist für ${stock.jsonName} nicht verfügbar"
            return
        }
        val row = spec.sizes.firstOrNull { thickness in it.minMm..it.maxMm }
        val n = places * perPlace(length, spec.spacing, spec.min, spec.perJoint)
        val dowel: String?
        if (row != null) {
            addConsumable(row.consumable, n, "Stk")
            dowel = Regex("""(\d+)\s*×""").find(row.consumable)?.groupValues?.get(1)
        } else {
            val word = spec.sizes.firstOrNull()?.consumable?.substringBefore(' ') ?: spec.joinType
            addConsumable("$word passend zu $thickness mm wählen", n, "Stk")
            warnings += "Für $thickness mm gibt es keine Standardgröße ($word)"
            dowel = null
        }
        for (id in spec.toolIds) {
            if (id == "bohrer-duebel") {
                if (dowel != null) {
                    val drill = "bohrer-$dowel"
                    joinTools += if (Catalog.tool(drill) != null) toolEntry(drill)
                    else "name:Holzbohrer $dowel mm" to ToolLine("Holzbohrer $dowel mm", null, false)
                }
            } else joinTools += toolEntry(id)
        }
        for (e in spec.extras) if (extrasAdded.add(e)) addConsumable(e, 1, "Stk")
    }

    private fun addConsumable(name: String, count: Int, unit: String) {
        if (count <= 0) return
        val old = consumables[name]
        consumables[name] = if (old == null) ConsumableLine(name, count, unit) else old.copy(count = old.count + count)
    }
}
