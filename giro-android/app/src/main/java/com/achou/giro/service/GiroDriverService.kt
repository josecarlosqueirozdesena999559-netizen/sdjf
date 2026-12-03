package com.achou.giro.service

import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.IBinder
import androidx.core.app.NotificationCompat
import com.achou.giro.MainActivity
import com.achou.giro.R
import com.achou.giro.data.PermissionsAndLocationManager

class GiroDriverService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        PermissionsAndLocationManager(this).ensureNotificationChannels()
        val openIntent = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = PendingIntent.getActivity(
            this,
            101,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, PermissionsAndLocationManager.CHANNEL_ONLINE)
            .setSmallIcon(R.drawable.illo_bike)
            .setContentTitle("Você está online no GIRO")
            .setContentText("Aguardando chamadas de entregas próximas. Toque para voltar ao mapa.")
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pending)
            .build()

        startForeground(1001, notification)
        return START_STICKY
    }

    companion object {
        fun start(context: Context) {
            try {
                context.startForegroundService(Intent(context, GiroDriverService::class.java))
            } catch (_: Exception) {
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, GiroDriverService::class.java))
            } catch (_: Exception) {
            }
        }
    }
}
