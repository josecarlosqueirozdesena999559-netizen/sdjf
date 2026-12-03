package com.achou.giro.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.speech.tts.TextToSpeech
import com.achou.giro.R
import java.util.Locale

class GiroVoiceNavigator(private val context: Context) {
    private val prefs = context.getSharedPreferences("giro_android_prefs_v1", Context.MODE_PRIVATE)
    private val voiceKey = "giro_driver_voice_nav_enabled_v1"

    var isVoiceEnabled: Boolean = if (prefs.contains(voiceKey)) prefs.getBoolean(voiceKey, true) else true
        private set

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingText: String? = null

    private val handler = Handler(Looper.getMainLooper())
    private var isAlertRinging = false
    private var alertRunnable: Runnable? = null

    init {
        tts = TextToSpeech(context.applicationContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts?.language = Locale("pt", "BR")
                tts?.setSpeechRate(1.03f)
                ttsReady = true
                pendingText?.let { text ->
                    pendingText = null
                    speak(text, force = true)
                }
            }
        }
    }

    fun toggleVoice(): Boolean {
        isVoiceEnabled = !isVoiceEnabled
        prefs.edit().putBoolean(voiceKey, isVoiceEnabled).apply()
        if (isVoiceEnabled) {
            speak("Narração ativada.", force = true)
        } else {
            stopSpeaking()
        }
        return isVoiceEnabled
    }

    fun speak(text: String, force: Boolean = false) {
        if (!isVoiceEnabled && !force) return
        val clean = text.trim()
        if (clean.isEmpty()) return
        if (!ttsReady) {
            pendingText = clean
            return
        }
        tts?.stop()
        tts?.speak(clean, TextToSpeech.QUEUE_FLUSH, null, "giro_${System.currentTimeMillis()}")
    }

    fun stopSpeaking() {
        pendingText = null
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
    }

    fun startRideAlertSound() {
        stopRideAlertSound()
        isAlertRinging = true
        val runnable = object : Runnable {
            override fun run() {
                if (!isAlertRinging) return
                playPulse()
                handler.postDelayed(this, 1900L)
            }
        }
        alertRunnable = runnable
        handler.post(runnable)
    }

    fun stopRideAlertSound() {
        isAlertRinging = false
        alertRunnable?.let { handler.removeCallbacks(it) }
        alertRunnable = null
    }

    private fun playPulse() {
        try {
            val mp = MediaPlayer.create(context.applicationContext, R.raw.chat_receive)
            mp?.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            mp?.setOnCompletionListener { it.release() }
            mp?.start()
        } catch (_: Exception) {
        }

        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            vibrator?.vibrate(VibrationEffect.createOneShot(260L, VibrationEffect.DEFAULT_AMPLITUDE))
        } catch (_: Exception) {
        }
    }

    fun release() {
        stopRideAlertSound()
        stopSpeaking()
        tts?.shutdown()
    }
}
