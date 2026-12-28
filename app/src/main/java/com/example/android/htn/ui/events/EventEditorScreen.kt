package com.example.android.htn.ui.events

import com.example.android.htn.ui.components.AppScaffold
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DateRangePicker
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDateRangePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.android.htn.data.Event
import com.example.android.htn.data.UserProfile
import com.example.android.htn.ui.components.BackTopBar
import com.example.android.htn.ui.components.LoadingBox
import com.example.android.htn.ui.rememberApp
import com.example.android.htn.ui.userMessage
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

private data class LoadedEvent(val event: Event?)

/**
 * Organizers create an event, or edit the one with [eventId]. New events default to [initialDate].
 * [onSaved] gets the event's id.
 */
@Composable
fun EventEditorScreen(
    eventId: String?,
    initialDate: LocalDate,
    me: UserProfile,
    onBack: () -> Unit,
    onSaved: (String) -> Unit,
) {
    val repository = rememberApp().repository
    val loadedFlow = remember(eventId) { eventId?.let { id -> repository.event(id).map { LoadedEvent(it) } } }
    val loaded = loadedFlow?.collectAsStateWithLifecycle(initialValue = null)?.value
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    var saving by remember { mutableStateOf(false) }

    AppScaffold(
        topBar = { BackTopBar(if (eventId == null) "New event" else "Edit event", onBack) },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { padding ->
        when {
            eventId != null && loaded == null -> LoadingBox(Modifier.padding(padding))
            eventId != null && loaded?.event == null ->
                Text("This event no longer exists.", Modifier.padding(padding).padding(16.dp))
            else -> EventForm(
                existing = loaded?.event,
                initialDate = initialDate,
                saving = saving,
                modifier = Modifier.padding(padding),
                onSave = { name, location, description, start, end ->
                    saving = true
                    scope.launch {
                        try {
                            if (eventId == null) {
                                onSaved(repository.createEvent(name, location, description, start, end, me.uid))
                            } else {
                                repository.updateEvent(eventId, name, location, description, start, end)
                                onSaved(eventId)
                            }
                        } catch (e: Exception) {
                            saving = false
                            snackbar.showSnackbar(e.userMessage())
                        }
                    }
                },
            )
        }
    }
}

@Composable
private fun EventForm(
    existing: Event?,
    initialDate: LocalDate,
    saving: Boolean,
    modifier: Modifier = Modifier,
    onSave: (name: String, location: String, description: String, start: Long, end: Long) -> Unit,
) {
    // Seeded once: later changes to the stored event shouldn't overwrite what's being typed.
    var name by rememberSaveable { mutableStateOf(existing?.name.orEmpty()) }
    var location by rememberSaveable { mutableStateOf(existing?.location.orEmpty()) }
    var description by rememberSaveable { mutableStateOf(existing?.description.orEmpty()) }
    var startDay by rememberSaveable { mutableLongStateOf(existing?.startEpochDay ?: initialDate.toEpochDay()) }
    var endDay by rememberSaveable { mutableLongStateOf(existing?.endEpochDay ?: initialDate.toEpochDay()) }
    var pickingDates by remember { mutableStateOf(false) }
    val fmt = remember { DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM) }
    val start = LocalDate.ofEpochDay(startDay)
    val end = LocalDate.ofEpochDay(endDay)

    Column(
        modifier.fillMaxSize().imePadding().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        OutlinedTextField(name, { name = it }, label = { Text("Name") }, singleLine = true,
            isError = name.length > 100, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(location, { location = it }, label = { Text("Location") }, singleLine = true,
            isError = location.length > 100, modifier = Modifier.fillMaxWidth())
        Text("Dates", style = MaterialTheme.typography.labelLarge)
        OutlinedButton(onClick = { pickingDates = true }) {
            Text(if (start == end) start.format(fmt) else "${start.format(fmt)} – ${end.format(fmt)}")
        }
        OutlinedTextField(description, { description = it }, label = { Text("Description (optional)") },
            minLines = 3, isError = description.length > 2000, modifier = Modifier.fillMaxWidth())
        Text(
            "Teams lock, and accepted people can no longer withdraw, ${Event.TEAM_LOCK_DAYS} days before the start " +
                "(${start.minusDays(Event.TEAM_LOCK_DAYS).format(fmt)}).",
            style = MaterialTheme.typography.bodySmall,
        )
        if (existing != null && startDay != existing.startEpochDay) {
            Text(
                "Moving the start date moves that deadline too. Tell attendees about the new dates yourself: " +
                    "the app doesn't email them.",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.error,
            )
        }
        Button(
            enabled = !saving && name.isNotBlank() && name.length <= 100 && location.length <= 100 &&
                description.length <= 2000,
            onClick = { onSave(name, location, description, startDay, endDay) },
            modifier = Modifier.fillMaxWidth(),
        ) { Text(if (existing == null) "Create event" else "Save changes") }
    }

    if (pickingDates) {
        EventDatesPicker(
            start = start,
            end = end,
            onDismiss = { pickingDates = false },
            onPicked = { s, e ->
                startDay = s.toEpochDay()
                endDay = e.toEpochDay()
                pickingDates = false
            },
        )
    }
}

private fun LocalDate.toUtcMillis(): Long = atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()

private fun Long.utcMillisToDate(): LocalDate = Instant.ofEpochMilli(this).atZone(ZoneOffset.UTC).toLocalDate()

/** Pick one day (tap once) or a range (tap start, then end) of at most [MAX_EVENT_DAYS] days. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun EventDatesPicker(start: LocalDate, end: LocalDate, onDismiss: () -> Unit, onPicked: (LocalDate, LocalDate) -> Unit) {
    val state = rememberDateRangePickerState(
        initialSelectedStartDateMillis = start.toUtcMillis(),
        initialSelectedEndDateMillis = end.toUtcMillis(),
        initialDisplayedMonthMillis = start.toUtcMillis(),
    )
    val pickedStart = state.selectedStartDateMillis?.utcMillisToDate()
    val pickedEnd = state.selectedEndDateMillis?.utcMillisToDate() ?: pickedStart
    val tooLong = pickedStart != null && pickedEnd != null && pickedEnd.toEpochDay() - pickedStart.toEpochDay() > MAX_EVENT_DAYS

    DatePickerDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            TextButton(
                enabled = pickedStart != null && !tooLong,
                onClick = { onPicked(pickedStart!!, pickedEnd!!) },
            ) { Text("OK") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    ) {
        DateRangePicker(
            state = state,
            title = { Text("Event dates", Modifier.padding(start = 24.dp, top = 16.dp)) },
            headline = {
                Text(
                    if (tooLong) "Events can last at most ${MAX_EVENT_DAYS + 1} days"
                    else "Tap the first day, then the last (or just one day)",
                    style = MaterialTheme.typography.bodyMedium,
                    color = if (tooLong) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(start = 24.dp, end = 12.dp, bottom = 12.dp),
                )
            },
            showModeToggle = false,
            modifier = Modifier.weight(1f),
        )
    }
}

private const val MAX_EVENT_DAYS = Event.MAX_EXTRA_DAYS
