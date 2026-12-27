package com.example.android.htn.ui.components

import androidx.compose.ui.platform.LocalDensity
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.layout.Spacer
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.material3.CardDefaults
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import kotlin.math.roundToInt
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.runtime.getValue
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
        title = { Text(title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
        navigationIcon = {
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
            }
        },
        actions = { actions() },
        colors = clearTopBarColors(),
    )
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun LoadingBox(modifier: Modifier = Modifier) {
    Box(modifier.fillMaxSize(), contentAlignment = Alignment.Center) { LoadingIndicator() }
}

/**
 * A headline number with its label, as a raised tile; numbers count up into place. [icon] sits in
 * a pressed-in well, and [emphasized] picks out the tile to look at first.
 */
@Composable
fun StatCard(
    label: String,
    value: String,
    modifier: Modifier = Modifier,
    emphasized: Boolean = false,
    icon: ImageVector? = null,
) {
    val scheme = MaterialTheme.colorScheme
    val digits = value.takeWhile { it.isDigit() }
    val target = digits.toIntOrNull()
    val counted = remember { Animatable(0f) }
    LaunchedEffect(target) { if (target != null) counted.animateTo(target.toFloat(), tween(700)) }
    val shape = MaterialTheme.shapes.large
    Surface(
        modifier = modifier.appear().neuRaised(shape),
        shape = shape,
        color = if (emphasized) scheme.primaryContainer else glassColor(),
        contentColor = if (emphasized) scheme.onPrimaryContainer else scheme.onSurface,
    ) {
        // Number and label on the left, icon tucked into the corner, so a tile is two lines tall.
        Row(Modifier.padding(start = 12.dp, end = 8.dp, top = 8.dp, bottom = 8.dp), verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f)) {
                Text(
                    if (target == null) value else "${counted.value.roundToInt()}${value.drop(digits.length)}",
                    style = MaterialTheme.typography.titleLarge,
                )
                Text(label, style = MaterialTheme.typography.labelMedium, color = LocalContentColor.current.copy(alpha = 0.75f))
            }
            icon?.let {
                NeuWell(Modifier.size(26.dp)) { Icon(it, contentDescription = null, modifier = Modifier.size(14.dp)) }
            }
        }
    }
}

/** One tile of a [StatGrid]. */
data class StatItem(val label: String, val value: String, val icon: ImageVector? = null, val emphasized: Boolean = false)

/**
 * Stat tiles laid out three to a row, or two where the screen is narrow or the text is large, so
 * labels have room and never break in the middle of a word.
 */
