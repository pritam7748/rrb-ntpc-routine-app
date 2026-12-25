package com.routine.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log

class AlarmRingingService : Service() {
    companion object {
        private const val TAG = "RoutineAlarmService"
        const val CHANNEL_ID = "routine_alarm_ringing_v2"
        const val NOTIFICATION_ID = 42001

        @Volatile
        var isRinging: Boolean = false

        var onAlarmStateChanged: (() -> Unit)? = null

        fun stopActiveAlarm(context: Context) {
            val appContext = context.applicationContext
            AlarmScheduler.clearActiveAlarm(appContext)
            appContext.stopService(Intent(appContext, AlarmRingingService::class.java))
            val nm = appContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIFICATION_ID)
            isRinging = false
            onAlarmStateChanged?.invoke()
        }
    }

    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var vibrator: Vibrator? = null
    private var savedAlarmVolume: Int = -1

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == AlarmScheduler.ACTION_STOP_ALARM) {
            stopAlarmAndSelf()
            return START_NOT_STICKY
        }

        val alarmId = intent?.getIntExtra(AlarmScheduler.EXTRA_ALARM_ID, AlarmScheduler.TEST_ALARM_ID)
            ?: AlarmScheduler.TEST_ALARM_ID
        val routineId = intent?.getStringExtra(AlarmScheduler.EXTRA_ROUTINE_ID) ?: ""
        val title = intent?.getStringExtra(AlarmScheduler.EXTRA_TITLE) ?: "Routine Alarm"
        val category = intent?.getStringExtra(AlarmScheduler.EXTRA_CATEGORY) ?: "Daily Routine"
        val isPersistent = intent?.getBooleanExtra(AlarmScheduler.EXTRA_IS_PERSISTENT, true) ?: true
        val isTest = intent?.getBooleanExtra(AlarmScheduler.EXTRA_IS_TEST, false) ?: false

        AlarmScheduler.saveActiveAlarm(
            context = this,
            alarmId = alarmId,
            routineId = routineId,
            title = title,
            category = category,
            isPersistent = isPersistent,
            isTest = isTest
        )
        isRinging = true

        ensureNotificationChannel()
        val notification = buildAlarmNotification(title, category)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            Log.e(TAG, "startForeground error: ${e.message}")
            try {
                startForeground(NOTIFICATION_ID, notification)
            } catch (ignored: Exception) {
            }
        }

        acquireWakeLock()
        startAlarmAudio(isPersistent)
        if (AlarmScheduler.isVibrateEnabled(this)) {
            startVibration()
        }

        // Notify live Flutter UI immediately if open
        onAlarmStateChanged?.invoke()

        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Keep ringing even if the user swipes the app away from Recents!
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        releaseResources()
        super.onDestroy()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Routine Alarms",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Full-screen persistent alarms for your daily routines"
                // Sound and vibration are controlled directly by this service on USAGE_ALARM stream
                setSound(null, null)
                enableVibration(false)
                enableLights(true)
                lightColor = 0xFFEF4444.toInt()
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setBypassDnd(true)
            }
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildAlarmNotification(title: String, category: String): Notification {
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("from_alarm", true)
        }
        val openPendingIntent = PendingIntent.getActivity(this, 42002, openIntent, piFlags)

        val stopIntent = Intent(this, AlarmRingingService::class.java).apply {
            action = AlarmScheduler.ACTION_STOP_ALARM
        }
        val stopPendingIntent = PendingIntent.getService(this, 42003, stopIntent, piFlags)

        val stopAction = Notification.Action.Builder(
            R.drawable.ic_notification,
            "Stop Alarm",
            stopPendingIntent
        ).build()

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText("$category • Tap to open or press Stop")
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setColor(0xFFEF4444.toInt())
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(openPendingIntent)
            .setFullScreenIntent(openPendingIntent, true)
            .addAction(stopAction)

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            builder.setPriority(Notification.PRIORITY_MAX)
        }

        return builder.build()
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock == null) {
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = pm.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "Routine:AlarmRingingWakeLock"
                ).apply {
                    setReferenceCounted(false)
                }
            }
            wakeLock?.acquire(10 * 60 * 1000L) // 10 min safety cap
        } catch (e: Exception) {
            Log.w(TAG, "WakeLock acquire failed: ${e.message}")
        }
    }

    private fun startAlarmAudio(loop: Boolean) {
        releaseAudio()

        // If alarm volume is completely muted (0), temporarily raise to 85% so alarm is always audible
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val current = am.getStreamVolume(AudioManager.STREAM_ALARM)
            if (current == 0) {
                val max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                savedAlarmVolume = 0
                val target = Math.max(1, (max * 0.85f).toInt())
                am.setStreamVolume(AudioManager.STREAM_ALARM, target, 0)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Could not inspect alarm volume: ${e.message}")
        }

        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .setFlags(AudioAttributes.FLAG_AUDIBILITY_ENFORCED)
            .build()

        // Primary: bundled classic twin-bell mechanical alarm clock WAV
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(attributes)
            resources.openRawResourceFd(R.raw.classic_alarm).use { afd ->
                mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            }
            mp.isLooping = loop
            mp.setVolume(1.0f, 1.0f)
            mp.setOnCompletionListener {
                if (!loop) {
                    stopAlarmAndSelf()
                }
            }
            mp.prepare()
            mp.start()
            mediaPlayer = mp
            return
        } catch (e: Exception) {
            Log.e(TAG, "Classic alarm playback failed, trying system default: ${e.message}")
            releaseAudio()
        }

        // Fallback: device default alarm sound
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            if (uri != null) {
                val mp = MediaPlayer()
                mp.setAudioAttributes(attributes)
                mp.setDataSource(this, uri)
                mp.isLooping = loop
                mp.setVolume(1.0f, 1.0f)
                mp.setOnCompletionListener {
                    if (!loop) {
                        stopAlarmAndSelf()
                    }
                }
                mp.prepare()
                mp.start()
                mediaPlayer = mp
            }
        } catch (e: Exception) {
            Log.e(TAG, "Fallback alarm playback failed: ${e.message}")
        }
    }

    private fun startVibration() {
        stopVibration()
        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            vibrator = vib
            val pattern = longArrayOf(0L, 650L, 300L, 650L, 450L)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vib.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(pattern, 0)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Vibration start failed: ${e.message}")
        }
    }

    private fun stopVibration() {
        try {
            vibrator?.cancel()
        } catch (ignored: Exception) {
        }
        vibrator = null
    }

    private fun releaseAudio() {
        try {
            mediaPlayer?.let { mp ->
                if (mp.isPlaying) {
                    mp.stop()
                }
                mp.reset()
                mp.release()
            }
        } catch (ignored: Exception) {
        }
        mediaPlayer = null

        if (savedAlarmVolume >= 0) {
            try {
                val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                am.setStreamVolume(AudioManager.STREAM_ALARM, savedAlarmVolume, 0)
            } catch (ignored: Exception) {
            }
            savedAlarmVolume = -1
        }
    }

    private fun releaseResources() {
        isRinging = false
        releaseAudio()
        stopVibration()
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (ignored: Exception) {
        }
        wakeLock = null
        AlarmScheduler.clearActiveAlarm(this)
        onAlarmStateChanged?.invoke()
    }

    private fun stopAlarmAndSelf() {
        releaseResources()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (ignored: Exception) {
        }
        stopSelf()
    }
}
