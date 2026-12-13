package cz.krechler.spotr.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/** Spotr blue (like the iOS accent) on neutral light and dark backgrounds, no Material purple. */
private val Blue = Color(0xFF2F7DE1)

private val Light = lightColorScheme(
    primary = Blue,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFD9E7FB),
    onPrimaryContainer = Color(0xFF0B2E5C),
    secondary = Color(0xFF4A6382),
    secondaryContainer = Color(0xFFE3ECF7),
    onSecondaryContainer = Color(0xFF0B2E5C),
    tertiary = Color(0xFF2EA44F),
    background = Color(0xFFF7F8FA),
    surface = Color(0xFFF7F8FA),
    surfaceVariant = Color(0xFFE6E9EE),
    surfaceContainerLowest = Color.White,
    surfaceContainerLow = Color(0xFFF3F5F8),
    surfaceContainer = Color(0xFFEEF1F5),
    surfaceContainerHigh = Color(0xFFE8ECF1),
    surfaceContainerHighest = Color(0xFFE2E6EC),
)

private val Dark = darkColorScheme(
    primary = Color(0xFF6FA8F0),
    onPrimary = Color(0xFF00305F),
    primaryContainer = Color(0xFF1C4A86),
    onPrimaryContainer = Color(0xFFD9E7FB),
    secondaryContainer = Color(0xFF2B3A4E),
    onSecondaryContainer = Color(0xFFD9E7FB),
    tertiary = Color(0xFF5BD07A),
    background = Color(0xFF111316),
    surface = Color(0xFF111316),
    surfaceVariant = Color(0xFF2A2E34),
    surfaceContainerLowest = Color(0xFF0C0E10),
    surfaceContainerLow = Color(0xFF181B1F),
    surfaceContainer = Color(0xFF1C1F24),
    surfaceContainerHigh = Color(0xFF23272C),
    surfaceContainerHighest = Color(0xFF2B2F35),
)

@Composable
fun SpotrTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) Dark else Light, content = content)
}
