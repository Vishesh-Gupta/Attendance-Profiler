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
class AppFlowTest {

    @get:Rule
    // The v2 rule queues the app's coroutines so they resume on the main thread, as they do on a device.
    // The old one resumed them on whichever Firebase thread delivered a result, which navigation rejects.
    val compose = createEmptyComposeRule()

    private val host = BuildConfig.FIREBASE_EMULATOR_HOST
    private val documents get() = "http://$host:8080/v1/projects/demo-attendance/databases/(default)/documents"
    private var shots = 0

    @Before
    fun requireEmulators() {
        assumeTrue("Built without -PfirebaseEmulatorHost, so there is no backend to run against", host.isNotEmpty())
    }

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

    // --- Driving the UI

    private fun signUp(name: String, email: String) {
        waitFor("Create account")
        click("Create account")
        type("Full name", name)
        type("School / company (optional)", "University of Waterloo")
        type("Email", email)
        type("Password", PASSWORD)
        clickLast("Create account")
    }

    private fun signIn(email: String) {
        waitFor("Create account")
        type("Email", email)
        type("Password", PASSWORD)
        clickLast("Sign in")
        waitFor("Show my check-in pass")
    }

    private fun signOut() {
        while (!exists(hasContentDescription("Sign out"))) {
            if (exists(hasText("Home"))) click("Home") else clickDescribed("Back")
            settle()
        }
        clickDescribed("Sign out")
        waitFor("Create account")
    }

    private fun currentUid(): String = FirebaseAuth.getInstance().currentUser!!.uid

    private fun click(text: String) {
        waitFor(text)
        steady()
        // Prefer exact matches and things that can be tapped: "Events" is also part of "Upcoming events",
        // and "New event" appears in a hint as well as on the button.
        val exact = hasText(text) and !hasSetTextAction()
        val partial = hasText(text, substring = true) and !hasSetTextAction()
        val candidates = listOf(exact and hasClickAction(), exact, partial and hasClickAction(), partial)
        // The text may have been on the screen we just left, so wait for it on the one we're on now.
        waitUntil("\"$text\" to tap") { candidates.any { exists(it) } }
        val matcher = candidates.first { exists(it) }
        compose.onAllNodes(matcher)[0].performScrollToIfPossible().performClick()
        settle()
    }

    private fun clickLast(text: String) {
        waitFor(text)
        steady()
        compose.onAllNodes(hasText(text) and !hasSetTextAction()).onLast().performClick()
        settle()
    }

    private fun clickDescribed(description: String) {
        waitUntil("something described as \"$description\"") { exists(hasContentDescription(description)) }
        steady()
        compose.onAllNodes(hasContentDescription(description))[0].performClick()
        settle()
    }

    private fun type(label: String, value: String) {
        val field = hasSetTextAction() and hasText(label, substring = true)
        waitUntil("a field labelled \"$label\"") { exists(field) }
        steady()
        compose.onAllNodes(field)[0].performScrollToIfPossible().performTextReplacement(value)
        settle()
    }

    /** Brings a node fully onto the screen: scrolls plain columns directly, and drags lazy lists up. */
    private fun androidx.compose.ui.test.SemanticsNodeInteraction.performScrollToIfPossible() =
        apply {
            try {
                performScrollTo()
            } catch (_: AssertionError) {
                val root = compose.onAllNodes(isRoot()).onLast()
                val screenBottom = root.fetchSemanticsNode().boundsInRoot.bottom
                repeat(4) {
                    if (fetchSemanticsNode().boundsInRoot.bottom < screenBottom - 200f) return@repeat
                    root.performTouchInput { swipeUp(startY = centerY, endY = centerY - 400f, durationMillis = 200) }
                    steady()
                }
            }
            settle()
        }

    private fun waitFor(text: String) = waitUntil("\"$text\" on screen") { exists(hasText(text, substring = true)) }

    private fun exists(matcher: SemanticsMatcher): Boolean =
        compose.onAllNodes(matcher).fetchSemanticsNodes().isNotEmpty()

