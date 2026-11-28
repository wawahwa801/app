package app.speedbump.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val warmLight = lightColorScheme(
    primary = Color(0xFF9C3913),
    onPrimary = Color.White,
    primaryContainer = Color(0xFFFADBCB),
    onPrimaryContainer = Color(0xFF4D1F0B),
    secondary = Color(0xFF246B64),
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFD6EAE5),
    onSecondaryContainer = Color(0xFF113C37),
    background = Color(0xFFEAE6E3),
    onBackground = Color(0xFF282521),
    surface = Color(0xFFF7F2EE),
    onSurface = Color(0xFF282521),
    surfaceVariant = Color(0xFFE6DEDA),
    onSurfaceVariant = Color(0xFF5E5753),
    outline = Color(0xFF80736C),
)

private val warmDark = darkColorScheme(
    primary = Color(0xFFFFAD81),
    onPrimary = Color(0xFF4D1F0B),
    primaryContainer = Color(0xFF66361F),
    onPrimaryContainer = Color(0xFFFFE3D2),
    secondary = Color(0xFF91D3C8),
    onSecondary = Color(0xFF123A35),
    secondaryContainer = Color(0xFF28524D),
    onSecondaryContainer = Color(0xFFC8EBE4),
    background = Color(0xFF232121),
    onBackground = Color(0xFFF7F1EA),
    surface = Color(0xFF332E2C),
    onSurface = Color(0xFFF7F1EA),
    surfaceVariant = Color(0xFF49403D),
    onSurfaceVariant = Color(0xFFCDC1B9),
    outline = Color(0xFFA5958C),
)

@Composable
fun AppTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) warmDark else warmLight, content = content)
}

@Composable
fun SpeedbumpBackdrop(content: @Composable () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Box(Modifier.fillMaxSize().background(Brush.linearGradient(
        0f to colors.primary.copy(alpha = 0.16f),
        0.48f to colors.background.copy(alpha = 0f),
        1f to colors.secondary.copy(alpha = 0.17f),
    ))) {
        content()
    }
}

@Composable
fun SpeedbumpHeading(title: String) {
    val assets = LocalContext.current.assets
    val font = remember(assets) { FontFamily(Font(path = "Sacramento-Regular.ttf", assetManager = assets)) }
    Text(
        title,
        modifier = Modifier.semantics { heading() },
        fontFamily = font,
        fontSize = 52.sp,
        lineHeight = 58.sp,
        color = MaterialTheme.colorScheme.primary,
    )
}

@Composable
fun GlassCard(content: @Composable ColumnScope.() -> Unit) {
    val colors = MaterialTheme.colorScheme
    val shape = RoundedCornerShape(24.dp)
    Column(
        Modifier.fillMaxWidth()
            .background(Brush.linearGradient(listOf(colors.surface, colors.surface.copy(alpha = 0.62f))), shape)
            .border(1.dp, colors.onSurface.copy(alpha = 0.14f), shape)
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
        content = content,
    )
}
