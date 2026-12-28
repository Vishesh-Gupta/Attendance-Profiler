package com.example.android.htn.ui.events

import com.example.android.htn.ui.components.StatGrid
import com.example.android.htn.ui.components.StatItem
import androidx.compose.material.icons.filled.Face
import androidx.compose.material.icons.filled.Email
import androidx.compose.ui.Alignment
import com.example.android.htn.ui.components.glassColor
import androidx.compose.ui.text.style.TextOverflow
import com.example.android.htn.ui.components.AppScaffold
import com.example.android.htn.ui.components.AppCard
import com.example.android.htn.ui.components.AppListItem
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import com.example.android.htn.ui.countdownLabel
import com.example.android.htn.ui.components.Pill
import com.example.android.htn.ui.components.HeroCard
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.heightIn
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.LocationOn
import androidx.compose.material.icons.filled.DateRange
import com.example.android.htn.ui.theme.LocalStatusColors
import com.example.android.htn.ui.components.Avatar
import com.example.android.htn.ui.components.IconLine
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Clear
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SuggestionChip
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.example.android.htn.data.CheckInMethod
import com.example.android.htn.data.CheckInResult
import com.example.android.htn.data.Event
import com.example.android.htn.data.Project
import com.example.android.htn.data.RegistrationStatus
import com.example.android.htn.data.Role
import com.example.android.htn.data.UserProfile
import com.example.android.htn.ui.components.BackTopBar
import com.example.android.htn.ui.components.LoadingBox
import com.example.android.htn.ui.components.StatCard
import com.example.android.htn.ui.components.rememberQrScanner
import com.example.android.htn.ui.formatEpochDay
import com.example.android.htn.ui.formatEventDates
import com.example.android.htn.ui.rememberApp
import com.example.android.htn.ui.todayEpochDay
import java.text.DateFormat
import java.util.Date

