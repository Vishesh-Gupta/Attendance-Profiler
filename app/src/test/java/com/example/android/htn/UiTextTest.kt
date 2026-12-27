package com.example.android.htn

import com.example.android.htn.data.Event
import com.example.android.htn.data.ThemeMode
import com.example.android.htn.ui.countdownLabel
import com.example.android.htn.ui.greetingFor
import org.junit.Assert.assertEquals
import org.junit.Test

class UiTextTest {
    private val event = Event(id = "e", name = "Hack the North", location = "Waterloo", startEpochDay = 100, endEpochDay = 102)

    @Test
    fun greetingFollowsTheTimeOfDay() {
        assertEquals("Good morning", greetingFor(8))
        assertEquals("Good afternoon", greetingFor(14))
        assertEquals("Good evening", greetingFor(19))
        assertEquals("Hello", greetingFor(2))
    }

    @Test
    fun countdownCountsDownToTheEventAndThroughIt() {
        assertEquals("In 4 months", countdownLabel(event, 100 - 120))
        assertEquals("In 4 weeks", countdownLabel(event, 100 - 30))
        assertEquals("In 5 days", countdownLabel(event, 95))
        assertEquals("Tomorrow", countdownLabel(event, 99))
        assertEquals("Happening now", countdownLabel(event, 100))
        assertEquals("Happening now", countdownLabel(event, 102))
        assertEquals("Ended", countdownLabel(event, 103))
        assertEquals("Today", countdownLabel(event.copy(endEpochDay = 100), 100))
    }

    @Test
    fun autoThemeFollowsThePhoneAndTheOthersOverrideIt() {
        assertEquals(true, ThemeMode.AUTO.isDark(systemDark = true))
        assertEquals(false, ThemeMode.AUTO.isDark(systemDark = false))
        assertEquals(false, ThemeMode.LIGHT.isDark(systemDark = true))
        assertEquals(true, ThemeMode.DARK.isDark(systemDark = false))
    }
}
