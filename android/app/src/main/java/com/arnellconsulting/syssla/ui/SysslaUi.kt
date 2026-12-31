package com.arnellconsulting.syssla.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.clickable
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.arnellconsulting.syssla.AppModel
import com.arnellconsulting.syssla.AppState
import com.arnellconsulting.syssla.Screen
import com.arnellconsulting.syssla.Tab
import com.arnellconsulting.syssla.stopwatch

@Composable
fun SysslaUi(model: AppModel, onShowAmounts: () -> Unit) = SysslaTheme {
    BackHandler(model.canGoBack) { model.back() }
    Box(
        Modifier.fillMaxSize().background(Colors.background).windowInsetsPadding(WindowInsets.safeDrawing).imePadding(),
        contentAlignment = Alignment.TopCenter,
    ) {
        // Not wider than this on a tablet, where the rows would be hard to follow.
        Column(Modifier.widthIn(max = 600.dp).fillMaxSize()) {
            val state = model.state
            if (state == null) {
                Unreadable()
                return@Column
            }
            if (model.saveFailed) SaveFailed()
            // Keeps the chosen day and how far a list is scrolled while another screen is on top.
            val tabs = rememberSaveableStateHolder()
            when (val screen = model.screen) {
                null -> tabs.SaveableStateProvider("tabs") { Tabs(model, state, onShowAmounts) }
                // A new screen of the same kind starts from the top.
                else -> key(screen) {
                    when (screen) {
                        is Screen.Settings -> SettingsScreen(model, state)
                        is Screen.Choose -> ChooseScreen(model, state, screen)
                        is Screen.EditEntry -> EntryScreen(model, state, screen)
                        is Screen.EditCustomer -> CustomerScreen(model, screen, onShowAmounts)
                    }
                }
            }
        }
    }
}

@Composable
private fun Tabs(model: AppModel, state: AppState, onShowAmounts: () -> Unit) = Column(Modifier.fillMaxSize()) {
    Box(Modifier.weight(1f)) {
        when (model.tab) {
            Tab.Timer -> TimerScreen(model, state)
            Tab.Calendar -> CalendarScreen(model, state)
            Tab.Billing -> BillingScreen(model, state, onShowAmounts)
        }
    }
    Column(
        Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 8.dp, bottom = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        if (model.tab == Tab.Timer) TimerPanel(model, state) else RunningBar(model, state)
        TabBar(model)
    }
}

@Composable
private fun RunningBar(model: AppModel, state: AppState) {
    val timer = state.timer ?: return
    val seconds by elapsedSeconds(model, timer)
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(26.dp)).background(Colors.orange)
            .clickable(role = Role.Button) { model.select(Tab.Timer) }.heightIn(min = 52.dp).padding(horizontal = 20.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Label(state.name(timer.work), Modifier.weight(1f), weight = FontWeight.SemiBold, color = Colors.onOrange, maxLines = 1)
        Label(stopwatch(seconds), size = 18, weight = FontWeight.Bold, color = Colors.onOrange)
    }
}

@Composable
private fun TabBar(model: AppModel) {
    val shape = RoundedCornerShape(34.dp)
    Row(
        Modifier.clip(shape).background(Colors.raised).border(1.dp, Colors.outline, shape).padding(4.dp).selectableGroup(),
        horizontalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        for (tab in Tab.entries) {
            val selected = tab == model.tab
            val color = if (selected) Colors.accent else Colors.text
            Column(
                Modifier.clip(RoundedCornerShape(28.dp)).background(if (selected) Colors.selected else Colors.raised)
                    .selectable(selected, role = Role.Tab) { model.select(tab) }
                    .widthIn(min = 92.dp).heightIn(min = 54.dp).padding(horizontal = 8.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(3.dp, Alignment.CenterVertically),
            ) {
                Icon(
                    when (tab) {
                        Tab.Timer -> Icons.Timer
                        Tab.Calendar -> Icons.Calendar
                        Tab.Billing -> Icons.Billing
                    },
                    null, Modifier.size(22.dp), tint = color,
                )
                Label(tab.name, size = 11, weight = FontWeight.SemiBold, color = color, maxLines = 1)
            }
        }
    }
}

@Composable
private fun SaveFailed() = Label(
    "Your latest change couldn't be saved. Check that the phone has free storage.",
    Modifier.fillMaxWidth().padding(16.dp), 15, FontWeight.SemiBold, Colors.danger,
)

@Composable
private fun Unreadable() = Column(Modifier.padding(24.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
    Label("Your hours can't be read", size = 22, weight = FontWeight.Bold)
    Label(
        "The file with your hours is still on this phone and hasn't been changed. " +
            "Don't uninstall the app, because that deletes the file. Check for an update of syss.la.",
        color = Colors.muted,
    )
}
