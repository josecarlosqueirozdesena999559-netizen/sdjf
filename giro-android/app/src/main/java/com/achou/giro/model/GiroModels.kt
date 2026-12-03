package com.achou.giro.model

import android.graphics.Bitmap
import org.json.JSONArray
import org.json.JSONObject

enum class AccountRole(
    val raw: String,
    val title: String,
    val subtitle: String
) {
    CYCLIST(
        raw = "cyclist",
        title = "Ciclista",
        subtitle = "Faça entregas locais de bike com 100% do valor"
    ),
    STORE(
        raw = "store",
        title = "Loja ou comércio",
        subtitle = "Chame ciclistas para entregar pedidos da sua loja"
    );

    companion object {
        fun fromRaw(raw: String?): AccountRole =
            if (raw == "store") STORE else CYCLIST
    }
}

enum class VerificationStatus(val raw: String, val label: String) {
    PENDING_ANALYSIS("em_analise", "Em análise"),
    APPROVED("aprovado", "Aprovado"),
    REJECTED("reprovado", "Reprovado");

    companion object {
        fun fromRaw(raw: String?): VerificationStatus = when (raw) {
            "aprovado" -> APPROVED
            "reprovado" -> REJECTED
            else -> PENDING_ANALYSIS
        }
    }
}

enum class BikeType(val label: String, val subtitle: String) {
    URBANA("Bicicleta urbana", "Passeio, aro 26/29 para ruas da cidade"),
    MTB("Mountain Bike (MTB)", "Suspensão e pneus reforçados"),
    SPEED("Speed / Road", "Leve e rápida para trechos longos"),
    ELETRICA("Bicicleta elétrica (E-bike)", "Assistência elétrica no pedal"),
    CARGUEIRA("Cargueira / Dobrável", "Com bagageiro ou quadro compacto")
}

data class BikeColorOption(val name: String, val hex: Long) {
    companion object {
        val presets = listOf(
            BikeColorOption("Preta", 0xFF1F2421),
            BikeColorOption("Branca", 0xFFF4F6F4),
            BikeColorOption("Prata", 0xFF9CA3AF),
            BikeColorOption("Azul", 0xFF3B82F6),
            BikeColorOption("Vermelha", 0xFFEF4444),
            BikeColorOption("Verde", 0xFF22C55E),
            BikeColorOption("Amarela", 0xFFEAB308),
            BikeColorOption("Laranja", 0xFFF97316)
        )
    }
}

sealed class AuthRoute {
    data object Welcome : AuthRoute()
    data object LoginContact : AuthRoute()
    data object LoginPassword : AuthRoute()
    data object RegisterRole : AuthRoute()
    data object RegisterStoreName : AuthRoute()
    data object RegisterName : AuthRoute()
    data object RegisterDocument : AuthRoute()
    data object RegisterBikeType : AuthRoute()
    data object RegisterBikeColor : AuthRoute()
    data object RegisterBikePhoto : AuthRoute()
    data object RegisterFacialPhoto : AuthRoute()
    data object RegisterStoreAddress : AuthRoute()
    data object RegisterContact : AuthRoute()
    data object RegisterPassword : AuthRoute()
    data object AnalysisPending : AuthRoute()
    data class PermissionLocation(val isNewAccount: Boolean) : AuthRoute()
    data class PermissionNotifications(val isNewAccount: Boolean) : AuthRoute()
    data object StoreHome : AuthRoute()
    data object DriverHome : AuthRoute()
}

data class GeoPoint(val lat: Double, val lng: Double)

data class LocalAccount(
    val id: String,
    val role: AccountRole,
    val name: String,
    val storeName: String? = null,
    val document: String,
    val storeAddress: String? = null,
    val contact: String,
    val password: String,
    val bikeType: String? = null,
    val bikeColor: String? = null,
    val verificationStatus: VerificationStatus = VerificationStatus.APPROVED,
    val rejectionReason: String? = null,
    val blockedUntilIso: String? = null,
    val backendUserId: Int? = null,
    val rating: Double? = null,
    val bikePhotoBase64: String? = null,
    val facialPhotoBase64: String? = null
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("role", role.raw)
        put("name", name)
        put("storeName", storeName)
        put("document", document)
        put("storeAddress", storeAddress)
        put("contact", contact)
        put("password", password)
        put("bikeType", bikeType)
        put("bikeColor", bikeColor)
        put("verificationStatus", verificationStatus.raw)
        put("rejectionReason", rejectionReason)
        put("blockedUntilIso", blockedUntilIso)
        if (backendUserId != null) put("backendUserId", backendUserId)
    }

    companion object {
        fun fromJson(obj: JSONObject): LocalAccount = LocalAccount(
            id = obj.optString("id"),
            role = AccountRole.fromRaw(obj.optString("role")),
            name = obj.optString("name"),
            storeName = obj.optString("storeName").ifBlank { null },
            document = obj.optString("document"),
            storeAddress = obj.optString("storeAddress").ifBlank { null },
            contact = obj.optString("contact"),
            password = obj.optString("password"),
            bikeType = obj.optString("bikeType").ifBlank { null },
            bikeColor = obj.optString("bikeColor").ifBlank { null },
            verificationStatus = VerificationStatus.fromRaw(obj.optString("verificationStatus")),
            rejectionReason = obj.optString("rejectionReason").ifBlank { null },
            blockedUntilIso = obj.optString("blockedUntilIso").ifBlank { null },
            backendUserId = if (obj.has("backendUserId") && !obj.isNull("backendUserId")) obj.getInt("backendUserId") else null
        )
    }
}

