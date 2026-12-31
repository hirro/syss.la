package com.arnellconsulting.syssla.ui

import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts.CreateDocument
import androidx.compose.foundation.background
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
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.arnellconsulting.syssla.AppModel
import com.arnellconsulting.syssla.AppState
import com.arnellconsulting.syssla.Customer
import com.arnellconsulting.syssla.Project
import com.arnellconsulting.syssla.Screen
import com.arnellconsulting.syssla.Work
import com.arnellconsulting.syssla.csv
import com.arnellconsulting.syssla.hours

private const val PRIVACY_POLICY = "https://github.com/hirro/syss.la/blob/main/android/PRIVACY.md"

@Composable
fun SettingsScreen(model: AppModel, state: AppState) {
    val context = LocalContext.current
    val uriHandler = LocalUriHandler.current
    val export = rememberLauncherForActivityResult(CreateDocument("text/csv")) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        val exported = runCatching {
            checkNotNull(context.contentResolver.openOutputStream(uri, "wt"))
                .use { it.write(state.csv(model.zone()).encodeToByteArray()) }
        }.isSuccess
        val message = if (exported) "Hours exported" else "The hours couldn't be exported"
        Toast.makeText(context, message, Toast.LENGTH_LONG).show()
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, bottom = 24.dp)) {
        ScreenHeader("Settings", "Close", model::close)
        val (archived, active) = state.customers.sortedBy { it.name.lowercase() }.partition { it.archived }
        SectionTitle("Customers")
        Card {
            for (customer in active) {
                CustomerRow(state, customer) { model.editCustomer(customer) }
                Line()
            }
            CardRow({ model.editCustomer(null) }) { Label("Add customer", weight = FontWeight.SemiBold, color = Colors.accent) }
        }
        if (archived.isNotEmpty()) {
            SectionTitle("Archived customers")
            Card {
                archived.forEachIndexed { index, customer ->
                    if (index > 0) Line()
                    CustomerRow(state, customer) { model.editCustomer(customer) }
                }
            }
        }
        SectionTitle("Show hours as")
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Colors.card).padding(4.dp).selectableGroup(),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            for (decimal in listOf(true, false)) {
                val selected = decimal == state.decimalHours
                Box(
                    Modifier.weight(1f).clip(RoundedCornerShape(14.dp)).background(if (selected) Colors.selected else Colors.card)
                        .selectable(selected, role = Role.RadioButton) { model.setDecimalHours(decimal) }.heightIn(min = 48.dp),
                    contentAlignment = Alignment.Center,
                ) { Label(hours(450, decimal), size = 15, weight = FontWeight.SemiBold, color = if (selected) Colors.text else Colors.muted) }
            }
        }
        SectionTitle("Your data")
        Card {
            CardRow({ export.launch("syssla-hours-${model.today()}.csv") }) {
                Label("Export all hours", weight = FontWeight.SemiBold, color = Colors.accent)
            }
            Line()
            CardRow({
                // A phone without a browser throws here.
                runCatching { uriHandler.openUri(PRIVACY_POLICY) }
            }) { Label("Privacy policy", weight = FontWeight.SemiBold, color = Colors.accent) }
        }
        Label(
            "Your hours are stored only on this phone. If you lose it or uninstall the app, they are gone, so export them now and then.",
            Modifier.padding(horizontal = 4.dp, vertical = 10.dp), 14, color = Colors.muted,
        )
    }
}

@Composable
private fun CustomerRow(state: AppState, customer: Customer, onClick: () -> Unit) = CardRow(onClick) {
    Dot(state.color(customer.id).dot)
    Label(customer.name, Modifier.weight(1f), weight = FontWeight.SemiBold)
    if (customer.rate == null) Label("Not billable", color = Colors.muted)
    Icon(Icons.Next, null, Modifier.size(18.dp), tint = Colors.muted)
}

