package com.example.android.htn.ui.events

import androidx.compose.foundation.layout.FlowRow
import com.example.android.htn.ui.components.AppScaffold
import com.example.android.htn.ui.components.AppCard
import com.example.android.htn.ui.components.AppTopBar
import androidx.compose.ui.graphics.Color
import androidx.compose.material3.LocalContentColor
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.material.icons.filled.LocationOn
import com.example.android.htn.ui.countdownLabel
import com.example.android.htn.ui.components.accentFor
import com.example.android.htn.ui.components.IconLine
import com.example.android.htn.ui.components.HeroCard
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.layout.PaddingValues
import java.time.format.TextStyle
import com.example.android.htn.ui.currentLocale
import com.example.android.htn.ui.theme.LocalStatusColors
import com.example.android.htn.ui.components.StatusPill
import com.example.android.htn.ui.components.Pill
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.Surface
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Card
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Arrangement
import com.example.android.htn.data.RegistrationStatus
import com.example.android.htn.ui.components.EmptyState
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DateRangePicker
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.rememberDateRangePickerState
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.android.htn.data.Event
import com.example.android.htn.data.UserProfile
import com.example.android.htn.ui.calendar.EventCalendar
import com.example.android.htn.ui.components.LoadingBox
import com.example.android.htn.ui.formatEventDates
import com.example.android.htn.ui.rememberApp
import com.example.android.htn.ui.todayEpochDay
import com.example.android.htn.ui.userMessage
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.Instant
import java.time.ZoneOffset
import java.time.format.FormatStyle

private data class EventRow(
    val event: Event,
    val checkedIn: Boolean,
    val application: RegistrationStatus?,
    val checkedInCount: Int?,
)

private enum class EventsView(val label: String) { LIST("List"), CALENDAR("Calendar") }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EventsScreen(me: UserProfile, onOpenEvent: (String) -> Unit, onNewEvent: (LocalDate) -> Unit) {
    val repository = rememberApp().repository
    val rowsFlow = remember(me.uid, me.role) {
        // Check-in staff see everyone's check-ins (for counts); everyone else only their own.
        val checkIns = if (me.role.canCheckIn) repository.allCheckIns() else repository.checkInsOf(me.uid)
        combine(repository.events(), checkIns, repository.registrationsOf(me.uid)) { events, checkIns, regs ->
            val counts = checkIns.groupingBy { it.eventId }.eachCount()
            val mine = checkIns.filter { it.userId == me.uid }.map { it.eventId }.toSet()
            val applications = regs.associate { it.eventId to it.status }
            events.map { event ->
                EventRow(event, event.id in mine, applications[event.id], if (me.role.canCheckIn) counts[event.id] ?: 0 else null)
            }
        }
    }
    val rows by rowsFlow.collectAsStateWithLifecycle(initialValue = null)
    val scope = rememberCoroutineScope()
    val snackbar = remember { SnackbarHostState() }
    var view by rememberSaveable { mutableStateOf(EventsView.LIST) }
    var month by rememberSaveable { mutableStateOf(YearMonth.now()) }
    var selectedDay by rememberSaveable { mutableStateOf(LocalDate.now()) }

    AppScaffold(
        topBar = { AppTopBar("Events") },
        floatingActionButton = {
            if (me.role.canManageEvents) {
                ExtendedFloatingActionButton(
                    onClick = { onNewEvent(if (view == EventsView.CALENDAR) selectedDay else LocalDate.now()) },
                    icon = { Icon(Icons.Filled.Add, contentDescription = null) },
                    text = { Text("New event") },
                    // The label isn't reliably exposed to screen readers, so name the button itself.
                    modifier = Modifier.semantics { contentDescription = "New event" },
                )
            }
        },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding)) {
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().padding(horizontal = 16.dp)) {
                EventsView.entries.forEachIndexed { index, option ->
                    SegmentedButton(
                        selected = view == option,
                        onClick = { view = option },
                        shape = SegmentedButtonDefaults.itemShape(index, EventsView.entries.size),
                    ) { Text(option.label) }
                }
            }
            val list = rows
            if (list == null) {
                LoadingBox()
                return@Column
            }
            // Room at the bottom so the last event isn't hidden behind the New event button.
            LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 96.dp)) {
                when (view) {
                    EventsView.LIST -> listView(list, me, onOpenEvent)
                    EventsView.CALENDAR -> {
                        item {
                            EventCalendar(
                                month = month,
                                events = list.map { it.event },
                                selected = selectedDay,
                                onMonthChange = { month = it },
                                onSelect = { selectedDay = it; month = YearMonth.from(it) },
                                modifier = Modifier.padding(horizontal = 8.dp),
                            )
                        }
                        item {
                            Text(
                                selectedDay.format(DateTimeFormatter.ofPattern("EEEE, MMMM d")),
                                style = MaterialTheme.typography.titleMedium,
                                modifier = Modifier.padding(16.dp),
                            )
                        }
                        val onDay = list.filter { it.event.isOn(selectedDay.toEpochDay()) }
                        if (onDay.isEmpty()) {
                            item {
                                Text(
                                    "Nothing scheduled.",
                                    Modifier.padding(horizontal = 16.dp),
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                )
                            }
                        }
                        eventRows(onDay, onOpenEvent)
                    }
                }
            }
        }
    }
}