data class BackendUserDto(
    val id: Int,
    val role: String,
    val fullName: String?,
    val storeName: String?,
    val storeAddress: String?,
    val cpf: String?,
    val contact: String?,
    val email: String?,
    val bikeType: String?,
    val bikeColor: String?,
    val verificationStatus: String?,
    val rejectionReason: String?,
    val blockedUntil: String?,
    val rating: Double?
)

sealed class RegisterResult {
    data class Synced(val user: BackendUserDto) : RegisterResult()
    data class Rejected(val message: String) : RegisterResult()
    data object Offline : RegisterResult()
}

data class RideOffer(
    val deliveryId: String,
    val code: String?,
    val storeName: String,
    val clientName: String,
    val clientWhatsapp: String?,
    val pickupAddr: String,
    val dropoffAddr: String,
    val pickupLat: Double?,
    val pickupLng: Double?,
    val dropoffLat: Double?,
    val dropoffLng: Double?,
    val km: Double,
    val value: Double,
    val payment: String,
    val status: String
) {
    val pickupPoint: GeoPoint?
        get() = if (pickupLat != null && pickupLng != null) GeoPoint(pickupLat, pickupLng) else null

    val dropoffPoint: GeoPoint?
        get() = if (dropoffLat != null && dropoffLng != null) GeoPoint(dropoffLat, dropoffLng) else null
}

enum class StoreDeliveryPhase {
    IDLE, COMPOSING, SEARCHING, COMING_TO_STORE, ARRIVED_AT_STORE, OUT_FOR_DELIVERY, DELIVERED
}

enum class StoreDeliveryStatus(val raw: String, val label: String) {
    EM_ROTA("em_rota", "Em rota"),
    ENTREGUE("entregue", "Entregue");

    companion object {
        fun fromRaw(raw: String?): StoreDeliveryStatus =
            if (raw == "entregue") ENTREGUE else EM_ROTA
    }
}

data class StoreDeliveryRecord(
    val id: String,
    val code: String,
    val clientName: String,
    val clientWhatsapp: String,
    val address: String,
    val payment: String,
    val value: Double,
    val distanceKm: Double,
    val riderName: String,
    val dateText: String,
    val status: StoreDeliveryStatus
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("code", code)
        put("clientName", clientName)
        put("clientWhatsapp", clientWhatsapp)
        put("address", address)
        put("payment", payment)
        put("value", value)
        put("distanceKm", distanceKm)
        put("riderName", riderName)
        put("dateText", dateText)
        put("status", status.raw)
    }

    companion object {
        fun fromJson(obj: JSONObject): StoreDeliveryRecord = StoreDeliveryRecord(
            id = obj.optString("id"),
            code = obj.optString("code"),
            clientName = obj.optString("clientName"),
            clientWhatsapp = obj.optString("clientWhatsapp"),
            address = obj.optString("address"),
            payment = obj.optString("payment"),
            value = obj.optDouble("value", 6.0),
            distanceKm = obj.optDouble("distanceKm", 1.3),
            riderName = obj.optString("riderName"),
            dateText = obj.optString("dateText"),
            status = StoreDeliveryStatus.fromRaw(obj.optString("status"))
        )

        fun decodeList(raw: String?): List<StoreDeliveryRecord> {
            if (raw.isNullOrBlank()) return emptyList()
            return try {
                val arr = JSONArray(raw)
                (0 until arr.length()).map { fromJson(arr.getJSONObject(it)) }
            } catch (_: Exception) {
                emptyList()
            }
        }

        fun encodeList(list: List<StoreDeliveryRecord>): String {
            val arr = JSONArray()
            list.forEach { arr.put(it.toJson()) }
            return arr.toString()
        }
    }
}

enum class DriverRideStatus(val label: String) {
    COMPLETED("Concluída"),
    CANCELLED_BY_USER("Cancelada pelo cliente"),
    CANCELLED_BY_DRIVER("Cancelada por você");

    val isCancelled: Boolean get() = this != COMPLETED
}

data class DriverRideRecord(
    val id: String,
    val code: String,
    val storeName: String,
    val pickupAddress: String,
    val clientName: String,
    val dropoffAddress: String,
    val distanceKm: Double,
    val value: Double,
    val payment: String,
    val dateText: String,
    val status: DriverRideStatus
)
