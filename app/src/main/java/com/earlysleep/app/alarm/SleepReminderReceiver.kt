package com.earlysleep.app.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.earlysleep.app.data.SleepPrefs
import com.earlysleep.app.notifications.SleepNotifications
import com.earlysleep.app.service.ReminderService
import java.time.LocalDate
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

class SleepReminderReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val appContext = context.applicationContext
        val pendingResult = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val prefs = SleepPrefs(appContext)
                when (intent.action) {
                    ACTION_CHECK_IN -> {
                        prefs.checkIn()
                        ReminderService.stop(appContext)
                        SleepNotifications.cancelReminder(appContext)
                    }

                    ACTION_SNOOZE -> {
                        SleepNotifications.cancelReminder(appContext)
                        ReminderService.stop(appContext)
                        SleepAlarmScheduler.scheduleSnooze(appContext)
                    }

                    ACTION_TEST -> {
                        // 测试提醒强制触发，不再判断是否已打卡。
                        ReminderService.show(appContext)
                    }

                    else -> {
                        val enabled = prefs.remindersEnabled.first()
                        val alreadyCheckedIn = prefs.checkInDates.first()
                            .contains(LocalDate.now())
                        if (enabled && !alreadyCheckedIn) {
                            ReminderService.show(appContext)
                        }
                        if (enabled) {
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
        const val ACTION_CHECK_IN = "com.earlysleep.app.action.CHECK_IN"
        const val ACTION_SNOOZE = "com.earlysleep.app.action.SNOOZE"
    }
}
