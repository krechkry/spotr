package cz.krechler.spotr.ui.card

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Cases from iOS `VideoLink` and `VideoTime.format`. */
class VideoLinkTest {
    @Test fun youTube() {
        val link = VideoLink.parse("youtu.be/dQw4w9WgXcQ?t=42")!!
        assertEquals(VideoLink.Site.YOUTUBE, link.site)
        assertEquals("https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=95s", link.url(95))
        assertEquals("https://www.youtube.com/watch?v=dQw4w9WgXcQ", link.url(0))
        assertEquals("dQw4w9WgXcQ", VideoLink.parse("https://www.youtube.com/watch?v=dQw4w9WgXcQ&list=x")!!.id)
        assertEquals("dQw4w9WgXcQ", VideoLink.parse("https://m.youtube.com/shorts/dQw4w9WgXcQ")!!.id)
        assertNull(VideoLink.parse("https://www.youtube.com/channel/abc"))
    }

    @Test fun vimeo() {
        assertEquals("https://vimeo.com/76979871#t=95s", VideoLink.parse("https://vimeo.com/76979871")!!.url(95))
        assertEquals("https://vimeo.com/123/abcdef", VideoLink.parse("vimeo.com/123/abcdef")!!.url(0))
        assertEquals("https://vimeo.com/123/ff00", VideoLink.parse("https://player.vimeo.com/video/123?h=ff00")!!.url(0))
        assertNull(VideoLink.parse("https://vimeo.com/channels/staff"))
    }

    @Test fun otherSites() {
        assertNull(VideoLink.parse(""))
        assertNull(VideoLink.parse("https://instagram.com/p/abc"))
        assertNull(VideoLink.parse("not a link"))
    }

    @Test fun time() {
        assertEquals("0:00", VideoLink.formatTime(0))
        assertEquals("1:35", VideoLink.formatTime(95))
        assertEquals("1:02:03", VideoLink.formatTime(3723))
    }
}
