package com.arnellconsulting.syssla.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import com.arnellconsulting.syssla.AppState

object Colors {
    val background = Color(0xFF0E1013)
    val card = Color(0xFF181B20)
    val raised = Color(0xFF22262C)
    val control = Color(0xFF30353D)
    val selected = Color(0xFF3A3F48)
    val outline = Color(0xFF363C45)
    val line = Color(0xFF262B32)
    val text = Color(0xFFF3F4F6)
    val muted = Color(0xFFA3A9B3)
    val orange = Color(0xFFE86F1D)
    val onOrange = Color(0xFF1C0D03)
    val accent = Color(0xFFFF9A52)
    val danger = Color(0xFFFF8A80)
}

/** A bright colour for dots, and a dark one behind white text. */
data class CustomerColor(val dot: Color, val block: Color)

private val notBillable = CustomerColor(Color(0xFF8A919C), Color(0xFF343942))
private val customerColors = listOf(
    CustomerColor(Color(0xFF00A38D), Color(0xFF0B3F39)),
    CustomerColor(Color(0xFF6F8FF5), Color(0xFF27366B)),
    CustomerColor(Color(0xFFC77DDB), Color(0xFF4C2A57)),
    CustomerColor(Color(0xFFD9B23C), Color(0xFF4A3B0E)),
    CustomerColor(Color(0xFFE5719A), Color(0xFF5A2338)),
    CustomerColor(Color(0xFF6DB65B), Color(0xFF264520)),
)

fun AppState.color(customerId: String): CustomerColor {
    val index = customers.indexOfFirst { it.id == customerId }
    return if (index < 0 || customers[index].rate == null) notBillable else customerColors[index % customerColors.size]
}

@Composable
fun SysslaTheme(content: @Composable () -> Unit) = MaterialTheme(
    colorScheme = darkColorScheme(
        primary = Colors.accent, onPrimary = Colors.onOrange,
        primaryContainer = Colors.selected, onPrimaryContainer = Colors.text,
        secondaryContainer = Colors.selected, onSecondaryContainer = Colors.text,
        tertiaryContainer = Colors.selected, onTertiaryContainer = Colors.text,
        background = Colors.background, onBackground = Colors.text,
        surface = Colors.card, onSurface = Colors.text, onSurfaceVariant = Colors.muted,
        surfaceContainer = Colors.raised, surfaceContainerHigh = Colors.raised, surfaceContainerHighest = Colors.control,
        outline = Colors.outline, error = Colors.danger,
    ),
    content = content,
)
