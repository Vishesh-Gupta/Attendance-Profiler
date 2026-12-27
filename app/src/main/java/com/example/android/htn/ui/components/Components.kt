package com.example.android.htn.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.filled.Email
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.LoadingIndicator
import androidx.compose.material3.MaterialShapes
import androidx.compose.material3.toShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Surface
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import com.example.android.htn.data.RegistrationStatus
import com.example.android.htn.ui.theme.LocalStatusColors
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.example.android.htn.data.Role
import com.example.android.htn.profiling.AttendanceProfile
import com.example.android.htn.profiling.AttendanceTier
import com.example.android.htn.profiling.TimelineEntry
import com.example.android.htn.profiling.TimelineStatus
import com.example.android.htn.ui.formatEpochDay
import com.example.android.htn.ui.percent

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BackTopBar(title: String, onBack: () -> Unit, actions: @Composable () -> Unit = {}) {
    TopAppBar(
        title = { Text(title, maxLines = 1) },
        navigationIcon = {
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
            }
        },
        actions = { actions() },
    )
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun LoadingBox(modifier: Modifier = Modifier) {
    Box(modifier.fillMaxSize(), contentAlignment = Alignment.Center) { LoadingIndicator() }
}

/** A headline number with its label. [emphasized] picks it out as the one to look at first. */
@Composable
fun StatCard(label: String, value: String, modifier: Modifier = Modifier, emphasized: Boolean = false) {
    val scheme = MaterialTheme.colorScheme
    Surface(
        modifier = modifier,
        shape = MaterialTheme.shapes.large,
        color = if (emphasized) scheme.primaryContainer else scheme.surfaceContainerHigh,
        contentColor = if (emphasized) scheme.onPrimaryContainer else scheme.onSurface,
    ) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 12.dp)) {
            Text(value, style = MaterialTheme.typography.headlineMedium)
            Text(label, style = MaterialTheme.typography.labelMedium, color = LocalContentColor.current.copy(alpha = 0.75f))
        }
    }
}

/** A small, non-interactive label. Chips are for things you can tap; this only states a fact. */
@Composable
fun Pill(
    text: String,
    modifier: Modifier = Modifier,
    container: Color = MaterialTheme.colorScheme.secondaryContainer,
    content: Color = MaterialTheme.colorScheme.onSecondaryContainer,
    icon: ImageVector? = null,
) {
    Surface(modifier = modifier, shape = CircleShape, color = container, contentColor = content) {
        Row(
            Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            icon?.let { Icon(it, contentDescription = null, modifier = Modifier.size(14.dp)) }
            Text(text, style = MaterialTheme.typography.labelMedium)
        }
    }
}

@Composable
fun TierBadge(tier: AttendanceTier) {
    val scheme = MaterialTheme.colorScheme
    val (container, content) = when (tier) {
        AttendanceTier.NONE -> scheme.surfaceContainerHighest to scheme.onSurfaceVariant
        AttendanceTier.FIRST_TIMER -> scheme.secondaryContainer to scheme.onSecondaryContainer
        AttendanceTier.RETURNING -> scheme.primaryContainer to scheme.onPrimaryContainer
        AttendanceTier.VETERAN -> scheme.tertiaryContainer to scheme.onTertiaryContainer
    }
    Pill(tier.label, container = container, content = content, icon = Icons.Filled.Star.takeIf { tier == AttendanceTier.VETERAN })
}

@Composable
fun RoleBadge(role: Role) {
    val scheme = MaterialTheme.colorScheme
    val (container, content) = when (role) {
        Role.PARTICIPANT -> scheme.secondaryContainer to scheme.onSecondaryContainer
        Role.ORGANIZER -> scheme.primaryContainer to scheme.onPrimaryContainer
        Role.JUDGE, Role.VOLUNTEER -> scheme.tertiaryContainer to scheme.onTertiaryContainer
    }
    Pill(role.label, container = container, content = content)
}

/** Where someone's application stands, colour-coded the same way everywhere. */
@Composable
fun StatusPill(status: RegistrationStatus, modifier: Modifier = Modifier) {
    val scheme = MaterialTheme.colorScheme
    val status_ = LocalStatusColors.current
    val (container, content, icon) = when (status) {
        RegistrationStatus.PENDING -> Triple(scheme.surfaceContainerHighest, scheme.onSurfaceVariant, null)
        RegistrationStatus.APPROVED -> Triple(status_.warningContainer, status_.onWarningContainer, Icons.Filled.Email)
        RegistrationStatus.CONFIRMED -> Triple(status_.successContainer, status_.onSuccessContainer, Icons.Filled.Check)
        RegistrationStatus.WAITLISTED -> Triple(scheme.secondaryContainer, scheme.onSecondaryContainer, null)
        RegistrationStatus.DECLINED -> Triple(scheme.errorContainer, scheme.onErrorContainer, Icons.Filled.Close)
    }
    Pill(status.label, modifier, container, content, icon)
}

