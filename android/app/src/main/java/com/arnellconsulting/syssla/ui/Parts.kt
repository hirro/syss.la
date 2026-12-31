package com.arnellconsulting.syssla.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.arnellconsulting.syssla.ActiveTimer
import com.arnellconsulting.syssla.AppModel
import kotlinx.coroutines.delay

/** Digits of equal width, so that a running clock doesn't jump. */
fun textStyle(size: Int, weight: FontWeight = FontWeight.Normal, color: Color = Colors.text) =
    TextStyle(fontSize = size.sp, lineHeight = (size * 1.25f).sp, fontWeight = weight, color = color, fontFeatureSettings = "tnum")

@Composable
fun Label(
    text: String, modifier: Modifier = Modifier, size: Int = 16, weight: FontWeight = FontWeight.Normal,
    color: Color = Colors.text, maxLines: Int = Int.MAX_VALUE,
) = Text(text, modifier, style = textStyle(size, weight, color), maxLines = maxLines, overflow = TextOverflow.Ellipsis)

/** Seconds on the running timer, updated every second. */
@Composable
fun elapsedSeconds(model: AppModel, timer: ActiveTimer): State<Long> {
    fun seconds() = (model.now().toEpochMilli() - timer.startMillis).coerceAtLeast(0) / 1000
    return produceState(seconds(), timer) {
        while (true) {
            value = seconds()
            delay(1000 - (model.now().toEpochMilli() - timer.startMillis).coerceAtLeast(0) % 1000)
        }
    }
}

@Composable
fun RoundButton(icon: ImageVector, label: String, onClick: () -> Unit) = Box(
    Modifier.size(48.dp).clip(CircleShape).background(Colors.raised).clickable(role = Role.Button, onClick = onClick),
    contentAlignment = Alignment.Center,
) { Icon(icon, label, Modifier.size(22.dp), tint = Colors.text) }

@Composable
fun TabHeader(title: String, buttons: @Composable RowScope.() -> Unit) = Row(
    Modifier.fillMaxWidth().padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically,
    horizontalArrangement = Arrangement.spacedBy(10.dp),
) {
    Label(title, Modifier.weight(1f).semantics { heading() }, 32, FontWeight.Bold)
    buttons()
}

/** Title in the middle, with an action on each side. */
@Composable
fun ScreenHeader(
    title: String, back: String, onBack: () -> Unit,
    action: String? = null, enabled: Boolean = true, onAction: () -> Unit = {},
) = Row(Modifier.fillMaxWidth().padding(top = 4.dp), verticalAlignment = Alignment.CenterVertically) {
    TextAction(back, Modifier.widthIn(min = 72.dp), color = Colors.text, weight = FontWeight.Normal, onClick = onBack)
    Text(
        title, Modifier.weight(1f).semantics { heading() }, style = textStyle(17, FontWeight.SemiBold),
        textAlign = TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis,
    )
    Box(Modifier.widthIn(min = 72.dp), contentAlignment = Alignment.CenterEnd) {
        if (action != null) {
            TextAction(action, color = if (enabled) Colors.accent else Colors.muted, enabled = enabled, onClick = onAction)
        }
    }
}

@Composable
fun TextAction(
    text: String, modifier: Modifier = Modifier, color: Color = Colors.accent,
    weight: FontWeight = FontWeight.SemiBold, enabled: Boolean = true, onClick: () -> Unit,
) = Box(
    modifier.heightIn(min = 48.dp).clip(RoundedCornerShape(12.dp))
        .clickable(enabled, role = Role.Button, onClick = onClick).padding(horizontal = 4.dp),
    contentAlignment = Alignment.CenterStart,
) { Label(text, weight = weight, color = color) }

@Composable
fun SectionTitle(text: String) = Label(
    text, Modifier.padding(start = 4.dp, top = 24.dp, bottom = 8.dp).semantics { heading() }, 15, FontWeight.SemiBold, Colors.muted,
)

@Composable
fun Card(modifier: Modifier = Modifier, radius: Dp = 18.dp, content: @Composable ColumnScope.() -> Unit) = Column(
    modifier.fillMaxWidth().clip(RoundedCornerShape(radius)).background(Colors.card), content = content,
)

@Composable
fun Line() = HorizontalDivider(color = Colors.background)

@Composable
fun CardRow(onClick: (() -> Unit)? = null, content: @Composable RowScope.() -> Unit) = Row(
    Modifier.fillMaxWidth().then(if (onClick == null) Modifier else Modifier.clickable(role = Role.Button, onClick = onClick))
        .heightIn(min = 56.dp).padding(horizontal = 16.dp),
    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
    content = content,
)

@Composable
fun Dot(color: Color) = Box(Modifier.size(10.dp).clip(CircleShape).background(color))

@Composable
fun BigButton(text: String, color: Color = Colors.text, icon: ImageVector? = null, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Colors.card)
        .clickable(role = Role.Button, onClick = onClick).heightIn(min = 56.dp),
    verticalAlignment = Alignment.CenterVertically,
    horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally),
) {
    if (icon != null) Icon(icon, null, Modifier.size(20.dp), tint = color)
    Label(text, weight = FontWeight.SemiBold, color = color)
}

// The replacement keeps the text in an object of its own, while the editors keep plain texts.
@Suppress("DEPRECATION")
@Composable
fun TextInput(
    value: String, onChange: (String) -> Unit, label: String, modifier: Modifier = Modifier,
    placeholder: String = "", align: TextAlign = TextAlign.Start, number: Boolean = false,
    capitalization: KeyboardCapitalization = KeyboardCapitalization.Sentences,
) = BasicTextField(
    value, onChange, modifier.semantics { contentDescription = label }, singleLine = true,
    textStyle = textStyle(16).copy(textAlign = align), cursorBrush = SolidColor(Colors.accent),
    keyboardOptions = KeyboardOptions(
        capitalization = capitalization, keyboardType = if (number) KeyboardType.Decimal else KeyboardType.Text,
    ),
    decorationBox = { field ->
        Box(
            Modifier.heightIn(min = 48.dp),
            contentAlignment = if (align == TextAlign.End) Alignment.CenterEnd else Alignment.CenterStart,
        ) {
            if (value.isEmpty()) Label(placeholder, color = Colors.muted)
            field()
        }
    },
)

/** A label with a text field to the right of it. */
@Composable
fun InputRow(
    label: String, value: String, onChange: (String) -> Unit, placeholder: String = "",
    number: Boolean = false, unit: String? = null,
) = CardRow {
    Label(label)
    TextInput(
        value, onChange, label, Modifier.weight(1f), placeholder, TextAlign.End, number,
        KeyboardCapitalization.Words,
    )
    if (unit != null) Label(unit, color = Colors.muted)
}