@Composable
fun StatGrid(stats: List<StatItem>, modifier: Modifier = Modifier) {
    // Measured against the room actually available, not the screen.
    BoxWithConstraints(modifier) {
        val columns = if (maxWidth / LocalDensity.current.fontScale < 300.dp) 2 else 3
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            stats.chunked(columns).forEach { row ->
                // Equal heights, so a label that wraps doesn't leave its neighbours short.
                Row(Modifier.height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    row.forEach { StatCard(it.label, it.value, Modifier.weight(1f).fillMaxHeight(), it.emphasized, it.icon) }
                    repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
    }
}

/**
 * How a total splits into parts: a bar pressed into the surface, filled in the parts' colours,
 * with a legend underneath.
 */
@Composable
fun BreakdownBar(parts: List<Pair<String, Int>>, modifier: Modifier = Modifier) {
    val scheme = MaterialTheme.colorScheme
    val colors = listOf(scheme.primary, scheme.tertiary, scheme.secondary, scheme.primary.copy(alpha = 0.4f))
    val total = parts.sumOf { it.second }
    val grown = remember { Animatable(0f) }
    LaunchedEffect(total) { grown.animateTo(1f, tween(800)) }
    Column(modifier, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        NeuWell(Modifier.fillMaxWidth().height(18.dp), shape = CircleShape) {
            Row(Modifier.fillMaxSize().padding(4.dp), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                if (total > 0) {
                    parts.forEachIndexed { index, (_, count) ->
                        if (count > 0) Box(Modifier.weight(count.toFloat()).fillMaxHeight().background(colors[index % colors.size], CircleShape))
                    }
                    // Grows in from the left.
                    if (grown.value < 1f) Box(Modifier.weight(total * (1f - grown.value) / grown.value.coerceAtLeast(0.02f)))
                }
            }
        }
        FlowRow(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            parts.forEachIndexed { index, (label, count) ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    Box(Modifier.size(8.dp).background(colors[index % colors.size], CircleShape))
                    // Labels are singular ("judge"); add the plural for anything but one.
                    Text("$count $label${if (count == 1) "" else "s"}", style = MaterialTheme.typography.labelMedium, color = scheme.onSurfaceVariant, maxLines = 1)
                }
            }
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
            Text(text, style = MaterialTheme.typography.labelMedium, maxLines = 1, softWrap = false, overflow = TextOverflow.Ellipsis)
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

/** The app's mark: a tick among the theme's shapes, shown on the sign-in screens. */
@Composable
fun BrandMark(modifier: Modifier = Modifier, size: Dp = 112.dp) {
    Illustration(Icons.Filled.Check, modifier, size)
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
    Surface(
        modifier = modifier.size(size).neuRaised(CircleShape, elevation = if (size >= 56.dp) 6.dp else 3.dp),
        shape = CircleShape,
        color = container,
        contentColor = content,
    ) {
        Box(contentAlignment = Alignment.Center) {
            Text(
                initials,
                style = if (size >= 56.dp) MaterialTheme.typography.titleLarge else MaterialTheme.typography.titleSmall,
            )
        }
    }
}

/**
 * The standout card of a screen: generated cover art for [accentKey] on top, details underneath.
 * [cover] draws over the art, e.g. a countdown or a title.
 */
@Composable
fun HeroCard(
    modifier: Modifier = Modifier,
    accentKey: String = "",
    onClick: (() -> Unit)? = null,
    coverHeight: Dp = 64.dp,
    cover: @Composable BoxScope.() -> Unit = {},
    content: @Composable ColumnScope.() -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    AppCard(
        modifier = modifier,
        onClick = onClick,
        shape = MaterialTheme.shapes.extraLarge,
        colors = CardDefaults.cardColors(containerColor = scheme.primaryContainer, contentColor = scheme.onPrimaryContainer),
    ) {
        CompositionLocalProvider(LocalContentColor provides scheme.onPrimary) {
            CoverArt(accentKey, Modifier.padding(6.dp).fillMaxWidth().height(coverHeight)) {
                Box(Modifier.matchParentSize().padding(horizontal = 14.dp, vertical = 10.dp), content = cover)
            }
        }
        Column(
            Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 14.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
            content = content,
        )
    }
}

/** A row of steps with the finished ones ticked, e.g. Applied, Approved, Confirmed, Checked in. */
@Composable
fun StepTracker(steps: List<String>, done: Int, modifier: Modifier = Modifier) {
    val scheme = MaterialTheme.colorScheme
    // Every step gets the same width, so labels stay under their own dot at any text size.
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
        steps.forEachIndexed { index, label ->
            val finished = index < done
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Box(Modifier.fillMaxWidth().height(24.dp), contentAlignment = Alignment.Center) {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        // The connecting line runs from the previous dot to this one and on to the next.
                        val before = if (finished) scheme.primary else scheme.primary.copy(alpha = 0.2f)
                        val after = if (index + 1 < done) scheme.primary else scheme.primary.copy(alpha = 0.2f)
                        Box(Modifier.weight(1f).height(2.dp).background(if (index == 0) Color.Transparent else before))
                        Spacer(Modifier.size(28.dp))
                        Box(Modifier.weight(1f).height(2.dp).background(if (index == steps.lastIndex) Color.Transparent else after))
                    }
                    Surface(
                        shape = CircleShape,
                        color = if (finished) scheme.primary else scheme.primary.copy(alpha = 0.12f),
                        contentColor = if (finished) scheme.onPrimary else LocalContentColor.current,
                        modifier = Modifier.size(24.dp),
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            if (finished) Icon(Icons.Filled.Check, contentDescription = null, modifier = Modifier.size(16.dp))
                            else Text("${index + 1}", style = MaterialTheme.typography.labelSmall, maxLines = 1)
                        }
                    }
                }
                // Four labels share one row, so each shrinks to fit its share at large text sizes.
                Text(
                    label,
                    style = MaterialTheme.typography.labelSmall,
                    autoSize = TextAutoSize.StepBased(minFontSize = 7.sp, maxFontSize = MaterialTheme.typography.labelSmall.fontSize, stepSize = 0.5.sp),
                    color = LocalContentColor.current.copy(alpha = if (finished) 1f else 0.7f),
                    textAlign = TextAlign.Center,
                    maxLines = 1,
                    softWrap = false,
                )
            }
        }
    }
}

