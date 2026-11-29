package de.woodplanner.core.catalog

import org.junit.jupiter.api.Test
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue

class CatalogTest {
    @Test
    fun materialLookup() {
        val m = Catalog.material("multiplex-18")!!
        assertEquals(18, m.thicknessMm)
        assertEquals("Multiplex 18 mm", m.name)
        assertEquals("Kantholz 70×70", Catalog.material("kantholz-70")!!.name)
        assertNull(Catalog.material("nope"))
    }

    @Test
    fun kantholzSchraubenFor70() {
        val spec = Catalog.joinSpec("schrauben", Stock.KANTHOLZ)!!
        assertEquals("Konstruktionsschraube 6 × 120", spec.sizes.first { 70 in it.minMm..it.maxMm }.consumable)
        assertEquals(2, spec.perJoint)
    }

    @Test
    fun noTaschenlochForKantholz() {
        assertNull(Catalog.joinSpec("taschenloch", Stock.KANTHOLZ))
    }

    @Test
    fun allToolIdsExist() {
        val ids = Catalog.tools.map { it.id }.toSet()
        Catalog.joinSpecs.flatMap { it.toolIds }.filter { it != "bohrer-duebel" }
            .forEach { assertTrue(it in ids, it) }
        Catalog.baseToolIds.forEach { assertTrue(it in ids, it) }
    }

    @Test
    fun idsUnique() {
        assertEquals(Catalog.materials.size, Catalog.materials.map { it.id }.toSet().size)
        assertEquals(Catalog.tools.size, Catalog.tools.map { it.id }.toSet().size)
        val keys = Catalog.joinSpecs.map { it.joinType to it.stock }
        assertEquals(keys.size, keys.toSet().size)
    }
}
