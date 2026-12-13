package cz.krechler.spotr

import cz.krechler.spotr.model.SpotType
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.util.Base64
import java.util.Locale
import java.util.UUID

/**
 * Link to one spot, ported from iOS `SpotLink` (branch v1.1, `Spotr/Spot/SpotLink.swift`) and `web/spot.js`.
 * Pure logic without the network (tests `SpotLinkTest`).
 *
 * - Public spot: `https://krechkry.github.io/spotr/spot?<code>`, the code is the spot's 16 byte UUID as base64url
 *   without `=` (22 characters). No name, type or location in the link.
 * - The page's button opens `spotr://spot?<same code>`.
 * - Older public link (up to iOS build 42): `spot#id=<UUID>&n=...&t=...&ll=...`, still read.
 * - Private and crew spot: `spot#n=<name>&t=<type>&ll=<location>` (the data after # never reaches the server).
 *   Android 1.0 shows only public spots, so it just reads these.
 *
 * Anyone can write a link: the code and the id are checked strictly, tracking junk from social networks
 * (`fbclid`, `utm_...`, `igsh`, a trailing dot or bracket) is ignored.
 */
object SpotLink {
    const val HOST = "krechkry.github.io"
    const val BASE = "https://krechkry.github.io/spotr/"
    const val PAGE = "spot"
    const val APP_SCHEME = "spotr"
    const val APP_HOST = "spot"
    /** A longer link is surely not from Spotr. */
    const val MAX_LENGTH = 2000
    /** Spot name limit, like iOS `TextKind.spotName`. */
    const val NAME_LIMIT = 60

    /** What a private spot link says about the spot. */
    data class Info(val name: String, val type: SpotType?, val latitude: Double, val longitude: Double)

    sealed interface Reading {
        /** A spot in the public database, [id] is the UUID in upper case. */
        data class PublicSpot(val id: String) : Reading
        data class PrivateSpot(val info: Info) : Reading
        /** No data: only the preview below the link was opened (Messenger), not the link itself. */
        data object Empty : Reading
        /** There is data, but it is not valid. */
        data object Broken : Reading
    }

    private const val KEY_ID = "id"
    private const val KEY_NAME = "n"
    private const val KEY_TYPE = "t"
    private const val KEY_LOCATION = "ll"
    private val ALL_KEYS = setOf(KEY_ID, KEY_NAME, KEY_TYPE, KEY_LOCATION)

    // Building a link

    /** Share link of a public spot, null when [spotID] is not a UUID. */
    fun url(spotID: String): String? = uuid(spotID)?.let { BASE + PAGE + "?" + shortCode(it) }

