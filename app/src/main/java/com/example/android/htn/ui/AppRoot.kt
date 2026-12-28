package com.example.android.htn.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.animation.core.tween
import androidx.compose.animation.scaleIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.fadeIn
import com.example.android.htn.ui.components.AppScaffold
import androidx.compose.material.icons.filled.Home
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import com.example.android.htn.data.Role
import com.example.android.htn.data.UserProfile
import com.example.android.htn.ui.auth.AuthScreen
import com.example.android.htn.ui.auth.FirebaseSetupRequiredScreen
import com.example.android.htn.ui.auth.ProfileSetupScreen
import com.example.android.htn.ui.components.LoadingBox
import com.example.android.htn.ui.events.ApplicationsScreen
import com.example.android.htn.ui.events.EventDetailScreen
import com.example.android.htn.ui.events.EventEditorScreen
import com.example.android.htn.ui.events.EventsScreen
import java.time.LocalDate
import com.example.android.htn.ui.people.PeopleScreen
import com.example.android.htn.ui.people.PersonScreen
import com.example.android.htn.ui.profile.ProfileScreen
import com.example.android.htn.ui.projects.EventProjectsScreen
import com.example.android.htn.ui.projects.ProjectDetailScreen
import com.example.android.htn.ui.projects.ResultsScreen
import com.example.android.htn.ui.projects.TeamScreen
import com.example.android.htn.ui.projects.ProjectsTab

@Composable
fun AppRoot() {
    val app = rememberApp()
    if (!app.firebaseConfigured) {
        FirebaseSetupRequiredScreen()
        return
    }
    val sessionFlow = remember { sessionState(app.authRepository, app.repository) }
    val session by sessionFlow.collectAsStateWithLifecycle(initialValue = SessionState.Loading)

    when (val s = session) {
        SessionState.Loading -> LoadingBox()
        SessionState.SignedOut -> AuthScreen()
        is SessionState.NeedsProfile -> ProfileSetupScreen(s.user)
        // Rebuild navigation on account or role change, since the available screens depend on both.
        is SessionState.SignedIn -> key(s.profile.uid, s.profile.role) { SignedInApp(s.profile) }
    }
}

private enum class Tab(val route: String, val icon: ImageVector) {
    PROFILE("profile", Icons.Filled.Home),
    EVENTS("events", Icons.Filled.DateRange),
    PEOPLE("people", Icons.Filled.Person),
    PROJECTS("projects", Icons.Filled.Star),
}

/** Each role gets only the tabs it has data for. */
private fun tabsFor(role: Role): List<Pair<Tab, String>> = when (role) {
    Role.PARTICIPANT -> listOf(Tab.PROFILE to "Home", Tab.EVENTS to "Events", Tab.PROJECTS to "My projects")
    Role.JUDGE -> listOf(Tab.PROFILE to "Home", Tab.EVENTS to "Events", Tab.PROJECTS to "Judging")
    Role.VOLUNTEER -> listOf(Tab.PROFILE to "Home", Tab.EVENTS to "Events")
    Role.ORGANIZER -> listOf(
        Tab.PROFILE to "Home", Tab.EVENTS to "Events", Tab.PEOPLE to "People", Tab.PROJECTS to "Projects",
    )
}

private fun NavHostController.openTab(route: String) = navigate(route) {
    popUpTo(graph.findStartDestination().id) { saveState = true }
    launchSingleTop = true
    restoreState = true
}

