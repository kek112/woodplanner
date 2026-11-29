package de.woodplanner.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import de.woodplanner.app.ui.WoodplannerNavHost
import de.woodplanner.app.ui.theme.WoodplannerTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            WoodplannerTheme {
                WoodplannerNavHost()
            }
        }
    }
}
