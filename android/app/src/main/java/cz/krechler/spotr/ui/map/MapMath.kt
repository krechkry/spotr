package cz.krechler.spotr.ui.map

import kotlin.math.PI
import kotlin.math.atan
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.pow
import kotlin.math.tan

/** Pure map math (Web Mercator with 512 dp tiles like MapLibre), tests `MapMathTest`. */
object MapMath {
    /**
     * Latitude of the camera center that puts [latitude] [offsetDp] above the center at [zoom].
     * Used so an opened spot stays visible above the card.
     */
    fun centerLatitudeBelow(latitude: Double, zoom: Double, offsetDp: Double): Double {
        val radius = 512.0 * 2.0.pow(zoom) / (2 * PI)
        val y = ln(tan(PI / 4 + Math.toRadians(latitude) / 2))
        val centerY = y - offsetDp / radius
        return Math.toDegrees(2 * atan(exp(centerY)) - PI / 2)
    }

    /** Should the map move to an opened spot: off screen, or low where the card covers it. */
    fun needsMove(screenY: Float?, mapHeight: Float, coveredFrom: Float = 0.45f): Boolean =
        screenY == null || screenY < 0 || screenY > mapHeight * coveredFrom
}