@Composable
fun CustomerScreen(model: AppModel, editor: Screen.EditCustomer, onShowAmounts: () -> Unit) {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, bottom = 24.dp)) {
        ScreenHeader(editor.customer?.name ?: "New customer", "Cancel", model::close, "Save", editor.canSave) { model.save(editor) }
        Card(Modifier.padding(top = 16.dp)) {
            InputRow("Name", editor.name, { editor.name = it }, "Customer")
            Line()
            if (editor.hasStoredRate && !model.amountsVisible) {
                CardRow {
                    Label("Rate per hour", Modifier.weight(1f))
                    Label("$HIDDEN_AMOUNT kr", Modifier.semantics { contentDescription = "Rate hidden" })
                    TextAction("Show", onClick = onShowAmounts)
                }
            } else {
                InputRow("Rate per hour", editor.rate, { editor.rate = it }, "Not billable", number = true, unit = "kr")
            }
        }
        Label(
            "Leave the rate empty if the time isn't billable. The rate is excluding VAT.",
            Modifier.padding(horizontal = 4.dp, vertical = 10.dp), 14, color = Colors.muted,
        )
        SectionTitle("Projects")
        Card {
            editor.projects.forEachIndexed { index, project ->
                InputRow("Project ${index + 1}", project.name, { editor.projects[index] = project.copy(name = it) }, "Name")
                Line()
            }
            CardRow({ editor.projects.add(Project(customerId = editor.id, name = "")) }) {
                Label("Add project", weight = FontWeight.SemiBold, color = Colors.accent)
            }
        }
        if (editor.customer != null) {
            Label(
                "Clear a name to remove the project. Its hours are kept.",
                Modifier.padding(horizontal = 4.dp, vertical = 10.dp), 14, color = Colors.muted,
            )
        }
        SectionTitle("On the invoice")
        Card {
            InputRow("Your reference", editor.invoiceRef, { editor.invoiceRef = it })
            Line()
            InputRow("Cost centre", editor.costPlace, { editor.costPlace = it })
            Line()
            InputRow("VAT", editor.vat, { editor.vat = it }, number = true, unit = "%")
        }
        editor.customer?.let { customer ->
            Box(Modifier.padding(top = 24.dp)) {
                BigButton(if (customer.archived) "Restore customer" else "Archive customer") {
                    model.save(editor, archived = !customer.archived)
                }
            }
        }
    }
}

@Composable
fun ChooseScreen(model: AppModel, state: AppState, screen: Screen.Choose) {
    var choosesCustomer by remember { mutableStateOf(false) }
    val customers = state.customers.filter { !it.archived }.sortedBy { it.name.lowercase() }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, bottom = 24.dp)) {
        ScreenHeader(screen.title, "Cancel", model::close)
        TextInput(
            screen.query, { screen.query = it }, "Find a project",
            Modifier.padding(top = 16.dp).fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Colors.card)
                .padding(horizontal = 16.dp, vertical = 4.dp),
            "Find a project",
        )
        var found = false
        for (customer in customers) {
            // A customer without projects can be chosen by itself.
            val projects = state.activeProjects(customer.id).ifEmpty { listOf(null) }
                .filter { "${customer.name} ${it?.name.orEmpty()}".contains(screen.query.trim(), ignoreCase = true) }
            if (projects.isEmpty()) continue
            found = true
            SectionTitle(customer.name)
            Card {
                projects.forEachIndexed { index, project ->
                    if (index > 0) Line()
                    CardRow({ screen.onChoose(Work(customer.id, project?.id)) }) {
                        Dot(state.color(customer.id).dot)
                        Label(project?.name ?: "No project", Modifier.weight(1f), weight = FontWeight.SemiBold)
                        Icon(Icons.Next, null, Modifier.size(18.dp), tint = Colors.accent)
                    }
                }
            }
        }
        if (!found) {
            Label("No project matches that. Add it below.", Modifier.padding(horizontal = 4.dp, vertical = 24.dp), color = Colors.muted)
        }
        Box(Modifier.padding(top = 24.dp)) {
            BigButton("New project", icon = Icons.Add) {
                if (customers.isEmpty()) model.editCustomer(null) else choosesCustomer = true
            }
        }
    }
    if (choosesCustomer) {
        AlertDialog(
            onDismissRequest = { choosesCustomer = false },
            title = { Label("New project for", size = 20, weight = FontWeight.SemiBold) },
            text = {
                Column(Modifier.verticalScroll(rememberScrollState())) {
                    for (customer in customers) {
                        CardRow({
                            choosesCustomer = false
                            model.editCustomer(customer, addProject = true)
                        }) {
                            Dot(state.color(customer.id).dot)
                            Label(customer.name)
                        }
                    }
                    CardRow({
                        choosesCustomer = false
                        model.editCustomer(null)
                    }) { Label("New customer", weight = FontWeight.SemiBold, color = Colors.accent) }
                }
            },
            confirmButton = { TextButton({ choosesCustomer = false }) { Label("Cancel") } },
        )
    }
}
