package cz.krechler.spotr.ui.card

import java.util.Locale

/**
 * Video link of a street knowledge entry: only YouTube and Vimeo, like iOS `VideoLink`
 * (`Spotr/Model/SpotKnowledge.swift`). Pure logic (tests `VideoLinkTest`).
 */
data class VideoLink(val site: Site, val id: String, val hash: String? = null) {
    enum class Site(val label: String) { YOUTUBE("YouTube"), VIMEO("Vimeo") }

    /** Link that opens the video at the given second (YouTube `t=`, Vimeo `#t=`). */
    fun url(atSeconds: Long): String {
        val t = maxOf(atSeconds, 0)
        return when (site) {
            Site.YOUTUBE -> "https://www.youtube.com/watch?v=$id" + (if (t > 0) "&t=${t}s" else "")
            Site.VIMEO -> "https://vimeo.com/$id" + (hash?.let { "/$it" } ?: "") + (if (t > 0) "#t=${t}s" else "")
        }
    }

    companion object {
        /** Checks the link, also without https:// (youtu.be/abc). Null = not a YouTube or Vimeo video. */
        fun parse(text: String): VideoLink? {
            var raw = text.trim()
            if (raw.isEmpty()) return null
            if (!raw.lowercase(Locale.ROOT).startsWith("http://") && !raw.lowercase(Locale.ROOT).startsWith("https://")) raw = "https://$raw"
            val afterScheme = raw.substringAfter("://")
            val fragmentless = afterScheme.substringBefore('#')
            val query = fragmentless.substringAfter('?', "")
            val hostAndPath = fragmentless.substringBefore('?')
            val rawHost = hostAndPath.substringBefore('/').substringAfter('@').substringBefore(':').lowercase(Locale.ROOT)
            if ('.' !in rawHost) return null
            val host = rawHost.removePrefix("www.")
            val path = hostAndPath.substringAfter('/', "").split('/').filter { it.isNotEmpty() }
            val params = query.split('&').mapNotNull { part ->
                val at = part.indexOf('=')
                if (at <= 0) null else part.substring(0, at) to part.substring(at + 1)
            }
            fun param(name: String) = params.firstOrNull { it.first == name }?.second
            return when (host) {
                "youtu.be" -> path.firstOrNull()?.takeIf(::isYouTubeID)?.let { VideoLink(Site.YOUTUBE, it) }
                "youtube.com", "m.youtube.com", "music.youtube.com", "youtube-nocookie.com" -> {
                    param("v")?.takeIf(::isYouTubeID)?.let { return VideoLink(Site.YOUTUBE, it) }
                    if (path.size >= 2 && path[0] in listOf("shorts", "embed", "live", "v") && isYouTubeID(path[1])) {
                        VideoLink(Site.YOUTUBE, path[1])
                    } else null
                }
                "vimeo.com", "player.vimeo.com" -> {
                    val index = path.indexOfFirst { p -> p.isNotEmpty() && p.all { it.isDigit() } }
                    if (index < 0) return null
                    var hash = param("h")
                    if (hash == null && index + 1 < path.size && path[index + 1].all { it.isDigit() || it.lowercaseChar() in 'a'..'f' }) {
                        hash = path[index + 1]
                    }
                    VideoLink(Site.VIMEO, path[index], hash)
                }
                else -> null
            }
        }

        private fun isYouTubeID(text: String): Boolean =
            text.length in 6..20 && text.all { it.isLetterOrDigit() || it == '-' || it == '_' }

        /** "1:30", "1:02:03" like iOS `VideoTime.format`. */
        fun formatTime(seconds: Long): String {
            val s = maxOf(seconds, 0)
            val h = s / 3600
            val m = (s % 3600) / 60
            val sec = s % 60
            return if (h > 0) String.format(Locale.ROOT, "%d:%02d:%02d", h, m, sec)
            else String.format(Locale.ROOT, "%d:%02d", m, sec)
        }
    }
}
