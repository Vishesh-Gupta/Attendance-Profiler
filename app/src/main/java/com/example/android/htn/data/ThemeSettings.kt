package com.example.android.htn.data

import android.app.UiModeManager
import android.content.Context
import android.os.Build
import androidx.core.content.edit
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

/** How the app picks between its light and dark looks. */
enum class ThemeMode(val label: String) {
    AUTO("Auto"),
    LIGHT("Light"),
    DARK("Dark");

    /** Whether to draw dark, given what the phone itself is set to. */
    fun isDark(systemDark: Boolean): Boolean = when (this) {
        AUTO -> systemDark
        LIGHT -> false
        DARK -> true
    }
}

/** Remembers the chosen [ThemeMode] on this phone. It belongs to the device, not the account. */
class ThemeSettings(private val context: Context) {
    private val prefs = context.getSharedPreferences("appearance", Context.MODE_PRIVATE)
    private val state = MutableStateFlow(
        prefs.getString(KEY, null)?.let { saved -> ThemeMode.entries.firstOrNull { it.name == saved } } ?: ThemeMode.AUTO,
    )
    val mode: StateFlow<ThemeMode> = state

    fun set(mode: ThemeMode) {
        prefs.edit { putString(KEY, mode.name) }
        state.value = mode
        // Android 12+ can apply the choice to the whole app, including the screen shown at startup.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            runCatching {
                context.getSystemService(UiModeManager::class.java)?.setApplicationNightMode(
                    when (mode) {
                        ThemeMode.AUTO -> UiModeManager.MODE_NIGHT_AUTO
                        ThemeMode.LIGHT -> UiModeManager.MODE_NIGHT_NO
                        ThemeMode.DARK -> UiModeManager.MODE_NIGHT_YES
                    },
                )
            }
        }
    }

    private companion object {
        const val KEY = "theme_mode"
    }
}
