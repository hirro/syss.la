package com.arnellconsulting.syssla

import android.app.Application
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import com.arnellconsulting.syssla.ui.SysslaUi
import com.github.takahirom.roborazzi.captureRoboImage
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** Uses the app the way a person does. The pictures end up in build/outputs/roborazzi. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [36], qualifiers = "w411dp-h891dp-420dpi", application = Application::class)
class AppTest {
    @get:Rule val compose = createComposeRule()
    @get:Rule val folder = TemporaryFolder()

    private val zone = ZoneId.of("Europe/Stockholm")
    private var now = at("2026-12-30T14:17:12")
    private val file by lazy { File(folder.root, "syssla.json") }
    private val store by lazy { Store(file) { it.run() } }

    private fun at(text: String): Instant = LocalDateTime.parse(text).atZone(zone).toInstant()

    @Before fun swedishNumbers() = Locale.setDefault(Locale.forLanguageTag("sv-SE"))

    private fun open(state: AppState? = null, allowAmounts: Boolean = true): AppModel {
        if (state != null) store.save(state) {}
        val model = AppModel(store, { now }, { zone })
        compose.setContent { SysslaUi(model, onShowAmounts = { if (allowAmounts) model.showAmounts() }) }
        return model
    }

    private fun picture(name: String) = compose.onRoot().captureRoboImage("build/outputs/roborazzi/$name.png")
    private fun tap(text: String) = compose.onNodeWithText(text).performClick()

    private fun sample(running: Boolean): AppState {
        val customers = listOf(
            Customer(id = "nw", name = "Northwind", rate = 1100.0, invoiceRef = "A. Lind", costPlace = "4310"),
            Customer(id = "ff", name = "Fjällform", rate = 950.0),
            Customer(id = "own", name = "Own company"),
        )
        val projects = listOf(
            Project("platform", "nw", "Platform"), Project("support", "nw", "Support"),
            Project("shop", "ff", "Web shop"), Project("admin", "own", "Admin"),
        )
        val platform = Work("nw", "platform")
        val shop = Work("ff", "shop")
        fun entry(work: Work, day: String, from: String, to: String, note: String) = TimeEntry(
            work = work, startMillis = at("${day}T$from:00").toEpochMilli(), endMillis = at("${day}T$to:00").toEpochMilli(), note = note,
        )
        return AppState(
            customers, projects,
            listOf(
                entry(platform, "2026-11-12", "08:00", "15:30", "Planning"),
                entry(shop, "2026-11-13", "08:00", "12:15", "Checkout"),
                entry(platform, "2026-12-28", "08:05", "12:00", "Planning"),
                entry(platform, "2026-12-28", "12:45", "16:15", "Login flow"),
                entry(Work("own", "admin"), "2026-12-28", "16:15", "17:00", "Bookkeeping"),
                entry(platform, "2026-12-29", "08:10", "11:50", "API review"),
                entry(shop, "2026-12-29", "12:35", "16:40", "Checkout"),
                entry(platform, "2026-12-30", "08:02", "11:45", "API review"),
            ),
            if (running) ActiveTimer(platform, at("2026-12-30T12:30:00").toEpochMilli()) else null,
        )
    }

    @Test
    fun `from an empty app to a saved entry`() {
        val model = open()
        picture("empty")
        tap("Add a customer")
        compose.onNodeWithContentDescription("Name").performTextInput("Northwind")
        compose.onNodeWithContentDescription("Rate per hour").performTextInput("1 100")
        compose.onNodeWithContentDescription("Project 1").performTextInput("Platform")
        tap("Save")
        tap("Choose project")
        tap("Platform")
        compose.onNodeWithText("Started 14:17").assertIsDisplayed()
        // The timer is still there after a restart.
        assertEquals(model.state?.timer, store.load().timer)

        now = now.plusSeconds(90 * 60)
        compose.onNodeWithContentDescription("Stop timer").performClick()
        val saved = store.load()
        assertNull(saved.timer)
        assertEquals(90, saved.entries.single().minutes)
        assertEquals(1100.0, saved.customers.single().rate!!, 0.0)
    }

