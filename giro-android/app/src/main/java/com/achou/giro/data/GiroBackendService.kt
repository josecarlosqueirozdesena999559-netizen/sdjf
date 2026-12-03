package com.achou.giro.data

import com.achou.giro.BuildConfig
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
    val BASE_URL: String = BuildConfig.GIRO_API_BASE_URL.trimEnd('/')
    @Volatile private var authToken: String? = null

    fun logout() { authToken = null }

    private suspend fun request(
        path: String,
        method: String = "GET",
        body: JSONObject? = null,
        timeoutMs: Int = 18_000
    ): Pair<Int, String>? = withContext(Dispatchers.IO) {
        var conn: HttpURLConnection? = null
        try {
            val url = URL("$BASE_URL/${path.trimStart('/')}")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = method
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
                setRequestProperty("Accept", "application/json")
                if (body != null) {
                    setRequestProperty("Content-Type", "application/json")
                    doOutput = true
                }
                authToken?.let { setRequestProperty("Authorization", "Bearer $it") }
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
        blockedUntil = obj.optString("blocked_until").ifBlank { null },
        rating = if (obj.has("rating") && !obj.isNull("rating")) obj.optDouble("rating") else null
    )

    suspend fun fetchPublicMapboxToken(): String? {
        val (status, raw) = request("api/config/public", "GET", timeoutMs = 10_000) ?: return null
        if (status !in 200..299) return null
        return try {
            JSONObject(raw).optString("mapboxToken").ifBlank { null }
        } catch (_: Exception) {
            null
        }
    }

    suspend fun validateField(type: String, value: String, role: String): Pair<Boolean, String?> {
        val payload = JSONObject().apply {
            put("type", type)
            put("value", value)
            put("role", role)
        }
        val (status, raw) = request("api/auth/validate", "POST", payload)
            ?: return false to "Sem conexão com o servidor. Confira se o Docker está ativo e tente novamente."
        if (status in 200..299) return true to null
        val err = try { JSONObject(raw).optString("error").ifBlank { null } } catch (_: Exception) { null }
        return false to (err ?: "Valor inválido.")
    }

    suspend fun registerAccount(account: LocalAccount): RegisterResult {
        val cleanDigits = account.document.filter { it.isDigit() }
        val payload = JSONObject().apply {
            put("role", account.role.raw)
            put("fullName", account.name)
            put("document", cleanDigits)
            put("contact", account.contact)
            put("email", account.contact.lowercase())
            put("password", account.password)
            put("lgpdConsent", true)
            account.storeName?.let { put("storeName", it) }
            account.storeAddress?.let { put("storeAddress", it) }
            account.bikeType?.let { put("bikeType", it) }
            account.bikeColor?.let { put("bikeColor", it) }
            account.bikePhotoBase64?.let { put("transportPhotoBase64", it) }
            account.facialPhotoBase64?.let { put("facialPhotoBase64", it) }
        }

        val (status, raw) = request("api/auth/register", "POST", payload, timeoutMs = 35_000)
            ?: return RegisterResult.Offline

        return try {
            val json = JSONObject(raw)
            if (status in 200..299 && json.has("user")) {
                authToken = json.optString("token").ifBlank { null }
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
            if (!json.has("user")) return null
            authToken = json.optString("token").ifBlank { null }
            parseUserDto(json.getJSONObject("user"))
        } catch (_: Exception) {
            null
        }
    }

    suspend fun fetchMyDeliveries(): List<com.achou.giro.model.DriverRideRecord> {
        val (status, raw) = request("api/deliveries/mine", "GET") ?: return emptyList()
        if (status !in 200..299) return emptyList()
        return try {
            val rows = JSONObject(raw).optJSONArray("deliveries") ?: return emptyList()
            (0 until rows.length()).mapNotNull { i ->
                val d = rows.optJSONObject(i) ?: return@mapNotNull null
                val state = when (d.optString("status")) {
                    "delivered" -> com.achou.giro.model.DriverRideStatus.COMPLETED
                    "cancelled_by_driver" -> com.achou.giro.model.DriverRideStatus.CANCELLED_BY_DRIVER
                    else -> com.achou.giro.model.DriverRideStatus.CANCELLED_BY_USER
                }
                com.achou.giro.model.DriverRideRecord(
                    id = d.optString("deliveryId"), code = d.optString("code"),
                    storeName = d.optString("storeName"), pickupAddress = d.optString("pickupAddr"),
                    clientName = d.optString("clientName"), dropoffAddress = d.optString("dropoffAddr"),
                    distanceKm = d.optDouble("km"), value = d.optDouble("value"),
                    payment = d.optString("payment"), dateText = d.optLong("createdAt").toString(), status = state
                )
            }
        } catch (_: Exception) { emptyList() }
    }

    suspend fun fetchStoreHistory(): List<com.achou.giro.model.StoreDeliveryRecord> {
        val (status, raw) = request("api/deliveries/mine", "GET") ?: return emptyList()
        if (status !in 200..299) return emptyList()
        return try {
            val rows = JSONObject(raw).optJSONArray("deliveries") ?: return emptyList()
            (0 until rows.length()).mapNotNull { i ->
                val d = rows.optJSONObject(i) ?: return@mapNotNull null
                com.achou.giro.model.StoreDeliveryRecord(
                    id = d.optString("deliveryId"), code = d.optString("code"),
                    clientName = d.optString("clientName"), clientWhatsapp = d.optString("clientWhatsapp"),
                    address = d.optString("dropoffAddr"), payment = d.optString("payment"),
                    value = d.optDouble("value"), distanceKm = d.optDouble("km"),
                    riderName = d.optString("riderName"), dateText = d.optLong("createdAt").toString(),
                    status = if (d.optString("status") == "delivered") com.achou.giro.model.StoreDeliveryStatus.ENTREGUE else com.achou.giro.model.StoreDeliveryStatus.EM_ROTA
                )
            }
        } catch (_: Exception) { emptyList() }
    }

    suspend fun updateProfile(name: String, storeName: String?, storeAddress: String?, bikeModel: String?): BackendUserDto? {
        val body = JSONObject().apply {
            put("name", name); put("storeName", storeName ?: ""); put("storeAddress", storeAddress ?: ""); put("bikeModel", bikeModel ?: "")
        }
        val (status, raw) = request("api/profile", "PATCH", body) ?: return null
        if (status !in 200..299) return null
        return try { parseUserDto(JSONObject(raw).getJSONObject("user")) } catch (_: Exception) { null }
    }

    suspend fun changePassword(current: String, next: String): Pair<Boolean, String?> {
        val body = JSONObject().apply { put("currentPassword", current); put("newPassword", next) }
        val (status, raw) = request("api/auth/change-password", "POST", body) ?: return false to "Server unavailable."
        if (status in 200..299) return true to null
        val message = try { JSONObject(raw).optString("error").ifBlank { "Password update failed." } } catch (_: Exception) { "Password update failed." }
        return false to message
    }

    suspend fun deleteAccount(): Boolean {
        val (status, _) = request("api/lgpd/me", "DELETE") ?: return false
        return status in 200..299
    }

    suspend fun fetchVerificationStatus(userId: Int?, contact: String): BackendUserDto? {
        val (status, raw) = request("api/auth/status", "GET") ?: return null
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

    data class StoreDeliveryRemoteState(
        val deliveryId: String,
        val code: String,
        val status: String,
        val driverName: String?,
        val driverBikeModel: String?,
        val driverRating: String?,
        val driverLat: Double?,
        val driverLng: Double?,
        val value: Double,
        val distanceKm: Double,
        val driverRatingCount: Int
    )

    suspend fun createStoreDelivery(
        storeName: String,
        pickupAddr: String,
        clientName: String,
        clientWhatsapp: String,
        dropoffAddr: String,
        payment: String,
        lat: Double,
        lng: Double
    ): StoreDeliveryRemoteState? {
        val payload = JSONObject().apply {
            put("storeName", storeName)
            put("pickupAddr", pickupAddr)
            put("clientName", clientName)
            put("clientWhatsapp", clientWhatsapp)
            put("dropoffAddr", dropoffAddr)
            put("payment", payment)
            put("lat", lat)
            put("lng", lng)
        }
        val (status, raw) = request("api/store/deliveries", "POST", payload, timeoutMs = 12_000) ?: return null
        if (status !in 200..299) return null
        return parseStoreState(raw)
    }

    suspend fun pollStoreDelivery(deliveryId: String): StoreDeliveryRemoteState? {
        val encoded = URLEncoder.encode(deliveryId, "UTF-8")
        val (status, raw) = request("api/store/deliveries/$encoded", "GET", timeoutMs = 10_000) ?: return null
        if (status !in 200..299) return null
        return parseStoreState(raw)
    }

    suspend fun cancelStoreDelivery(deliveryId: String) {
        val encoded = URLEncoder.encode(deliveryId, "UTF-8")
        request("api/store/deliveries/$encoded/cancel", "POST", JSONObject(), timeoutMs = 8_000)
    }

    private fun parseStoreState(raw: String): StoreDeliveryRemoteState? {
        return try {
            val d = JSONObject(raw).optJSONObject("delivery") ?: return null
            val drv = d.optJSONObject("driver")
            StoreDeliveryRemoteState(
                deliveryId = d.optString("deliveryId"),
                code = d.optString("code"),
                status = d.optString("status", "searching"),
                driverName = drv?.optString("name")?.ifBlank { null },
                driverBikeModel = drv?.optString("bikeModel")?.ifBlank { null },
                driverRating = drv?.optString("rating")?.ifBlank { null },
                driverLat = if (drv != null && drv.has("lat")) drv.optDouble("lat") else null,
                driverLng = if (drv != null && drv.has("lng")) drv.optDouble("lng") else null,
                value = d.optDouble("value", 0.0),
                distanceKm = d.optDouble("km", 0.0),
                driverRatingCount = drv?.optInt("ratingCount", 0) ?: 0
            )
        } catch (_: Exception) {
            null
        }
    }
}