/** The app's mark: a tick in a soft "cookie" shape, shown on the sign-in screens. */
@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun BrandMark(modifier: Modifier = Modifier, size: Dp = 72.dp) {
    Surface(
        modifier = modifier.size(size),
        shape = MaterialShapes.Cookie9Sided.toShape(),
        color = MaterialTheme.colorScheme.primary,
        contentColor = MaterialTheme.colorScheme.onPrimary,
    ) {
        Box(contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.Check, contentDescription = null, modifier = Modifier.size(size * 0.5f))
        }
    }
}

/** A person's initials in a circle. */
@Composable
fun Avatar(name: String, modifier: Modifier = Modifier, size: Dp = 40.dp) {
    val initials = name.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
        .let { parts -> (parts.take(1) + parts.drop(1).takeLast(1)).joinToString("") { it.take(1).uppercase() } }
        .ifEmpty { "?" }
    Surface(
        modifier = modifier.size(size),
        shape = CircleShape,
        color = MaterialTheme.colorScheme.primaryContainer,
        contentColor = MaterialTheme.colorScheme.onPrimaryContainer,
    ) {
        Box(contentAlignment = Alignment.Center) {
            Text(
                initials,
                style = if (size >= 64.dp) MaterialTheme.typography.headlineSmall else MaterialTheme.typography.titleSmall,
            )
        }
    }
}

/** One line of detail with an icon, e.g. a date or a place. */
@Composable
fun IconLine(
    icon: ImageVector,
    text: String,
    modifier: Modifier = Modifier,
    tint: Color = MaterialTheme.colorScheme.primary,
    secondary: Boolean = false,
) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(20.dp))
        Text(
            text,
            style = if (secondary) MaterialTheme.typography.bodyMedium else MaterialTheme.typography.bodyLarge,
            color = if (secondary) MaterialTheme.colorScheme.onSurfaceVariant else LocalContentColor.current,
        )
    }
}

@Composable
fun SectionTitle(text: String, modifier: Modifier = Modifier) {
    Text(text, style = MaterialTheme.typography.titleMedium, modifier = modifier)
}

/** What a list shows when there is nothing in it yet. */
@Composable
fun EmptyState(icon: ImageVector, title: String, body: String, modifier: Modifier = Modifier) {
    Column(
        modifier.fillMaxWidth().padding(horizontal = 32.dp, vertical = 48.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Surface(
            shape = CircleShape,
            color = MaterialTheme.colorScheme.secondaryContainer,
            contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
            modifier = Modifier.size(72.dp),
        ) {
            Box(contentAlignment = Alignment.Center) { Icon(icon, contentDescription = null, modifier = Modifier.size(32.dp)) }
        }
        Text(title, style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center)
        Text(
            body,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
    }
}

/** Stat cards for an attendance profile. Pair with [timelineItem] rows for the history. */
@Composable
fun ProfileStats(profile: AttendanceProfile) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            StatCard("Events attended", "${profile.eventsAttended}", Modifier.weight(1f), emphasized = true)
            StatCard("Attendance", percent(profile.attendanceRate), Modifier.weight(1f))
            StatCard("No-shows", "${profile.noShows}", Modifier.weight(1f))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            StatCard("Current streak", "${profile.currentStreak}", Modifier.weight(1f))
            StatCard("Longest streak", "${profile.longestStreak}", Modifier.weight(1f))
        }
        profile.firstSeen?.let { Text("First seen at ${it.name} (${formatEpochDay(it.startEpochDay)})") }
        profile.lastSeen?.let { Text("Last seen at ${it.name} (${formatEpochDay(it.startEpochDay)})") }
    }
}

@Composable
fun TimelineRow(entry: TimelineEntry, onClick: () -> Unit) {
    val (icon, label, tint) = when (entry.status) {
        TimelineStatus.ATTENDED -> Triple(Icons.Filled.Check, "Attended", MaterialTheme.colorScheme.primary)
        TimelineStatus.NO_SHOW -> Triple(Icons.Filled.Warning, "Registered, didn't attend", MaterialTheme.colorScheme.error)
        TimelineStatus.MISSED -> Triple(Icons.Filled.Close, "Didn't attend", MaterialTheme.colorScheme.outline)
    }
    ListItem(
        headlineContent = { Text(entry.event.name) },
        supportingContent = { Text("${formatEpochDay(entry.event.startEpochDay)} · $label") },
        leadingContent = { Icon(icon, contentDescription = null, tint = tint) },
        modifier = Modifier.clickable(onClick = onClick),
    )
    HorizontalDivider()
}
