package com.arnellconsulting.syssla.ui

import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.arnellconsulting.syssla.AppModel
import com.arnellconsulting.syssla.AppState
import com.arnellconsulting.syssla.CustomerLine
import com.arnellconsulting.syssla.MonthReport
import com.arnellconsulting.syssla.Screen
import com.arnellconsulting.syssla.hours
import com.arnellconsulting.syssla.label
import com.arnellconsulting.syssla.money
import com.arnellconsulting.syssla.monthReports
import com.arnellconsulting.syssla.shareText

const val HIDDEN_AMOUNT = "••••••"

@Composable
fun BillingScreen(model: AppModel, state: AppState, onShowAmounts: () -> Unit) {
    val zone = model.zone()
    val months = remember(state.customers, state.projects, state.entries, zone) { state.monthReports(zone) }
    // The latest month is open from the start. An empty text means that all are closed.
    var opened by rememberSaveable { mutableStateOf<String?>(null) }
    val open = opened ?: months.firstOrNull()?.month?.toString()
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 16.dp)) {
        item {
            TabHeader("Billing") { RoundButton(Icons.Settings, "Settings") { model.open(Screen.Settings) } }
            if (months.isEmpty()) {
                Label("The hours to invoice for each month show up here.", Modifier.padding(top = 20.dp), color = Colors.muted)
            } else {
                AmountLock(model.amountsVisible, onShow = onShowAmounts, onHide = model::hideAmounts)
            }
        }
        items(months, key = { it.month.toString() }) { report ->
            val isOpen = report.month.toString() == open
            Row(
                Modifier.fillMaxWidth().padding(top = 10.dp).clip(RoundedCornerShape(16.dp))
                    .clickable(role = Role.Button) { opened = if (isOpen) "" else report.month.toString() }
                    .semantics { stateDescription = if (isOpen) "Open" else "Closed" }
                    .heightIn(min = 64.dp).padding(horizontal = 4.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Label(report.month.label(model.today()), Modifier.weight(1f), 22, FontWeight.Bold)
                Label("${hours(report.billableMinutes, state.decimalHours)} billable", size = 17, weight = FontWeight.SemiBold)
            }
            if (isOpen) MonthCard(state, report, model.amountsVisible)
        }
    }
}

@Composable
private fun AmountLock(visible: Boolean, onShow: () -> Unit, onHide: () -> Unit) = Row(
    Modifier.fillMaxWidth().padding(top = 14.dp).clip(RoundedCornerShape(18.dp)).background(Colors.card)
        .heightIn(min = 52.dp).padding(start = 16.dp, end = 12.dp),
    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
) {
    Icon(Icons.Lock, null, Modifier.size(20.dp), tint = Colors.muted)
    Label(if (visible) "Amounts are showing" else "Amounts are hidden", Modifier.weight(1f), 15)
    TextAction(if (visible) "Hide" else "Show", onClick = if (visible) onHide else onShow)
}

@Composable
private fun MonthCard(state: AppState, report: MonthReport, amountsVisible: Boolean) = Card(radius = 22.dp) {
    report.customers.forEachIndexed { index, line ->
        if (index > 0) Line()
        CustomerPart(state, report, line, amountsVisible)
    }
    if (report.customers.any { it.amount != null }) {
        Line()
        CardRow {
            Label("To invoice, excl. VAT", Modifier.weight(1f), 15, FontWeight.SemiBold)
            Amount(report.amount, amountsVisible, 20)
        }
    }
}

@Composable
private fun CustomerPart(state: AppState, report: MonthReport, line: CustomerLine, amountsVisible: Boolean) {
    val context = LocalContext.current
    Column(Modifier.padding(horizontal = 16.dp, vertical = 14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Dot(state.color(line.customerId).dot)
            Label(line.name, Modifier.weight(1f), 17, FontWeight.SemiBold)
            Label(hours(line.minutes, state.decimalHours), size = 17, weight = FontWeight.SemiBold)
        }
        for (project in line.projects) {
            val name = project.name ?: if (line.projects.size > 1) "Other" else null
            val text = listOfNotNull(name, if (line.amount == null) "not billable" else null).joinToString(", ")
            if (text.isEmpty()) continue
            Row(Modifier.padding(start = 22.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Label(text.replaceFirstChar(Char::uppercase), Modifier.weight(1f), 15, color = Colors.muted)
                Label(hours(project.minutes, state.decimalHours), size = 15, color = Colors.muted)
            }
        }
        if (line.amount != null) {
            Row(Modifier.padding(start = 18.dp), verticalAlignment = Alignment.CenterVertically) {
                TextAction("Share hours") {
                    val send = Intent(Intent.ACTION_SEND).setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, shareText(line, report.month, state.decimalHours))
                    context.startActivity(Intent.createChooser(send, null))
                }
                Row(Modifier.weight(1f), horizontalArrangement = Arrangement.End) { Amount(line.amount, amountsVisible, 17) }
            }
        }
    }
}

@Composable
private fun Amount(amount: Double, visible: Boolean, size: Int) = Label(
    "${if (visible) money(amount) else HIDDEN_AMOUNT} kr",
    if (visible) Modifier else Modifier.semantics { contentDescription = "Amount hidden" },
    size, FontWeight.Bold,
)
