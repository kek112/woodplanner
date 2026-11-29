package de.woodplanner.core.def

import de.woodplanner.core.catalog.Catalog
import de.woodplanner.core.catalog.MaterialKind

/** Semantische Prüfungen einer geparsten Definition. */
object StaticChecks {
    private val joinVars = setOf("join_schrauben", "join_taschenloch", "join_duebel")

    fun check(def: ProjectTypeDef, reservedIds: Set<String> = emptySet()): List<DefError> {
        val errors = mutableListOf<DefError>()
        fun err(path: String, msg: String) { errors += DefError(path, msg) }

        if (def.id in reservedIds) err("id", "ID ist bereits durch einen eingebauten Typ belegt")

        // Parameter
        val seen = HashSet<String>()
        def.parameters.forEachIndexed { i, p ->
            val path = "parameters[$i]"
            if (!seen.add(p.key)) err("$path.key", "doppelter Parameter-Key \"${p.key}\"")
            when (p) {
                is LengthParam -> if (p.default !in p.min..p.max)
                    err("$path.default", "Standardwert ${p.default} liegt nicht zwischen ${p.min} und ${p.max}")
                is IntParam -> if (p.default !in p.min..p.max)
                    err("$path.default", "Standardwert ${p.default} liegt nicht zwischen ${p.min} und ${p.max}")
                is ChoiceParam -> if (p.default !in p.options)
                    err("$path.default", "Standardwert ${p.default} ist nicht in den Optionen")
                is MaterialParam -> {
                    val m = Catalog.material(p.default)
                    if (m == null) err("$path.default", "unbekanntes Material \"${p.default}\"")
                    else if (m.kind != p.kind) err("$path.default", "Material \"${p.default}\" passt nicht zur Art \"${p.kind.jsonName}\"")
                }
                is BoolParam -> {}
            }
        }

        // Join-Typen
        def.joinTypes.forEachIndexed { i, t ->
            if (t !in Catalog.joinTypes) err("joinTypes[$i]", "unbekannte Verbindungsart \"$t\"")
        }

        // Variablen
        val known = def.parameters.map { it.key }.toSet() + def.derived.keys + joinVars
        fun vars(path: String, c: Cond?) {
            c ?: return
            for (v in c.expr.variables()) if (v !in known) err(path, "unbekannte Variable \"$v\"")
        }
        def.derived.forEach { (k, c) -> vars("derived.$k", c) }
        def.parts.forEachIndexed { i, p ->
            val b = "parts[$i]"
            vars("$b.count", p.count); vars("$b.length", p.length); vars("$b.width", p.width)
            vars("$b.thickness", p.thickness); vars("$b.when", p.whenCond)
        }
        def.joints.forEachIndexed { i, j ->
            val b = "joints[$i]"
            vars("$b.count", j.count); vars("$b.length", j.length)
            vars("$b.thickness", j.thickness); vars("$b.when", j.whenCond)
        }
        def.consumables.forEachIndexed { i, c ->
            vars("consumables[$i].count", c.count); vars("consumables[$i].when", c.whenCond)
        }
        def.tools.forEachIndexed { i, t -> vars("tools[$i].when", t.whenCond) }
        def.warnings.forEachIndexed { i, w -> vars("warnings[$i].when", w.whenCond) }
        def.notes.forEachIndexed { i, n -> vars("notes[$i].when", n.whenCond) }

        // Zyklen
        errors += cycles(def)

        // Teile: Material und Kantholz
        val materialParams = def.parameters.filterIsInstance<MaterialParam>().associateBy { it.key }
        def.parts.forEachIndexed { i, p ->
            val b = "parts[$i]"
            val mat = p.material
            val kind: MaterialKind? = when {
                mat == null -> null
                mat in materialParams -> materialParams.getValue(mat).kind
                else -> Catalog.material(mat)?.kind.also {
                    if (it == null) err("$b.material", "unbekanntes Material \"$mat\"")
                }
            }
            if (p.width == null && kind != MaterialKind.KANTHOLZ) err("$b.width", "Breite darf nur bei Kantholz fehlen")
            if (p.thickness == null && kind == null) err("$b.thickness", "Dicke fehlt (oder Material angeben)")
        }

        // Verbindungen
        def.joints.forEachIndexed { i, j ->
            val stock = j.stock
            if (j.mode is JoinMode.Chosen && stock != null) {
                for (t in def.joinTypes) {
                    if (t in Catalog.joinTypes && Catalog.joinSpec(t, stock) == null)
                        err("joints[$i].stock", "keine Verbindungsdaten für \"$t\" bei ${stock.jsonName}")
                }
            }
        }

        // Werkzeuge
        def.tools.forEachIndexed { i, t ->
            val id = t.id
            if (id != null && Catalog.tool(id) == null) err("tools[$i].id", "unbekanntes Werkzeug \"$id\"")
        }

        // Beispiel
        def.example?.let { ex ->
            for (k in ex.inputs.keys) if (k !in seen) err("example.inputs.$k", "kein Parameter mit Key \"$k\"")
            val jt = ex.joinType
            if (jt != null && jt !in def.joinTypes) err("example.joinType", "Verbindungsart \"$jt\" ist nicht in joinTypes")
        }
        return errors
    }

    private fun deps(def: ProjectTypeDef): Map<String, Set<String>> =
        def.derived.mapValues { (_, c) -> c.expr.variables().filter { it in def.derived }.toSet() }

    private fun cycles(def: ProjectTypeDef): List<DefError> {
        val deps = deps(def)
        val result = mutableListOf<DefError>()
        val done = HashSet<String>()
        val stack = ArrayList<String>()
        fun visit(k: String) {
            val idx = stack.indexOf(k)
            if (idx >= 0) {
                val cyc = stack.subList(idx, stack.size) + k
                result += DefError("derived.${cyc.first()}", "Zyklus: ${cyc.joinToString(" → ")}")
                return
            }
            if (k in done) return
            stack += k
            for (d in deps.getValue(k)) visit(d)
            stack.removeAt(stack.size - 1)
            done += k
        }
        for (k in def.derived.keys) visit(k)
        return result
    }

    /** Abgeleitete Schlüssel, Abhängigkeiten zuerst. Bei Zyklus: Ordenbare, dann Rest in Deklarationsreihenfolge. */
    fun derivedOrder(def: ProjectTypeDef): List<String> {
        val deps = deps(def)
        val out = ArrayList<String>()
        val placed = HashSet<String>()
        var progress = true
        while (progress) {
            progress = false
            for (k in def.derived.keys) {
                if (k !in placed && deps.getValue(k).all { it in placed }) {
                    out += k; placed += k; progress = true
                }
            }
        }
        for (k in def.derived.keys) if (k !in placed) out += k
        return out
    }
}
