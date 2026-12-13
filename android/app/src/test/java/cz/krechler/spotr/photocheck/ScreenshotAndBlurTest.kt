package cz.krechler.spotr.photocheck

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ScreenshotHintTest {
    @Test fun iPhoneUserComment() {
        assertTrue(ScreenshotHint.isScreenshot("Screenshot", null, 1179, 2556))
        assertTrue(ScreenshotHint.isScreenshot("screenshot", "Apple", 4032, 3024))
    }

    @Test fun androidFileName() {
        assertTrue(ScreenshotHint.isScreenshot(null, null, 1080, 2400, fileName = "Screenshot_20261213-101500_Spotr.png"))
        assertTrue(ScreenshotHint.isScreenshot(null, null, 900, 900, fileName = "screenshot.jpg"))
    }

    @Test fun displaySizeWithoutCamera() {
        assertTrue(ScreenshotHint.isScreenshot(null, null, 1080, 1920))
        // Landscape counts the same.
        assertTrue(ScreenshotHint.isScreenshot(null, "", 2400, 1080))
        assertTrue(ScreenshotHint.isScreenshot(null, null, 1344, 2992))
        // A camera make wins: a phone photo of that size is a photo.
        assertFalse(ScreenshotHint.isScreenshot(null, "Google", 1080, 2400))
        assertFalse(ScreenshotHint.isScreenshot(null, null, 4032, 3024))
    }

    @Test fun tallPngWithoutCamera() {
        assertTrue(ScreenshotHint.isScreenshot(null, null, 1000, 2000, mimeType = "image/png"))
        assertFalse(ScreenshotHint.isScreenshot(null, null, 1000, 2000, mimeType = "image/jpeg"))
        assertFalse(ScreenshotHint.isScreenshot(null, null, 1200, 900, mimeType = "image/png"))
    }

    @Test fun origin() {
        assertEquals(PhotoOrigin.CAMERA, PhotoOrigin.classify(null, "samsung", "SM-S921B", true, 4000, 3000))
        assertEquals(PhotoOrigin.CAMERA, PhotoOrigin.classify(null, null, null, true, 4000, 3000))
        assertEquals(PhotoOrigin.NO_CAMERA, PhotoOrigin.classify(null, null, " ", false, 1600, 1200))
        assertEquals(PhotoOrigin.SCREENSHOT, PhotoOrigin.classify(null, null, null, false, 1080, 2340))
    }
}

class OnSiteCheckTest {
    @Test fun distances() {
        // About 111 m per 0.001 degree of latitude.
        val d = OnSiteCheck.distance(50.0, 14.0, 50.001, 14.0)
        assertEquals(111.2, d, 0.5)
        assertEquals(OnSiteCheck.Result.ON_SITE, OnSiteCheck.classify(50.001 to 14.0, 50.0, 14.0))
        assertEquals(OnSiteCheck.Result.NEARBY, OnSiteCheck.classify(50.005 to 14.0, 50.0, 14.0))
        assertEquals(OnSiteCheck.Result.FAR, OnSiteCheck.classify(50.02 to 14.0, 50.0, 14.0))
        assertEquals(OnSiteCheck.Result.NO_LOCATION, OnSiteCheck.classify(null, 50.0, 14.0))
        assertTrue(OnSiteCheck.isVerified(listOf(null, 50.0005 to 14.0), 50.0, 14.0))
        assertFalse(OnSiteCheck.isVerified(listOf(null), 50.0, 14.0))
    }
}

class PublicPhotoSpecTest {
    @Test fun sizesLikeIOS() {
        assertEquals(1200, PublicPhotoSpec.FULL_SIZE)
        assertEquals(300, PublicPhotoSpec.THUMB_SIZE)
        assertEquals(72, PublicPhotoSpec.FULL_QUALITY)
        assertEquals(1200 to 900, PublicPhotoSpec.fitted(4000, 3000, 1200))
        assertEquals(225 to 300, PublicPhotoSpec.fitted(3000, 4000, 300))
        // Never bigger than the original.
        assertEquals(800 to 600, PublicPhotoSpec.fitted(800, 600, 1200))
    }

    @Test fun sampleSizeKeepsEnoughPixels() {
        assertEquals(2, PublicPhotoSpec.sampleSize(4000, 3000, 1200))
        assertEquals(1, PublicPhotoSpec.sampleSize(2000, 1500, 1200))
        assertEquals(8, PublicPhotoSpec.sampleSize(12000, 9000, 1200))
        val s = PublicPhotoSpec.sampleSize(12000, 9000, 1200)
        assertTrue(12000 / s >= 1200)
    }

    @Test fun idsLikeIOS() {
        val id = PublicPhotoSpec.newID()
        assertTrue(id.matches(Regex("[0-9A-F]{8}-[0-9A-F]{4}-4[0-9A-F]{3}-[89AB][0-9A-F]{3}-[0-9A-F]{12}")))
        assertNotEquals(id, PublicPhotoSpec.newID())
    }
}

class FaceBlurTest {
    @Test fun paddingLikeIOS() {
        val r = FaceBlur.regions(listOf(NormRect(0.4, 0.4, 0.6, 0.6))).single()
        assertEquals(0.31, r.left, 1e-9)
        assertEquals(0.69, r.bottom, 1e-9)
        assertEquals(4, FaceBlur.blockSize(10, 12))
        assertEquals(20, FaceBlur.blockSize(120, 90))
    }

    private fun checker(w: Int, h: Int) = IntArray(w * h) { i ->
        val x = i % w; val y = i / w
        if ((x + y) % 2 == 0) 0xFFFFFFFF.toInt() else 0xFF000000.toInt()
    }

    @Test fun blursOnlyTheFace() {
        val w = 100; val h = 80
        val pixels = checker(w, h)
        val before = pixels.copyOf()
        val done = FaceBlur.blurPixels(pixels, w, h, listOf(NormRect(0.4, 0.4, 0.6, 0.6)))
        assertEquals(1, done)
        // Outside untouched.
        for (y in 0 until h) for (x in 0 until w) {
            val inside = x in 40 until 60 && y in 32 until 48
            if (!inside) assertEquals("($x, $y)", before[y * w + x], pixels[y * w + x])
        }
        // Inside the checkerboard is gone: neighbours are (almost) the same grey.
        val a = pixels[40 * w + 50] and 0xFF
        val b = pixels[40 * w + 51] and 0xFF
        assertTrue("$a vs $b", kotlin.math.abs(a - b) < 20)
        assertTrue(a in 60..200)
    }

    @Test fun flatColorStaysFlat() {
        val w = 50; val h = 50
        val color = 0xFF336699.toInt()
        val pixels = IntArray(w * h) { color }
        FaceBlur.blurPixels(pixels, w, h, listOf(NormRect(0.0, 0.0, 1.0, 1.0)))
        assertTrue(pixels.all { it == color })
    }

    @Test fun nothingToBlur() {
        val pixels = checker(10, 10)
        assertEquals(0, FaceBlur.blurPixels(pixels, 10, 10, emptyList()))
        assertEquals(0, FaceBlur.blurPixels(pixels, 10, 10, listOf(NormRect(1.2, 1.2, 1.5, 1.5))))
    }
}
