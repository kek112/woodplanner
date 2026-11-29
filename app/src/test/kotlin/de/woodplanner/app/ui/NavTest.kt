package de.woodplanner.app.ui

import org.junit.Assert.assertEquals
import org.junit.Test

class NavTest {

    @Test
    fun routePatternsAreAsSpecified() {
        assertEquals("projects", Routes.PROJECTS)
        assertEquals("typePicker", Routes.TYPE_PICKER)
        assertEquals("params/{projectId}", Routes.PARAMS)
        assertEquals("result/{projectId}", Routes.RESULT)
        assertEquals("types", Routes.TYPES)
        assertEquals("import", Routes.IMPORT)
    }

    @Test
    fun startDestinationIsProjects() {
        assertEquals(Routes.PROJECTS, Routes.START)
    }

    @Test
    fun routeBuildersFillInProjectId() {
        assertEquals("params/42", Routes.params(42L))
        assertEquals("result/7", Routes.result(7L))
    }
}
