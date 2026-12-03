package com.achou.giro.data

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.achou.giro.MainActivity
import com.achou.giro.R
import com.achou.giro.model.GeoPoint
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.util.Locale

class PermissionsAndLocationManager(private val context: Context) {
    private val prefs = context.getSharedPreferences("giro_android_prefs_v1", Context.MODE_PRIVATE)
    private val askedLocationKey = "giro_permission_location_asked_v1"
    private val askedNotificationKey = "giro_permission_notification_asked_v1"
    private val cachedLatKey = "giro_cached_lat_v1"
    private val cachedLngKey = "giro_cached_lng_v1"

    private val locationManager = context.getSystemService(Context.LOCATION_SERVICE) as LocationManager

    private val _userCoordinate = MutableStateFlow<GeoPoint?>(null)
    val userCoordinate: StateFlow<GeoPoint?> = _userCoordinate.asStateFlow()

    private var trackingActive = false

    private val listener = object : LocationListener {
        override fun onLocationChanged(location: Location) {
            saveAndEmit(location.latitude, location.longitude)
        }

        @Deprecated("Deprecated in Java")
        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        override fun onProviderEnabled(provider: String) {}
        override fun onProviderDisabled(provider: String) {}
    }

    init {
        prefs.edit().remove(cachedLatKey).remove(cachedLngKey).apply()
        ensureNotificationChannels()
        if (isLocationGranted()) {
            pullLastKnownLocation()
        }
    }

    private fun loadCachedCoordinate(): GeoPoint? {
        if (!prefs.contains(cachedLatKey) || !prefs.contains(cachedLngKey)) return null
        val lat = Double.fromBits(prefs.getLong(cachedLatKey, 0L))
        val lng = Double.fromBits(prefs.getLong(cachedLngKey, 0L))
        return GeoPoint(lat, lng)
    }

    private fun saveAndEmit(lat: Double, lng: Double) {
        _userCoordinate.value = GeoPoint(lat, lng)
    }

    fun isLocationGranted(): Boolean {
        val fine = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    fun isNotificationGranted(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    val hasAskedLocationPermission: Boolean
        get() = prefs.getBoolean(askedLocationKey, false) || isLocationGranted()

    val hasAskedNotificationPermission: Boolean
        get() = prefs.getBoolean(askedNotificationKey, false) || isNotificationGranted()

    fun markLocationPermissionAsked() {
        prefs.edit().putBoolean(askedLocationKey, true).apply()
        if (isLocationGranted()) pullLastKnownLocation()
    }

    fun markNotificationPermissionAsked() {
        prefs.edit().putBoolean(askedNotificationKey, true).apply()
    }

    @SuppressLint("MissingPermission")
    fun pullLastKnownLocation() {
        if (!isLocationGranted()) return
        try {
            val providers = locationManager.getProviders(true)
            var best: Location? = null
            for (provider in providers) {
                val loc = locationManager.getLastKnownLocation(provider) ?: continue
                if (best == null || loc.accuracy < best.accuracy) {
                    best = loc
                }
            }
            if (best != null) {
                saveAndEmit(best.latitude, best.longitude)
            }
        } catch (_: Exception) {
        }
    }

    @SuppressLint("MissingPermission")
    fun startDriverTracking() {
        if (!isLocationGranted() || trackingActive) return
        trackingActive = true
        try {
            if (locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                locationManager.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1500L, 3f, listener)
            }
            if (locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                locationManager.requestLocationUpdates(LocationManager.NETWORK_PROVIDER, 2500L, 5f, listener)
            }
        } catch (_: Exception) {
        }
    }

    fun stopDriverTracking() {
        if (!trackingActive) return
        trackingActive = false
        try {
            locationManager.removeUpdates(listener)
        } catch (_: Exception) {
        }
    }

    suspend fun fetchCurrentAddress(): String? = withContext(Dispatchers.IO) {
        if (!isLocationGranted()) return@withContext null
        pullLastKnownLocation()
        var point = _userCoordinate.value
        if (point == null) {
            val wasTracking = trackingActive
            if (!wasTracking) startDriverTracking()
            point = withTimeoutOrNull(15_000L) { _userCoordinate.filterNotNull().first() }
            if (!wasTracking) stopDriverTracking()
        }
        val currentPoint = point ?: return@withContext null
        try {
            val geocoder = Geocoder(context, Locale("pt", "BR"))
            @Suppress("DEPRECATION")
            val addresses: List<Address>? = geocoder.getFromLocation(currentPoint.lat, currentPoint.lng, 1)
            val place = addresses?.firstOrNull() ?: return@withContext null
            val parts = mutableListOf<String>()
            val street = place.thoroughfare
            val number = place.subThoroughfare
            if (!street.isNullOrBlank()) {
                parts.add(if (!number.isNullOrBlank()) "$street, $number" else street)
            }
            val district = place.subLocality
            if (!district.isNullOrBlank()) parts.add(district)
            val city = place.locality ?: place.subAdminArea
            if (!city.isNullOrBlank()) parts.add(city)
            if (parts.isEmpty()) place.getAddressLine(0) else parts.joinToString(" — ")
        } catch (_: Exception) {
            null
        }
    }

    fun ensureNotificationChannels() {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val onlineChannel = NotificationChannel(
            CHANNEL_ONLINE,
            "Ciclista Online GIRO",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Mantém você disponível para receber novas corridas"
        }
        val rideChannel = NotificationChannel(
            CHANNEL_RIDES,
            "Chamadas de Entrega",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Alertas sonoros e imediatos de novas corridas"
            enableVibration(true)
        }
        manager.createNotificationChannel(onlineChannel)
        manager.createNotificationChannel(rideChannel)
    }

    fun showIncomingRideNotification(storeName: String, fareText: String, kmText: String) {
        if (!isNotificationGranted()) return
        ensureNotificationChannels()
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = PendingIntent.getActivity(
            context,
            102,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_RIDES)
            .setSmallIcon(R.drawable.illo_bike)
            .setContentTitle("Nova entrega · $fareText")
            .setContentText("$storeName ($kmText). Toque para abrir o GIRO e aceitar.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify((System.currentTimeMillis() % 100000).toInt() + 200, notification)
    }

    companion object {
        const val CHANNEL_ONLINE = "giro_online_channel"
        const val CHANNEL_RIDES = "giro_rides_channel"
    }
}
