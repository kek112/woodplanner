package de.woodplanner.core.calc

import de.woodplanner.core.catalog.MaterialKind
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.assertThrows

class ParamValuesTest {
    private val def = testDef(
        params = """
            {"key":"H","label":"Höhe","type":"length","default":800,"min":200,"max":2000},
            {"key":"b","label":"Bool","type":"bool","default":true},
            {"key":"c","label":"Wahl","type":"choice","default":1,"options":[0,1,2]},
            {"key":"s","label":"Material","type":"material","kind":"platte","default":"multiplex-18"}
        """,
        joinTypes = """["schrauben","duebel"]""",
        parts = """{"name":"A","count":"1","length":"H","width":"10","thickness":"s"}""",
    )

    @Test fun defaultsUseDefinitionDefaults() {
        val d = defaults(def)
        assertEquals("schrauben", d.joinType)
        assertEquals(ParamValue.Num(800), d.values["H"])
        assertEquals(ParamValue.Num(1), d.values["b"])
        assertEquals(ParamValue.Mat("multiplex-18", null, MaterialKind.PLATTE), d.values["s"])
    }

    @Test fun roundTrip() {
        val input = ProjectInput(
            mapOf(
                "B" to ParamValue.Num(1600),
                "s" to ParamValue.Mat("multiplex-18", null, MaterialKind.PLATTE),
                "t" to ParamValue.Mat(null, 17, MaterialKind.PLATTE),
                "r" to ParamValue.Mat("hdf-3", null, MaterialKind.RUECKWAND),
            ),
            "schrauben",
        )
        val json = ParamValuesCodec.encode(input)
        assertEquals(input, ParamValuesCodec.decode(json))
    }

    @Test fun encodeShape() {
        val input = ProjectInput(
            mapOf(
                "B" to ParamValue.Num(1600),
                "s" to ParamValue.Mat("multiplex-18", null, MaterialKind.PLATTE),
                "t" to ParamValue.Mat(null, 17, MaterialKind.PLATTE),
            ),
            "schrauben",
        )
        assertEquals(
            """{"joinType":"schrauben","values":{"B":1600,"s":{"material":"multiplex-18"},"t":{"customMm":17,"kind":"platte"}}}""",
            ParamValuesCodec.encode(input),
        )
    }

    @Test fun malformedJsonThrowsIllegalArgument() {
        assertThrows<IllegalArgumentException> { ParamValuesCodec.decode("{nope") }
        assertThrows<IllegalArgumentException> { ParamValuesCodec.decode("[1]") }
    }

    @Test fun reconcileDropsRenamedKeyAndDefaultsNewOne() {
        val stored = ProjectInput(mapOf("Hoehe" to ParamValue.Num(900)), "schrauben")
        val r = reconcile(def, stored)
        assertEquals(setOf("H", "b", "c", "s"), r.values.keys)
        assertEquals(ParamValue.Num(800), r.values["H"])
    }

    @Test fun reconcileKeepsValidValues() {
        val stored = defaults(def).let { it.copy(values = it.values + ("H" to ParamValue.Num(900)) + ("c" to ParamValue.Num(2))) }
        val r = reconcile(def, stored)
        assertEquals(ParamValue.Num(900), r.values["H"])
        assertEquals(ParamValue.Num(2), r.values["c"])
    }

    @Test fun reconcileUnknownMaterialAndWrongTypes() {
        val stored = ProjectInput(
            mapOf(
                "s" to ParamValue.Mat("eiche-99", null, MaterialKind.PLATTE),
                "H" to ParamValue.Mat("multiplex-18", null, MaterialKind.PLATTE),
                "c" to ParamValue.Num(7),
                "b" to ParamValue.Num(5),
            ),
            "schrauben",
        )
        val r = reconcile(def, stored)
        assertEquals(ParamValue.Mat("multiplex-18", null, MaterialKind.PLATTE), r.values["s"])
        assertEquals(ParamValue.Num(800), r.values["H"])
        assertEquals(ParamValue.Num(1), r.values["c"])
        assertEquals(ParamValue.Num(1), r.values["b"])
    }

    @Test fun reconcileKeepsCustomThickness() {
        val stored = ProjectInput(mapOf("s" to ParamValue.Mat(null, 17, MaterialKind.PLATTE)), "schrauben")
        assertEquals(ParamValue.Mat(null, 17, MaterialKind.PLATTE), reconcile(def, stored).values["s"])
    }

    @Test fun reconcileUnavailableJoinType() {
        val r = reconcile(def, ProjectInput(emptyMap(), "taschenloch"))
        assertEquals("schrauben", r.joinType)
    }
}
