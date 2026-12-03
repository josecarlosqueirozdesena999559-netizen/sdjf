package com.achou.giro.data

import com.achou.giro.model.AccountRole
import com.achou.giro.model.BackendUserDto
import com.achou.giro.model.LocalAccount
import com.achou.giro.model.RegisterResult
import com.achou.giro.model.RideOffer
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

object GiroBackendService {
    const val BASE_URL = "https://messaging-socks-thin-grammar.trycloudflare.com"

    private suspend fun request(
        path: String,
        method: String = "GET",
        body: JSONObject? = null,
        timeoutMs: Int = 18_000
    ): Pair<Int, String>? = withContext(Dispatchers.IO) {
        var conn: HttpURLConnection? = null
        try {
            val url = URL("$BASE_URL/$path".replace("//api", "/api"))
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = method
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
                setRequestProperty("Accept", "application/json")
                if (body != null) {
                    setRequestProperty("Content-Type", "application/json")
                    doOutput = true
                }
            }
            if (body != null) {
                OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                    writer.write(body.toString())
                }
            }
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val responseText = stream?.use { s ->
                BufferedReader(InputStreamReader(s, Charsets.UTF_8)).readText()
            } ?: ""
            code to responseText
        } catch (_: Exception) {
            null
        } finally {
            conn?.disconnect()
        }
    }

    private fun parseUserDto(obj: JSONObject): BackendUserDto = BackendUserDto(
        id = obj.optInt("id"),
        role = obj.optString("role"),
        fullName = obj.optString("full_name").ifBlank { null },
        storeName = obj.optString("store_name").ifBlank { null },
        storeAddress = obj.optString("store_address").ifBlank { null },
        cpf = obj.optString("cpf").ifBlank { null },
        contact = obj.optString("contact").ifBlank { null },
        email = obj.optString("email").ifBlank { null },
        bikeType = obj.optString("bike_type").ifBlank { null },
        bikeColor = obj.optString("bike_color").ifBlank { null },
        verificationStatus = obj.optString("verification_status").ifBlank { null },
        rejectionReason = obj.optString("rejection_reason").ifBlank { null },
        blockedUntil = obj.optString("blocked_until").ifBlank { null }
    )

    suspend fun validateField(type: String, value: String, role: String): Pair<Boolean, String?> {
        val payload = JSONObject().apply {
            put("type", type)
            put("value", value)
            put("role", role)
        }
        val (status, raw) = request("api/auth/validate", "POST", payload) ?: return true to null
        if (status in 200..299) return true to null
        val err = try { JSONObject(raw).optString("error").ifBlank { null } } catch (_: Exception) { null }
        return false to (err ?: "Valor inválido.")
    }

    suspend fun registerAccount(account: LocalAccount): RegisterResult {
        val cleanDigits = account.document.filter { it.isDigit() }
        val payload = JSONObject().apply {
            put("role", account.role.raw)
            put("full_name", account.name)
            put("cpf", cleanDigits)
            put("contact", account.contact)
            put("email", account.contact.lowercase())
            put("password", account.password)
            put("lgpd_consent", true)
            account.storeName?.let { put("store_name", it) }
            account.storeAddress?.let { put("store_address", it) }
            account.bikeType?.let { put("bike_type", it) }
            account.bikeColor?.let { put("bike_color", it) }
            account.bikePhotoBase64?.let { put("bike_photo_base64", it) }
            account.facialPhotoBase64?.let { put("facial_photo_base64", it) }
        }

        val (status, raw) = request("api/auth/register", "POST", payload, timeoutMs = 35_000)
            ?: return RegisterResult.Offline

        return try {
            val json = JSONObject(raw)
            if (status in 200..299 && json.has("user")) {
                RegisterResult.Synced(parseUserDto(json.getJSONObject("user")))
            } else {
                RegisterResult.Rejected(json.optString("error").ifBlank { "Não foi possível validar o cadastro." })
            }
        } catch (_: Exception) {
            RegisterResult.Offline
        }
    }

    suspend fun loginAccount(contact: String, password: String): BackendUserDto? {
        val payload = JSONObject().apply {
            put("contact", contact)
            put("email", contact.lowercase())
            put("password", password)
        }
        val (status, raw) = request("api/auth/login", "POST", payload) ?: return null
        if (status !in 200..299) return null
        return try {
            val json = JSONObject(raw)
            if (json.has("user")) parseUserDto(json.getJSONObject("user")) else null
        } catch (_: Exception) {
            null
        }
    }

    suspend fun fetchVerificationStatus(userId: Int?, contact: String): BackendUserDto? {
        val query = if (userId != null) {
            "id=$userId"
        } else {
            "contact=${URLEncoder.encode(contact, "UTF-8")}"
        }
        val (status, raw) = request("api/auth/status?$query", "GET") ?: return null
        if (status !in 200..299) return null
        return try {
            val json = JSONObject(raw)
            if (json.has("user")) parseUserDto(json.getJSONObject("user")) else null
        } catch (_: Exception) {
            null
        }
    }

    suspend fun setDriverOnline(
        driverId: String,
        name: String,
        bikeModel: String,
        lat: Double,
        lng: Double
    ): Boolean {
        val payload = JSONObject().apply {
            put("driverId", driverId)
            put("name", name)
            put("bikeModel", bikeModel)
            put("lat", lat)
            put("lng", lng)
        }
        val (status, raw) = request("api/driver/online", "POST", payload, timeoutMs = 10_000) ?: return false
        if (status !in 200..299) return false
        return try { JSONObject(raw).optBoolean("ok", true) } catch (_: Exception) { true }
    }

    suspend fun setDriverOffline(driverId: String) {
        val payload = JSONObject().apply { put("driverId", driverId) }
        request("api/driver/offline", "POST", payload, timeoutMs = 8_000)
    }

    suspend fun pollRideOffer(driverId: String, lat: Double?, lng: Double?): RideOffer? {
        val sb = StringBuilder("api/driver/poll-offer?driverId=")
            .append(URLEncoder.encode(driverId, "UTF-8"))
        if (lat != null && lng != null) {
            sb.append("&lat=").append(lat).append("&lng=").append(lng)
        }
        val (status, raw) = request(sb.toString(), "GET", timeoutMs = 10_000) ?: return null
        if (status !in 200..299) return null
        return try {
            val root = JSONObject(raw)
            if (root.isNull("offer")) return null
            val o = root.getJSONObject("offer")
            val pickupArr: JSONArray? = o.optJSONArray("pickup")
            val dropoffArr: JSONArray? = o.optJSONArray("dropoff")
            RideOffer(
                deliveryId = o.optString("deliveryId"),
                code = o.optString("code").ifBlank { null },
                storeName = o.optString("storeName"),
                clientName = o.optString("clientName"),
                clientWhatsapp = o.optString("clientWhatsapp").ifBlank { null },
                pickupAddr = o.optString("pickupAddr"),
                dropoffAddr = o.optString("dropoffAddr"),
                pickupLng = pickupArr?.optDouble(0),
                pickupLat = pickupArr?.optDouble(1),
                dropoffLng = dropoffArr?.optDouble(0),
                dropoffLat = dropoffArr?.optDouble(1),
                km = o.optDouble("km", 1.0),
                value = o.optDouble("value", 6.0),
                payment = o.optString("payment", "Pix"),
                status = o.optString("status", "searching")
            )
        } catch (_: Exception) {
            null
        }
    }

    suspend fun acceptRideOffer(driverId: String, deliveryId: String): Boolean {
        val payload = JSONObject().apply {
            put("driverId", driverId)
            put("deliveryId", deliveryId)
        }
        val (status, _) = request("api/driver/accept-delivery", "POST", payload, timeoutMs = 10_000) ?: return false
        return status in 200..299
    }

    suspend fun declineRideOffer(driverId: String, deliveryId: String) {
        val payload = JSONObject().apply {
            put("driverId", driverId)
            put("deliveryId", deliveryId)
        }
        request("api/driver/decline-delivery", "POST", payload, timeoutMs = 8_000)
    }

    suspend fun updateDeliveryStage(deliveryId: String, status: String, code: String? = null): String? {
        val payload = JSONObject().apply {
            put("deliveryId", deliveryId)
            put("status", status)
            if (!code.isNullOrBlank()) put("code", code)
        }
        val (httpStatus, raw) = request("api/driver/delivery-status", "POST", payload, timeoutMs = 10_000)
            ?: return "Não foi possível conectar ao servidor."
        if (httpStatus in 200..299) return null
        return try {
            JSONObject(raw).optString("error").ifBlank { "Erro ao atualizar corrida." }
        } catch (_: Exception) {
            "Erro ao atualizar corrida."
        }
    }
}
