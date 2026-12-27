package com.example.android.htn.ui.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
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
    outlined: Boolean = false,
) {
    Surface(
        modifier = modifier,
        shape = CircleShape,
        color = container,
        contentColor = content,
        border = if (outlined) BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant) else null,
    ) {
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
        AttendanceTier.NONE -> Color.Transparent to scheme.onSurfaceVariant
        AttendanceTier.FIRST_TIMER -> scheme.secondaryContainer to scheme.onSecondaryContainer
        AttendanceTier.RETURNING -> scheme.primaryContainer to scheme.onPrimaryContainer
        AttendanceTier.VETERAN -> scheme.tertiaryContainer to scheme.onTertiaryContainer
    }
    Pill(
        tier.label,
        container = container,
        content = content,
        icon = Icons.Filled.Star.takeIf { tier == AttendanceTier.VETERAN },
        outlined = tier == AttendanceTier.NONE,
    )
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
        RegistrationStatus.PENDING -> Triple(Color.Transparent, scheme.onSurfaceVariant, null)
        RegistrationStatus.APPROVED -> Triple(status_.warningContainer, status_.onWarningContainer, Icons.Filled.Email)
        RegistrationStatus.CONFIRMED -> Triple(status_.successContainer, status_.onSuccessContainer, Icons.Filled.Check)
        RegistrationStatus.WAITLISTED -> Triple(scheme.secondaryContainer, scheme.onSecondaryContainer, null)
        RegistrationStatus.DECLINED -> Triple(scheme.errorContainer, scheme.onErrorContainer, Icons.Filled.Close)
    }
    Pill(status.label, modifier, container, content, icon, outlined = status == RegistrationStatus.PENDING)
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

/**
 * One of the theme's three accent pairs (container, content), always the same for the same [key].
 * It gives each person and event their own colour while staying inside the phone's palette.
 */
@Composable
fun accentFor(key: String): Pair<Color, Color> {
    val scheme = MaterialTheme.colorScheme
    return when (key.hashCode().mod(3)) {
        0 -> scheme.primaryContainer to scheme.onPrimaryContainer
        1 -> scheme.tertiaryContainer to scheme.onTertiaryContainer
        else -> scheme.secondaryContainer to scheme.onSecondaryContainer
    }
}

/** A person's initials in a circle, in that person's accent colour. */
@Composable
fun Avatar(name: String, modifier: Modifier = Modifier, size: Dp = 40.dp) {
    val initials = name.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
        .let { parts -> (parts.take(1) + parts.drop(1).takeLast(1)).joinToString("") { it.take(1).uppercase() } }
        .ifEmpty { "?" }
    val (container, content) = accentFor(name.trim().lowercase())
    Surface(modifier = modifier.size(size), shape = CircleShape, color = container, contentColor = content) {
        Box(contentAlignment = Alignment.Center) {
            Text(
                initials,
                style = if (size >= 56.dp) MaterialTheme.typography.titleLarge else MaterialTheme.typography.titleSmall,
            )
        }
    }
}

/**
 * The standout card of a screen: a soft gradient in the theme's colours with a large decorative
 * shape behind the content. [accentKey] picks the shape, so each event keeps its own.
 */
