package de.woodplanner.core.calc

data class PartLine(
    val name: String,
    val count: Int,
    val lengthMm: Int,
    val widthMm: Int,
    val thicknessMm: Int,
    val material: String,
    val note: String?,
)

data class ToolLine(val name: String, val note: String?, val inCatalog: Boolean)

data class ConsumableLine(val name: String, val count: Int, val unit: String)

data class CalcResult(
    val parts: List<PartLine>,
    val tools: List<ToolLine>,
    val consumables: List<ConsumableLine>,
    val warnings: List<String>,
    val notes: List<String>,
)
