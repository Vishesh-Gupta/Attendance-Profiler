package com.example.android.htn.flow

import android.graphics.Bitmap
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.test.SemanticsMatcher
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.android.htn.BuildConfig
import com.example.android.htn.MainActivity
import com.google.firebase.auth.FirebaseAuth
import org.json.JSONObject
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.time.LocalDate

/**
 * Walks the real app through an event from start to finish against the local Firebase emulators:
 * sign-up, creating and editing an event, applying, approval, confirming from the email link,
 * forming a team and check-in. Screenshots of each step are saved to app/build/flow-screenshots.
 *
 * Skipped unless the build points at the emulators. Run it with `npm run test:app` in firebase/.
 */
@RunWith(AndroidJUnit4::class)
@Config(sdk = [36], qualifiers = "w411dp-h891dp-420dpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class AppFlowTest : EmulatorUiTest() {

    @Test
    fun anEventFromSignUpToCheckIn() {
        val run = System.currentTimeMillis() % 1_000_000
        val organizerEmail = "olivia$run@example.com"
        val participantEmail = "ada$run@example.com"
        val eventName = "Hack the North $run"
        val today = LocalDate.now().toEpochDay()
        compose.mainClock.autoAdvance = false
        ActivityScenario.launch(MainActivity::class.java)
        waitFor("Create account")
        shot("sign-in")

        // The first organizer signs up like anyone else and is promoted by hand (see README).
        signUp("Olivia Organizer", organizerEmail)
        waitFor("Show my check-in pass")
        firestorePatch("users/${currentUid()}", "role", """{"stringValue":"ORGANIZER"}""")
        waitFor("See everyone")
        shot("organizer-profile")

        click("Events")
        clickDescribed("New event")
        type("Name", eventName)
        type("Location", "Waterloo")
        shot("new-event")
        click("Create event")
        waitFor("Check-in desk")
        shot("event-as-organizer")

        clickDescribed("Edit event")
        type("Location", "Waterloo, ON")
        click("Save changes")
        waitFor("Check-in desk")
        waitFor("Waterloo, ON")

        // Teams lock 14 days out, so move the event a month ahead while people apply and team up.
        val eventId = eventIdNamed(eventName)
        moveEvent(eventId, today + 30)
        waitFor("Check-in opens on")
        signOut()

        signUp("Ada Lovelace", participantEmail)
        waitFor("Show my check-in pass")
        val participantUid = currentUid()
        waitFor("Applications are open")
        shot("participant-home")
        click("Show my check-in pass")
        waitUntil("the QR pass") { exists(hasContentDescription("Check-in QR code for Ada Lovelace")) }
        click("Done")
        click("Events")
        waitFor(eventName)
        shot("events")
        click(eventName)
        click("Apply to attend")
        waitFor("Application received")
        shot("applied")
        signOut()

        signIn(organizerEmail)
        click("Events")
        click(eventName)
        click("Review 1 pending")
        waitFor("Ada Lovelace")
        shot("applications")
        click("Approve")
        waitFor("Approve Ada Lovelace?")
        clickLast("Approve")
        val link = waitForConfirmationLink(eventId, participantUid)
        signOut()

        // Opening the emailed link only shows a page; pressing its button confirms.
        assertTrue(http("GET", link).contains("Confirm your spot"))
        assertTrue(http("POST", link).contains("confirmed"))

        signIn(participantEmail)
        waitFor("You're in.")
        shot("home-confirmed")
        click("Show my check-in pass")
        waitUntil("the QR pass") { exists(hasContentDescription("Check-in QR code for Ada Lovelace")) }
        click("Done")
        click("Events")
        click(eventName)
        waitFor("You're confirmed!")
        shot("confirmed")
        click("Create or join a team")
        type("Project name", "Pocket Robot")
        type("What did you build?", "A robot that fits in your pocket.")
        click("Create team project")
        waitFor("Share code")
        shot("team")
        signOut()

        // Event day.
        moveEvent(eventId, today)
        signIn(organizerEmail)
        click("Events")
        click(eventName)
        type("No pass? Search by name or email", "Ada")
        click("Check in")
        waitFor("Checked in: Ada Lovelace")
        shot("checked-in")

        // The same account on a phone set to dark mode.
        clickDescribed("Back")
        click("People")
        waitFor("Ada Lovelace")
        shot("people")
        click("Projects")
        waitFor("1 project(s)")
        shot("projects")
        click("Home")
        clickDescribed("Settings")
        click("Dark")
        waitFor("Always dark")
        click("Done")
        waitFor("NEXT UP")
        shot("home-dark")
        click("Events")
        waitFor(eventName)
        shot("events-dark")
        click(eventName)
        waitFor("Check-in desk")
        shot("event-dark")
    }
}
