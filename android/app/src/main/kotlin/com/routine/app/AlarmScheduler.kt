package com.routine.app

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

object AlarmScheduler {
    private const val TAG = "RoutineAlarmScheduler"

    const val PREFS_NAME = "routine_alarms_prefs"
    const val KEY_ROUTINES = "routines_json"
    const val KEY_SCHEDULED_IDS = "scheduled_ids_json"
    const val KEY_ACTIVE_ALARM = "active_alarm_json"
    const val KEY_VIBRATE_ENABLED = "vibrate_enabled"
    const val KEY_COMPLETED_ONCE = "completed_once_ids_json"

    const val TEST_ALARM_ID = 999999

    const val ACTION_TRIGGER_ALARM = "com.routine.app.ACTION_TRIGGER_ALARM"
    const val ACTION_STOP_ALARM = "com.routine.app.ACTION_STOP_ALARM"

    const val EXTRA_ALARM_ID = "alarm_id"
    const val EXTRA_ROUTINE_ID = "routine_id"
    const val EXTRA_TITLE = "title"
    const val EXTRA_CATEGORY = "category"
    const val EXTRA_IS_PERSISTENT = "is_persistent"
    const val EXTRA_IS_TEST = "is_test"

    fun safeAlarmId(routineId: String): Int {
        return ((routineId.hashCode() and 0x7FFFFFFF) % 500000) + 1
    }

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun saveAndSyncRoutines(context: Context, routinesJson: String) {
        val appContext = context.applicationContext
        cancelPreviouslyScheduled(appContext)
        prefs(appContext).edit().putString(KEY_ROUTINES, routinesJson).apply()
        scheduleFromStoredJson(appContext, routinesJson)
    }

    fun rescheduleAll(context: Context) {
        val appContext = context.applicationContext
        val raw = prefs(appContext).getString(KEY_ROUTINES, null) ?: return
        cancelPreviouslyScheduled(appContext)
        scheduleFromStoredJson(appContext, raw)
    }