@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun HeroCard(
    modifier: Modifier = Modifier,
    accentKey: String = "",
    onClick: (() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    val polygons = listOf(
        MaterialShapes.Cookie9Sided, MaterialShapes.Sunny, MaterialShapes.Flower,
        MaterialShapes.Clover4Leaf, MaterialShapes.SoftBurst, MaterialShapes.Cookie6Sided,
    )
    val decoration = polygons[accentKey.hashCode().mod(polygons.size)].toShape()
    val body: @Composable () -> Unit = {
        Box(Modifier.background(Brush.linearGradient(listOf(scheme.primaryContainer, scheme.tertiaryContainer)))) {
            Box(
                Modifier.align(Alignment.TopEnd).offset(x = 48.dp, y = (-48).dp).size(180.dp)
                    .background(scheme.primary.copy(alpha = 0.10f), decoration),
            )
            Column(Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
        }
    }
    val shape = MaterialTheme.shapes.extraLarge
    if (onClick != null) {
        Surface(onClick = onClick, modifier = modifier, shape = shape, color = scheme.primaryContainer,
            contentColor = scheme.onPrimaryContainer, content = body)
    } else {
        Surface(modifier = modifier, shape = shape, color = scheme.primaryContainer,
            contentColor = scheme.onPrimaryContainer, content = body)
    }
}

/** A row of steps with the finished ones ticked, e.g. Applied, Approved, Confirmed, Checked in. */
@Composable
fun StepTracker(steps: List<String>, done: Int, modifier: Modifier = Modifier) {
    val scheme = MaterialTheme.colorScheme
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
        steps.forEachIndexed { index, label ->
            val finished = index < done
            if (index > 0) {
                Box(
                    Modifier.weight(1f).padding(top = 11.dp, start = 4.dp, end = 4.dp).height(2.dp)
                        .background(if (finished) scheme.primary else scheme.primary.copy(alpha = 0.2f), CircleShape),
                )
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Surface(
                    shape = CircleShape,
                    color = if (finished) scheme.primary else scheme.primary.copy(alpha = 0.12f),
                    contentColor = if (finished) scheme.onPrimary else LocalContentColor.current,
                    modifier = Modifier.size(24.dp),
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        if (finished) Icon(Icons.Filled.Check, contentDescription = null, modifier = Modifier.size(16.dp))
                        else Text("${index + 1}", style = MaterialTheme.typography.labelSmall)
                    }
                }
                Text(
                    label,
                    style = MaterialTheme.typography.labelSmall,
                    color = LocalContentColor.current.copy(alpha = if (finished) 1f else 0.7f),
                )
            }
        }
    }
}

/** Attendance rate as a ring with the percentage in the middle. */
@Composable
fun AttendanceRing(rate: Double, modifier: Modifier = Modifier, size: Dp = 96.dp) {
    val track = MaterialTheme.colorScheme.surfaceContainerHighest
    val fill = MaterialTheme.colorScheme.primary
    val sweep by animateFloatAsState(rate.toFloat().coerceIn(0f, 1f) * 360f, label = "attendance")
    Box(modifier.size(size), contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxSize().padding(6.dp)) {
            val stroke = Stroke(width = 10.dp.toPx(), cap = StrokeCap.Round)
            drawArc(track, 0f, 360f, useCenter = false, style = stroke)
            if (sweep > 0f) drawArc(fill, -90f, sweep, useCenter = false, style = stroke)
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text(percent(rate), style = MaterialTheme.typography.titleLarge)
            Text("attended", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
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

/** An attendance profile at a glance. Pair with [TimelineRow] rows for the history. */
@Composable
fun ProfileStats(profile: AttendanceProfile) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Surface(shape = MaterialTheme.shapes.large, color = MaterialTheme.colorScheme.surfaceContainerHigh) {
            Row(
                Modifier.fillMaxWidth().padding(16.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                AttendanceRing(profile.attendanceRate)
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    TierBadge(profile.tier)
                    Text(
                        if (profile.eligibleEvents == 0) "No events yet"
                        else "${profile.eventsAttended} of ${profile.eligibleEvents} events attended",
                        style = MaterialTheme.typography.titleMedium,
                    )
                    val seen = profile.lastSeen
                    Text(
                        if (seen != null) "Last seen at ${seen.name}" else "Check in to an event to start your record.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }
        Row(Modifier.height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            StatCard("Current streak", "${profile.currentStreak}", Modifier.weight(1f).fillMaxHeight(), emphasized = profile.currentStreak > 1)
            StatCard("Longest streak", "${profile.longestStreak}", Modifier.weight(1f).fillMaxHeight())
            StatCard("No-shows", "${profile.noShows}", Modifier.weight(1f).fillMaxHeight())
        }
        profile.firstSeen?.let {
            Text(
                "First seen at ${it.name} (${formatEpochDay(it.startEpochDay)})",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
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
