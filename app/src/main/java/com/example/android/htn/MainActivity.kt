package com.example.android.htn

import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.runtime.getValue
import androidx.compose.runtime.DisposableEffect
import androidx.compose.foundation.isSystemInDarkTheme
import android.graphics.Color
import androidx.activity.SystemBarStyle
import com.example.android.htn.ui.components.AppBackground
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.example.android.htn.ui.AppRoot
import com.example.android.htn.ui.theme.AttendanceTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val themeSettings = (application as AttendanceApp).themeSettings
        setContent {
            val mode by themeSettings.mode.collectAsStateWithLifecycle()
            val dark = mode.isDark(isSystemInDarkTheme())
            // Status and navigation bar icons have to contrast with the app's look, not the phone's.
            DisposableEffect(dark) {
                val bars = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { dark }
                enableEdgeToEdge(statusBarStyle = bars, navigationBarStyle = bars)
                onDispose {}
            }
            AttendanceTheme(darkTheme = dark) {
                AppBackground { AppRoot() }
            }
        }
    }
}
