package com.routine.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.util.Log

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != AlarmScheduler.ACTION_TRIGGER_ALARM) return

        val appContext = context.applicationContext
        val pm = appContext.getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Routine:AlarmReceiverWakeLock"
        )
        wakeLock.setReferenceCounted(false)
        wakeLock.acquire(15_000L)

        val alarmId = intent.getIntExtra(AlarmScheduler.EXTRA_ALARM_ID, AlarmScheduler.TEST_ALARM_ID)
        val routineId = intent.getStringExtra(AlarmScheduler.EXTRA_ROUTINE_ID) ?: ""
        val title = intent.getStringExtra(AlarmScheduler.EXTRA_TITLE) ?: "Routine Alarm"
        val category = intent.getStringExtra(AlarmScheduler.EXTRA_CATEGORY) ?: "Daily Routine"
        val isPersistent = intent.getBooleanExtra(AlarmScheduler.EXTRA_IS_PERSISTENT, true)
        val isTest = intent.getBooleanExtra(AlarmScheduler.EXTRA_IS_TEST, false)

        Log.i("RoutineAlarmReceiver", "Alarm fired! id=$alarmId title='$title' isTest=$isTest")

        // Immediately schedule next repeat occurrence even if app stays completely killed
        if (!isTest && routineId.isNotEmpty()) {
            AlarmScheduler.rescheduleSingleById(appContext, routineId)
        }

        val serviceIntent = Intent(appContext, AlarmRingingService::class.java).apply {
            action = AlarmScheduler.ACTION_TRIGGER_ALARM
            putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
            putExtra(AlarmScheduler.EXTRA_ROUTINE_ID, routineId)
            putExtra(AlarmScheduler.EXTRA_TITLE, title)
            putExtra(AlarmScheduler.EXTRA_CATEGORY, category)
            putExtra(AlarmScheduler.EXTRA_IS_PERSISTENT, isPersistent)
            putExtra(AlarmScheduler.EXTRA_IS_TEST, isTest)
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                appContext.startForegroundService(serviceIntent)
            } else {
                appContext.startService(serviceIntent)
            }
        } catch (e: Exception) {
            Log.e("RoutineAlarmReceiver", "Failed to start AlarmRingingService: ${e.message}")
        }
    }
}
