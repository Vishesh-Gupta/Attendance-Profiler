package com.example.android.htn.ui.profile

import androidx.compose.foundation.layout.FlowRow
import com.example.android.htn.ui.components.StatGrid
import com.example.android.htn.ui.components.StatItem
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Star
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.android.htn.ui.components.BreakdownBar
import com.example.android.htn.ui.components.NeuIconButton
import com.example.android.htn.data.ThemeMode
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material.icons.filled.Settings
import com.example.android.htn.ui.components.AppScaffold
import com.example.android.htn.ui.components.AppCard
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Email
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Surface
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextOverflow
import com.example.android.htn.data.CheckIn
import com.example.android.htn.data.Event
import com.example.android.htn.data.Registration
import com.example.android.htn.data.RegistrationStatus
import com.example.android.htn.ui.components.HeroCard
import com.example.android.htn.ui.components.Pill
import com.example.android.htn.ui.components.StepTracker
import com.example.android.htn.ui.countdownLabel
import com.example.android.htn.ui.formatEpochDay
import com.example.android.htn.ui.formatEventDates
import com.example.android.htn.ui.greetingFor
import com.example.android.htn.ui.theme.LocalStatusColors
import java.time.LocalTime
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import com.example.android.htn.ui.components.Avatar
import android.view.WindowManager
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ExitToApp
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogWindowProvider
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.android.htn.data.AttendanceRepository
import com.example.android.htn.data.QrPass
import com.example.android.htn.data.Role
import com.example.android.htn.data.UserProfile
import com.example.android.htn.profiling.AttendanceProfile
import com.example.android.htn.profiling.AttendanceProfiler
import com.example.android.htn.profiling.Judging
import com.example.android.htn.ui.components.ProfileStats
import com.example.android.htn.ui.components.QrCode
import com.example.android.htn.ui.components.RoleBadge
import com.example.android.htn.ui.components.StatCard
import com.example.android.htn.ui.components.TierBadge
import com.example.android.htn.ui.components.TimelineRow
import com.example.android.htn.ui.rememberApp
import com.example.android.htn.ui.todayEpochDay
import com.example.android.htn.ui.userMessage
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.ZoneId

/** Role-specific numbers shown on the profile; each role only loads data it is allowed to read. */
private data class RoleStats(
    val cards: List<Stat>,
    val action: String?,
    /** For organizers: everyone with an account, split by role. */
    val people: List<Pair<String, Int>>? = null,
)

private data class Stat(val label: String, val value: String, val icon: ImageVector)

/** The event the home screen leads with, and where this person stands with it. */
private data class NextUp(val event: Event, val status: RegistrationStatus?, val checkedIn: Boolean)

private data class HomeState(val profile: AttendanceProfile, val nextUp: NextUp?)

/** The soonest event that hasn't ended, preferring one this person has applied to. */
private fun nextUp(events: List<Event>, checkIns: List<CheckIn>, registrations: List<Registration>, today: Long): NextUp? {
    val status = registrations.associate { it.eventId to it.status }
    val upcoming = events.filter { !it.isOver(today) }.sortedBy { it.startEpochDay }
    val event = upcoming.firstOrNull { status[it.id] != null && status[it.id] != RegistrationStatus.DECLINED }
        ?: upcoming.firstOrNull()
        ?: return null
    return NextUp(event, status[event.id], checkIns.any { it.eventId == event.id })
}