@Composable
fun EventDetailScreen(
    eventId: String,
    me: UserProfile,
    onBack: () -> Unit,
    onOpenPerson: (String) -> Unit,
    onOpenProjects: () -> Unit,
    onOpenTeam: () -> Unit,
    onOpenResults: () -> Unit,
    onOpenApplications: () -> Unit,
    onEdit: () -> Unit,
) {
    val repository = rememberApp().repository
    val vm: EventDetailViewModel = viewModel(
        key = "event-$eventId-${me.role}",
        factory = viewModelFactory { initializer { EventDetailViewModel(eventId, me, repository) } },
    )
    val state by vm.state.collectAsStateWithLifecycle()
    val lastScan by vm.lastScan.collectAsStateWithLifecycle()
    val snackbar = remember { SnackbarHostState() }
    var confirmDelete by remember { mutableStateOf(false) }
    val scan = rememberQrScanner(onScanned = vm::onScanned, onError = vm::onScanFailed)

    LaunchedEffect(vm) { vm.messages.collect { snackbar.showSnackbar(it) } }

    AppScaffold(
        topBar = {
            BackTopBar(state.event?.name.orEmpty(), onBack) {
                if (me.role.canManageEvents && state.event != null) {
                    IconButton(onClick = onEdit) {
                        Icon(Icons.Filled.Edit, contentDescription = "Edit event")
                    }
                    IconButton(onClick = { confirmDelete = true }) {
                        Icon(Icons.Filled.Delete, contentDescription = "Delete event")
                    }
                }
            }
        },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { padding ->
        val event = state.event
        if (state.loading) {
            LoadingBox(Modifier.padding(padding))
            return@AppScaffold
        }
        if (event == null) {
            Text("This event no longer exists.", Modifier.padding(padding).padding(16.dp))
            return@AppScaffold
        }

        LazyColumn(Modifier.fillMaxSize().padding(padding)) {
            item {
                Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    val eventOver = event.isOver(todayEpochDay())
                    val teamsOpen = event.teamsOpen(todayEpochDay())
                    HeroCard(
                        accentKey = event.id,
                        coverHeight = 96.dp,
                        cover = {
                            Pill(
                                countdownLabel(event, todayEpochDay()),
                                modifier = Modifier.align(Alignment.TopStart),
                                container = MaterialTheme.colorScheme.surface,
                                content = MaterialTheme.colorScheme.onSurface,
                            )
                            Text(
                                event.name,
                                style = MaterialTheme.typography.titleLarge,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.align(Alignment.BottomStart),
                            )
                        },
                    ) {
                        IconLine(Icons.Filled.DateRange, formatEventDates(event))
                        if (event.location.isNotBlank()) IconLine(Icons.Filled.LocationOn, event.location)
                        if (!eventOver) {
                            IconLine(
                                Icons.Filled.Lock,
                                (if (teamsOpen) "Teams lock and withdrawals close on " else "Teams locked on ") +
                                    formatEpochDay(event.teamDeadlineEpochDay) + ".",
                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                secondary = true,
                            )
                        }
                    }
                    if (event.description.isNotBlank()) {
                        // Three lines to start with; tap for the rest.
                        var expanded by rememberSaveable { mutableStateOf(false) }
                        var clipped by remember { mutableStateOf(false) }
                        Column(Modifier.clickable(enabled = clipped || expanded) { expanded = !expanded }) {
                            Text(
                                event.description,
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                maxLines = if (expanded) Int.MAX_VALUE else 3,
                                overflow = TextOverflow.Ellipsis,
                                onTextLayout = { if (!expanded) clipped = it.hasVisualOverflow },
                            )
                            if (clipped || expanded) {
                                Text(
                                    if (expanded) "Show less" else "Read more",
                                    style = MaterialTheme.typography.labelLarge,
                                    color = MaterialTheme.colorScheme.primary,
                                )
                            }
                        }
                    }
                    // Staff are checked in without applying, so only participants (and anyone who
                    // applied before becoming staff) see the application card.
                    if (me.role == Role.PARTICIPANT || state.myStatus != null || state.checkedIn) {
                        MyStatusCard(
                            status = state.myStatus,
                            email = me.email,
                            checkedIn = state.checkedIn,
                            upcoming = !eventOver,
                            canWithdraw = teamsOpen,
                            onTeam = state.myTeam != null,
                            onSetRegistered = vm::setRegistered,
                            onResendEmail = vm::resendConfirmationEmail,
                        )
                    }
                    if (me.role.canSeeEveryone) {
                        ApplicationsCard(state.applications.values.groupingBy { it }.eachCount(), onOpenApplications)
                    }
                    if (state.resultsPublished) {
                        Button(onClick = onOpenResults, modifier = Modifier.fillMaxWidth().heightIn(min = 56.dp)) {
                            Icon(Icons.Filled.Star, contentDescription = null)
                            Spacer(Modifier.width(8.dp))
                            Text("See results", style = MaterialTheme.typography.titleMedium)
                        }
                    }
                    if (me.role == Role.PARTICIPANT) {
                        TeamCard(
                            state.myTeam,
                            status = state.myStatus,
                            eventOver = eventOver,
                            teamsOpen = teamsOpen,
                            onOpen = onOpenTeam,
                        )
                    }
                    if (me.role.canSeeEveryone || me.role.canJudge) {
                        ProjectsCard(state.projectCount, me.role, onOpenProjects)
                    }
                    if (me.role.canCheckIn) {
                        CheckInDesk(
                            event,
                            lastScan,
                            canApprove = me.role.canSeeEveryone,
                            onScan = scan,
                            onDismiss = vm::dismissScan,
                            onApproveAndCheckIn = vm::approveAndCheckIn,
                        )
                    }
                }
            }
            if (me.role.canCheckIn && event.checkInOpen(todayEpochDay())) {
                manualCheckIn(state, canApprove = me.role.canSeeEveryone, vm)
            }
            if (me.role.canCheckIn) attendance(state, me, vm, onOpenPerson)
        }
    }

    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text("Delete event?") },
            text = { Text("All applications, check-ins, teams, scores and results for this event will be removed for everyone.") },
            confirmButton = {
                TextButton(onClick = {
                    confirmDelete = false
                    vm.deleteEvent(onBack)
                }) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Cancel") } },
        )
    }
}

