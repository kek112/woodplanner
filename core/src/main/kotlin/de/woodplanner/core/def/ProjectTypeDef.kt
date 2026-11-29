package de.woodplanner.core.def

import de.woodplanner.core.catalog.MaterialKind
import de.woodplanner.core.catalog.Stock
import de.woodplanner.core.expr.Expr
import kotlinx.serialization.json.JsonPrimitive

data class DefError(val path: String, val message: String)

sealed interface ParamDef {
    val key: String
    val label: String
}

data class LengthParam(override val key: String, override val label: String, val default: Int, val min: Int, val max: Int) : ParamDef
data class IntParam(override val key: String, override val label: String, val default: Int, val min: Int, val max: Int) : ParamDef
data class BoolParam(override val key: String, override val label: String, val default: Boolean) : ParamDef
data class ChoiceParam(override val key: String, override val label: String, val default: Int, val options: List<Int>) : ParamDef
data class MaterialParam(override val key: String, override val label: String, val kind: MaterialKind, val default: String) : ParamDef

/** Geparste Formel samt Quelltext. */
data class Cond(val src: String, val expr: Expr)

data class PartDef(
    val name: String,
    val count: Cond,
    val length: Cond,
    val width: Cond?,
    val thickness: Cond?,
    val material: String?,
    val note: String?,
    val whenCond: Cond?,
)

sealed interface JoinMode {
    object Chosen : JoinMode
    data class Fixed(val consumable: String, val spacing: Int?, val min: Int, val perJoint: Int?) : JoinMode
}

data class JointDef(
    val name: String,
    val count: Cond,
    val length: Cond,
    val mode: JoinMode,
    val stock: Stock?,
    val thickness: Cond?,
    val whenCond: Cond?,
)

data class ConsumableDef(val name: String, val count: Cond, val unit: String, val whenCond: Cond?)

data class ToolRef(val id: String?, val name: String?, val whenCond: Cond?)

data class TextDef(val text: String, val whenCond: Cond?)

data class ExpectedPart(val name: String, val count: Int, val length: Int, val width: Int, val thickness: Int)

data class ExampleDef(
    val inputs: Map<String, JsonPrimitive>,
    val joinType: String?,
    val expectedParts: List<ExpectedPart>,
)

data class ProjectTypeDef(
    val format: Int,
    val id: String,
    val name: String,
    val version: Int,
    val description: String,
    val parameters: List<ParamDef>,
    val joinTypes: List<String>,
    val derived: Map<String, Cond>,
    val parts: List<PartDef>,
    val joints: List<JointDef>,
    val consumables: List<ConsumableDef>,
    val tools: List<ToolRef>,
    val warnings: List<TextDef>,
    val notes: List<TextDef>,
    val example: ExampleDef?,
    val sourceJson: String,
)