@OptIn(ExperimentalCoroutinesApi::class)
@Composable
fun ProfileScreen(me: UserProfile, onOpenEvent: (String) -> Unit, onOpenTab: (String) -> Unit) {
    val app = rememberApp()
    val repository = app.repository
    val homeFlow = remember(me.uid) {
        combine(repository.events(), repository.checkInsOf(me.uid), repository.registrationsOf(me.uid)) { events, checkIns, regs ->
            val today = todayEpochDay()
            HomeState(
                AttendanceProfiler.profile(me.uid, events, checkIns, regs, today),
                nextUp(events, checkIns, regs, today),
            )
        }
    }
    val home by homeFlow.collectAsStateWithLifecycle(initialValue = null)
    // Organizers also see how many applications are waiting on them for that event.
    val pendingFlow = remember(me.uid, me.role) {
        if (!me.role.canManageEvents) flowOf(0)
        else homeFlow.map { it.nextUp?.event?.id }.distinctUntilChanged().flatMapLatest { eventId ->
            if (eventId == null) flowOf(0)
            else repository.registrationsForEvent(eventId).map { regs -> regs.count { it.status == RegistrationStatus.PENDING } }
        }
    }
    val pending by pendingFlow.collectAsStateWithLifecycle(initialValue = 0)
    val roleStatsFlow = remember(me.uid, me.role) { roleStats(repository, me) }
    val roleStats by roleStatsFlow.collectAsStateWithLifecycle(initialValue = null)
    var showPass by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf(false) }
    var showSettings by remember { mutableStateOf(false) }
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()

    AppScaffold(snackbarHost = { SnackbarHost(snackbar) }) { padding ->
        LazyColumn(Modifier.fillMaxSize().padding(padding), contentPadding = PaddingValues(bottom = 24.dp)) {
            item {
                Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Avatar(me.name, size = 48.dp)
                        Column(Modifier.weight(1f)) {
                            Text(
                                greetingFor(remember { LocalTime.now().hour }),
                                style = MaterialTheme.typography.labelLarge,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                            Text(me.name, style = MaterialTheme.typography.titleLarge, maxLines = 2, overflow = TextOverflow.Ellipsis)
                            // Wraps under the badge when the two don't fit side by side.
                            FlowRow(itemVerticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                RoleBadge(me.role)
                                Text(
                                    me.organization.ifBlank { me.email },
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                        NeuIconButton(Icons.Filled.Settings, "Settings", onClick = { showSettings = true })
                        NeuIconButton(Icons.AutoMirrored.Filled.ExitToApp, "Sign out", onClick = { app.authRepository.signOut() })
                    }
                    home?.nextUp?.let { NextUpCard(it, me, pending, onOpen = { onOpenEvent(it.event.id) }) }
                    PassCard(me, onClick = { showPass = true })
                }
            }
            roleStats?.let { stats -> item { RoleSection(me.role, stats, onOpenTab) } }
            home?.let { attendanceSection(it.profile, onOpenEvent) }
        }
    }

    if (showPass) PassDialog(me, onDismiss = { showPass = false })
    if (showSettings) {
        SettingsDialog(
            onEditProfile = { showSettings = false; editing = true },
            onDismiss = { showSettings = false },
        )
    }
    if (editing) {
        EditProfileDialog(
            me,
            onDismiss = { editing = false },
            onSave = { name, org ->
                editing = false
                scope.launch {
                    try { repository.updateProfile(me.uid, name, org) }
                    catch (e: Exception) { snackbar.showSnackbar(e.userMessage()) }
                }
            },
        )
    }
}

private fun roleStats(repository: AttendanceRepository, me: UserProfile): Flow<RoleStats> =
    when (me.role) {
        Role.PARTICIPANT -> repository.projectsOf(me.uid).map {
            RoleStats(listOf(Stat("Team projects", "${it.size}", Icons.Filled.Star)), action = "projects")
        }
        Role.JUDGE -> combine(repository.assignedProjects(me.uid), repository.scoresBy(me.uid)) { projects, scores ->
            val progress = Judging.progress(me.uid, projects, scores)
            RoleStats(
                listOf(
                    Stat("Assigned", "${progress.total}", Icons.Filled.Star),
                    Stat("Scored", "${progress.scored}", Icons.Filled.Check),
                    Stat("Left to score", "${progress.remaining}", Icons.Filled.Edit),
                ),
                action = "projects",
            )
        }
        Role.VOLUNTEER -> repository.allCheckIns().map { checkIns ->
            val mine = checkIns.filter { it.checkedInBy == me.uid }
            val zone = ZoneId.systemDefault()
            val today = LocalDate.now(zone)
            val todayCount = mine.count { java.time.Instant.ofEpochMilli(it.checkedInAt).atZone(zone).toLocalDate() == today }
            RoleStats(
                listOf(
                    Stat("People you checked in", "${mine.size}", Icons.Filled.Person),
                    Stat("Today", "$todayCount", Icons.Filled.DateRange),
                ),
                action = "events",
            )
        }
        Role.ORGANIZER -> combine(repository.users(), repository.events(), repository.allCheckIns(), repository.allProjects()) {
                users, events, checkIns, projects ->
            val today = todayEpochDay()
            val byRole = users.groupingBy { it.role }.eachCount()
            RoleStats(
                listOf(
                    Stat("Upcoming events", "${events.count { !it.isOver(today) }}", Icons.Filled.DateRange),
                    Stat("Check-ins", "${checkIns.size}", Icons.Filled.Check),
                    Stat("Projects", "${projects.size}", Icons.Filled.Star),
                ),
                action = "people",
                people = listOf(
                    "participant" to (byRole[Role.PARTICIPANT] ?: 0),
                    "judge" to (byRole[Role.JUDGE] ?: 0),
                    "volunteer" to (byRole[Role.VOLUNTEER] ?: 0),
                    "organizer" to (byRole[Role.ORGANIZER] ?: 0),
                ),
            )
        }
    }

@Composable
private fun RoleSection(role: Role, stats: RoleStats, onOpenTab: (String) -> Unit) {
    Column(Modifier.padding(horizontal = 16.dp, vertical = 4.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        // The heading and its shortcut share a line.
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                when (role) {
                    Role.PARTICIPANT -> "Your projects"
                    Role.JUDGE -> "Your judging"
                    Role.VOLUNTEER -> "Your check-in shifts"
                    Role.ORGANIZER -> "Overview"
                },
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier.weight(1f),
            )
            stats.action?.let { route ->
                TextButton(onClick = { onOpenTab(route) }, contentPadding = PaddingValues(horizontal = 8.dp), modifier = Modifier.height(32.dp)) {
                    Text(
                        when (role) {
                            Role.PARTICIPANT -> "My projects"
                            Role.JUDGE -> "Go to judging"
                            Role.VOLUNTEER -> "Go to check-in"
                            Role.ORGANIZER -> "See everyone"
                        }
                    )
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, modifier = Modifier.size(18.dp))
                }
            }
        }
        stats.people?.let { people ->
            AppCard(Modifier.fillMaxWidth(), watermark = Icons.Filled.Person) {
                Column(Modifier.padding(horizontal = 14.dp, vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("${people.sumOf { it.second }}", style = MaterialTheme.typography.headlineSmall)
                        Text(
                            "people with an account",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(bottom = 3.dp),
                        )
                    }
                    BreakdownBar(people)
                }
            }
        }
        StatGrid(stats.cards.map { StatItem(it.label, it.value, it.icon) })
    }
}

