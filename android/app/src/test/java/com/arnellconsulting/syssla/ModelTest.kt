package com.arnellconsulting.syssla

import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.YearMonth
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private val zone = ZoneId.of("Europe/Stockholm")
private fun at(text: String): Instant = ZonedDateTime.of(java.time.LocalDateTime.parse(text), zone).toInstant()

class ModelTest {
    private val customer = Customer(id = "c", name = "Northwind", rate = 1100.0)
    private val project = Project(id = "p", customerId = "c", name = "Platform")
    private val work = Work("c", "p")
    private val state = AppState(customers = listOf(customer), projects = listOf(project))

    private fun entry(start: String, end: String, work: Work = this.work, note: String? = null) =
        TimeEntry(work = work, startMillis = at(start).toEpochMilli(), endMillis = at(end).toEpochMilli(), note = note)

    @Test
    fun `starting a second timer saves the first`() {
        val other = Work("c", null)
        val result = state.startTimer(work, at("2026-12-30T08:00:00")).startTimer(other, at("2026-12-30T09:30:00"))
        assertEquals(90, result.entries.single().minutes)
        assertEquals(work, result.entries.single().work)
        assertEquals(other, result.timer?.work)
    }

    @Test
    fun `a clock that was turned back gives no negative time`() {
        val result = state.startTimer(work, at("2026-12-30T08:00:00")).stopTimer(at("2026-12-30T07:00:00"))
        assertEquals(0, result.entries.single().minutes)
        assertNull(result.timer)
    }

    @Test
    fun `an entry counts on the day and month it started`() {
        val result = state.save(entry("2026-11-30T23:30:00", "2026-12-01T01:00:00"))
        assertEquals(LocalDate.of(2026, 11, 30), result.entries.single().day(zone))
        assertEquals(listOf(YearMonth.of(2026, 11)), result.monthReports(zone).map { it.month })
    }

    @Test
    fun `the amount comes from the total minutes and is rounded once`() {
        // Three times 20 minutes is exactly one hour, though 0.33 h three times is not.
        val result = (8..10).fold(state) { s, hour ->
            s.save(entry("2026-12-30T%02d:00:00".format(hour), "2026-12-30T%02d:20:00".format(hour)))
        }
        val report = result.monthReports(zone).single()
        assertEquals(60, report.billableMinutes)
        assertEquals(1100.0, report.amount, 0.0)
    }

    @Test
    fun `time without a rate is not billable`() {
        val own = Customer(id = "o", name = "Own company")
        val result = state.save(own, emptyList())
            .save(entry("2026-12-30T08:00:00", "2026-12-30T09:00:00"))
            .save(entry("2026-12-30T10:00:00", "2026-12-30T12:00:00", Work("o")))
        val report = result.monthReports(zone).single()
        assertEquals(60, report.billableMinutes)
        assertEquals(1100.0, report.amount, 0.0)
        assertEquals(listOf("Northwind", "Own company"), report.customers.map { it.name })
        assertNull(report.customers.last().amount)
    }

    @Test
    fun `a removed project is kept when it has hours`() {
        val unused = Project(id = "u", customerId = "c", name = "Unused")
        val before = state.copy(projects = listOf(project, unused)).save(entry("2026-12-30T08:00:00", "2026-12-30T09:00:00"))
        val after = before.save(customer, emptyList())
        assertEquals(listOf(project.copy(archived = true)), after.projects)
        assertEquals("Northwind, Platform", after.name(work))
        assertTrue(after.recentWork().isEmpty())
    }

    @Test
    fun `an end before the start is on the next day`() {
        val times = EntryTimes(at("2026-12-30T22:00:00").atZone(zone), at("2026-12-30T23:00:00").atZone(zone))
        val changed = times.withEnd(LocalTime.of(1, 0))
        assertEquals(180, changed.minutes)
        assertTrue(changed.endsLaterDay)
        assertEquals(60, changed.withEnd(LocalTime.of(23, 0)).minutes)
        assertEquals(LocalDate.of(2027, 1, 2), changed.withDate(LocalDate.of(2027, 1, 1)).end.toLocalDate())
    }

    @Test
    fun `the end can't be moved to before the start`() {
        val times = EntryTimes(at("2026-12-30T08:00:00").atZone(zone), at("2026-12-30T08:05:00").atZone(zone))
        assertEquals(times, times.moveEnd(-5))
        assertEquals(times, times.moveStart(5))
        assertEquals(10, times.moveEnd(5).minutes)
    }

    @Test
    fun `hours when summer time starts are the real ones`() {
        assertEquals(60, entry("2026-03-29T01:30:00", "2026-03-29T03:30:00").minutes)
    }
}

class FormattingTest {
    private val swedish = Locale.forLanguageTag("sv-SE")

    @Test
    fun `hours as decimals or hours and minutes`() {
        assertEquals("7,50 h", hours(450, true, swedish))
        assertEquals("7:30", hours(450, false, swedish))
        assertEquals("3,7", shortHours(223, true, swedish))
    }

    @Test
    fun `numbers with comma, point and spaces`() {
        assertEquals(1100.5, parseNumber("1 100,5")!!, 0.0)
        assertEquals(1100.5, parseNumber("1100.5")!!, 0.0)
        assertNull(parseNumber("abc"))
        assertNull(parseNumber("-5"))
        assertEquals("1100,5", numberText(1100.5, swedish))
        assertEquals("1100", numberText(1100.0, swedish))
        assertEquals("1\u00a0234\u00a0567", money(1234566.5))
    }

    @Test
    fun `shared and exported hours contain no money`() {
        val state = AppState(
            customers = listOf(Customer(id = "c", name = "Northwind", rate = 1234.0)),
            projects = listOf(Project(id = "p", customerId = "c", name = "Platform; \"new\"")),
        ).save(
            TimeEntry(
                work = Work("c", "p"), note = "=1+1",
                startMillis = at("2026-12-30T08:00:00").toEpochMilli(), endMillis = at("2026-12-30T09:30:00").toEpochMilli(),
            ),
        )
        val report = state.monthReports(zone).single()
        val shared = shareText(report.customers.single(), report.month, decimal = false)
        assertEquals("Northwind, December 2026\n\nPlatform; \"new\": 1:30\nTotal: 1:30", shared)

        val csv = state.csv(zone)
        assertFalse(csv.contains("1234"))
        assertFalse(csv.contains("1851"))
        val row = csv.lines()[1]
        assertTrue(row, row.startsWith("2026-12-30;08:00;09:30;"))
        assertTrue(row, row.endsWith(";Northwind;\"Platform; \"\"new\"\"\";'=1+1"))
    }
}
