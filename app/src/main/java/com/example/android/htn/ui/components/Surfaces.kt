package com.example.android.htn.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Card
import androidx.compose.material3.CardColors
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.Icon
import androidx.compose.material3.ListItem
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialShapes
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.toShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.graphics.shapes.RoundedPolygon

/** The decorative shapes used across the app, so the backdrop, covers and illustrations match. */
@OptIn(ExperimentalMaterial3ExpressiveApi::class)
private val polygons: List<RoundedPolygon>
    get() = listOf(
        MaterialShapes.Cookie9Sided, MaterialShapes.Sunny, MaterialShapes.Flower, MaterialShapes.Clover4Leaf,
        MaterialShapes.SoftBurst, MaterialShapes.Cookie6Sided, MaterialShapes.Pentagon, MaterialShapes.Clover8Leaf,
    )

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun polygonShape(index: Int): Shape = polygons[index.mod(polygons.size)].toShape()

/** A slow, endless turn, in degrees. [seconds] is the time for one full turn. */
@Composable
private fun slowTurn(seconds: Int, reverse: Boolean = false): Float {
    val turn by rememberInfiniteTransition(label = "turn").animateFloat(
        initialValue = 0f,
        targetValue = if (reverse) -360f else 360f,
        animationSpec = infiniteRepeatable(tween(seconds * 1000, easing = LinearEasing)),
        label = "turn",
    )
    return turn
}

/** A slow back-and-forth between 0 and 1, for things that should breathe rather than spin. */
@Composable
private fun drift(seconds: Int): Float {
    val value by rememberInfiniteTransition(label = "drift").animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(seconds * 1000, easing = FastOutSlowInEasing), RepeatMode.Reverse),
        label = "drift",
    )
    return value
}

/**
 * The backdrop behind every screen: a wash of the theme's colours with large, slowly turning
 * watermark shapes. Screens draw on top of it with transparent scaffolds.
 */
@Composable
fun AppBackground(content: @Composable () -> Unit) {
    val scheme = MaterialTheme.colorScheme
    Box(Modifier.fillMaxSize().background(scheme.background)) {
        Box(
            Modifier.matchParentSize().background(
                Brush.verticalGradient(
                    0f to scheme.primaryContainer.copy(alpha = 0.75f),
                    0.4f to scheme.primaryContainer.copy(alpha = 0.12f),
                    0.7f to scheme.tertiaryContainer.copy(alpha = 0.15f),
                    1f to scheme.tertiaryContainer.copy(alpha = 0.6f),
                ),
            ),
        )
        Box(
            Modifier.align(Alignment.TopEnd).offset(x = 110.dp, y = (-70).dp).size(340.dp)
                .rotate(slowTurn(140)).background(scheme.primary.copy(alpha = 0.07f), polygonShape(1)),
        )
        Box(
            Modifier.align(Alignment.CenterStart).offset(x = (-150).dp, y = 40.dp).size(320.dp)
                .rotate(slowTurn(180, reverse = true)).background(scheme.tertiary.copy(alpha = 0.07f), polygonShape(0)),
        )
        Box(
            Modifier.align(Alignment.BottomEnd).offset(x = 90.dp, y = 60.dp).size(300.dp)
                .rotate(slowTurn(160)).background(scheme.secondary.copy(alpha = 0.08f), polygonShape(3)),
        )
        Surface(color = Color.Transparent, contentColor = scheme.onBackground, content = content)
    }
}

/** A scaffold that lets [AppBackground] show through. Use it for every screen. */
@Composable
fun AppScaffold(
    modifier: Modifier = Modifier,
    topBar: @Composable () -> Unit = {},
    bottomBar: @Composable () -> Unit = {},
    snackbarHost: @Composable () -> Unit = {},
    floatingActionButton: @Composable () -> Unit = {},
    content: @Composable (PaddingValues) -> Unit,
) {
    Scaffold(
        modifier = modifier,
        topBar = topBar,
        bottomBar = bottomBar,
        snackbarHost = snackbarHost,
        floatingActionButton = floatingActionButton,
        containerColor = Color.Transparent,
        contentColor = MaterialTheme.colorScheme.onBackground,
        content = content,
    )
}

/** The title bar of a top-level tab. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AppTopBar(title: String) {
    TopAppBar(
        title = { Text(title, style = MaterialTheme.typography.headlineMedium) },
        colors = clearTopBarColors(),
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun clearTopBarColors() = TopAppBarDefaults.topAppBarColors(
    containerColor = Color.Transparent,
    scrolledContainerColor = Color.Transparent,
)

@Composable
private fun isDark() = MaterialTheme.colorScheme.background.luminance() < 0.5f

/** The fill of the app's standard card: frosted, so the backdrop tints it slightly. */
@Composable
fun glassColor(): Color {
    val scheme = MaterialTheme.colorScheme
    return if (isDark()) scheme.surfaceContainerHigh.copy(alpha = 0.78f) else scheme.surfaceContainerLowest.copy(alpha = 0.78f)
}

@Composable
fun glassBorder() = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f))

/**
 * The one card style used throughout: frosted, softly outlined, and it eases in when it appears.
 * Pass [colors] for a card that carries meaning in its colour, and [watermark] for a large faint
 * icon in the corner that says what the card is about.
 */