    /** Screen transitions swallow taps, so let them finish before touching anything. */
    private fun steady() = repeat(6) { settle() }

    /** Firebase answers on background threads and reports on the main looper, which tests must pump. */
    private fun settle() {
        // New windows (dialogs) are only laid out on a later frame, so let looper time pass too.
        shadowOf(android.os.Looper.getMainLooper()).idleFor(java.time.Duration.ofMillis(50))
        // Step the clock by hand: spinners and text cursors animate forever, so the UI never goes idle.
        compose.mainClock.advanceTimeBy(100)
        compose.waitForIdle()
    }

    private fun waitUntil(what: String, timeoutMillis: Long = 30_000, condition: () -> Boolean) {
        val deadline = System.currentTimeMillis() + timeoutMillis
        while (true) {
            settle()
            if (runCatching(condition).getOrDefault(false)) return
            if (System.currentTimeMillis() > deadline) {
                shot("timeout")
                throw AssertionError("Timed out waiting for $what")
            }
            Thread.sleep(50)
        }
    }

    private fun shot(name: String) {
        val dir = File(System.getProperty("flowScreenshotDir") ?: return).apply { mkdirs() }
        runCatching {
            steady()
            val file = File(dir, "%02d-%s.png".format(++shots, name))
            val bitmap = compose.onAllNodes(isRoot()).onLast().captureToImage().asAndroidBitmap()
            file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }.onFailure { println("Screenshot $name failed: $it") }
    }

    // --- The backend, as an administrator (the emulator accepts "owner" as a superuser token)

    private fun http(method: String, url: String, body: String? = null): String {
        val connection = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = method
            setRequestProperty("Authorization", "Bearer owner")
            if (body != null) {
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
                outputStream.use { it.write(body.toByteArray()) }
            }
        }
        val stream = if (connection.responseCode < 400) connection.inputStream else connection.errorStream
        val text = stream.bufferedReader().readText()
        check(connection.responseCode < 400) { "$method $url failed (${connection.responseCode}): $text" }
        return text
    }

    private fun firestorePatch(path: String, field: String, valueJson: String) {
        val name = "projects/demo-attendance/databases/(default)/documents/$path"
        http(
            "POST",
            "$documents:commit",
            """{"writes":[{"update":{"name":"$name","fields":{"$field":$valueJson}},"updateMask":{"fieldPaths":["$field"]}}]}""",
        )
    }

    private fun moveEvent(eventId: String, startEpochDay: Long) {
        firestorePatch("events/$eventId", "startEpochDay", """{"integerValue":"$startEpochDay"}""")
        firestorePatch("events/$eventId", "endEpochDay", """{"integerValue":"${startEpochDay + 1}"}""")
    }

    private fun listDocuments(collection: String): List<JSONObject> {
        val all = JSONObject(http("GET", "$documents/$collection?pageSize=300")).optJSONArray("documents") ?: return emptyList()
        return (0 until all.length()).map { all.getJSONObject(it) }
    }

    private fun JSONObject.string(field: String): String? =
        optJSONObject("fields")?.optJSONObject(field)?.optString("stringValue")

    private fun eventIdNamed(name: String): String =
        listDocuments("events").first { it.string("name") == name }.getString("name").substringAfterLast('/')

    /** The approval email is queued in `mail` by the onRegistrationDecision function. */
    private fun waitForConfirmationLink(eventId: String, uid: String): String {
        var link: String? = null
        waitUntil("the approval email") {
            val mail = listDocuments("mail").firstOrNull {
                it.string("eventId") == eventId && it.string("userId") == uid && it.string("status") == "APPROVED"
            }
            val text = mail?.optJSONObject("fields")?.optJSONObject("message")?.optJSONObject("mapValue")
                ?.optJSONObject("fields")?.optJSONObject("text")?.optString("stringValue")
            link = text?.let { Regex("""Confirm your spot: (\S+)""").find(it)?.groupValues?.get(1) }
            link != null
        }
        return link!!
    }

    private companion object {
        const val PASSWORD = "correct-horse"
    }
}