    @Test
    fun `timer and calendar`() {
        open(sample(running = true))
        compose.onNodeWithText("1:47:12").assertIsDisplayed()
        compose.onNodeWithText("5,50 h").assertIsDisplayed()
        picture("timer")
        tap("Calendar")
        compose.waitForIdle()
        picture("calendar")
    }

    @Test
    fun `the calendar stays on the chosen day after adding time`() {
        val model = open(sample(running = false))
        tap("Calendar")
        compose.onNodeWithContentDescription("Monday 28 December", substring = true).performClick()
        compose.onNodeWithContentDescription("Add time by hand").performClick()
        tap("Save")
        assertEquals(LocalDate.of(2026, 12, 28), model.state?.entries?.last()?.day(zone))
        compose.onNodeWithContentDescription("Monday 28 December", substring = true).assertIsSelected()
        // Coming back from another tab starts from today.
        tap("Timer")
        tap("Calendar")
        compose.onNodeWithContentDescription("Wednesday 30 December", substring = true).assertIsSelected()
    }

    @Test
    fun `starting again`() {
        val model = open(sample(running = false))
        picture("timer-idle")
        tap("Start again")
        assertEquals(Work("nw", "platform"), model.state?.timer?.work)
    }

    @Test
    fun `amounts are hidden until unlocked and again after leaving`() {
        val model = open(sample(running = false))
        tap("Billing")
        picture("billing")
        // 18.80 hours for Northwind and 4.08 for Fjällform in December.
        val northwind = "${money(888 * 1100 / 60.0)} kr"
        compose.onNodeWithText(northwind).assertDoesNotExist()
        tap("Show")
        compose.onNodeWithText(northwind).assertIsDisplayed()
        picture("billing-amounts")
        tap("Calendar")
        assertFalse(model.amountsVisible)
        tap("Billing")
        compose.onNodeWithText(northwind).assertDoesNotExist()
    }

    @Test
    fun `a stored rate is hidden and survives saving without unlocking`() {
        open(sample(running = false), allowAmounts = false)
        compose.onNodeWithContentDescription("Settings").performClick()
        picture("settings")
        tap("Northwind")
        compose.onNodeWithText("1100").assertDoesNotExist()
        tap("Show")
        compose.onNodeWithText("1100").assertDoesNotExist()
        picture("customer")
        tap("Save")
        assertEquals(1100.0, store.load().customer("nw")!!.rate!!, 0.0)
    }

    @Test
    fun `changing and deleting an entry`() {
        open(sample(running = false))
        compose.onNodeWithText("08:02–11:45  API review").performClick()
        compose.onNodeWithContentDescription("End 5 minutes later").performClick()
        compose.onNodeWithText("3,80 h").assertIsDisplayed()
        picture("edit")
        tap("Save")
        val changed = store.load().entries.last()
        assertEquals(228, changed.minutes)

        compose.onNodeWithText("08:02–11:50  API review").performClick()
        compose.onNodeWithText("Delete entry").performScrollTo().performClick()
        tap("Delete")
        assertFalse(store.load().entries.any { it.id == changed.id })
    }

    @Test
    fun `choosing another project and finding one`() {
        val model = open(sample(running = false))
        tap("Other")
        picture("choose")
        compose.onNode(hasSetTextAction()).performTextInput("shop")
        assertEquals(0, compose.onAllNodesWithText("Platform").fetchSemanticsNodes().size)
        tap("Web shop")
        assertEquals(Work("ff", "shop"), model.state?.timer?.work)
    }

    @Test
    fun `a damaged file is not replaced`() {
        file.writeText("{ broken")
        val model = open()
        compose.onNodeWithText("Your hours can't be read").assertIsDisplayed()
        model.start(Work("c"))
        assertEquals("{ broken", file.readText())
    }
}
