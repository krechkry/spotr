package cz.krechler.spotr.data.cloudkit

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException
import java.util.concurrent.TimeUnit

/**
 * CloudKit Web Services for the public database of `iCloud.cz.krechler.spotr` (REST, JSON).
 * Reading needs only the API token (`ckAPIToken`, limited to this container by Apple).
 * Writing (adding spots, reports) needs a signed in Apple ID (`ckWebAuthToken`), added later.
 */
class CloudKitClient(
    private val apiToken: String,
    private val environment: String = "production",
    private val http: OkHttpClient = defaultHttp,
) {
    class CloudKitException(val code: String, message: String) : IOException("CloudKit $code: $message") {
        val isTemporary: Boolean
            get() = code == "AUTHENTICATION_FAILED" || code == "THROTTLED" || code == "TRY_AGAIN_LATER" ||
                code == "SERVICE_UNAVAILABLE" || code.startsWith("HTTP 5") || code == "HTTP 401"
    }

    private val base = "https://api.apple-cloudkit.com/database/1/$CONTAINER/$environment/public"

    /** One filter of a query (`filterBy`), e.g. `geohash IN [..]`. */
    data class Filter(val field: String, val comparator: String, val value: JsonElement, val type: String)

    /** All records of [recordType] matching [filters] (pages of 200, at most [limit]). */
    suspend fun query(recordType: String, filters: List<Filter>, desiredKeys: List<String>? = null, limit: Int = 3000): List<JsonObject> {
        val result = mutableListOf<JsonObject>()
        var marker: String? = null
        do {
            val body = buildJsonObject {
                put("query", buildJsonObject {
                    put("recordType", recordType)
                    put("filterBy", buildJsonArray {
                        filters.forEach { f ->
                            add(buildJsonObject {
                                put("fieldName", f.field)
                                put("comparator", f.comparator)
                                put("fieldValue", buildJsonObject { put("value", f.value); put("type", f.type) })
                            })
                        }
                    })
                })
                put("resultsLimit", minOf(200, limit - result.size))
                desiredKeys?.let { keys -> put("desiredKeys", JsonArray(keys.map { JsonPrimitive(it) })) }
                marker?.let { put("continuationMarker", it) }
            }
            val response = post("records/query", body)
            response["records"]?.jsonArray?.forEach { r -> (r as? JsonObject)?.let { if (it["serverErrorCode"] == null) result.add(it) } }
            marker = (response["continuationMarker"] as? JsonPrimitive)?.content
        } while (marker != null && result.size < limit)
        return result
    }

    /** Records by name. Missing ones are left out. */
    suspend fun lookup(recordNames: List<String>, desiredKeys: List<String>? = null): List<JsonObject> {
        if (recordNames.isEmpty()) return emptyList()
        val result = mutableListOf<JsonObject>()
        for (chunk in recordNames.chunked(200)) {
            val body = buildJsonObject {
                put("records", JsonArray(chunk.map { n -> buildJsonObject { put("recordName", n) } }))
                desiredKeys?.let { keys -> put("desiredKeys", JsonArray(keys.map { JsonPrimitive(it) })) }
            }
            post("records/lookup", body)["records"]?.jsonArray?.forEach { r ->
                (r as? JsonObject)?.let { if (it["serverErrorCode"] == null) result.add(it) }
            }
        }
        return result
    }

    /**
     * A new API token takes 5 to 10 minutes to reach all Apple servers, until then some calls answer 401
     * AUTHENTICATION_FAILED. So 401 and server hiccups are tried again a few times before giving up.
     */
    private suspend fun post(path: String, body: JsonObject): JsonObject {
        var attempt = 0
        while (true) {
            try {
                return postOnce(path, body)
            } catch (e: CloudKitException) {
                attempt++
                if (attempt >= 3 || !e.isTemporary) throw e
                kotlinx.coroutines.delay(800L * attempt)
            }
        }
    }

    private suspend fun postOnce(path: String, body: JsonObject): JsonObject = withContext(Dispatchers.IO) {
        val url = "$base/$path?ckAPIToken=$apiToken"
        val request = Request.Builder().url(url)
            .post(body.toString().toRequestBody("application/json".toMediaType()))
            .build()
        http.newCall(request).execute().use { response ->
            val text = response.body?.string().orEmpty()
            val json = runCatching { Json.parseToJsonElement(text).jsonObject }.getOrNull()
            if (!response.isSuccessful || json == null) {
                val code = json?.get("serverErrorCode")?.jsonPrimitive?.content ?: "HTTP ${response.code}"
                val reason = json?.get("reason")?.jsonPrimitive?.content ?: text.take(200)
                throw CloudKitException(code, reason)
            }
            json
        }
    }

    companion object {
        const val CONTAINER = "iCloud.cz.krechler.spotr"
        val defaultHttp: OkHttpClient by lazy {
            OkHttpClient.Builder().connectTimeout(15, TimeUnit.SECONDS).readTimeout(30, TimeUnit.SECONDS).build()
        }

        fun stringList(values: List<String>) = JsonArray(values.map { JsonPrimitive(it) })
    }
}