@Composable
fun AppCard(
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null,
    shape: Shape = MaterialTheme.shapes.large,
    colors: CardColors? = null,
    watermark: ImageVector? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    val cardColors = colors ?: CardDefaults.cardColors(containerColor = glassColor(), contentColor = MaterialTheme.colorScheme.onSurface)
    val border = if (colors == null) glassBorder() else null
    val body: @Composable ColumnScope.() -> Unit = {
        if (watermark == null) content()
        else Box {
            Box(Modifier.matchParentSize().clip(shape)) {
                Icon(
                    watermark,
                    contentDescription = null,
                    tint = LocalContentColor.current.copy(alpha = 0.07f),
                    modifier = Modifier.align(Alignment.BottomEnd).offset(x = 18.dp, y = 18.dp).size(120.dp).rotate(-14f),
                )
            }
            Column(content = content)
        }
    }
    if (onClick != null) Card(onClick = onClick, modifier = modifier.appear(), shape = shape, colors = cardColors, border = border, content = body)
    else Card(modifier = modifier.appear(), shape = shape, colors = cardColors, border = border, content = body)
}

/** A list row in the standard card style, so lists match the cards around them. */
@Composable
fun AppListItem(
    headlineContent: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    overlineContent: @Composable (() -> Unit)? = null,
    supportingContent: @Composable (() -> Unit)? = null,
    leadingContent: @Composable (() -> Unit)? = null,
    trailingContent: @Composable (() -> Unit)? = null,
    highlighted: Boolean = false,
) {
    Surface(
        modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp).appear().clip(MaterialTheme.shapes.large).then(modifier),
        shape = MaterialTheme.shapes.large,
        color = if (highlighted) MaterialTheme.colorScheme.secondaryContainer else glassColor(),
        border = if (highlighted) null else glassBorder(),
    ) {
        ListItem(
            headlineContent = headlineContent,
            overlineContent = overlineContent,
            supportingContent = supportingContent,
            leadingContent = leadingContent,
            trailingContent = trailingContent,
            colors = ListItemDefaults.colors(containerColor = Color.Transparent),
        )
    }
}

/** Fades and lifts content into place the first time it is shown. */
@Composable
fun Modifier.appear(): Modifier {
    val progress = remember { Animatable(0f) }
    LaunchedEffect(Unit) { progress.animateTo(1f, tween(380, easing = FastOutSlowInEasing)) }
    return graphicsLayer {
        alpha = progress.value
        translationY = (1f - progress.value) * 28.dp.toPx()
        val scale = 0.97f + 0.03f * progress.value
        scaleX = scale
        scaleY = scale
    }
}

/**
 * Cover art generated for [key]: a gradient with drifting shapes, different for every event but
 * always in the current theme's colours. It stands in for a cover photo.
 */
@Composable
fun CoverArt(key: String, modifier: Modifier = Modifier, content: @Composable BoxScope.() -> Unit = {}) {
    val scheme = MaterialTheme.colorScheme
    val seed = key.hashCode()
    val ends = when (seed.mod(3)) {
        0 -> listOf(scheme.primary, scheme.tertiary)
        1 -> listOf(scheme.tertiary, scheme.primary)
        else -> listOf(scheme.primary, scheme.secondary)
    }
    val sway = drift(9)
    Box(modifier.clip(MaterialTheme.shapes.large).background(Brush.linearGradient(ends))) {
        Box(
            Modifier.align(Alignment.CenterEnd).offset(x = 36.dp + 10.dp * sway, y = (-18).dp).size(170.dp)
                .rotate(slowTurn(60)).background(scheme.onPrimary.copy(alpha = 0.16f), polygonShape(seed)),
        )
        Box(
            Modifier.align(Alignment.BottomEnd).offset(x = (-96).dp, y = 44.dp - 8.dp * sway).size(110.dp)
                .rotate(slowTurn(45, reverse = true)).background(scheme.primaryContainer.copy(alpha = 0.30f), polygonShape(seed / 7 + 3)),
        )
        Box(
            Modifier.align(Alignment.TopStart).offset(x = (-30).dp, y = (-34).dp + 6.dp * sway).size(96.dp)
                .rotate(slowTurn(80)).background(scheme.tertiaryContainer.copy(alpha = 0.22f), polygonShape(seed / 13 + 5)),
        )
        Box(
            Modifier.align(Alignment.TopEnd).offset(x = (-150).dp + 12.dp * sway, y = 18.dp).size(18.dp)
                .background(scheme.onPrimary.copy(alpha = 0.55f), polygonShape(seed / 3 + 1)),
        )
        content()
    }
}

/** A small picture built from the theme's shapes around an [icon], for empty and welcome screens. */
@Composable
fun Illustration(icon: ImageVector, modifier: Modifier = Modifier, size: Dp = 128.dp) {
    val scheme = MaterialTheme.colorScheme
    val bob = drift(4)
    Box(modifier.size(size), contentAlignment = Alignment.Center) {
        Box(Modifier.size(size * 0.86f).rotate(slowTurn(40)).background(scheme.primaryContainer, polygonShape(0)))
        Box(
            Modifier.align(Alignment.TopEnd).offset(y = 6.dp * bob).size(size * 0.3f)
                .rotate(slowTurn(24, reverse = true)).background(scheme.tertiaryContainer, polygonShape(1)),
        )
        Box(
            Modifier.align(Alignment.BottomStart).offset(x = 4.dp, y = (-6).dp * bob).size(size * 0.2f)
                .background(scheme.secondaryContainer, polygonShape(3)),
        )
        Box(Modifier.size(size * 0.5f).background(scheme.primary, polygonShape(5)), contentAlignment = Alignment.Center) {
            Icon(icon, contentDescription = null, tint = scheme.onPrimary, modifier = Modifier.size(size * 0.26f))
        }
    }
}
