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
import androidx.compose.ui.test.swipeDown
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
 * Drives the real app on the JVM against the local Firebase emulators: taps, typing, waiting,
 * screenshots, and administrator access to the backend. Tests are skipped unless the build points
 * at the emulators (-PfirebaseEmulatorHost).
 */
abstract class EmulatorUiTest {

    @get:Rule
    // The v2 rule queues the app's coroutines so they resume on the main thread, as they do on a device.
    // The old one resumed them on whichever Firebase thread delivered a result, which navigation rejects.
    val compose = createEmptyComposeRule()

    protected val host = BuildConfig.FIREBASE_EMULATOR_HOST
    protected val documents get() = "http://$host:8080/v1/projects/demo-attendance/databases/(default)/documents"
    protected var shots = 0

    /** Sub-folder of app/build/flow-screenshots for this test's pictures. */
    protected open val screenshotFolder = ""

    /** Drags the screen's content up by about half a screen. */
    protected fun scrollDown() {
        // A drag that pauses before letting go, so the list doesn't fling on past what we're looking for.
        compose.onAllNodes(isRoot()).onLast().performTouchInput {
            down(center.copy(y = centerY + 300f))
            moveTo(center.copy(y = centerY - 500f), delayMillis = 300)
            advanceEventTime(500)
            up()
        }
        steady()
    }

    /** Lists remember where they were; this drags back to the start. */
    protected fun scrollToTop() {
        repeat(8) {
            compose.onAllNodes(isRoot()).onLast().performTouchInput { swipeDown(startY = centerY - 300f, endY = centerY + 700f, durationMillis = 150) }
            settle()
        }
        steady()
    }

    /** Scrolls down until [text] is on screen. */
    protected fun scrollTo(text: String) {
        repeat(12) { if (exists(hasText(text, substring = true))) return else scrollDown() }
        waitFor(text)
    }

    protected fun back() = clickDescribed("Back")

    @Before
    open fun requireEmulators() {
        assumeTrue("Built without -PfirebaseEmulatorHost, so there is no backend to run against", host.isNotEmpty())
    }

    // --- Driving the UI

    protected fun signUp(name: String, email: String) {
        waitFor("Create account")
        click("Create account")
        type("Full name", name)
        type("School / company (optional)", "University of Waterloo")
        type("Email", email)
        type("Password", PASSWORD)
        clickLast("Create account")
    }

    protected fun signIn(email: String, password: String = PASSWORD) {
        waitFor("Create account")
        type("Email", email)
        type("Password", password)
        clickLast("Sign in")
        waitFor("Show my check-in pass")
    }

    protected fun signOut() {
        while (!exists(hasContentDescription("Sign out"))) {
            if (exists(hasText("Home"))) click("Home") else clickDescribed("Back")
            settle()
        }
        clickDescribed("Sign out")
        waitFor("Create account")
    }

    protected fun currentUid(): String = FirebaseAuth.getInstance().currentUser!!.uid

    protected fun click(text: String) {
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

    protected fun clickLast(text: String) {
        waitFor(text)
        steady()
        compose.onAllNodes(hasText(text) and !hasSetTextAction()).onLast().performClick()
        settle()
    }

    protected fun clickDescribed(description: String) {
        waitUntil("something described as \"$description\"") { exists(hasContentDescription(description)) }
        steady()
        compose.onAllNodes(hasContentDescription(description))[0].performClick()
        settle()
    }

    protected fun type(label: String, value: String) {
        val field = hasSetTextAction() and hasText(label, substring = true)
        waitUntil("a field labelled \"$label\"") { exists(field) }
        steady()
        compose.onAllNodes(field)[0].performScrollToIfPossible().performTextReplacement(value)
        settle()
    }

    /** Brings a node fully onto the screen: scrolls plain columns directly, and drags lazy lists up. */
    protected fun androidx.compose.ui.test.SemanticsNodeInteraction.performScrollToIfPossible() =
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

    protected fun waitFor(text: String) = waitUntil("\"$text\" on screen") { exists(hasText(text, substring = true)) }

    protected fun exists(matcher: SemanticsMatcher): Boolean =
        compose.onAllNodes(matcher).fetchSemanticsNodes().isNotEmpty()

    /** Screen transitions swallow taps, so let them finish before touching anything. */
    protected fun steady() = repeat(6) { settle() }

    /** Firebase answers on background threads and reports on the main looper, which tests must pump. */
    protected fun settle() {
        // New windows (dialogs) are only laid out on a later frame, so let looper time pass too.
        shadowOf(android.os.Looper.getMainLooper()).idleFor(java.time.Duration.ofMillis(50))
        // Step the clock by hand: spinners and text cursors animate forever, so the UI never goes idle.
        compose.mainClock.advanceTimeBy(100)
        compose.waitForIdle()
    }

    protected fun waitUntil(what: String, timeoutMillis: Long = 30_000, condition: () -> Boolean) {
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

    protected fun shot(name: String) {
        val dir = File(System.getProperty("flowScreenshotDir") ?: return, screenshotFolder).apply { mkdirs() }
        runCatching {
            steady()
            val file = File(dir, "%02d-%s.png".format(++shots, name))
            val bitmap = compose.onAllNodes(isRoot()).onLast().captureToImage().asAndroidBitmap()
            file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }.onFailure { println("Screenshot $name failed: $it") }
    }

    // --- The backend, as an administrator (the emulator accepts "owner" as a superuser token)

    protected fun http(method: String, url: String, body: String? = null): String {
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

    protected fun firestorePatch(path: String, field: String, valueJson: String) {
        val name = "projects/demo-attendance/databases/(default)/documents/$path"
        http(
            "POST",
            "$documents:commit",
            """{"writes":[{"update":{"name":"$name","fields":{"$field":$valueJson}},"updateMask":{"fieldPaths":["$field"]}}]}""",
        )
    }

    protected fun moveEvent(eventId: String, startEpochDay: Long) {
        firestorePatch("events/$eventId", "startEpochDay", """{"integerValue":"$startEpochDay"}""")
        firestorePatch("events/$eventId", "endEpochDay", """{"integerValue":"${startEpochDay + 1}"}""")
    }

    protected fun listDocuments(collection: String): List<JSONObject> {
        val all = JSONObject(http("GET", "$documents/$collection?pageSize=300")).optJSONArray("documents") ?: return emptyList()
        return (0 until all.length()).map { all.getJSONObject(it) }
    }

    protected fun JSONObject.string(field: String): String? =
        optJSONObject("fields")?.optJSONObject(field)?.optString("stringValue")

    protected fun eventIdNamed(name: String): String =
        listDocuments("events").first { it.string("name") == name }.getString("name").substringAfterLast('/')

    /** The approval email is queued in `mail` by the onRegistrationDecision function. */
    protected fun waitForConfirmationLink(eventId: String, uid: String): String {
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

    protected companion object {
        const val PASSWORD = "correct-horse"
    }
}
