package com.arnellconsulting.syssla.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.arnellconsulting.syssla.AppModel
import com.arnellconsulting.syssla.AppState
import com.arnellconsulting.syssla.Screen
import com.arnellconsulting.syssla.Tab
import com.arnellconsulting.syssla.Work
import com.arnellconsulting.syssla.hours
import com.arnellconsulting.syssla.long
import com.arnellconsulting.syssla.minutesBetween
import com.arnellconsulting.syssla.short
import com.arnellconsulting.syssla.shortHours
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.TemporalAdjusters

private val hourHeight = 45.dp
private val hourWidth = 48.dp

/** Something drawn on the day, in minutes from midnight. */
private data class Block(val work: Work, val from: Int, val to: Int, val minutes: Int, val running: Boolean, val onClick: () -> Unit)

@Composable
fun CalendarScreen(model: AppModel, state: AppState) {
    val zone = model.zone()
    val today = model.today()
    var epochDay by rememberSaveable { mutableLongStateOf(today.toEpochDay()) }
    val day = LocalDate.ofEpochDay(epochDay)
    val monday = day.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
    val runningMinutes = state.timer?.let { (elapsedSeconds(model, it).value / 60).toInt() } ?: 0
    val runningDay = state.timer?.start?.atZone(zone)?.toLocalDate()

    fun minutes(date: LocalDate) =
        state.entries.filter { it.day(zone) == date }.sumOf { it.minutes } + if (date == runningDay) runningMinutes else 0

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, bottom = 16.dp)) {
        TabHeader("Calendar") {
            if (state.customers.isNotEmpty()) RoundButton(Icons.Add, "Add time by hand") { model.addEntry(day) }
            RoundButton(Icons.Settings, "Settings") { model.open(Screen.Settings) }
        }
        Row(Modifier.fillMaxWidth().padding(top = 14.dp), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            for (date in (0L..6L).map(monday::plusDays)) {
                val minutes = minutes(date)
                DayButton(date, date == day, minutes, state.decimalHours, Modifier.weight(1f)) { epochDay = date.toEpochDay() }
            }
        }
        Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            RoundButton(Icons.Previous, "Previous week") { epochDay -= 7 }
            Label(
                if (day == today) "Today, ${day.long().substringAfter(' ')}" else day.long(),
                Modifier.weight(1f).padding(horizontal = 12.dp), 17, FontWeight.SemiBold,
            )
            Label(hours(minutes(day), state.decimalHours), Modifier.padding(end = 12.dp), 17, FontWeight.SemiBold)
            RoundButton(Icons.Next, "Next week") { epochDay += 7 }
        }

        val blocks = state.entries.filter { it.day(zone) == day }.map { entry ->
            Block(
                entry.work, entry.start.minuteOf(day, zone), entry.end.minuteOf(day, zone), entry.minutes, false,
            ) { model.edit(entry) }
        } + listOfNotNull(
            state.timer?.takeIf { day == runningDay }?.let {
                val from = it.start.minuteOf(day, zone)
                Block(it.work, from, from + runningMinutes, runningMinutes, true) { model.select(Tab.Timer) }
            },
        )
        Day(state, blocks.sortedBy { it.from })
    }
}

/** Minutes from midnight at the start of the day. More than 24 hours when it's on a later day. */
private fun Instant.minuteOf(day: LocalDate, zone: ZoneId): Int {
    val time = atZone(zone)
    return ((time.toLocalDate().toEpochDay() - day.toEpochDay()) * 1440).toInt() + time.hour * 60 + time.minute
}

@Composable
private fun DayButton(
    date: LocalDate, selected: Boolean, minutes: Int, decimal: Boolean, modifier: Modifier, onClick: () -> Unit,
) {
    val color = when {
        selected -> Colors.background
        minutes > 0 -> Colors.text
        else -> Colors.muted
    }
    Column(
        modifier.clip(RoundedCornerShape(16.dp)).background(if (selected) Colors.text else Colors.card)
            .selectable(selected, role = Role.Tab, onClick = onClick).heightIn(min = 76.dp)
            .semantics { contentDescription = "${date.long()}, ${hours(minutes, decimal)}" },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(3.dp, Alignment.CenterVertically),
    ) {
        Label(date.short().take(1), Modifier.clearAndSetSemantics {}, 12, FontWeight.Medium, color)
        Label(date.dayOfMonth.toString(), Modifier.clearAndSetSemantics {}, 19, FontWeight.SemiBold, color)
        Label(shortHours(minutes, decimal), Modifier.clearAndSetSemantics {}, 12, FontWeight.Medium, color, maxLines = 1)
    }
}

@Composable
private fun Day(state: AppState, blocks: List<Block>) {
    // Normal working hours, and more when there is time outside them.
    val first = minOf(7, (blocks.minOfOrNull { it.from } ?: 1440) / 60)
    val last = maxOf(17, ((blocks.maxOfOrNull { it.to } ?: 0) + 59) / 60).coerceAtMost(24)
    fun position(minute: Int): Dp = hourHeight * ((minute.coerceAtMost(1440) - first * 60) / 60f)

    Box(Modifier.fillMaxWidth().padding(top = 8.dp).height(hourHeight * (last - first) + 16.dp)) {
        for (hour in first..last) {
            Row(
                Modifier.fillMaxWidth().offset(y = hourHeight * (hour - first) - 8.dp).height(16.dp).clearAndSetSemantics {},
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Label("%02d:00".format(hour), Modifier.width(hourWidth), 12, color = Colors.muted, maxLines = 1)
                Box(Modifier.weight(1f).height(1.dp).background(Colors.line))
            }
        }
        for (block in blocks) {
            val height = (position(block.to) - position(block.from) - 2.dp).coerceAtLeast(4.dp)
            val color = if (block.running) Colors.onOrange else Colors.text
            Row(
                Modifier.fillMaxWidth().padding(start = hourWidth).offset(y = position(block.from) + 1.dp).height(height)
                    .clip(RoundedCornerShape(minOf(12.dp, height / 3)))
                    .background(if (block.running) Colors.orange else state.color(block.work.customerId).block)
                    .clickable(role = Role.Button, onClick = block.onClick)
                    .semantics { contentDescription = "${state.name(block.work)}, ${hours(block.minutes, state.decimalHours)}" }
                    .padding(horizontal = 12.dp, vertical = if (height > 34.dp) 7.dp else 0.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = if (height > 34.dp) Alignment.Top else Alignment.CenterVertically,
            ) {
                if (height >= 18.dp) {
                    Label(state.name(block.work), Modifier.weight(1f), 14, FontWeight.SemiBold, color, 1)
                    Label(hours(block.minutes, state.decimalHours), size = 14, weight = FontWeight.SemiBold, color = color, maxLines = 1)
                }
            }
        }
    }
}
