package com.earlysleep.app.notifications

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import com.earlysleep.app.service.AlarmSound
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.earlysleep.app.MainActivity
import com.earlysleep.app.R
import com.earlysleep.app.alarm.SleepReminderReceiver


object SleepNotifications {

    const val REMINDER_NOTIFICATION_ID = 2300
    private const val BACKUP_ID = 2302
    private const val CHANNEL_BACKUP = "sleep_backup_v2"
    const val GUARD_NOTIFICATION_ID = 2301

    private const val CHANNEL_REMINDER = "bedtime_reminder"
    private const val CHANNEL_GUARD = "sleep_guard"

    fun createChannels(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return

        val reminderChannel = NotificationChannel(
            CHANNEL_REMINDER,
            context.getString(R.string.notification_channel_name),
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = context.getString(R.string.notification_channel_description)
            // 铃声和振动由 ReminderService 控制，避免与通知音重复。
            setSound(null, null)
            enableVibration(false)
            setShowBadge(true)
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
        }

        val guardChannel = NotificationChannel(
            CHANNEL_GUARD,
            "后台守护",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "保持入睡提醒按时触发的常驻通知"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }

        val backup = NotificationChannel(CHANNEL_BACKUP, "备用响铃", NotificationManager.IMPORTANCE_HIGH).apply {
            description = "提醒服务无法运行或播放时，由系统播放一次铃声"
            setSound(Uri.parse("android.resource://${context.packageName}/raw/starlight"), AlarmSound.attributes)
            enableVibration(false)
        }
        manager.createNotificationChannels(listOf(reminderChannel, guardChannel, backup))
    }

    fun backup(context: Context, test: Boolean): Boolean = runCatching {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return false
        if (!manager.areNotificationsEnabled() ||
            manager.getNotificationChannel(CHANNEL_BACKUP)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        manager.notify(BACKUP_ID, buildReminderNotification(context, test, true))
        true
    }.getOrDefault(false)

    fun buildReminderNotification(context: Context, test: Boolean = false, backup: Boolean = false): Notification {
        val contentIntent = PendingIntent.getActivity(
            context,
            1,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val acknowledgeIntent = PendingIntent.getBroadcast(
            context,
            2,
            Intent(context, SleepReminderReceiver::class.java)
                .setAction(SleepReminderReceiver.ACTION_ACKNOWLEDGE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = PendingIntent.getBroadcast(
            context,
            3,
            Intent(context, SleepReminderReceiver::class.java)
                .setAction(SleepReminderReceiver.ACTION_SNOOZE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val body = when {
            backup -> "提醒服务未能正常播放，已尝试使用备用通知。"
            test -> "测试将在 20 秒内自动停止。"
            else -> context.getString(R.string.notification_body)
        }
        return NotificationCompat.Builder(context, if (backup) CHANNEL_BACKUP else CHANNEL_REMINDER)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(Color.parseColor("#7EE3C4"))
            .setContentTitle(if (test) "后台测试 · 已触发" else context.getString(R.string.notification_title))
            .setContentText(body)
            .setStyle(
                NotificationCompat.BigTextStyle()
                    .bigText(body)
            )
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(!backup)
            .setAutoCancel(backup)
            .setTimeoutAfter(if (test) 21_000L else 181_000L)
            .setContentIntent(contentIntent)
            .addAction(
                R.drawable.ic_check,
                context.getString(R.string.action_acknowledge),
                acknowledgeIntent
            )
            .addAction(
                R.drawable.ic_snooze,
                context.getString(R.string.action_snooze),
                snoozeIntent
            )
            .build()
    }

    fun buildGuardNotification(context: Context): Notification {
        val contentIntent = PendingIntent.getActivity(
            context,
            5,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(context, CHANNEL_GUARD)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("早睡守护中")
            .setContentText("每天 ${com.earlysleep.app.alarm.SleepAlarmScheduler.label(context)} 提醒 · 后台守护已开启")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setShowWhen(false)
            .setContentIntent(contentIntent)
            .build()
    }

    fun cancelReminder(context: Context) {
        NotificationManagerCompat.from(context).cancel(REMINDER_NOTIFICATION_ID)
        NotificationManagerCompat.from(context).cancel(BACKUP_ID)
    }

    /**
     * Android 9 没有运行时通知权限，但仍可能被用户在系统设置中关闭通知或关闭提醒渠道。
     */
    fun areNotificationsAvailable(context: Context): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            return false
        }
        val manager = context.getSystemService(NotificationManager::class.java) ?: return false
        val channel = manager.getNotificationChannel(CHANNEL_REMINDER) ?: return true
        return channel.importance != NotificationManager.IMPORTANCE_NONE
    }
}
