package com.earlysleep.app.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.earlysleep.app.data.SleepPrefs
import com.earlysleep.app.notifications.SleepNotifications
import com.earlysleep.app.service.ReminderService
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

class SleepReminderReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val appContext = context.applicationContext
        // Keep the CPU awake while DataStore opens and the foreground service starts.
        if (intent.action in listOf(ACTION_TEST, ACTION_DAILY_REMINDER, ACTION_SNOOZE_FIRED)) {
            appContext.getSystemService(android.os.PowerManager::class.java)
                ?.newWakeLock(android.os.PowerManager.PARTIAL_WAKE_LOCK, "EarlySleep:Delivery")
                ?.acquire(10_000L)
        }
        val pendingResult = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val prefs = SleepPrefs(appContext)
                when (intent.action) {
                    ACTION_ACKNOWLEDGE -> {
                        ReminderService.stop(appContext)
                        SleepNotifications.cancelReminder(appContext)
                    }

                    ACTION_SNOOZE -> {
                        SleepNotifications.cancelReminder(appContext)
                        ReminderService.stop(appContext)
                        SleepAlarmScheduler.scheduleSnooze(appContext)
                    }

                    ACTION_TEST -> ReminderService.show(appContext, test = true)

                    ACTION_SNOOZE_FIRED -> {
                        ReminderService.show(appContext)
                    }

                    ACTION_DAILY_REMINDER -> {
                        val enabled = prefs.remindersEnabled.first()
                        if (enabled) {
                            ReminderService.show(appContext)
                            // 每次触发后重新排下一天的闹钟，避免长期运行后时间漂移。
                            SleepAlarmScheduler.scheduleDaily(appContext)
                        }
                    }
                }
            } finally {
                pendingResult.finish()
            }
        }
    }

    companion object {
        const val ACTION_DAILY_REMINDER = "com.earlysleep.app.action.DAILY_REMINDER"
        const val ACTION_SNOOZE_FIRED = "com.earlysleep.app.action.SNOOZE_FIRED"
        const val ACTION_TEST = "com.earlysleep.app.action.TEST_REMINDER"
        const val ACTION_ACKNOWLEDGE = "com.earlysleep.app.action.ACKNOWLEDGE"
        const val ACTION_SNOOZE = "com.earlysleep.app.action.SNOOZE"
    }
}