@Composable
private fun SignedInApp(me: UserProfile) {
    val navController = rememberNavController()
    val backStackEntry by navController.currentBackStackEntryAsState()
    val currentRoute = backStackEntry?.destination?.route
    val tabs = tabsFor(me.role)
    val tabRoutes = tabs.map { it.first.route }.toSet()

    AppScaffold(
        bottomBar = {
            if (currentRoute in tabRoutes) {
                NavigationBar(containerColor = MaterialTheme.colorScheme.surfaceContainer.copy(alpha = 0.92f)) {
                    tabs.forEach { (tab, label) ->
                        NavigationBarItem(
                            selected = currentRoute == tab.route,
                            onClick = { navController.openTab(tab.route) },
                            icon = { Icon(tab.icon, contentDescription = null) },
                            label = { Text(label) },
                        )
                    }
                }
            }
        },
    ) { padding ->
        val openEvent = { id: String -> navController.navigate("events/$id") }
        val openPerson = { uid: String -> navController.navigate("people/$uid") }
        val openProject = { eventId: String, projectId: String -> navController.navigate("events/$eventId/projects/$projectId") }
        val back: () -> Unit = { navController.popBackStack() }
        NavHost(
            navController = navController,
            startDestination = Tab.PROFILE.route,
            modifier = Modifier.padding(bottom = padding.calculateBottomPadding()),
            // Screens ease in and out rather than cutting.
            enterTransition = { fadeIn(tween(240)) + scaleIn(tween(240), initialScale = 0.96f) },
            exitTransition = { fadeOut(tween(120)) },
            popEnterTransition = { fadeIn(tween(240)) + scaleIn(tween(240), initialScale = 1.04f) },
            popExitTransition = { fadeOut(tween(120)) },
        ) {
            composable(Tab.PROFILE.route) {
                ProfileScreen(me, onOpenEvent = openEvent, onOpenTab = { if (it in tabRoutes) navController.openTab(it) })
            }
            composable(Tab.EVENTS.route) {
                EventsScreen(me, onOpenEvent = openEvent, onNewEvent = { navController.navigate("event-editor/new/${it.toEpochDay()}") })
            }
            composable("events/{eventId}") { entry ->
                val eventId = entry.arguments?.getString("eventId").orEmpty()
                EventDetailScreen(
                    eventId = eventId,
                    me = me,
                    onBack = back,
                    onOpenPerson = { if (me.role.canSeeEveryone) openPerson(it) },
                    onOpenProjects = { navController.navigate("events/$eventId/projects") },
                    onOpenTeam = { navController.navigate("events/$eventId/team") },
                    onOpenResults = { navController.navigate("events/$eventId/results") },
                    onOpenApplications = { navController.navigate("events/$eventId/applications") },
                    onEdit = { navController.navigate("event-editor/edit/$eventId") },
                )
            }
            composable("events/{eventId}/results") { entry ->
                ResultsScreen(entry.arguments?.getString("eventId").orEmpty(), me, onBack = back)
            }
            if (me.role == Role.PARTICIPANT) {
                composable("events/{eventId}/team") { entry ->
                    TeamScreen(entry.arguments?.getString("eventId").orEmpty(), me, onBack = back)
                }
            }
            if (Tab.PROJECTS.route in tabRoutes) {
                composable(Tab.PROJECTS.route) {
                    ProjectsTab(
                        me,
                        onOpenEventProjects = { navController.navigate("events/$it/projects") },
                        onOpenTeam = { navController.navigate("events/$it/team") },
                    )
                }
            }
            if (me.role.canJudge || me.role.canSeeEveryone) {
                composable("events/{eventId}/projects") { entry ->
                    val eventId = entry.arguments?.getString("eventId").orEmpty()
                    EventProjectsScreen(
                        eventId, me,
                        onBack = back,
                        onOpenProject = { openProject(eventId, it) },
                        onOpenResults = { navController.navigate("events/$eventId/results") },
                    )
                }
                composable("events/{eventId}/projects/{projectId}") { entry ->
                    ProjectDetailScreen(
                        eventId = entry.arguments?.getString("eventId").orEmpty(),
                        projectId = entry.arguments?.getString("projectId").orEmpty(),
                        me = me,
                        onBack = back,
                    )
                }
            }
            if (me.role.canSeeEveryone) {
                composable("events/{eventId}/applications") { entry ->
                    ApplicationsScreen(entry.arguments?.getString("eventId").orEmpty(), me, onBack = back, onOpenPerson = openPerson)
                }
                composable("event-editor/new/{day}") { entry ->
                    val day = entry.arguments?.getString("day")?.toLongOrNull() ?: LocalDate.now().toEpochDay()
                    EventEditorScreen(
                        eventId = null,
                        initialDate = LocalDate.ofEpochDay(day),
                        me = me,
                        onBack = back,
                        // Replace the form with the new event's page.
                        onSaved = { id -> navController.navigate("events/$id") { popUpTo(Tab.EVENTS.route) } },
                    )
                }
                composable("event-editor/edit/{eventId}") { entry ->
                    EventEditorScreen(
                        eventId = entry.arguments?.getString("eventId"),
                        initialDate = LocalDate.now(),
                        me = me,
                        onBack = back,
                        onSaved = { back() },
                    )
                }
                composable(Tab.PEOPLE.route) { PeopleScreen(onOpenPerson = openPerson) }
                composable("people/{uid}") { entry ->
                    PersonScreen(
                        uid = entry.arguments?.getString("uid").orEmpty(),
                        me = me,
                        onBack = back,
                        onOpenEvent = openEvent,
                        onOpenProject = openProject,
                    )
                }
            }
        }
    }
}
