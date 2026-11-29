package de.woodplanner.app.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument

/** Navigation routes shared by all screens. */
object Routes {
    const val ARG_PROJECT_ID = "projectId"

    const val PROJECTS = "projects"
    const val TYPE_PICKER = "typePicker"
    const val PARAMS = "params/{$ARG_PROJECT_ID}"
    const val RESULT = "result/{$ARG_PROJECT_ID}"
    const val TYPES = "types"
    const val IMPORT = "import"

    const val START = PROJECTS

    fun params(projectId: Long): String = "params/$projectId"
    fun result(projectId: Long): String = "result/$projectId"
}

@Composable
fun WoodplannerNavHost() {
    val navController = rememberNavController()
    val projectIdArg = listOf(navArgument(Routes.ARG_PROJECT_ID) { type = NavType.LongType })

    NavHost(navController = navController, startDestination = Routes.START) {
        composable(Routes.PROJECTS) { PlaceholderScreen("Projekte") }
        composable(Routes.TYPE_PICKER) { PlaceholderScreen("Projekttyp wählen") }
        composable(Routes.PARAMS, arguments = projectIdArg) { PlaceholderScreen("Maße") }
        composable(Routes.RESULT, arguments = projectIdArg) { PlaceholderScreen("Ergebnis") }
        composable(Routes.TYPES) { PlaceholderScreen("Projekttypen") }
        composable(Routes.IMPORT) { PlaceholderScreen("Projekttyp importieren") }
    }
}

/** Temporary screen until the real screens arrive (Tasks 13-14). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlaceholderScreen(title: String) {
    Scaffold(topBar = { TopAppBar(title = { Text(title) }) }) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            Text(title, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(16.dp))
        }
    }
}
