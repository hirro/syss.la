package com.arnellconsulting.syssla

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime

enum class Tab { Timer, Calendar, Billing }

/** A screen on top of the tabs. What is being edited lives here, so it survives rotation. */
sealed interface Screen {
    data object Settings : Screen
    class Choose(val title: String, val onChoose: (Work) -> Unit) : Screen {
        var query by mutableStateOf("")
    }
    class EditEntry(val entry: TimeEntry?, work: Work?, start: ZonedDateTime, end: ZonedDateTime) : Screen {
        var work by mutableStateOf(work)
        var times by mutableStateOf(EntryTimes(start, end))
        var note by mutableStateOf(entry?.note.orEmpty())
    }
    class EditCustomer(val customer: Customer?, projects: List<Project>, addProject: Boolean) : Screen {
        val id = customer?.id ?: newId()
        var name by mutableStateOf(customer?.name.orEmpty())
        var rate by mutableStateOf(customer?.rate?.let { numberText(it) }.orEmpty())
        var vat by mutableStateOf((if (customer == null) 25.0 else customer.vat)?.let { numberText(it) }.orEmpty())
        var invoiceRef by mutableStateOf(customer?.invoiceRef.orEmpty())
        var costPlace by mutableStateOf(customer?.costPlace.orEmpty())
        val projects = mutableStateListOf<Project>().apply {
            addAll(projects)
            if (addProject || projects.isEmpty() && customer == null) add(Project(customerId = id, name = ""))
        }

        val canSave get() = name.isNotBlank() && rate.isNumberOrBlank() && vat.isNumberOrBlank()
        val hasStoredRate get() = customer?.rate != null
        private fun String.isNumberOrBlank() = isBlank() || parseNumber(this) != null
    }
}

/** Start and end of an entry. The end is always after the start, on the next day if needed. */
data class EntryTimes(val start: ZonedDateTime, val end: ZonedDateTime) {
    val minutes: Int get() = minutesBetween(start.toInstant().toEpochMilli(), end.toInstant().toEpochMilli())
    val endsLaterDay: Boolean get() = end.toLocalDate() != start.toLocalDate()

    fun withDate(date: LocalDate): EntryTimes {
        val days = date.toEpochDay() - start.toLocalDate().toEpochDay()
        return EntryTimes(start.plusDays(days), end.plusDays(days))
    }

    fun withStart(time: LocalTime): EntryTimes {
        val start = start.with(time)
        return EntryTimes(start, if (end > start) end else firstAfter(start, end.toLocalTime()))
    }

    fun withEnd(time: LocalTime): EntryTimes = EntryTimes(start, firstAfter(start, time))

    fun moveStart(minutes: Long): EntryTimes = start.plusMinutes(minutes).let { if (it < end) copy(start = it) else this }
    fun moveEnd(minutes: Long): EntryTimes = end.plusMinutes(minutes).let { if (it > start) copy(end = it) else this }

    private fun firstAfter(start: ZonedDateTime, time: LocalTime): ZonedDateTime =
        start.with(time).let { if (it > start) it else it.plusDays(1) }
}

class AppModel(
    private val store: Store,
    val now: () -> Instant = Instant::now,
    val zone: () -> ZoneId = ZoneId::systemDefault,
) : ViewModel() {
    /** Null when the saved hours can't be read. Nothing is saved then, so that they aren't lost. */
    var state by mutableStateOf(runCatching { store.load() }.getOrNull())
        private set
    var saveFailed by mutableStateOf(false)
        private set
    var amountsVisible by mutableStateOf(false)
        private set
    var tab by mutableStateOf(Tab.Timer)
        private set
    private val screens = mutableStateListOf<Screen>()
    val screen: Screen? get() = screens.lastOrNull()

    fun today(): LocalDate = now().atZone(zone()).toLocalDate()

    private fun change(transform: (AppState) -> AppState) {
        val new = transform(state ?: return)
        state = new
        store.save(new) { saveFailed = !it }
    }

    // Navigation. Leaving a screen hides the amounts again.

    fun select(tab: Tab) {
        hideAmounts()
        this.tab = tab
    }

    fun open(screen: Screen) {
        hideAmounts()
        screens.add(screen)
    }

    fun close() {
        hideAmounts()
        screens.removeLastOrNull()
    }

    val canGoBack: Boolean get() = screens.isNotEmpty() || tab != Tab.Timer

    fun back() = if (screens.isNotEmpty()) close() else select(Tab.Timer)

    fun showAmounts() { amountsVisible = true }
    fun hideAmounts() { amountsVisible = false }

    // Timer

    fun start(work: Work) = change { it.startTimer(work, now()) }
    fun stop() = change { it.stopTimer(now()) }

    fun chooseAndStart() = open(Screen.Choose("Choose project") { work ->
        close()
        select(Tab.Timer)
        start(work)
    })

    // Entries

    fun addEntry(day: LocalDate) {
        val state = state ?: return
        // An hour that ends now, or at 09:00 for another day.
        val time = now().atZone(zone()).toLocalTime().withSecond(0).withNano(0)
        val end = if (day == today() && time.hour >= 1) time else LocalTime.of(9, 0)
        val endTime = day.atTime(end).atZone(zone())
        open(Screen.EditEntry(null, state.timer?.work ?: state.recentWork().firstOrNull(), endTime.minusHours(1), endTime))
    }

    fun edit(entry: TimeEntry) =
        open(Screen.EditEntry(entry, entry.work, entry.start.atZone(zone()), entry.end.atZone(zone())))

    fun chooseWork(editor: Screen.EditEntry) = open(Screen.Choose("Choose project") { work ->
        editor.work = work
        close()
    })

    fun save(editor: Screen.EditEntry) {
        val work = editor.work ?: return
        val start = editor.times.start.toInstant().toEpochMilli()
        val end = editor.times.end.toInstant().toEpochMilli()
        val note = editor.note.trimmedOrNull()
        val entry = editor.entry?.copy(work = work, startMillis = start, endMillis = end, note = note)
            ?: TimeEntry(work = work, startMillis = start, endMillis = end, note = note)
        change { it.save(entry) }
        close()
    }

    fun delete(entry: TimeEntry) {
        change { it.deleteEntry(entry.id) }
        close()
    }

    // Customers

    fun editCustomer(customer: Customer?, addProject: Boolean = false) =
        open(Screen.EditCustomer(customer, customer?.let { state?.activeProjects(it.id) }.orEmpty(), addProject))

    fun save(editor: Screen.EditCustomer, archived: Boolean = editor.customer?.archived ?: false) {
        if (!editor.canSave) return
        val customer = Customer(
            id = editor.id, name = editor.name.trim(),
            // Zero would make the time billable for nothing.
            rate = parseNumber(editor.rate)?.takeIf { it > 0 },
            vat = parseNumber(editor.vat),
            invoiceRef = editor.invoiceRef.trimmedOrNull(), costPlace = editor.costPlace.trimmedOrNull(),
            archived = archived,
        )
        val projects = editor.projects.filter { it.name.isNotBlank() }.map { it.copy(name = it.name.trim()) }
        change { it.save(customer, projects) }
        close()
    }

    fun setDecimalHours(decimal: Boolean) = change { it.copy(decimalHours = decimal) }
}
