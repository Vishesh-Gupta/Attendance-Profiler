package com.example.android.htn.ui.components

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.CornerBasedShape
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/**
 * The colours of the app's soft, moulded surfaces: pieces look pushed out of the backdrop (a
 * highlight up and to the left, a shadow down and to the right) or pressed into it.
 */
@Immutable
data class NeuColors(val surface: Color, val highlight: Color, val shadow: Color)

@Composable
fun neuColors(): NeuColors {
    val scheme = MaterialTheme.colorScheme
    return if (scheme.background.luminance() < 0.5f) {
        NeuColors(
            surface = scheme.surfaceContainer.copy(alpha = 0.86f),
            highlight = Color.White.copy(alpha = 0.09f),
            shadow = Color.Black.copy(alpha = 0.55f),
        )
    } else {
        NeuColors(
            surface = scheme.surface.copy(alpha = 0.80f),
            highlight = Color.White.copy(alpha = 0.95f),
            // Shadows take the theme's tint rather than plain grey, so they sit in the palette.
            shadow = lerp(scheme.primary, Color.Black, 0.35f).copy(alpha = 0.26f),
        )
    }
}

private const val STEPS = 9

private fun DrawScope.cornerOf(shape: Shape): Float =
    ((shape as? CornerBasedShape)?.topStart?.toPx(size, this) ?: 0f).coerceAtMost(size.minDimension / 2f)

private fun outline(size: Size, corner: Float) =
    Path().apply { addRoundRect(RoundRect(0f, 0f, size.width, size.height, CornerRadius(corner))) }

/** A blurred copy of the shape, built from stacked, fading layers so it looks the same on every device. */
private fun DrawScope.softShadow(color: Color, shift: Offset, corner: Float, blur: Float) {
    for (step in 0 until STEPS) {
        val grow = blur * step / STEPS
        drawRoundRect(
            color = color.copy(alpha = color.alpha * (1f - step.toFloat() / STEPS) / (STEPS * 0.5f)),
            topLeft = Offset(shift.x - grow, shift.y - grow),
            size = Size(size.width + 2 * grow, size.height + 2 * grow),
            cornerRadius = CornerRadius(corner + grow),
        )
    }
}

/** Makes a surface look raised out of the backdrop. [shape] must match the surface's own shape. */
@Composable
fun Modifier.neuRaised(shape: Shape, elevation: Dp = 7.dp): Modifier {
    val colors = neuColors()
    return drawBehind {
        val corner = cornerOf(shape)
        val distance = elevation.toPx()
        // Only outside the surface: it is slightly see-through, and shadows must not show inside it.
        clipPath(outline(size, corner), clipOp = ClipOp.Difference) {
            softShadow(colors.shadow, Offset(distance, distance), corner, distance * 1.6f)
            softShadow(colors.highlight, Offset(-distance, -distance), corner, distance * 1.6f)
        }
    }
}

/** Makes a surface look pressed into the backdrop: shaded along the top and left, lit along the bottom and right. */
@Composable
fun Modifier.neuInset(shape: Shape, depth: Dp = 5.dp): Modifier {
    val colors = neuColors()
    return drawWithContent {
        drawContent()
        val corner = cornerOf(shape)
        val reach = depth.toPx()
        clipPath(outline(size, corner)) {
            for (step in 0 until STEPS) {
                val shift = reach * (step + 1) / STEPS
                val fade = (1f - step.toFloat() / STEPS) / (STEPS * 0.45f)
                val band = Stroke(width = reach)
                drawRoundRect(
                    colors.shadow.copy(alpha = colors.shadow.alpha * fade),
                    topLeft = Offset(shift - reach / 2, shift - reach / 2),
                    size = Size(size.width + reach, size.height + reach),
                    cornerRadius = CornerRadius(corner + reach / 2),
                    style = band,
                )
                drawRoundRect(
                    colors.highlight.copy(alpha = colors.highlight.alpha * fade),
                    topLeft = Offset(-shift - reach / 2, -shift - reach / 2),
                    size = Size(size.width + reach, size.height + reach),
                    cornerRadius = CornerRadius(corner + reach / 2),
                    style = band,
                )
            }
        }
    }
}

/** A hollow pressed into a surface, for an icon or a small readout. */
@Composable
fun NeuWell(
    modifier: Modifier = Modifier,
    shape: Shape = CircleShape,
    content: @Composable BoxScope.() -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    val dark = scheme.background.luminance() < 0.5f
    Surface(
        modifier = modifier.neuInset(shape),
        shape = shape,
        color = if (dark) Color.Black.copy(alpha = 0.22f) else scheme.primary.copy(alpha = 0.06f),
        contentColor = scheme.primary,
    ) {
        Box(contentAlignment = Alignment.Center, content = content)
    }
}

/** A round raised button holding one icon. */
@Composable
fun NeuIconButton(icon: ImageVector, contentDescription: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    Surface(
        onClick = onClick,
        modifier = modifier.size(44.dp).neuRaised(CircleShape, elevation = 5.dp),
        shape = CircleShape,
        color = neuColors().surface,
        contentColor = MaterialTheme.colorScheme.onSurface,
    ) {
        Box(contentAlignment = Alignment.Center) {
            CompositionLocalProvider(LocalContentColor provides MaterialTheme.colorScheme.onSurfaceVariant) {
                Icon(icon, contentDescription = contentDescription, modifier = Modifier.size(22.dp))
            }
        }
    }
}
