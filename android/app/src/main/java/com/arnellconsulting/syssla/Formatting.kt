package com.arnellconsulting.syssla

import java.text.DecimalFormatSymbols
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.roundToLong

// The texts are in English, so the names of days and months are too.
private val dayFormat = DateTimeFormatter.ofPattern("EEEE d MMMM", Locale.ENGLISH)
private val shortDayFormat = DateTimeFormatter.ofPattern("EEE d MMMM", Locale.ENGLISH)
private val timeFormat = DateTimeFormatter.ofPattern("HH:mm", Locale.ROOT)
private val monthFormat = DateTimeFormatter.ofPattern("MMMM", Locale.ENGLISH)
private val monthYearFormat = DateTimeFormatter.ofPattern("MMMM yyyy", Locale.ENGLISH)

fun LocalDate.long(): String = dayFormat.format(this)
fun LocalDate.short(): String = shortDayFormat.format(this)
fun Instant.clock(zone: ZoneId): String = timeFormat.format(atZone(zone))

/** The year is only shown when it isn't this year. */
fun YearMonth.label(today: LocalDate): String =
    (if (year == today.year) monthFormat else monthYearFormat).format(this)

private fun decimal(value: Double, decimals: Int, locale: Locale) = String.format(locale, "%.${decimals}f", value)

/** Hours with their unit, such as "7,50 h" or "7:30". */
fun hours(minutes: Int, decimal: Boolean, locale: Locale = Locale.getDefault()): String =
    if (decimal) "${decimal(minutes / 60.0, 2, locale)} h" else "%d:%02d".format(Locale.ROOT, minutes / 60, minutes % 60)

/** For the narrow days of the week. */
fun shortHours(minutes: Int, decimal: Boolean, locale: Locale = Locale.getDefault()): String = when {
    minutes == 0 -> "–"
    decimal -> decimal(minutes / 60.0, 1, locale)
    else -> hours(minutes, false)
}

/** Whole kronor, such as "12 345". */
fun money(amount: Double): String =
    amount.roundToLong().toString().replace(Regex("\\B(?=(\\d{3})+$)"), "\u00a0")

fun stopwatch(seconds: Long): String =
    "%d:%02d:%02d".format(Locale.ROOT, seconds / 3600, seconds / 60 % 60, seconds % 60)

/** Accepts both comma and point, and spaces between thousands. Null when it isn't a number of zero or more. */
fun parseNumber(text: String): Double? =
    text.filterNot { it.isWhitespace() || it == '\u00a0' }.replace(',', '.').toDoubleOrNull()?.takeIf { it >= 0 && it.isFinite() }

fun numberText(value: Double, locale: Locale = Locale.getDefault()): String {
    val text = value.toBigDecimal().stripTrailingZeros().toPlainString()
    return text.replace('.', DecimalFormatSymbols.getInstance(locale).decimalSeparator)
}

fun String.trimmedOrNull(): String? = trim().ifEmpty { null }

// Sharing

/** The hours for one customer and month. Never contains money. */
fun shareText(line: CustomerLine, month: YearMonth, decimal: Boolean): String = buildString {
    appendLine("${line.name}, ${monthYearFormat.format(month)}")
    appendLine()
    for (project in line.projects) appendLine("${project.name ?: "Other"}: ${hours(project.minutes, decimal)}")
    append("Total: ${hours(line.minutes, decimal)}")
}

/** All hours as a table for a spreadsheet. Never contains money. */
fun AppState.csv(zone: ZoneId): String = buildString {
    append('\uFEFF') // Makes Excel read å, ä and ö correctly.
    append("Date;Start;End;Hours;Customer;Project;Note\r\n")
    for (entry in entries.sortedBy { it.startMillis }) {
        val cells = listOf(
            entry.day(zone).toString(), entry.start.clock(zone), entry.end.clock(zone),
            decimal(entry.minutes / 60.0, 2, Locale.getDefault()),
            customer(entry.work.customerId)?.name.orEmpty(),
            projects.find { it.id == entry.work.projectId }?.name.orEmpty(),
            entry.note.orEmpty(),
        )
        append(cells.joinToString(";", postfix = "\r\n") { csvCell(it) })
    }
}

private fun csvCell(text: String): String {
    // A spreadsheet would run text that starts like a formula.
    val safe = if (text.firstOrNull() in setOf('=', '+', '-', '@', '\t')) "'$text" else text
    return if (safe.any { it in ";\"\r\n" }) "\"${safe.replace("\"", "\"\"")}\"" else safe
}
