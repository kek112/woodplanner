package de.woodplanner.core.calc

import de.woodplanner.core.def.DefinitionParser
import de.woodplanner.core.def.ParseResult
import de.woodplanner.core.def.ProjectTypeDef

internal fun testDef(
    params: String,
    joinTypes: String = """["schrauben","taschenloch","duebel"]""",
    derived: String = "{}",
    parts: String = "",
    joints: String = "",
    consumables: String = "",
    tools: String = "",
    warnings: String = "",
    notes: String = "",
): ProjectTypeDef {
    val json = """{"format":1,"id":"t","name":"T","version":1,
        "parameters":[$params],"joinTypes":$joinTypes,"derived":$derived,
        "parts":[$parts],"joints":[$joints],"consumables":[$consumables],"tools":[$tools],
        "warnings":[$warnings],"notes":[$notes]}"""
    return when (val r = DefinitionParser.parse(json)) {
        is ParseResult.Ok -> r.def
        is ParseResult.Failed -> error("Parser: ${r.errors}")
    }
}
