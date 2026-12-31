package com.arnellconsulting.syssla.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp

/** The icons of the design, drawn on a 24 by 24 grid. */
object Icons {
    val Add = line("M12 5v14M5 12h14")
    val Settings = line(
        "M4 8h9M19 8h1M4 16h1M11 16h9M13.4 8a2.6 2.6 0 1 0 5.2 0a2.6 2.6 0 1 0 -5.2 0M5.4 16a2.6 2.6 0 1 0 5.2 0a2.6 2.6 0 1 0 -5.2 0",
    )
    val Timer = line("M4 13a8 8 0 1 0 16 0a8 8 0 1 0 -16 0M12 9v4l2.5 2M9.5 2h5")
    val Calendar = line(
        "M6.5 5h11a3 3 0 0 1 3 3v10a3 3 0 0 1 -3 3h-11a3 3 0 0 1 -3 -3v-10a3 3 0 0 1 3 -3zM3.5 10h17M8 2.5V6M16 2.5V6",
    )
    val Billing = line("M6 3h9l4 4v14H6zM14.5 3v4.5H19M9.5 12h6M9.5 16h6")
    val Lock = line(
        "M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4.5a2.5 2.5 0 0 1 -2.5 2.5h-9a2.5 2.5 0 0 1 -2.5 -2.5v-4.5a2.5 2.5 0 0 1 2.5 -2.5zM8.5 11V7.5a3.5 3.5 0 0 1 7 0V11",
    )
    val Next = line("M9 5l7 7l-7 7")
    val Previous = line("M15 5l-7 7l7 7")
    val Play = fill("M6 3.3v17.4L20.4 12z")
    val Stop = fill("M6.5 2h11a4.5 4.5 0 0 1 4.5 4.5v11a4.5 4.5 0 0 1 -4.5 4.5h-11a4.5 4.5 0 0 1 -4.5 -4.5v-11a4.5 4.5 0 0 1 4.5 -4.5z")

    private fun builder() = ImageVector.Builder("icon", 24.dp, 24.dp, 24f, 24f)

    private fun line(path: String) = builder().addPath(
        addPathNodes(path), stroke = SolidColor(Color.White), strokeLineWidth = 2f,
        strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round,
    ).build()

    private fun fill(path: String) = builder().addPath(addPathNodes(path), fill = SolidColor(Color.White)).build()
}
