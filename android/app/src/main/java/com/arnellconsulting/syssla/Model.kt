package com.arnellconsulting.syssla

import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.util.UUID
import kotlin.math.roundToInt
import kotlin.math.roundToLong
import kotlinx.serialization.Serializable

fun newId(): String = UUID.randomUUID().toString()

@Serializable
data class Customer(
    val id: String = newId(),
    val name: String,
    /** Hourly rate in SEK excluding VAT. Null when the time isn't billable. */
    val rate: Double? = null,
    val vat: Double? = 25.0,
    val invoiceRef: String? = null,
    val costPlace: String? = null,
    val archived: Boolean = false,
)

@Serializable
data class Project(
    val id: String = newId(),
    val customerId: String,
    val name: String,
    val archived: Boolean = false,
)

/** What time is spent on. The project is null for a customer without projects. */
@Serializable
data class Work(val customerId: String, val projectId: String? = null)

@Serializable
data class TimeEntry(
    val id: String = newId(),
    val work: Work,
    val startMillis: Long,
    val endMillis: Long,
    val note: String? = null,
) {
    val start: Instant get() = Instant.ofEpochMilli(startMillis)
    val end: Instant get() = Instant.ofEpochMilli(endMillis)
    val minutes: Int get() = minutesBetween(startMillis, endMillis)

    /** An entry belongs to the day it started. */
    fun day(zone: ZoneId): LocalDate = start.atZone(zone).toLocalDate()
}

/** The running timer. It becomes a time entry when stopped. */
@Serializable
data class ActiveTimer(val work: Work, val startMillis: Long) {
    val start: Instant get() = Instant.ofEpochMilli(startMillis)
}

fun minutesBetween(startMillis: Long, endMillis: Long): Int =
    ((endMillis - startMillis).coerceAtLeast(0) / 60_000.0).roundToInt()

/** Everything the app keeps on the phone. */
@Serializable
data class AppState(
    val customers: List<Customer> = emptyList(),
    val projects: List<Project> = emptyList(),
    val entries: List<TimeEntry> = emptyList(),
    val timer: ActiveTimer? = null,
    val decimalHours: Boolean = true,
) {
    fun customer(id: String): Customer? = customers.find { it.id == id }

    fun activeProjects(customerId: String): List<Project> =
        projects.filter { it.customerId == customerId && !it.archived }.sortedBy { it.name.lowercase() }

    fun name(work: Work): String {
        val customer = customer(work.customerId)?.name ?: "Unknown customer"
        val project = projects.find { it.id == work.projectId }?.name
        return if (project == null) customer else "$customer, $project"
    }

    private fun isActive(work: Work) =
        customer(work.customerId)?.archived == false &&
            (work.projectId == null || projects.any { it.id == work.projectId && !it.archived })

    /** What was worked on most recently, latest first. */
    fun recentWork(): List<Work> =
        entries.sortedByDescending { it.endMillis }.map { it.work }.distinct().filter(::isActive)

    // Timer

    /** Starts a timer. One that is already running is stopped and saved first. */
    fun startTimer(work: Work, now: Instant): AppState =
        stopTimer(now).copy(timer = ActiveTimer(work, now.toEpochMilli()))

    fun stopTimer(now: Instant): AppState {
        val running = timer ?: return this
        val end = now.toEpochMilli().coerceAtLeast(running.startMillis)
        return copy(
            timer = null,
            entries = entries + TimeEntry(work = running.work, startMillis = running.startMillis, endMillis = end),
        )
    }

    // Changes

    fun save(entry: TimeEntry): AppState =
        copy(entries = entries.filter { it.id != entry.id } + entry)

    fun deleteEntry(id: String): AppState = copy(entries = entries.filter { it.id != id })

    /**
     * Saves a customer with its active projects. A project that is no longer in the list is
     * removed, or archived if there is time on it, so that no hours are lost.
     */
    fun save(customer: Customer, activeProjects: List<Project>): AppState {
        val kept = activeProjects.map { it.id }.toSet()
        val used = (entries.map { it.work.projectId } + timer?.work?.projectId).toSet()
        val others = projects.filter { it.id !in kept }.mapNotNull {
            when {
                it.customerId != customer.id || it.archived -> it
                it.id in used -> it.copy(archived = true)
                else -> null
            }
        }
        val known = customers.any { it.id == customer.id }
        return copy(
            // The position in the list decides the colour, so it must not change.
            customers = if (known) customers.map { if (it.id == customer.id) customer else it } else customers + customer,
            projects = others + activeProjects,
        )
    }
}

data class ProjectLine(val name: String?, val minutes: Int)

data class CustomerLine(
    val customerId: String,
    val name: String,
    val minutes: Int,
    /** Excluding VAT. Null when the customer has no rate. */
    val amount: Double?,
    val projects: List<ProjectLine>,
)

data class MonthReport(val month: YearMonth, val customers: List<CustomerLine>) {
    val billableMinutes: Int get() = customers.filter { it.amount != null }.sumOf { it.minutes }
    val amount: Double get() = customers.sumOf { it.amount ?: 0.0 }
}

/** The months with hours, latest first. */
fun AppState.monthReports(zone: ZoneId): List<MonthReport> =
    entries.groupBy { YearMonth.from(it.day(zone)) }.toSortedMap(reverseOrder()).map { (month, entries) ->
        MonthReport(
            month,
            entries.groupBy { it.work.customerId }.map { (id, entries) ->
                val customer = customer(id)
                val minutes = entries.sumOf { it.minutes }
                CustomerLine(
                    customerId = id,
                    name = customer?.name ?: "Unknown customer",
                    minutes = minutes,
                    // From the total minutes and rounded once, so that it matches the hours on the invoice.
                    amount = customer?.rate?.let { (minutes * it / 60 * 100).roundToLong() / 100.0 },
                    projects = entries.groupBy { it.work.projectId }.map { (projectId, entries) ->
                        ProjectLine(projects.find { it.id == projectId }?.name, entries.sumOf { it.minutes })
                    }.sortedBy { it.name?.lowercase() ?: "" },
                )
            }.sortedWith(compareBy({ it.amount == null }, { it.name.lowercase() })),
        )
    }