@Composable
private fun MyStatusCard(
    status: RegistrationStatus?,
    email: String,
    checkedIn: Boolean,
    upcoming: Boolean,
    canWithdraw: Boolean,
    onTeam: Boolean,
    onSetRegistered: (Boolean) -> Unit,
    onResendEmail: () -> Unit,
) {
    var confirmWithdraw by remember { mutableStateOf(false) }
    // The card's colour says where you stand before you read a word of it.
    val scheme = MaterialTheme.colorScheme
    val statusColors = LocalStatusColors.current
    val (container, content) = when {
        checkedIn || (upcoming && status == RegistrationStatus.CONFIRMED) ->
            statusColors.successContainer to statusColors.onSuccessContainer
        upcoming && status == RegistrationStatus.APPROVED -> statusColors.warningContainer to statusColors.onWarningContainer
        upcoming && status == RegistrationStatus.DECLINED -> scheme.errorContainer to scheme.onErrorContainer
        upcoming && status == null -> scheme.primaryContainer to scheme.onPrimaryContainer
        else -> glassColor() to scheme.onSurface
    }
    AppCard(
        Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = container, contentColor = content),
        watermark = if (checkedIn || status == RegistrationStatus.CONFIRMED) Icons.Filled.Check else Icons.Filled.Email,
    ) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            when {
                checkedIn -> Text("You're checked in.", style = MaterialTheme.typography.titleMedium)
                !upcoming -> Text(
                    if (status == RegistrationStatus.CONFIRMED) "You confirmed but weren't checked in."
                    else "You didn't attend this event."
                )
                status == null -> {
                    Text("Want to come?", style = MaterialTheme.typography.titleMedium)
                    Text("Apply, and organizers will email you once they've reviewed your application.")
                    Button(onClick = { onSetRegistered(true) }) { Text("Apply to attend") }
                }
                else -> {
                    Text(
                        when (status) {
                            RegistrationStatus.PENDING -> "Application received"
                            RegistrationStatus.APPROVED -> "You're approved! Confirm your spot"
                            RegistrationStatus.CONFIRMED -> "You're confirmed!"
                            RegistrationStatus.WAITLISTED -> "You're on the waitlist"
                            RegistrationStatus.DECLINED -> "Application not accepted"
                        },
                        style = MaterialTheme.typography.titleMedium,
                    )
                    Text(
                        when (status) {
                            RegistrationStatus.PENDING -> "Organizers are reviewing applications. We'll email you with their decision."
                            RegistrationStatus.APPROVED ->
                                "Tap \"Confirm my spot\" in the email we sent to $email. You can't form a team or " +
                                    "check in until you do."
                            RegistrationStatus.CONFIRMED -> "Form your team below, and show your pass at check-in."
                            RegistrationStatus.WAITLISTED -> "We'll email you if a spot opens up."
                            RegistrationStatus.DECLINED -> "Unfortunately there isn't a spot for you at this event."
                        }
                    )
                    if (status == RegistrationStatus.APPROVED) {
                        Button(onClick = onResendEmail) { Text("Resend confirmation email") }
                    }
                    val accepted = status == RegistrationStatus.APPROVED || status == RegistrationStatus.CONFIRMED
                    when {
                        status == RegistrationStatus.DECLINED -> Unit
                        accepted && !canWithdraw -> Text(
                            "It's less than ${Event.TEAM_LOCK_DAYS} days before the event, so you can no longer withdraw. " +
                                "Contact the organizers if something comes up.",
                            style = MaterialTheme.typography.bodySmall,
                        )
                        else -> TextButton(
                            onClick = { confirmWithdraw = true },
                            colors = ButtonDefaults.textButtonColors(contentColor = content),
                        ) {
                            Text(if (status == RegistrationStatus.CONFIRMED) "I can't make it" else "Withdraw application")
                        }
                    }
                }
            }
        }
    }
    if (confirmWithdraw) {
        AlertDialog(
            onDismissRequest = { confirmWithdraw = false },
            title = { Text("Withdraw application?") },
            text = {
                Text(
                    "If you apply again, you'll go back to the review queue." +
                        if (onTeam) " You'll also be removed from your team." else ""
                )
            },
            confirmButton = {
                TextButton(onClick = { confirmWithdraw = false; onSetRegistered(false) }) { Text("Withdraw") }
            },
            dismissButton = { TextButton(onClick = { confirmWithdraw = false }) { Text("Keep") } },
        )
    }
}

