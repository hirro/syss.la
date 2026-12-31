package com.arnellconsulting.syssla.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.arnellconsulting.syssla.AppModel
import com.arnellconsulting.syssla.AppState
import com.arnellconsulting.syssla.Screen
import com.arnellconsulting.syssla.TimeEntry
import com.arnellconsulting.syssla.clock
import com.arnellconsulting.syssla.hours
import com.arnellconsulting.syssla.long
import com.arnellconsulting.syssla.stopwatch

@Composable
fun TimerScreen(model: AppModel, state: AppState) {
    val zone = model.zone()
    val today = model.today()
    val days = remember(state.entries, zone) {
        state.entries.sortedByDescending { it.startMillis }.groupBy { it.day(zone) }
    }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 16.dp)) {
        item {
            TabHeader("Timer") {
                if (state.customers.isNotEmpty()) {
                    RoundButton(Icons.Add, "Add time by hand") { model.addEntry(today) }
                }
                RoundButton(Icons.Settings, "Settings") { model.open(Screen.Settings) }
            }
            TodayTotal(model, state, days[today].orEmpty().sumOf { it.minutes })
        }
        days[today]?.let { item(key = today.toString()) { DayCard(model, state, it) } }
        items((days - today).toList(), key = { it.first.toString() }) { (day, entries) ->
            Row(Modifier.fillMaxWidth().padding(top = 20.dp, bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Label(day.long(), Modifier.weight(1f), 17, FontWeight.SemiBold)
                Label(hours(entries.sumOf { it.minutes }, state.decimalHours), size = 17, weight = FontWeight.SemiBold)
            }
            DayCard(model, state, entries)
        }
        if (days.isEmpty()) {
            item {
                Label(
                    if (state.customers.isEmpty()) "Add a customer to start tracking time. Your hours are stored only on this phone."
                    else "Your hours show up here when you stop the timer.",
                    Modifier.padding(top = 8.dp), color = Colors.muted,
                )
            }
        }
    }
}

@Composable
private fun TodayTotal(model: AppModel, state: AppState, savedMinutes: Int) {
    val timer = state.timer
    // The running time counts from its start, also when that was yesterday.
    val running = if (timer == null) 0 else elapsedSeconds(model, timer).value
    Row(Modifier.fillMaxWidth().padding(top = 20.dp, bottom = 14.dp)) {
        Label("Today", Modifier.weight(1f).alignByBaseline(), 17, FontWeight.SemiBold)
        Label(
            hours(savedMinutes + (running / 60).toInt(), state.decimalHours), Modifier.alignByBaseline(),
            34, FontWeight.Bold,
        )
    }
}

@Composable
private fun DayCard(model: AppModel, state: AppState, entries: List<TimeEntry>) = Card {
    entries.forEachIndexed { index, entry ->
        if (index > 0) Line()
        val name = state.name(entry.work)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Row(
                Modifier.weight(1f).clickable(onClickLabel = "Edit", role = Role.Button) { model.edit(entry) }
                    .heightIn(min = 68.dp).padding(start = 14.dp, top = 12.dp, bottom = 12.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Dot(state.color(entry.work.customerId).dot)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Label(name, weight = FontWeight.SemiBold, maxLines = 1)
                    val zone = model.zone()
                    val times = "${entry.start.clock(zone)}–${entry.end.clock(zone)}"
                    Label(listOfNotNull(times, entry.note).joinToString("  "), size = 14, color = Colors.muted, maxLines = 1)
                }
                Label(hours(entry.minutes, state.decimalHours), weight = FontWeight.SemiBold)
            }
            Box(
                Modifier.size(48.dp).clip(CircleShape).clickable(role = Role.Button) { model.start(entry.work) },
                contentAlignment = Alignment.Center,
            ) { Icon(Icons.Play, "Start $name again", Modifier.size(16.dp), tint = Colors.muted) }
        }
    }
}

/** The running timer, or the ways to start one. */
@Composable
fun TimerPanel(model: AppModel, state: AppState) {
    val timer = state.timer
    if (timer != null) {
        val seconds by elapsedSeconds(model, timer)
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Colors.orange)
                .padding(start = 20.dp, top = 16.dp, end = 16.dp, bottom = 16.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Column(Modifier.weight(1f)) {
                Label(state.name(timer.work), weight = FontWeight.SemiBold, color = Colors.onOrange, maxLines = 1)
                Label(stopwatch(seconds), size = 44, weight = FontWeight.Bold, color = Colors.onOrange, maxLines = 1)
                Label("Started ${timer.start.clock(model.zone())}", size = 14, weight = FontWeight.Medium, color = Colors.onOrange)
            }
            Box(
                Modifier.size(76.dp).clip(CircleShape).background(Colors.onOrange).clickable(role = Role.Button) { model.stop() },
                contentAlignment = Alignment.Center,
            ) { Icon(Icons.Stop, "Stop timer", Modifier.size(26.dp), tint = Colors.text) }
        }
        return
    }

    val recent = remember(state) { state.recentWork().take(2) }
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(Colors.raised).padding(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        val last = recent.getOrNull(0)
        when {
            state.customers.isEmpty() -> StartButton("Get started", "Add a customer", Icons.Add) { model.editCustomer(null) }
            last == null -> StartButton("Start", "Choose project") { model.chooseAndStart() }
            else -> {
                StartButton("Start again", state.name(last)) { model.start(last) }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    recent.getOrNull(1)?.let { work -> SmallStart(state.name(work), Modifier.weight(1f)) { model.start(work) } }
                    SmallStart("Other", if (recent.size > 1) Modifier else Modifier.weight(1f)) { model.chooseAndStart() }
                }
            }
        }
    }
}

@Composable
private fun StartButton(
    title: String, name: String, icon: ImageVector = Icons.Play, onClick: () -> Unit,
) = Row(
    Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Colors.orange)
        .clickable(role = Role.Button, onClick = onClick).heightIn(min = 68.dp).padding(horizontal = 20.dp, vertical = 8.dp),
    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
) {
    Icon(icon, null, Modifier.size(24.dp), tint = Colors.onOrange)
    Column {
        Label(title, size = 14, weight = FontWeight.Medium, color = Colors.onOrange)
        Label(name, size = 18, weight = FontWeight.Bold, color = Colors.onOrange, maxLines = 1)
    }
}

@Composable
private fun SmallStart(name: String, modifier: Modifier, onClick: () -> Unit) = Box(
    modifier.clip(RoundedCornerShape(18.dp)).background(Colors.control)
        .clickable(role = Role.Button, onClick = onClick).heightIn(min = 50.dp).padding(horizontal = 22.dp),
    contentAlignment = Alignment.Center,
) { Label(name, size = 15, weight = FontWeight.SemiBold, maxLines = 1) }
