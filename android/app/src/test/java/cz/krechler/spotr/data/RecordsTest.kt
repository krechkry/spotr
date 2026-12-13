package cz.krechler.spotr.data

import cz.krechler.spotr.data.cloudkit.Records
import cz.krechler.spotr.model.ModerationAction
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RecordsTest {
    private fun json(s: String) = Json.parseToJsonElement(s).jsonObject

    @Test fun parsesPublicSpot() {
        val r = json("""
            {"recordName":"spot.0a1b2c3d-0000-4000-8000-000000000001","recordType":"PublicSpot",
             "created":{"timestamp":1765000000000,"userRecordName":"_abc"},
             "fields":{
               "name":{"value":"Letná handrail","type":"STRING"},
               "type":{"value":"rail-down","type":"STRING"},
               "extraTypes":{"value":["box-down"],"type":"STRING_LIST"},
               "photoIDs":{"value":["P1","P2"],"type":"STRING_LIST"},
               "rejectedPhotoIDs":{"value":["P2"],"type":"STRING_LIST"},
               "location":{"value":{"latitude":50.0975,"longitude":14.4205},"type":"LOCATION"},
               "publishedAt":{"value":1765000001000,"type":"TIMESTAMP"},
               "verifiedOnSite":{"value":1,"type":"INT64"},
               "review":{"value":"pending","type":"STRING"},
               "authorName":{"value":"Kuba","type":"STRING"}
             }}""")
        val spot = Records.spot(r)!!
        assertEquals("0A1B2C3D-0000-4000-8000-000000000001", spot.id)
        assertEquals("Letná handrail", spot.name)
        assertEquals(listOf("P1"), spot.photoIDs)
        assertEquals(50.0975, spot.latitude, 1e-9)
        assertEquals(1765000001000, spot.publishedAt)
        assertTrue(spot.verified)
        assertEquals("pending", spot.review)
        assertEquals("u2fk", spot.geohash)
    }

    @Test fun spotWithoutLocationIsSkipped() {
        assertNull(Records.spot(json("""{"recordName":"spot.X","fields":{}}""")))
    }

    @Test fun assetURLGetsFileName() {
        val r = json("""{"recordName":"photo.P1","fields":{
            "spotID":{"value":"abc","type":"STRING"},
            "full":{"value":{"downloadURL":"https://cvws.icloud-content.com/B/x/${'$'}{f}?o=1","size":10},"type":"ASSETID"}}}""")
        val photo = Records.photo(r)!!
        assertEquals("https://cvws.icloud-content.com/B/x/photo.jpg?o=1", photo.fullUrl)
        assertEquals(photo.fullUrl, photo.thumbUrl)
        assertEquals("ABC", photo.spotID)
    }

    @Test fun moderationDecision() {
        val (target, d) = Records.decision(json("""{"recordName":"mod.x","fields":{
            "targetID":{"value":"abc","type":"STRING"},"action":{"value":"reject","type":"STRING"},
            "createdAt":{"value":5,"type":"TIMESTAMP"}}}"""))!!
        assertEquals("ABC", target)
        assertEquals(ModerationAction.REJECT, d.action)
        assertEquals(5L, d.date)
    }
}
