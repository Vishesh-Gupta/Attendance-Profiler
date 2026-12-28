package com.example.android.htn.flow

import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.android.htn.MainActivity
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/**
 * A picture tour of every screen with the large, awkward dataset from firebase/seed.mjs: long and
 * non-Latin names, many events, full teams, scores and results. It asserts little; its output is
 * the screenshots in app/build/flow-screenshots/seeded, for a person to look over.
 *
 * Run it with `npm run test:screens` in firebase/, which starts the emulators and seeds them.
 */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class SeededScreensTest : EmulatorUiTest() {

    private var prefix = ""
    private val problems = mutableListOf<String>()
    override val screenshotFolder get() = "seeded"

    @Before
    fun requireSeededData() {
        assumeTrue("Needs the seeded emulators: run `npm run test:screens`", System.getProperty("seededData") == "true")
    }

    @Test
    @Config(sdk = [36], qualifiers = "w411dp-h891dp-420dpi")
    fun everyScreenOnATypicalPhone() {
        prefix = "phone"
        ActivityScenario.launch(MainActivity::class.java)
        organizer(deep = true)
        participant(deep = true)
        part("long name") {
            signIn("longname@demo.test", SEED_PASSWORD)
            waitFor("NEXT UP")
            snap("longname-home")
        }
        part("sign out long name") { signOut() }
        judge()
        volunteer()
        assertTrue("Some screens could not be reached:\n" + problems.joinToString("\n"), problems.isEmpty())
    }

    @Test
    @Config(sdk = [36], qualifiers = "w320dp-h640dp-320dpi", fontScale = 1.3f)
    fun mainScreensOnASmallPhoneWithLargeText() {
        prefix = "small"
        ActivityScenario.launch(MainActivity::class.java)
        organizer(deep = false)
        participant(deep = false)
        assertTrue("Some screens could not be reached:\n" + problems.joinToString("\n"), problems.isEmpty())
    }

    private fun organizer(deep: Boolean) {
        part("organizer home") {
            signIn("organizer@demo.test", SEED_PASSWORD)
            waitFor("NEXT UP")
            snap("org-home")
            scrollDown(); snap("org-home-2")
            scrollDown(); snap("org-home-3")
        }
        part("organizer event page") {
            click("Events"); scrollToTop(); click(NOW)
            waitFor("Check-in desk")
            snap("org-event")
            click("Review")
            waitFor("Pending review")
            snap("org-applications")
            scrollDown(); snap("org-applications-2")
            back()
            click("Judges, leaderboard & results")
            waitFor("Leaderboard")
            snap("org-judging")
            scrollDown(); snap("org-judging-2")
            back()
            scrollDown(); snap("org-event-2")
            scrollDown(); snap("org-event-3")
            scrollDown(); snap("org-event-4")
            back()
        }
        part("organizer events") {
            click("Events"); scrollToTop()
            waitFor(NOW)
            snap("org-events")
            scrollDown(); snap("org-events-2")
            scrollDown(); scrollDown(); snap("org-events-3")
            click("Calendar")
            snap("org-calendar")
            click("List")
        }
        part("organizer people") {
            click("People")
            waitFor("Ada Lovelace")
            snap("org-people")
            scrollDown(); snap("org-people-2")
            if (deep) {
                type("Search by name, email or school", "Wolfe")
                click("Wolfeschlegel")
                waitFor("longname@demo.test")
                snap("org-person")
                scrollDown(); snap("org-person-2")
                back()
            }
        }
        if (deep) {
            part("organizer projects and results") {
                click("Projects")
                waitFor("project(s)")
                snap("org-projects")
                click("Events"); scrollToTop()
                scrollTo(RESULTS_EVENT)
                click(RESULTS_EVENT)
                click("Judges, leaderboard & results")
                click("View")
                waitFor("results")
                snap("org-results")
                scrollDown(); snap("org-results-2")
            }
        }
        part("sign out organizer") { signOut() }
    }

    private fun participant(deep: Boolean) {
        part("participant home") {
            signIn("ada@demo.test", SEED_PASSWORD)
            waitFor("NEXT UP")
            snap("ada-home")
            scrollDown(); snap("ada-home-2")
            scrollDown(); snap("ada-home-3")
        }
        part("participant event and team") {
            click("Events"); scrollToTop(); click(NOW)
            waitFor("You're confirmed!")
            snap("ada-event")
            scrollDown(); snap("ada-event-2")
            click("project")
            waitFor("Team (")
            snap("ada-team")
            scrollDown(); snap("ada-team-2")
            back(); back()
        }
        part("participant events") {
            click("Events"); scrollToTop()
            waitFor(NOW)
            snap("ada-events")
            scrollDown(); snap("ada-events-2")
        }
        if (deep) {
            part("participant projects and results") {
                click("My projects")
                snap("ada-projects")
                click("Events"); scrollToTop()
                scrollTo(RESULTS_EVENT)
                click(RESULTS_EVENT)
                click("See results")
                waitFor("results")
                snap("ada-results")
                scrollDown(); snap("ada-results-2")
            }
        }
        part("sign out participant") { signOut() }
    }

    private fun judge() {
        part("judge") {
            signIn("judge@demo.test", SEED_PASSWORD)
            waitFor("Your judging")
            snap("judge-home")
            click("Judging")
            waitFor("project(s)")
            snap("judge-events")
            click(NOW)
            waitFor("Projects assigned to you")
            snap("judge-list")
            click("Pocket Robot")
            waitFor("Pocket Robot")
            snap("judge-project")
            scrollDown(); snap("judge-project-2")
        }
        part("sign out judge") { signOut() }
    }

    private fun volunteer() {
        part("volunteer") {
            signIn("volunteer@demo.test", SEED_PASSWORD)
            waitFor("Your check-in shifts")
            snap("vol-home")
            click("Events"); scrollToTop(); click(NOW)
            waitFor("Check-in desk")
            snap("vol-event")
            type("No pass? Search by name or email", "an")
            snap("vol-search")
            scrollDown(); snap("vol-search-2")
        }
        part("sign out volunteer") { signOut() }
    }

    /** One stretch of the tour. If it can't get through, note why and carry on with the rest. */
    private fun part(name: String, steps: () -> Unit) {
        try {
            steps()
        } catch (e: Throwable) {
            problems += "$prefix / $name: ${e.message}"
        }
    }

    private fun snap(name: String) = shot("$prefix-$name")

    private companion object {
        const val SEED_PASSWORD = "password123"
        const val NOW = "Hack the North 2026"
        const val RESULTS_EVENT = "Autumn Hack Weekend"
    }
}