private fun LazyListScope.listView(rows: List<EventRow>, me: UserProfile, onOpenEvent: (String) -> Unit) {
    if (rows.isEmpty()) {
        item {
            EmptyState(
                Icons.Filled.DateRange,
                "No events yet",
                if (me.role.canManageEvents) "Tap New event to create one, for example Hack the North."
                else "Check back once organizers add one.",
            )
        }
        return
    }
    val today = todayEpochDay()
    val (past, current) = rows.partition { it.event.isOver(today) }
    if (current.isNotEmpty()) {
        // The soonest event leads the list; the rest follow as compact cards.
        val soonestFirst = current.sortedBy { it.event.startEpochDay }
        val featured = soonestFirst.first()
        item { SectionHeader("Happening now & upcoming") }
        item(key = featured.event.id) { FeaturedEventCard(featured, onClick = { onOpenEvent(featured.event.id) }) }
        eventRows(soonestFirst.drop(1), onOpenEvent)
    }
    if (past.isNotEmpty()) {
        item { SectionHeader("Past") }
        eventRows(past, onOpenEvent)
    }
}

@Composable
private fun SectionHeader(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.titleSmall,
        color = MaterialTheme.colorScheme.primary,
        modifier = Modifier.padding(start = 16.dp, top = 16.dp, bottom = 4.dp),
    )
}

private fun LazyListScope.eventRows(rows: List<EventRow>, onOpenEvent: (String) -> Unit) {
    items(rows, key = { it.event.id }) { row -> EventCard(row, onClick = { onOpenEvent(row.event.id) }) }
}

/** The next event, given the most room on the screen. */
@Composable
private fun FeaturedEventCard(row: EventRow, onClick: () -> Unit) {
    val event = row.event
    HeroCard(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp),
        accentKey = event.id,
        onClick = onClick,
        coverHeight = 132.dp,
        cover = {
            Pill(
                countdownLabel(event, todayEpochDay()),
                modifier = Modifier.align(Alignment.BottomStart),
                container = MaterialTheme.colorScheme.surface,
                content = MaterialTheme.colorScheme.onSurface,
            )
        },
    ) {
        Text(event.name, style = MaterialTheme.typography.headlineMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
        IconLine(Icons.Filled.DateRange, formatEventDates(event))
        if (event.location.isNotBlank()) IconLine(Icons.Filled.LocationOn, event.location)
        EventPills(row)
    }
}

/** Where the viewer stands with an event, and for staff how many people have arrived. */
@Composable
private fun EventPills(row: EventRow) {
    if (!row.checkedIn && row.application == null && row.checkedInCount == null) return
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        val status = LocalStatusColors.current
        when {
            row.checkedIn -> Pill("Checked in", container = status.successContainer,
                content = status.onSuccessContainer, icon = Icons.Filled.Check)
            row.application != null -> StatusPill(row.application)
        }
        row.checkedInCount?.let {
            Pill("$it checked in", container = Color.Transparent,
                content = LocalContentColor.current, outlined = true)
        }
    }
}

/** One event: its start date as a tile, then what it is and where the viewer stands with it. */
@Composable
private fun EventCard(row: EventRow, onClick: () -> Unit) {
    val event = row.event
    val over = event.isOver(todayEpochDay())
    AppCard(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp),
    ) {
        Row(
            Modifier.padding(12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            DateTile(LocalDate.ofEpochDay(event.startEpochDay), accentKey = event.id, muted = over)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(event.name, style = MaterialTheme.typography.titleMedium)
                Text(
                    listOf(formatEventDates(event), event.location).filter { it.isNotBlank() }.joinToString(" · "),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                EventPills(row)
            }
        }
    }
}

@Composable
private fun DateTile(date: LocalDate, accentKey: String, muted: Boolean) {
    val scheme = MaterialTheme.colorScheme
    val (accent, onAccent) = accentFor(accentKey)
    Surface(
        shape = MaterialTheme.shapes.medium,
        color = if (muted) scheme.surfaceContainerHighest else accent,
        contentColor = if (muted) scheme.onSurfaceVariant else onAccent,
        modifier = Modifier.size(56.dp),
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            Text(
                date.month.getDisplayName(TextStyle.SHORT, currentLocale()).uppercase(currentLocale()),
                style = MaterialTheme.typography.labelSmall,
            )
            Text("${date.dayOfMonth}", style = MaterialTheme.typography.titleLarge)
        }
    }
}
