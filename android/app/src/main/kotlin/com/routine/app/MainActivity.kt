package com.routine.app

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.routine.app/alarm"
    private var alarmChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyAlarmWindowFlags()
    }

    override fun onResume() {
        super.onResume()
        applyAlarmWindowFlags()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        applyAlarmWindowFlags()
        notifyAlarmState()
    }

    override fun onDestroy() {
        AlarmRingingService.onAlarmStateChanged = null
        super.onDestroy()
    }

    private fun applyAlarmWindowFlags() {
        val hasActiveAlarm = AlarmScheduler.getActiveAlarmJson(this) != null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(hasActiveAlarm)
            setTurnScreenOn(hasActiveAlarm)
        }
        if (hasActiveAlarm) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1) {
                @Suppress("DEPRECATION")
                window.addFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1) {
                @Suppress("DEPRECATION")
                window.clearFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
        }
    }

    private fun notifyAlarmState() {
        runOnUiThread {
            applyAlarmWindowFlags()
            val activeJson = AlarmScheduler.getActiveAlarmJson(this)
            alarmChannel?.invokeMethod("onAlarmStateChanged", activeJson)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        alarmChannel = channel

        AlarmRingingService.onAlarmStateChanged = {
            notifyAlarmState()
        }

        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "syncAlarms" -> {
                        val json = call.argument<String>("routinesJson") ?: "[]"
                        AlarmScheduler.saveAndSyncRoutines(this, json)
                        result.success(true)
                    }

                    "cancelAlarm" -> {
                        val alarmId = call.argument<Int>("alarmId") ?: -1
                        if (alarmId > 0) {
                            AlarmScheduler.cancelAlarm(this, alarmId)
                        }
                        result.success(true)
                    }

                    "scheduleTestAlarm" -> {
                        val seconds = call.argument<Int>("seconds") ?: 5
                        val title = call.argument<String>("title") ?: "Routine Test Alarm"
                        val category = call.argument<String>("category") ?: "Alarm Check"
                        AlarmScheduler.scheduleTestAlarm(this, seconds, title, category)
                        result.success(true)
                    }

                    "stopAlarm" -> {
                        AlarmRingingService.stopActiveAlarm(this)
                        applyAlarmWindowFlags()
                        result.success(true)
                    }

                    "getActiveAlarm" -> {
                        result.success(AlarmScheduler.getActiveAlarmJson(this))
                    }

                    "consumeCompletedOnceIds" -> {
                        result.success(AlarmScheduler.consumeCompletedOnceIds(this))
                    }

                    "rescheduleAll" -> {
                        AlarmScheduler.rescheduleAll(this)
                        result.success(true)
                    }

                    "setVibrateEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        AlarmScheduler.setVibrateEnabled(this, enabled)
                        result.success(true)
                    }

                    "getPermissionStatus" -> {
                        val status = mapOf(
                            "notification" to AlarmScheduler.hasNotificationPermission(this),
                            "exactAlarm" to AlarmScheduler.canScheduleExactAlarms(this),
                            "fullScreenIntent" to AlarmScheduler.canUseFullScreenIntent(this),
                            "batteryOptimization" to AlarmScheduler.isIgnoringBatteryOptimizations(this)
                        )
                        result.success(status)
                    }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (!AlarmScheduler.hasNotificationPermission(this)) {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
                            }
                        }
                        result.success(true)
                    }

                    "openExactAlarmSettings" -> {
                        openExactAlarmSettings()
                        result.success(true)
                    }

                    "openFullScreenIntentSettings" -> {
                        openFullScreenIntentSettings()
                        result.success(true)
                    }

                    "requestIgnoreBatteryOptimizations" -> {
                        openBatteryOptimizationSettings()
                        result.success(true)
                    }

                    "openAppSettings" -> {
                        openAppDetails()
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("ALARM_ERROR", e.message, null)
            }
        }
    }

    private fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
                return
            } catch (ignored: Exception) {
            }
        }
        openAppDetails()
    }

    private fun openFullScreenIntentSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                val intent = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
                return
            } catch (ignored: Exception) {
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
                startActivity(intent)
                return
            } catch (ignored: Exception) {
            }
        }
        openAppDetails()
    }

    private fun openBatteryOptimizationSettings() {
        try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
            return
        } catch (ignored: Exception) {
        }
        try {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            return
        } catch (ignored: Exception) {
        }
        openAppDetails()
    }

    private fun openAppDetails() {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (ignored: Exception) {
        }
    }
}
