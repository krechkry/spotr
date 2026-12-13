package cz.krechler.spotr.model

import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

/**
 * Map tiles of the public database, the same as iOS `Geohash` (`Spotr/Community/CommunityModel.swift`).
 * Public spots are fetched per tile with 4 characters (about 25 x 20 km in Prague).
 */
object Geohash {
    const val PRECISION = 4
    /** Most tiles per query. A bigger view (a whole country) is not fetched, zooming in is enough. */
    const val MAX_TILES = 16
    private const val ALPHABET = "0123456789bcdefghjkmnpqrstuvwxyz"

    fun cellSize(precision: Int = PRECISION): Pair<Double, Double> {
        val bits = precision * 5
        val lonBits = (bits + 1) / 2
        val latBits = bits / 2
        return Pair(180 / 2.0.pow(latBits), 360 / 2.0.pow(lonBits))
    }

    fun encode(latitude: Double, longitude: Double, precision: Int = PRECISION): String {
        var latLo = -90.0; var latHi = 90.0
        var lonLo = -180.0; var lonHi = 180.0
        val sb = StringBuilder()
        var bit = 0; var value = 0; var even = true
        while (sb.length < precision) {
            if (even) {
                val mid = (lonLo + lonHi) / 2
                if (longitude >= mid) { value = value * 2 + 1; lonLo = mid } else { value *= 2; lonHi = mid }
            } else {
                val mid = (latLo + latHi) / 2
                if (latitude >= mid) { value = value * 2 + 1; latLo = mid } else { value *= 2; latHi = mid }
            }
            even = !even
            bit++
            if (bit == 5) { sb.append(ALPHABET[value]); bit = 0; value = 0 }
        }
        return sb.toString()
    }

    /** Tiles covering the map view. Null = the view is too big. */
    fun tiles(minLat: Double, maxLat: Double, minLon: Double, maxLon: Double): List<String>? {
        val (sLat, sLon) = cellSize()
        val rows = ceil((maxLat - minLat) / sLat).toInt() + 1
        val cols = ceil((maxLon - minLon) / sLon).toInt() + 1
        if (rows * cols > MAX_TILES * 2) return null
        val result = mutableListOf<String>()
        var lat = minLat
        while (true) {
            var lon = minLon
            while (true) {
                val hash = encode(min(max(lat, -89.999), 89.999), wrap(lon))
                if (hash !in result) result.add(hash)
                if (lon >= maxLon) break
                lon = min(lon + sLon, maxLon)
            }
            if (lat >= maxLat) break
            lat = min(lat + sLat, maxLat)
        }
        return if (result.size <= MAX_TILES) result else null
    }

    private fun wrap(lon: Double): Double {
        var v = lon
        while (v >= 180) v -= 360
        while (v < -180) v += 360
        return v
    }
}
