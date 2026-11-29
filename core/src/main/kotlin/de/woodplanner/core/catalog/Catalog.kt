package de.woodplanner.core.catalog

enum class MaterialKind(val jsonName: String) {
    PLATTE("platte"), RUECKWAND("rueckwand"), KANTHOLZ("kantholz");

    companion object {
        fun fromJson(name: String): MaterialKind? = entries.firstOrNull { it.jsonName == name }
    }
}

enum class Stock(val jsonName: String) {
    PLATTE("platte"), KANTHOLZ("kantholz");

    companion object {
        fun fromJson(name: String): Stock? = entries.firstOrNull { it.jsonName == name }
    }
}

data class Material(val id: String, val name: String, val kind: MaterialKind, val thicknessMm: Int)

data class Tool(val id: String, val name: String, val note: String? = null)

data class SizeRow(val minMm: Int, val maxMm: Int, val consumable: String)

data class JoinSpec(
    val joinType: String,
    val stock: Stock,
    val sizes: List<SizeRow>,
    val spacing: Int?,
    val min: Int,
    val perJoint: Int?,
    val toolIds: List<String>,
    val extras: List<String>,
)

object Catalog {
    private fun plates(id: String, name: String, thicknesses: List<Int>) =
        thicknesses.map { Material("$id-$it", "$name $it mm", MaterialKind.PLATTE, it) }

    val materials: List<Material> =
        plates("multiplex", "Multiplex", listOf(12, 15, 18, 21)) +
            plates("leimholz", "Leimholz", listOf(18, 19, 27)) +
            plates("mdf", "MDF", listOf(16, 19)) +
            plates("span", "Spanplatte", listOf(16, 19)) +
            Material("hdf-3", "HDF 3 mm", MaterialKind.RUECKWAND, 3) +
            Material("sperrholz-4", "Sperrholz 4 mm", MaterialKind.RUECKWAND, 4) +
            listOf(45, 60, 70, 80).map { Material("kantholz-$it", "Kantholz $it×$it", MaterialKind.KANTHOLZ, it) }

    val tools: List<Tool> = listOf(
        Tool("massband", "Maßband/Zollstock"),
        Tool("winkel", "Anschlagwinkel"),
        Tool("bleistift", "Bleistift"),
        Tool("saege", "Handkreissäge mit Führungsschiene", "oder Zuschnitt im Baumarkt"),
        Tool("schleifer", "Schleifpapier/Schleifer"),
        Tool("akkuschrauber", "Akkuschrauber"),
    ) + listOf(3, 4, 5, 6, 8, 10).map { Tool("bohrer-$it", "Holzbohrer $it mm") } + listOf(
        Tool("senker", "Senker"),
        Tool("taschenlochlehre", "Taschenlochbohrlehre mit Stufenbohrer"),
        Tool("duebellehre", "Dübellehre/Bohrschablone"),
        Tool("tiefenstopp", "Tiefenstopp"),
        Tool("zwingen", "Zwingen"),
        Tool("gummihammer", "Gummihammer"),
        Tool("forstner-35", "Forstnerbohrer 35 mm"),
        Tool("lochreihenschablone", "Lochreihenschablone oder Abstandsklotz"),
    )

    val joinTypes: Map<String, String> = linkedMapOf(
        "schrauben" to "Verschrauben",
        "taschenloch" to "Taschenlöcher",
        "duebel" to "Holzdübel mit Bohrschablone",
    )

    val baseToolIds: List<String> = listOf("massband", "winkel", "bleistift", "saege", "schleifer")

    private val leim = listOf("Holzleim (1 Flasche)")

    val joinSpecs: List<JoinSpec> = listOf(
        JoinSpec(
            "schrauben", Stock.PLATTE,
            listOf(
                SizeRow(12, 15, "Spanplattenschraube 3,5 × 30"),
                SizeRow(16, 19, "Spanplattenschraube 4 × 40"),
                SizeRow(20, 24, "Spanplattenschraube 4 × 50"),
                SizeRow(25, 30, "Spanplattenschraube 5 × 60"),
            ),
            150, 2, null, listOf("akkuschrauber", "bohrer-3", "senker"), emptyList(),
        ),
        JoinSpec(
            "taschenloch", Stock.PLATTE,
            listOf(
                SizeRow(12, 15, "Taschenlochschraube 25 mm"),
                SizeRow(16, 24, "Taschenlochschraube 32 mm"),
                SizeRow(25, 30, "Taschenlochschraube 38 mm"),
            ),
            150, 2, null, listOf("taschenlochlehre", "akkuschrauber", "zwingen"), leim,
        ),
        JoinSpec(
            "duebel", Stock.PLATTE,
            listOf(
                SizeRow(12, 15, "Holzdübel 6 × 30"),
                SizeRow(16, 24, "Holzdübel 8 × 40"),
                SizeRow(25, 30, "Holzdübel 10 × 50"),
            ),
            150, 2, null,
            listOf("duebellehre", "bohrer-duebel", "tiefenstopp", "akkuschrauber", "zwingen", "gummihammer"), leim,
        ),
        JoinSpec(
            "schrauben", Stock.KANTHOLZ,
            listOf(
                SizeRow(20, 39, "Konstruktionsschraube 6 × 80"),
                SizeRow(40, 59, "Konstruktionsschraube 6 × 100"),
                SizeRow(60, 79, "Konstruktionsschraube 6 × 120"),
                SizeRow(80, 99, "Konstruktionsschraube 6 × 140"),
                SizeRow(100, 120, "Konstruktionsschraube 6 × 160"),
            ),
            null, 2, 2, listOf("akkuschrauber", "bohrer-4"), emptyList(),
        ),
        JoinSpec(
            "duebel", Stock.KANTHOLZ,
            listOf(
                SizeRow(20, 59, "Holzdübel 8 × 40"),
                SizeRow(60, 120, "Holzdübel 10 × 60"),
            ),
            null, 2, 2,
            listOf("duebellehre", "bohrer-duebel", "tiefenstopp", "zwingen", "gummihammer"), leim,
        ),
    )

    fun material(id: String): Material? = materials.firstOrNull { it.id == id }
    fun tool(id: String): Tool? = tools.firstOrNull { it.id == id }
    fun joinSpec(joinType: String, stock: Stock): JoinSpec? =
        joinSpecs.firstOrNull { it.joinType == joinType && it.stock == stock }
}
