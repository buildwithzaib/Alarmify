
package com.example.smart_alarm_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.util.Log

class AlarmService : Service() {

    private var mediaPlayer: MediaPlayer? = null

    companion object {
        const val CHANNEL_ID = "alarm_service_channel"
        const val NOTIFICATION_ID = 999

        const val ACTION_START = "START_ALARM"
        const val ACTION_STOP = "STOP_ALARM"

        const val EXTRA_SOUND = "alarm_sound"

        private const val TAG = "AlarmifyService"
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        Log.d(TAG, "Service created")
    }

    override fun onStartCommand(
        intent: Intent?,
        flags: Int,
        startId: Int
    ): Int {

        Log.d(TAG, "onStartCommand: ${intent?.action}")

        when (intent?.action) {

            ACTION_START -> {
                val soundName =
                    intent.getStringExtra(EXTRA_SOUND)
                        ?: "digital_alarm"

                startAlarm(soundName)
            }

            ACTION_STOP -> {
                stopAlarm()
                stopSelf()
            }

            else -> {
                Log.d(TAG, "Unknown or null action")
            }
        }

        return START_STICKY
    }

    private fun startAlarm(soundName: String) {

        if (mediaPlayer?.isPlaying == true) {
            Log.d(TAG, "Alarm already playing")
            return
        }

        startForeground(
            NOTIFICATION_ID,
            createNotification()
        )

        val soundResource = when (soundName) {
            "classic_alarm" -> R.raw.classic_alarm
            else -> R.raw.digital_alarm
        }

        try {
            mediaPlayer?.release()

            mediaPlayer = MediaPlayer.create(
                this,
                soundResource
            )

            mediaPlayer?.apply {
                isLooping = true

                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(
                            AudioAttributes.CONTENT_TYPE_SONIFICATION
                        )
                        .build()
                )

                start()
            }

            Log.d(TAG, "Alarm playback started")

        } catch (e: Exception) {
            Log.e(TAG, "Playback error", e)
        }
    }

    private fun stopAlarm() {

        Log.d(TAG, "Stopping alarm playback")

        try {
            mediaPlayer?.let { player ->
                if (player.isPlaying) {
                    player.stop()
                }
                player.release()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping MediaPlayer", e)
        }

        mediaPlayer = null

        stopForeground(true)
    }

    private fun createNotification(): Notification {

        val activityIntent = Intent(
            this,
            MainActivity::class.java
        )

        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            activityIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                PendingIntent.FLAG_IMMUTABLE
        )

        return Notification.Builder(this, CHANNEL_ID)
            .setContentTitle("Alarmify")
            .setContentText("Alarm is ringing")
            .setSmallIcon(applicationInfo.icon)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .build()
    }

    private fun createNotificationChannel() {

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {

            val channel = NotificationChannel(
                CHANNEL_ID,
                "Alarm Service",
                NotificationManager.IMPORTANCE_LOW
            )

            val manager = getSystemService(
                NotificationManager::class.java
            )

            manager.createNotificationChannel(channel)
        }
    }

    override fun onDestroy() {
        Log.d(TAG, "Service destroyed")

        stopAlarm()

        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }
}