@Composable
private fun ApplicationsCard(counts: Map<RegistrationStatus, Int>, onOpen: () -> Unit) {
    AppCard(Modifier.fillMaxWidth(), watermark = Icons.Filled.Email) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text("Applications", style = MaterialTheme.typography.titleMedium)
            Text(RegistrationStatus.entries.joinToString(" · ") { "${counts[it] ?: 0} ${it.label.lowercase()}" })
            Button(onClick = onOpen) {
                val pending = counts[RegistrationStatus.PENDING] ?: 0
                Text(if (pending > 0) "Review $pending pending" else "Review applications")
            }
        }
    }
}

@Composable
private fun TeamCard(
    team: Project?,
    status: RegistrationStatus?,
    eventOver: Boolean,
    teamsOpen: Boolean,
    onOpen: () -> Unit,
) {
    AppCard(Modifier.fillMaxWidth(), watermark = Icons.Filled.Face) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text("Your team", style = MaterialTheme.typography.titleMedium)
            when {
                team != null -> {
                    Text(team.title, style = MaterialTheme.typography.bodyLarge)
                    Text(team.teamLabel, style = MaterialTheme.typography.bodySmall)
                    OutlinedButton(onClick = onOpen) {
                        Text(
                            when {
                                eventOver -> "View project"
                                teamsOpen -> "Manage, edit or switch team"
                                else -> "Edit project"
                            }
                        )
                    }
                }
                eventOver -> Text("You didn't submit a project for this event.")
                !teamsOpen -> Text("Teams are locked for this event, and you're not on one.")
                status == RegistrationStatus.APPROVED -> Text("Confirm your spot from the email first, then you can start or join a team.")
                status != RegistrationStatus.CONFIRMED -> Text(
                    "Once you're approved and have confirmed your spot, you can start a team project or join your " +
                        "teammates'. No need to wait for check-in."
                )
                else -> {
                    Text("Start a team project, or join your teammates with their team code.")
                    Button(onClick = onOpen) { Text("Create or join a team") }
                }
            }
        }
    }
}

@Composable
private fun ProjectsCard(count: Int, role: Role, onOpen: () -> Unit) {
    AppCard(Modifier.fillMaxWidth(), watermark = Icons.Filled.Star) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text("Projects", style = MaterialTheme.typography.titleMedium)
            Text(if (role.canJudge) "$count assigned to you" else "$count submitted")
            Button(onClick = onOpen, enabled = count > 0) {
                Text(if (role.canJudge) "Judge projects" else "Judges, leaderboard & results")
            }
        }
    }
}

@Composable
private fun CheckInDesk(
    event: Event,
    lastScan: ScanOutcome?,
    canApprove: Boolean,
    onScan: () -> Unit,
    onDismiss: () -> Unit,
    onApproveAndCheckIn: (UserProfile, CheckInMethod) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("Check-in desk", style = MaterialTheme.typography.titleMedium)
        val today = todayEpochDay()
        if (!event.checkInOpen(today)) {
            Text(
                if (event.isOver(today)) "This event has ended, so check-in is closed."
                else "Check-in opens on ${formatEpochDay(event.checkInOpensEpochDay)}, the day before the event starts."
            )
            return@Column
        }
        lastScan?.let { ScanResultCard(it, canApprove, onDismiss, onApproveAndCheckIn) }
        Button(onClick = onScan, modifier = Modifier.fillMaxWidth().heightIn(min = 56.dp)) {
            Text(if (lastScan == null) "Scan QR pass" else "Scan next", style = MaterialTheme.typography.titleMedium)
        }
    }
}