private fun androidx.compose.foundation.lazy.LazyListScope.attendanceSection(
    profile: AttendanceProfile,
    onOpenEvent: (String) -> Unit,
) {
    item {
        Column(Modifier.padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 4.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("Your attendance", style = MaterialTheme.typography.titleMedium)
            ProfileStats(profile)
        }
    }
    items(profile.timeline, key = { it.event.id }) { TimelineRow(it) { onOpenEvent(it.event.id) } }
}

/** What's coming up for this person and the one thing they should do about it. */
@Composable
private fun NextUpCard(next: NextUp, me: UserProfile, pending: Int, onOpen: () -> Unit) {
    val event = next.event
    val today = todayEpochDay()
    val statusColors = LocalStatusColors.current
    HeroCard(
        accentKey = event.id,
        onClick = onOpen,
        cover = {
            Text("NEXT UP", style = MaterialTheme.typography.labelLarge, modifier = Modifier.align(Alignment.CenterStart))
            Pill(
                countdownLabel(event, today),
                modifier = Modifier.align(Alignment.CenterEnd),
                container = MaterialTheme.colorScheme.surface,
                content = MaterialTheme.colorScheme.onSurface,
            )
        },
    ) {
        Text(event.name, style = MaterialTheme.typography.titleLarge, maxLines = 2, overflow = TextOverflow.Ellipsis)
        Text(
            listOf(formatEventDates(event), event.location).filter { it.isNotBlank() }.joinToString(" · "),
            style = MaterialTheme.typography.bodyMedium,
        )
        val checkInOpens = "Check-in starts ${formatEpochDay(event.checkInOpensEpochDay)}."
        if (me.role == Role.PARTICIPANT || next.status != null) {
            val done = when {
                next.checkedIn -> 4
                next.status == RegistrationStatus.CONFIRMED -> 3
                next.status == RegistrationStatus.APPROVED -> 2
                next.status == RegistrationStatus.PENDING || next.status == RegistrationStatus.WAITLISTED -> 1
                else -> 0
            }
            if (next.status != RegistrationStatus.DECLINED) {
                StepTracker(listOf("Applied", "Approved", "Confirmed", "Checked in"), done, Modifier.padding(vertical = 4.dp))
            }
            Text(
                when {
                    next.checkedIn -> "You're checked in. Have a great event!"
                    next.status == null -> "Applications are open. Tap to apply."
                    next.status == RegistrationStatus.PENDING -> "Organizers are reviewing your application."
                    next.status == RegistrationStatus.APPROVED -> "You're approved. Confirm your spot with the button in your email."
                    next.status == RegistrationStatus.WAITLISTED -> "You're on the waitlist. We'll email you if a spot opens."
                    next.status == RegistrationStatus.DECLINED -> "Your application wasn't accepted this time."
                    event.checkInOpen(today) -> "Check-in is open. Show your pass at the desk."
                    else -> "You're in. $checkInOpens"
                },
                style = MaterialTheme.typography.bodyMedium,
            )
        } else {
            if (pending > 0) {
                Pill(
                    if (pending == 1) "1 application to review" else "$pending applications to review",
                    container = statusColors.warningContainer,
                    content = statusColors.onWarningContainer,
                    icon = Icons.Filled.Email,
                )
            }
            Text(
                if (event.checkInOpen(today)) "The check-in desk is open." else checkInOpens,
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}

/** The pass as a ticket stub: tap it to show the full-size code. */
@Composable
private fun PassCard(me: UserProfile, onClick: () -> Unit) {
    AppCard(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.primary,
            contentColor = MaterialTheme.colorScheme.onPrimary,
        ),
    ) {
        Row(
            Modifier.padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Surface(shape = MaterialTheme.shapes.small, color = Color.White) {
                QrCode(QrPass.encode(me.uid), contentDescription = null, modifier = Modifier.padding(3.dp).size(38.dp))
            }
            Column(Modifier.weight(1f)) {
                Text("Show my check-in pass", style = MaterialTheme.typography.titleSmall)
                Text("One code for every event's check-in desk", style = MaterialTheme.typography.bodySmall)
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null)
        }
    }
}

@Composable
private fun PassDialog(me: UserProfile, onDismiss: () -> Unit) {
    Dialog(onDismissRequest = onDismiss) {
        MaxBrightness()
        AppCard(
            shape = MaterialTheme.shapes.extraLarge,
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerHigh),
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                // The stub: who the pass belongs to.
                Surface(color = MaterialTheme.colorScheme.primary, contentColor = MaterialTheme.colorScheme.onPrimary) {
                    Row(
                        Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Column(Modifier.weight(1f)) {
                            Text("CHECK-IN PASS", style = MaterialTheme.typography.labelMedium)
                            Text(me.name, style = MaterialTheme.typography.titleLarge, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        RoleBadge(me.role)
                    }
                }
                Column(
                    Modifier.padding(20.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    // Always black on white, whatever the theme: that's what scanners read best.
                    Surface(shape = MaterialTheme.shapes.large, color = Color.White) {
                        QrCode(
                            content = QrPass.encode(me.uid),
                            contentDescription = "Check-in QR code for ${me.name}",
                            modifier = Modifier.padding(12.dp).widthIn(max = 280.dp).fillMaxWidth().aspectRatio(1f),
                        )
                    }
                    Text(
                        "Show this to a volunteer or organizer to check in.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = TextAlign.Center,
                    )
                    FilledTonalButton(onClick = onDismiss, modifier = Modifier.fillMaxWidth()) { Text("Done") }
                }
            }
        }
    }
}

/** Appearance (auto, light or dark) and the way to edit your details. */
@Composable
private fun SettingsDialog(onEditProfile: () -> Unit, onDismiss: () -> Unit) {
    val settings = rememberApp().themeSettings
    val mode by settings.mode.collectAsStateWithLifecycle()
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Settings") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Appearance", style = MaterialTheme.typography.titleSmall)
                SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                    ThemeMode.entries.forEachIndexed { index, option ->
                        SegmentedButton(
                            selected = mode == option,
                            onClick = { settings.set(option) },
                            shape = SegmentedButtonDefaults.itemShape(index, ThemeMode.entries.size),
                        ) { Text(option.label) }
                    }
                }
                Text(
                    when (mode) {
                        ThemeMode.AUTO -> "Follows your phone: dark when the phone is in dark mode."
                        ThemeMode.LIGHT -> "Always light, whatever the phone is set to."
                        ThemeMode.DARK -> "Always dark, whatever the phone is set to."
                    },
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                OutlinedButton(onClick = onEditProfile, modifier = Modifier.fillMaxWidth()) {
                    Icon(Icons.Filled.Edit, contentDescription = null, modifier = Modifier.size(18.dp))
                    Text("Edit profile", Modifier.padding(start = 8.dp))
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Done") } },
    )
}

/** Scanners read a bright screen much more reliably. Applies to the dialog's own window. */
@Composable
private fun MaxBrightness() {
    val window = (LocalView.current.parent as? DialogWindowProvider)?.window ?: return
    DisposableEffect(window) {
        val previous = window.attributes.screenBrightness
        window.attributes = window.attributes.apply {
            screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_FULL
        }
        onDispose { window.attributes = window.attributes.apply { screenBrightness = previous } }
    }
}

@Composable
private fun EditProfileDialog(me: UserProfile, onDismiss: () -> Unit, onSave: (String, String) -> Unit) {
    var name by remember { mutableStateOf(me.name) }
    var organization by remember { mutableStateOf(me.organization) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Edit profile") },
        text = {
            Column {
                OutlinedTextField(name, { name = it }, label = { Text("Full name") }, singleLine = true)
                OutlinedTextField(organization, { organization = it }, label = { Text("School / company") }, singleLine = true)
                Text("Only an organizer can change your role.", style = MaterialTheme.typography.bodySmall,
                    modifier = Modifier.padding(top = 8.dp))
            }
        },
        confirmButton = {
            TextButton(
                enabled = name.isNotBlank() && name.length <= 100 && organization.length <= 100,
                onClick = { onSave(name, organization) },
            ) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}