/** Attendance rate as a ring with the percentage in the middle. */
@Composable
fun AttendanceRing(rate: Double, modifier: Modifier = Modifier, baseSize: Dp = 96.dp) {
    // Grows with the phone's text size, so the percentage always fits inside.
    val size = baseSize * LocalDensity.current.fontScale.coerceIn(1f, 1.5f)
    val track = MaterialTheme.colorScheme.surfaceContainerHighest
    val fill = MaterialTheme.colorScheme.primary
    // Sweeps round from empty each time the ring appears.
    val swept = remember { Animatable(0f) }
    LaunchedEffect(rate) { swept.animateTo(rate.toFloat().coerceIn(0f, 1f) * 360f, tween(900)) }
    val sweep = swept.value
    Box(modifier.size(size), contentAlignment = Alignment.Center) {
        // A dial pressed into the card, with the progress running round its rim.
        NeuWell(Modifier.fillMaxSize()) {}
        Canvas(Modifier.fillMaxSize().padding(9.dp)) {
            val stroke = Stroke(width = 8.dp.toPx(), cap = StrokeCap.Round)
            drawArc(track.copy(alpha = 0.5f), 0f, 360f, useCenter = false, style = stroke)
            if (sweep > 0f) drawArc(fill, -90f, sweep, useCenter = false, style = stroke)
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text(percent(rate), style = MaterialTheme.typography.titleMedium)
            // A small ring only has room for the number.
            if (baseSize >= 90.dp) Text("attended", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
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
        Illustration(icon)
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
    // One card: the ring, the headline, and the three streak numbers in a strip along the bottom.
    AppCard(Modifier.fillMaxWidth(), watermark = Icons.Filled.Star) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                AttendanceRing(profile.attendanceRate, baseSize = 72.dp)
                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    TierBadge(profile.tier)
                    Text(
                        if (profile.eligibleEvents == 0) "No events yet"
                        else "${profile.eventsAttended} of ${profile.eligibleEvents} events attended",
                        style = MaterialTheme.typography.titleSmall,
                    )
                    val seen = profile.lastSeen
                    val first = profile.firstSeen
                    Text(
                        when {
                            seen == null -> "Check in to an event to start your record."
                            first == null || first.id == seen.id -> "Last seen at ${seen.name}"
                            else -> "Last seen at ${seen.name} · first at ${first.name} (${formatEpochDay(first.startEpochDay)})"
                        },
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
            Row(Modifier.fillMaxWidth().neuInset(MaterialTheme.shapes.medium).padding(vertical = 8.dp)) {
                listOf(
                    "Current streak" to profile.currentStreak,
                    "Longest streak" to profile.longestStreak,
                    "No-shows" to profile.noShows,
                ).forEach { (label, value) ->
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("$value", style = MaterialTheme.typography.titleMedium)
                        Text(label, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
                    }
                }
            }
        }
    }
}

/** One event in a person's history. */
@Composable
fun TimelineRow(entry: TimelineEntry, onClick: () -> Unit) {
    val (icon, label, tint) = when (entry.status) {
        TimelineStatus.ATTENDED -> Triple(Icons.Filled.Check, "Attended", MaterialTheme.colorScheme.primary)
        TimelineStatus.NO_SHOW -> Triple(Icons.Filled.Warning, "Registered, didn't attend", MaterialTheme.colorScheme.error)
        TimelineStatus.MISSED -> Triple(Icons.Filled.Close, "Didn't attend", MaterialTheme.colorScheme.outline)
    }
    AppListItem(
        headlineContent = { Text(entry.event.name) },
        supportingContent = { Text("${formatEpochDay(entry.event.startEpochDay)} · $label") },
        leadingContent = { Icon(icon, contentDescription = null, tint = tint) },
        modifier = Modifier.clickable(onClick = onClick),
    )
}