@Composable
private fun ScanResultCard(
    outcome: ScanOutcome,
    canApprove: Boolean,
    onDismiss: () -> Unit,
    onApproveAndCheckIn: (UserProfile, CheckInMethod) -> Unit,
) {
    val notApproved = (outcome as? ScanOutcome.Done)?.let { done ->
        (done.result as? CheckInResult.NotApproved)?.let { it to done.method }
    }
    // Solid green, amber or red, readable at arm's length across a desk.
    val statusColors = LocalStatusColors.current
    val scheme = MaterialTheme.colorScheme
    val good = statusColors.success to statusColors.onSuccess
    val caution = statusColors.warning to statusColors.onWarning
    val bad = scheme.error to scheme.onError
    val (colors, title, detail) = when (outcome) {
        is ScanOutcome.Done -> when (val r = outcome.result) {
            is CheckInResult.CheckedIn -> Triple(good, "Checked in: ${r.user.name}", r.user.role.label)
            is CheckInResult.AlreadyCheckedIn -> Triple(caution, "Already checked in: ${r.user.name}", r.user.role.label)
            is CheckInResult.NotApproved -> Triple(
                bad,
                if (r.status == RegistrationStatus.APPROVED) "Not confirmed: ${r.user.name}" else "Not approved: ${r.user.name}",
                (r.status?.let { "Application: ${it.label.lowercase()}." } ?: "They never applied.") +
                    if (canApprove) "" else " Ask an organizer.",
            )
            CheckInResult.UnknownUser -> Triple(bad, "Unknown person", "This pass doesn't match any account.")
        }
        ScanOutcome.NotAPass -> Triple(bad, "Not a check-in pass", "Ask them to open My pass in the app.")
        is ScanOutcome.Failed -> Triple(bad, "Check-in failed", outcome.message)
    }
    val (color, onColor) = colors
    // A buzz the volunteer can feel without looking: one kind for "in", another for "stop".
    val haptics = LocalHapticFeedback.current
    LaunchedEffect(outcome) {
        haptics.performHapticFeedback(if (colors == good) HapticFeedbackType.Confirm else HapticFeedbackType.Reject)
    }
    AppCard(
        Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.extraLarge,
        colors = CardDefaults.cardColors(containerColor = color, contentColor = onColor),
    ) {
        Row(Modifier.padding(16.dp)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(title, style = MaterialTheme.typography.titleLarge)
                Text(detail)
                if (canApprove && notApproved != null) {
                    val (result, method) = notApproved
                    Button(
                        onClick = { onApproveAndCheckIn(result.user, method) },
                        colors = ButtonDefaults.buttonColors(containerColor = onColor, contentColor = color),
                    ) { Text(if (result.status == RegistrationStatus.APPROVED) "Confirm & check in" else "Approve & check in") }
                }
            }
            IconButton(onClick = onDismiss) { Icon(Icons.Filled.Clear, contentDescription = "Dismiss") }
        }
    }
}