    /** 16 bytes of the id as base64url without `=`: 22 characters, only letters, digits, `-` and `_`. */
    fun shortCode(id: UUID): String {
        val bytes = ByteBuffer.allocate(16).putLong(id.mostSignificantBits).putLong(id.leastSignificantBits).array()
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes)
    }

    // Reading a link

    /** Id of the public spot the link points to (UUID in upper case), null for anything else. */
    fun spotID(url: String): String? = (read(url) as? Reading.PublicSpot)?.id

    /** Is it a spot link at all: `spotr://spot?...` or the Spotr page itself? */
    fun isLink(url: String): Boolean = parse(url)?.let { it.isApp || it.isPage } ?: false

    fun read(url: String): Reading {
        if (url.length > MAX_LENGTH) return Reading.Broken
        val parts = parse(url) ?: return Reading.Broken
        if (!parts.isApp && !parts.isPage) return Reading.Broken
        // The page's button puts `key=value` data after ?, the page itself only after #.
        when (val code = code(parts.query, stopAtKeys = parts.isApp)) {
            is Code.Id -> return Reading.PublicSpot(code.id)
            Code.Broken -> return Reading.Broken
            Code.None -> Unit
        }
        val raw = if (parts.isApp) parts.query else parts.fragment
        val values = values(raw)
        values[KEY_ID]?.let { text ->
            // A broken id: the link is not valid, it is never taken as a private spot.
            return uuid(text)?.let { Reading.PublicSpot(it.toString().uppercase(Locale.ROOT)) } ?: Reading.Broken
        }
        info(values)?.let { return Reading.PrivateSpot(it) }
        return if (hasData(raw)) Reading.Broken else Reading.Empty
    }

    private class Parts(val isApp: Boolean, val isPage: Boolean, val query: String, val fragment: String)

    /** Splits the link by hand (lenient like iOS, `java.net.URI` refuses broken `%` escapes). */
    private fun parse(url: String): Parts? {
        val hashAt = url.indexOf('#')
        val fragment = if (hashAt >= 0) url.substring(hashAt + 1) else ""
        val beforeHash = if (hashAt >= 0) url.substring(0, hashAt) else url
        val queryAt = beforeHash.indexOf('?')
        val query = if (queryAt >= 0) beforeHash.substring(queryAt + 1) else ""
        val base = if (queryAt >= 0) beforeHash.substring(0, queryAt) else beforeHash
        val schemeEnd = base.indexOf("://")
        if (schemeEnd <= 0) return null
        val scheme = base.substring(0, schemeEnd).lowercase(Locale.ROOT)
        val rest = base.substring(schemeEnd + 3)
        val slash = rest.indexOf('/')
        val authority = if (slash >= 0) rest.substring(0, slash) else rest
        val path = if (slash >= 0) rest.substring(slash) else ""
        val isApp = scheme == APP_SCHEME && authority.lowercase(Locale.ROOT) == APP_HOST && (path.isEmpty() || path == "/")
        val isPage = scheme == "https" && isSpotrHost(authority) && isSpotPath(path)
        return Parts(isApp, isPage, query, fragment)
    }

    /** `krechkry.github.io`, optionally with port 443. No user (`x@evil.example`), no other host. */
    private fun isSpotrHost(authority: String): Boolean {
        if ('@' in authority) return false
        val host = authority.substringBefore(':').lowercase(Locale.ROOT)
        val port = authority.substringAfter(':', "")
        return host == HOST && (port.isEmpty() || port == "443")
    }

    /** `/spotr/spot`, also with `.html` or a trailing `/`. */
    private fun isSpotPath(rawPath: String): Boolean {
        val path = (percentDecode(rawPath) ?: return false).removeSuffix("/")
        return path == "/spotr/$PAGE" || path == "/spotr/$PAGE.html"
    }

    private sealed interface Code {
        data class Id(val id: String) : Code
        data object Broken : Code
        data object None : Code
    }

    /**
     * Short code from the part after ?. The first piece that is not a foreign parameter decides: what social
     * networks add (`fbclid=...`, `utm_source=...`, `igsh=...`) is skipped. Same rules as `readCode` in `web/spot.js`.
     */
    private fun code(query: String, stopAtKeys: Boolean): Code {
        for (part in query.split('&')) {
            if (part.isEmpty()) continue
            val text = percentDecode(part) ?: part
            idFromCode(text)?.let { return Code.Id(it) }
            val key = foreignKey(text) ?: return Code.Broken
            if (stopAtKeys && key in ALL_KEYS) return Code.None
        }
        return Code.None
    }

    private val CODE_REGEX = Regex("^([A-Za-z0-9_\\-]{22})(?![A-Za-z0-9_\\-]|=.)")
    private val KEY_REGEX = Regex("^([A-Za-z0-9_.\\[\\]\\-]+)=")
    private val UUID_REGEX = Regex("^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$")
    private val COORD_REGEX =
        Regex("^(-?[0-9]{1,3}(?:\\.[0-9]{1,10})?),(-?[0-9]{1,3}(?:\\.[0-9]{1,10})?)(?!\\.?[0-9])")

    /**
     * Id from the short code: exactly 22 base64url characters, 16 bytes and the only valid spelling (encoding
     * it back gives the same code). What is glued after the code (a dot, a bracket, `?utm=...`) is dropped.
     */
    private fun idFromCode(text: String): String? {
        val code = CODE_REGEX.find(text)?.groupValues?.get(1) ?: return null
        val bytes = runCatching { Base64.getUrlDecoder().decode(code) }.getOrNull() ?: return null
        if (bytes.size != 16) return null
        val buffer = ByteBuffer.wrap(bytes)
        val id = UUID(buffer.long, buffer.long)
        return if (shortCode(id) == code) id.toString().uppercase(Locale.ROOT) else null
    }

    /** Key of a `key=...` parameter. Anything else (a cut code, say) = null. */
    private fun foreignKey(text: String): String? = KEY_REGEX.find(text)?.groupValues?.get(1)

    /** Is there something from Spotr in the data, or at least a piece that is not a foreign parameter? */
    private fun hasData(raw: String): Boolean =
        raw.split('&').filter { it.isNotEmpty() }.any { part -> foreignKey(part)?.let { it in ALL_KEYS } ?: true }

    /** `key=value` separated by &. The first of a repeated key wins, broken encoding is skipped. */
    private fun values(raw: String): Map<String, String> {
        val result = LinkedHashMap<String, String>()
        for (part in raw.split('&')) {
            val at = part.indexOf('=')
            if (at < 0) continue
            val key = part.substring(0, at)
            val value = percentDecode(part.substring(at + 1)) ?: continue
            if (key !in result) result[key] = value
        }
        return result
    }

    private fun info(values: Map<String, String>): Info? {
        val (lat, lon) = values[KEY_LOCATION]?.let(::coordinates) ?: return null
        val type = values[KEY_TYPE]?.let { raw -> SpotType.entries.firstOrNull { it.raw == raw } }
        return Info(cleanName(values[KEY_NAME] ?: ""), type, lat, lon)
    }

    /** `50.087500,14.421300`. Out of range, 0,0 or another shape = null. Junk glued after the numbers is dropped. */
    private fun coordinates(text: String): Pair<Double, Double>? {
        val match = COORD_REGEX.find(text) ?: return null
        val lat = match.groupValues[1].toDoubleOrNull() ?: return null
        val lon = match.groupValues[2].toDoubleOrNull() ?: return null
        if (kotlin.math.abs(lat) > 90 || kotlin.math.abs(lon) > 180 || (lat == 0.0 && lon == 0.0)) return null
        return lat to lon
    }

    /** Name on one line, within the limit and without invisible control characters (also the ones that flip text). */
    private fun cleanName(text: String): String {
        val sb = StringBuilder()
        var i = 0
        while (i < text.length) {
            val cp = text.codePointAt(i)
            i += Character.charCount(cp)
            when {
                cp == '\n'.code || cp == '\r'.code || cp == 0x2028 || cp == 0x2029 -> sb.append(' ')
                Character.getType(cp) == Character.CONTROL.toInt() -> Unit
                cp in 0x202A..0x202E || cp in 0x2066..0x2069 -> Unit
                else -> sb.appendCodePoint(cp)
            }
        }
        val oneLine = sb.toString().replace(Regex("\\s+"), " ").trim()
        if (oneLine.codePointCount(0, oneLine.length) <= NAME_LIMIT) return oneLine
        return oneLine.substring(0, oneLine.offsetByCodePoints(0, NAME_LIMIT)).trim()
    }

    /** Strict UUID (8-4-4-4-12 hex digits); `java.util.UUID.fromString` alone takes much more. */
    private fun uuid(text: String): UUID? =
        if (UUID_REGEX.matches(text)) runCatching { UUID.fromString(text) }.getOrNull() else null

    /** Percent decoding as UTF-8, null when an escape or the bytes are broken (like iOS `removingPercentEncoding`). */
    internal fun percentDecode(text: String): String? {
        if ('%' !in text) return text
        val out = ByteArrayOutputStream()
        var i = 0
        while (i < text.length) {
            if (text[i] == '%') {
                if (i + 2 >= text.length) return null
                val hi = Character.digit(text[i + 1], 16)
                val lo = Character.digit(text[i + 2], 16)
                if (hi < 0 || lo < 0) return null
                out.write(hi * 16 + lo)
                i += 3
            } else {
                val cp = text.codePointAt(i)
                out.write(String(Character.toChars(cp)).toByteArray(Charsets.UTF_8))
                i += Character.charCount(cp)
            }
        }
        val bytes = out.toByteArray()
        val decoder = Charsets.UTF_8.newDecoder()
        return runCatching { decoder.decode(ByteBuffer.wrap(bytes)).toString() }.getOrNull()
    }
}
