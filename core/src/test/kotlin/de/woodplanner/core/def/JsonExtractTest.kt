package de.woodplanner.core.def

import org.junit.jupiter.api.Test
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull

class JsonExtractTest {
    @Test fun fencedBlock() {
        val t = "Hier ist dein Typ:\n```json\n{\"a\":1}\n```\nViel Spaß"
        assertEquals("{\"a\":1}", JsonExtract.extract(t))
    }

    @Test fun firstOfTwoBlocks() {
        val t = "```json\n{\"a\":1}\n```\ntext\n```json\n{\"b\":2}\n```"
        assertEquals("{\"a\":1}", JsonExtract.extract(t))
    }

    @Test fun fenceWithoutLanguage() {
        assertEquals("{\"a\":1}", JsonExtract.extract("x\n```\n{\"a\":1}\n```"))
    }

    @Test fun noFence() {
        assertEquals("{\"a\":{\"b\":2}}", JsonExtract.extract("bla {\"a\":{\"b\":2}} bla"))
    }

    @Test fun none() {
        assertNull(JsonExtract.extract("kein json"))
    }
}