private fun LazyListScope.manualCheckIn(state: EventDetailState, canApprove: Boolean, vm: EventDetailViewModel) {
    item {
        var query by rememberSaveable { mutableStateOf("") }
        val checkedInIds = state.arrivals.map { it.checkIn.userId }.toSet()
        val q = query.trim()
        val matches = if (q.isEmpty()) emptyList() else state.people.filter {
            it.name.contains(q, true) || it.email.contains(q, true) || it.organization.contains(q, true)
        }.take(20)
        Column {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                singleLine = true,
                leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
                label = { Text("No pass? Search by name or email") },
            )
            matches.forEach { person ->
                val application = state.applications[person.uid]
                val needsApproval = person.role == Role.PARTICIPANT && application != RegistrationStatus.CONFIRMED
                AppListItem(
                    leadingContent = { Avatar(person.name) },
                    headlineContent = { Text(person.name) },
                    supportingContent = {
                        Text(
                            "${person.email} · ${person.role.label}" +
                                if (person.role == Role.PARTICIPANT) " · ${application?.label ?: "Didn't apply"}" else ""
                        )
                    },
                    trailingContent = {
                        when {
                            person.uid in checkedInIds -> Icon(Icons.Filled.Check, contentDescription = "Already checked in")
                            needsApproval && canApprove -> Button(onClick = {
                                vm.approveAndCheckIn(person, CheckInMethod.MANUAL)
                                query = ""
                            }) { Text(if (application == RegistrationStatus.APPROVED) "Confirm & check in" else "Approve & check in") }
                            needsApproval -> Text(
                                if (application == RegistrationStatus.APPROVED) "Not confirmed" else "Not approved",
                                color = MaterialTheme.colorScheme.error,
                            )
                            else -> Button(onClick = {
                                vm.checkIn(person.uid, CheckInMethod.MANUAL)
                                query = ""
                            }) { Text("Check in") }
                        }
                    },
                )
            }
            if (q.isNotEmpty() && matches.isEmpty()) {
                Text("No one matches. They need to create an account first.", Modifier.padding(16.dp))
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
private fun LazyListScope.attendance(
    state: EventDetailState,
    me: UserProfile,
    vm: EventDetailViewModel,
    onOpenPerson: (String) -> Unit,
) {
    item {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text("Attendance", style = MaterialTheme.typography.titleMedium)
            val summary = state.summary
            if (summary == null) {
                Text("${state.arrivals.size} checked in")
                return@Column
            }
            StatGrid(
                listOf(
                    StatItem("Checked in", "${summary.checkedIn}", Icons.Filled.Check, emphasized = true),
                    StatItem("Confirmed", "${summary.registered}", Icons.Filled.Email),
                    StatItem("Not arrived", "${summary.notYetArrived}", Icons.Filled.DateRange),
                    StatItem("First-timers", "${summary.firstTimers}"),
                    StatItem("Returning", "${summary.returning}"),
                    StatItem("Staff in", "${summary.walkIns}"),
                ),
                Modifier.padding(vertical = 4.dp),
            )
            if (summary.byRole.isNotEmpty()) {
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    summary.byRole.toSortedMap().forEach { (role, count) ->
                        SuggestionChip(onClick = {}, label = { Text("${role.label}: $count") })
                    }
                }
            }
        }
    }
    items(state.arrivals, key = { it.checkIn.userId }) { arrival ->
        val time = remember(arrival.checkIn.checkedInAt) {
            DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(arrival.checkIn.checkedInAt))
        }
        AppListItem(
            leadingContent = { Avatar(arrival.user?.name.orEmpty()) },
            headlineContent = { Text(arrival.user?.name ?: "Unknown") },
            supportingContent = {
                Text(
                    listOfNotNull(
                        arrival.user?.role?.label,
                        arrival.user?.organization?.takeIf { it.isNotBlank() },
                        "$time, ${if (arrival.checkIn.method == CheckInMethod.QR) "QR" else "manual"}",
                    ).joinToString(" · "),
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            },
            trailingContent = if (me.role.canCheckIn) {
                {
                    IconButton(onClick = { vm.undoCheckIn(arrival.checkIn.userId) }) {
                        Icon(Icons.Filled.Clear, contentDescription = "Undo check-in")
                    }
                }
            } else null,
            modifier = if (me.role.canSeeEveryone) Modifier.clickable { onOpenPerson(arrival.checkIn.userId) } else Modifier,
        )
    }
}
