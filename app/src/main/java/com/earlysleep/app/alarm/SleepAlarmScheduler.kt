package com.earlysleep.app.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.earlysleep.app.MainActivity
import java.time.ZonedDateTime

object SleepAlarmScheduler {

    const val BEDTIME_HOUR = 23
    const val BEDTIME_MINUTE = 0

    private const val DAILY_REQUEST_CODE = 2300
    private const val SNOOZE_REQUEST_CODE = 2301
    private const val TEST_REQUEST_CODE = 2302
    private const val SHOW_REQUEST_CODE = 2310

    /**
     * 使用 setAlarmClock：系统最高优先级闹钟，会显示闹钟图标，并豁免 Doze / 应用待机。
     * Android 12+ 没有精确闹钟权限时降级为非精确闹钟。
     */
    fun scheduleDaily(context: Context) {
        scheduleAlarmClock(
            context = context,
            triggerAtMillis = nextTrigger(context).toInstant().toEpochMilli(),
            operation = dailyPendingIntent(context)
        )
    }

    fun scheduleSnooze(context: Context, delayMinutes: Long = 10L) {
        scheduleAlarmClock(
            context = context,
            triggerAtMillis = System.currentTimeMillis() + delayMinutes * 60_000L,
            operation = snoozePendingIntent(context)
        )
    }

    fun scheduleTest(context: Context, delaySeconds: Long = 15L) {
        val target = System.currentTimeMillis() + delaySeconds * 1000L
        scheduleAlarmClock(context, target, testPendingIntent(context))
        context.getSharedPreferences("clock", 0).edit().putLong("testAt", target).apply()
    }

    fun cancelTest(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(testPendingIntent(context))
        context.getSharedPreferences("clock", 0).edit().remove("testAt").apply()
    }

    fun cancel(context: Context) {
        val alarmManager = context.getSystemService(AlarmManager::class.java) ?: return
        alarmManager.cancel(dailyPendingIntent(context))
        alarmManager.cancel(snoozePendingIntent(context))
        cancelTest(context)
    }

    fun minutes(context: Context): Int =
        context.getSharedPreferences("clock", 0).getInt("minutes", 23 * 60)

    fun label(context: Context): String {
        val m = minutes(context)
        return java.lang.String.format(java.util.Locale.ROOT, "%02d:%02d", m/60, m%60)
    }

    fun nextTrigger(context: Context? = null): ZonedDateTime {
        val m = context?.let { minutes(it) } ?: 23 * 60
        val now = ZonedDateTime.now()
        var target = now
            .withHour(m/60)
            .withMinute(m%60)
            .withSecond(0)
            .withNano(0)
        if (!target.isAfter(now)) target = target.plusDays(1)
        return target
    }

    private fun scheduleAlarmClock(context: Context, triggerAtMillis: Long, operation: PendingIntent) {
        val alarmManager = context.getSystemService(AlarmManager::class.java) ?: return
        if (!canScheduleExact(alarmManager)) {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                operation
            )
            return
        }
        val showIntent = PendingIntent.getActivity(
            context,
            SHOW_REQUEST_CODE,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            alarmManager.setAlarmClock(
                AlarmManager.AlarmClockInfo(triggerAtMillis, showIntent),
                operation
            )
        } catch (e: SecurityException) {
            // 部分系统在没有精确闹钟权限时会抛异常，降级避免提醒完全丢失。
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                operation
            )
        }
    }

    fun canScheduleExact(alarmManager: AlarmManager): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()

    private fun dailyPendingIntent(context: Context): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            DAILY_REQUEST_CODE,
            Intent(context, SleepReminderReceiver::class.java)
                .setAction(SleepReminderReceiver.ACTION_DAILY_REMINDER),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    private fun snoozePendingIntent(context: Context): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            SNOOZE_REQUEST_CODE,
            Intent(context, SleepReminderReceiver::class.java)
                .setAction(SleepReminderReceiver.ACTION_SNOOZE_FIRED),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    private fun testPendingIntent(context: Context): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            TEST_REQUEST_CODE,
            Intent(context, SleepReminderReceiver::class.java)
                .setAction(SleepReminderReceiver.ACTION_TEST),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
}
