package de.woodplanner.core.builtin

import de.woodplanner.core.def.DefinitionParser
import de.woodplanner.core.def.ParseResult
import de.woodplanner.core.def.ProjectTypeDef

/** Eingebaute Projekttypen, geladen aus `projecttypes/<id>.json` im Classpath. */
object BuiltinTypes {
    private val fileIds = listOf("sideboard", "nachtschrank", "werkbank")

    val all: List<ProjectTypeDef> by lazy { fileIds.mapNotNull { load(it) } }
    val ids: Set<String> by lazy { all.map { it.id }.toSet() }

    fun get(id: String): ProjectTypeDef? = all.firstOrNull { it.id == id }

    private fun load(id: String): ProjectTypeDef? {
        val url = BuiltinTypes::class.java.getResource("/projecttypes/$id.json") ?: return null
        val text = url.readText(Charsets.UTF_8)
        return when (val r = DefinitionParser.parse(text)) {
            is ParseResult.Ok -> r.def.also {
                if (it.id != id) throw IllegalStateException("Eingebaute Definition $id hat abweichende id '${it.id}'")
            }
            is ParseResult.Failed -> throw IllegalStateException("Eingebaute Definition $id ungültig: ${r.errors}")
        }
    }
}