    private fun cancelPreviouslyScheduled(context: Context) {
        val rawIds = prefs(context).getString(KEY_SCHEDULED_IDS, null)
        if (!rawIds.isNullOrEmpty()) {
            try {
                val arr = JSONArray(rawIds)
                for (i in 0 until arr.length()) {
                    val id = arr.optInt(i, -1)
                    if (id > 0 && id != TEST_ALARM_ID) {
                        cancelAlarm(context, id)
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Failed clearing old alarm IDs: ${e.message}")
            }
        }
        prefs(context).edit().putString(KEY_SCHEDULED_IDS, "[]").apply()
    }

    private fun scheduleFromStoredJson(context: Context, routinesJson: String) {
        val scheduledIds = JSONArray()
        try {
            val arr = JSONArray(routinesJson)
            val now = System.currentTimeMillis()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                if (!obj.optBoolean("isEnabled", true)) continue

                val routineId = obj.optString("id", "")
                val alarmId = obj.optInt("alarmId", safeAlarmId(routineId))
                val title = obj.optString("title", "Routine Alarm")
                val category = obj.optString("category", "Daily Routine")
                val hour = obj.optInt("hour", 7)
                val minute = obj.optInt("minute", 0)
                val isPersistent = obj.optBoolean("isPersistentAlarm", true)
                val repeatDays = parseRepeatDays(obj.optJSONArray("repeatDays"))

                val triggerAt = computeNextTriggerMillis(hour, minute, repeatDays, now)
                scheduleAlarmIntent(
                    context = context,
                    alarmId = alarmId,
                    triggerAtMillis = triggerAt,
                    routineId = routineId,
                    title = title,
                    category = category,
                    isPersistent = isPersistent,
                    isTest = false
                )
                scheduledIds.put(alarmId)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error scheduling routines: ${e.message}")
        }
        prefs(context).edit().putString(KEY_SCHEDULED_IDS, scheduledIds.toString()).apply()
    }

    fun rescheduleSingleById(context: Context, routineId: String) {
        val appContext = context.applicationContext
        val raw = prefs(appContext).getString(KEY_ROUTINES, null) ?: return
        try {
            val arr = JSONArray(raw)
            var modified = false
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                if (obj.optString("id", "") != routineId) continue
                if (!obj.optBoolean("isEnabled", true)) return

                val repeatDays = parseRepeatDays(obj.optJSONArray("repeatDays"))
                if (repeatDays.isEmpty()) {
                    // One-time alarm: disable after firing so it won't repeat or resurrect
                    obj.put("isEnabled", false)
                    modified = true
                    recordCompletedOnce(appContext, routineId)
                    break
                }

                val alarmId = obj.optInt("alarmId", safeAlarmId(routineId))
                val title = obj.optString("title", "Routine Alarm")
                val category = obj.optString("category", "Daily Routine")
                val hour = obj.optInt("hour", 7)
                val minute = obj.optInt("minute", 0)
                val isPersistent = obj.optBoolean("isPersistentAlarm", true)

                // Add 65s offset so we strictly jump to the next day / next repeat weekday
                val nextTrigger = computeNextTriggerMillis(
                    hour = hour,
                    minute = minute,
                    repeatDays = repeatDays,
                    nowMillis = System.currentTimeMillis() + 65_000L
                )
                scheduleAlarmIntent(
                    context = appContext,
                    alarmId = alarmId,
                    triggerAtMillis = nextTrigger,
                    routineId = routineId,
                    title = title,
                    category = category,
                    isPersistent = isPersistent,
                    isTest = false
                )
                break
            }
            if (modified) {
                prefs(appContext).edit().putString(KEY_ROUTINES, arr.toString()).apply()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error rescheduling routine $routineId: ${e.message}")
        }
    }

    fun scheduleTestAlarm(context: Context, seconds: Int, title: String, category: String) {
        val appContext = context.applicationContext
        cancelAlarm(appContext, TEST_ALARM_ID)
        val safeSeconds = if (seconds < 2) 2 else seconds
        val triggerAt = System.currentTimeMillis() + (safeSeconds * 1000L)
        scheduleAlarmIntent(
            context = appContext,
            alarmId = TEST_ALARM_ID,
            triggerAtMillis = triggerAt,
            routineId = "",
            title = title,
            category = category,
            isPersistent = true,
            isTest = true
        )
    }

    private fun scheduleAlarmIntent(
        context: Context,
        alarmId: Int,
        triggerAtMillis: Long,
        routineId: String,
        title: String,
        category: String,
        isPersistent: Boolean,
        isTest: Boolean
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val triggerIntent = Intent(context, AlarmReceiver::class.java).apply {
            action = ACTION_TRIGGER_ALARM
            putExtra(EXTRA_ALARM_ID, alarmId)
            putExtra(EXTRA_ROUTINE_ID, routineId)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_CATEGORY, category)
            putExtra(EXTRA_IS_PERSISTENT, isPersistent)
            putExtra(EXTRA_IS_TEST, isTest)
        }

        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val triggerPendingIntent = PendingIntent.getBroadcast(
            context,
            alarmId,
            triggerIntent,
            piFlags
        )

        val showIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("from_alarm", true)
        }
        val showPendingIntent = PendingIntent.getActivity(
            context,
            alarmId xor 0x200000,
            showIntent,
            piFlags
        )

        try {
            // setAlarmClock is highest priority: wakes Doze, survives kill, exempt from Android 14+ FGS limits
            val clockInfo = AlarmManager.AlarmClockInfo(triggerAtMillis, showPendingIntent)
            alarmManager.setAlarmClock(clockInfo, triggerPendingIntent)
            Log.i(TAG, "Scheduled AlarmClock id=$alarmId '$title' at $triggerAtMillis")
        } catch (se: SecurityException) {
            Log.w(TAG, "Exact alarm denied, falling back to setAndAllowWhileIdle: ${se.message}")
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                triggerPendingIntent
            )
        } catch (e: Exception) {
            Log.e(TAG, "Failed scheduling alarm id=$alarmId: ${e.message}")
        }
    }

    fun cancelAlarm(context: Context, alarmId: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = ACTION_TRIGGER_ALARM
        }
        val existing = PendingIntent.getBroadcast(
            context,
            alarmId,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (existing != null) {
            alarmManager.cancel(existing)
            existing.cancel()
        }
    }

    private fun parseRepeatDays(arr: JSONArray?): List<Int> {
        if (arr == null) return emptyList()
        val list = mutableListOf<Int>()
        for (i in 0 until arr.length()) {
            val d = arr.optInt(i, -1)
            if (d in 1..7) list.add(d)
        }
        return list
    }

    private fun calendarDayToIso(calDay: Int): Int {
        return if (calDay == Calendar.SUNDAY) 7 else calDay - 1
    }

    fun computeNextTriggerMillis(
        hour: Int,
        minute: Int,
        repeatDays: List<Int>,
        nowMillis: Long = System.currentTimeMillis()
    ): Long {
        val cal = Calendar.getInstance()
        cal.timeInMillis = nowMillis
        cal.set(Calendar.HOUR_OF_DAY, hour)
        cal.set(Calendar.MINUTE, minute)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)

        if (cal.timeInMillis <= nowMillis + 1000L) {
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }

        if (repeatDays.isNotEmpty() && repeatDays.size < 7) {
            var guard = 0
            while (!repeatDays.contains(calendarDayToIso(cal.get(Calendar.DAY_OF_WEEK))) && guard < 8) {
                cal.add(Calendar.DAY_OF_YEAR, 1)
                guard++
            }
        }
        return cal.timeInMillis
    }

    fun saveActiveAlarm(
        context: Context,
        alarmId: Int,
        routineId: String,
        title: String,
        category: String,
        isPersistent: Boolean,
        isTest: Boolean
    ) {
        val obj = JSONObject().apply {
            put("alarmId", alarmId)
            put("routineId", routineId)
            put("title", title)
            put("category", category)
            put("isPersistent", isPersistent)
            put("isTest", isTest)
            put("triggeredAt", System.currentTimeMillis())
        }
        prefs(context).edit().putString(KEY_ACTIVE_ALARM, obj.toString()).apply()
    }

    fun clearActiveAlarm(context: Context) {
        prefs(context).edit().remove(KEY_ACTIVE_ALARM).apply()
    }

    fun getActiveAlarmJson(context: Context): String? {
        return prefs(context).getString(KEY_ACTIVE_ALARM, null)
    }

    private fun recordCompletedOnce(context: Context, routineId: String) {
        val raw = prefs(context).getString(KEY_COMPLETED_ONCE, "[]") ?: "[]"
        val arr = try {
            JSONArray(raw)
        } catch (e: Exception) {
            JSONArray()
        }
        var exists = false
        for (i in 0 until arr.length()) {
            if (arr.optString(i) == routineId) {
                exists = true
                break
            }
        }
        if (!exists) {
            arr.put(routineId)
            prefs(context).edit().putString(KEY_COMPLETED_ONCE, arr.toString()).apply()
        }
    }

    fun consumeCompletedOnceIds(context: Context): List<String> {
        val raw = prefs(context).getString(KEY_COMPLETED_ONCE, null) ?: return emptyList()
        prefs(context).edit().remove(KEY_COMPLETED_ONCE).apply()
        val result = mutableListOf<String>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val id = arr.optString(i, "")
                if (id.isNotEmpty()) result.add(id)
            }
        } catch (ignored: Exception) {
        }
        return result
    }

    fun isVibrateEnabled(context: Context): Boolean {
        return prefs(context).getBoolean(KEY_VIBRATE_ENABLED, true)
    }

    fun setVibrateEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_VIBRATE_ENABLED, enabled).apply()
    }

    fun hasNotificationPermission(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun canScheduleExactAlarms(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.canScheduleExactAlarms()
        } else {
            true
        }
    }

    fun canUseFullScreenIntent(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.canUseFullScreenIntent()
        } else {
            true
        }
    }

    fun isIgnoringBatteryOptimizations(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(context.packageName)
    }
}
