package com.arnellconsulting.syssla.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.arnellconsulting.syssla.AppModel
import com.arnellconsulting.syssla.AppState
import com.arnellconsulting.syssla.Screen
import com.arnellconsulting.syssla.clock
import com.arnellconsulting.syssla.hours
import com.arnellconsulting.syssla.short
import java.time.LocalDate
import java.time.LocalTime

private enum class Dialog { Date, Start, End, Delete }

@Composable
fun EntryScreen(model: AppModel, state: AppState, editor: Screen.EditEntry) {
    val times = editor.times
    var dialog by rememberSaveable { mutableStateOf<Dialog?>(null) }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, bottom = 24.dp)) {
        ScreenHeader(
            if (editor.entry == null) "Add time" else "Edit entry", "Cancel", model::close,
            "Save", editor.work != null,
        ) { model.save(editor) }
        Card(Modifier.padding(top = 16.dp)) {
            CardRow({ model.chooseWork(editor) }) {
                val work = editor.work
                if (work != null) Dot(state.color(work.customerId).dot)
                Label(work?.let(state::name) ?: "Choose project", Modifier.weight(1f), weight = FontWeight.SemiBold)
                Icon(Icons.Next, null, Modifier.size(18.dp), tint = Colors.muted)
            }
            Line()
            CardRow({ dialog = Dialog.Date }) {
                Label("Date", Modifier.weight(1f))
                Label(times.start.toLocalDate().short(), color = Colors.muted)
            }
        }
        Row(Modifier.padding(top = 12.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            TimeCard("Start", null, times.start.toInstant().clock(model.zone()), Modifier.weight(1f), { dialog = Dialog.Start }) {
                editor.times = times.moveStart(it)
            }
            val nextDay = if (times.endsLaterDay) times.end.toLocalDate().short() else null
            TimeCard("End", nextDay, times.end.toInstant().clock(model.zone()), Modifier.weight(1f), { dialog = Dialog.End }) {
                editor.times = times.moveEnd(it)
            }
        }
        SectionTitle("What did you do?")
        TextInput(
            editor.note, { editor.note = it }, "What did you do?",
            Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Colors.card).padding(horizontal = 16.dp, vertical = 4.dp),
        )
        Row(Modifier.fillMaxWidth().padding(start = 4.dp, end = 4.dp, top = 30.dp, bottom = 26.dp)) {
            Label("Total", Modifier.weight(1f).alignByBaseline(), 17, FontWeight.SemiBold)
            Label(hours(times.minutes, state.decimalHours), Modifier.alignByBaseline(), 40, FontWeight.Bold)
        }
        if (editor.entry != null) BigButton("Delete entry", Colors.danger) { dialog = Dialog.Delete }
    }

    when (dialog) {
        Dialog.Date -> ChooseDate(times.start.toLocalDate(), { dialog = null }) { editor.times = times.withDate(it) }
        Dialog.Start -> ChooseTime("Start", times.start.toLocalTime(), { dialog = null }) { editor.times = times.withStart(it) }
        Dialog.End -> ChooseTime("End", times.end.toLocalTime(), { dialog = null }) { editor.times = times.withEnd(it) }
        Dialog.Delete -> AlertDialog(
            onDismissRequest = { dialog = null },
            title = { Label("Delete this entry?", size = 20, weight = FontWeight.SemiBold) },
            text = { Label("${hours(times.minutes, state.decimalHours)} will be removed. You can't undo this.", color = Colors.muted) },
            confirmButton = { TextButton({ editor.entry?.let(model::delete) }) { Label("Delete", color = Colors.danger) } },
            dismissButton = { TextButton({ dialog = null }) { Label("Cancel") } },
        )
        null -> Unit
    }
}

@Composable
private fun TimeCard(
    title: String, day: String?, time: String, modifier: Modifier, onChoose: () -> Unit, onMove: (minutes: Long) -> Unit,
) = Column(
    modifier.clip(RoundedCornerShape(18.dp)).background(Colors.card).padding(16.dp),
    verticalArrangement = Arrangement.spacedBy(8.dp),
) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).clickable(onClickLabel = "Change", role = Role.Button, onClick = onChoose)) {
        Label(listOfNotNull(title, day).joinToString(", "), size = 15, color = Colors.muted)
        Label(time, Modifier.padding(top = 8.dp), 34, FontWeight.Bold, maxLines = 1)
    }
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        for (minutes in listOf(-5L, 5L)) {
            Box(
                Modifier.weight(1f).clip(RoundedCornerShape(14.dp)).background(Colors.control)
                    .clickable(role = Role.Button) { onMove(minutes) }.heightIn(min = 48.dp)
                    .semantics { contentDescription = "$title 5 minutes ${if (minutes < 0) "earlier" else "later"}" },
                contentAlignment = Alignment.Center,
            ) { Label(if (minutes < 0) "−5" else "+5", size = 15, weight = FontWeight.SemiBold) }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChooseDate(date: LocalDate, onClose: () -> Unit, onChoose: (LocalDate) -> Unit) {
    // The picker counts in UTC.
    val dayMillis = 24 * 60 * 60 * 1000L
    val picker = rememberDatePickerState(initialSelectedDateMillis = date.toEpochDay() * dayMillis)
    DatePickerDialog(
        onDismissRequest = onClose,
        confirmButton = {
            TextButton({
                picker.selectedDateMillis?.let { onChoose(LocalDate.ofEpochDay(Math.floorDiv(it, dayMillis))) }
                onClose()
            }) { Label("OK", color = Colors.accent, weight = FontWeight.SemiBold) }
        },
        dismissButton = { TextButton(onClose) { Label("Cancel") } },
    ) { DatePicker(picker) }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChooseTime(title: String, time: LocalTime, onClose: () -> Unit, onChoose: (LocalTime) -> Unit) {
    val picker = rememberTimePickerState(time.hour, time.minute, is24Hour = true)
    AlertDialog(
        onDismissRequest = onClose,
        title = { Label(title, size = 20, weight = FontWeight.SemiBold) },
        text = { TimePicker(picker) },
        confirmButton = {
            TextButton({
                onChoose(LocalTime.of(picker.hour, picker.minute))
                onClose()
            }) { Label("OK", color = Colors.accent, weight = FontWeight.SemiBold) }
        },
        dismissButton = { TextButton(onClose) { Label("Cancel") } },
    )
}
