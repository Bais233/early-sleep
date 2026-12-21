package com.earlysleep.app.service

import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.content.ContextCompat
import com.earlysleep.app.notifications.SleepNotifications
import com.earlysleep.app.ui.ReminderActivity

/**
 * 高强度提醒服务：前台通知 + 循环闹钟铃声 + 循环振动 + 全屏提醒页，最长持续 3 分钟。
 */
class ReminderService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private val stopRunnable = Runnable { stopAlert() }

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var alerting = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        SleepNotifications.createChannels(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> stopAlert()
            else -> startAlert()
        }
        return START_NOT_STICKY
    }

    private fun startAlert() {
        if (alerting) return
        alerting = true

        startForeground(
            SleepNotifications.REMINDER_NOTIFICATION_ID,
            SleepNotifications.buildReminderNotification(this)
        )
        acquireWakeLock()
        startSound()
        startVibration()
        launchFullScreen()
        handler.postDelayed(stopRunnable, ALERT_TIMEOUT_MS)
    }

    private fun stopAlert() {
        if (!alerting) {
            stopSelf()
            return
        }
        alerting = false
        handler.removeCallbacks(stopRunnable)
        cleanup()
        sendBroadcast(
            Intent(ACTION_DISMISS_REMINDER).setPackage(packageName)
        )
        stopSelf()
    }

    private fun acquireWakeLock() {
        val powerManager = getSystemService(PowerManager::class.java) ?: return
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "EarlySleep:Reminder"
        ).apply {
            setReferenceCounted(false)
            acquire(5 * 60_000L)
        }
    }

    private fun startSound() {
        if (mediaPlayer != null) return
        val uri = RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: return
        runCatching {
            mediaPlayer = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setDataSource(this@ReminderService, uri)
                isLooping = true
                prepare()
                start()
            }
        }.onFailure {
            mediaPlayer?.release()
            mediaPlayer = null
        }
    }

    private fun startVibration() {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Vibrator::class.java)
        } ?: return
        this.vibrator = vibrator
        val pattern = longArrayOf(0, 500, 300, 500, 300, 800)
        runCatching {
            vibrator.vibrate(VibrationEffect.createWaveform(pattern, 0))
        }
    }

    private fun launchFullScreen() {
        // Android 9 允许后台直接启动 Activity；Android 10+ 交给 fullScreenIntent。
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            runCatching {
                startActivity(
                    Intent(this, ReminderActivity::class.java).apply {
                        addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP
                        )
                    }
                )
            }
        }
    }

    private fun cleanup() {
        handler.removeCallbacks(stopRunnable)
        runCatching {
            mediaPlayer?.stop()
            mediaPlayer?.release()
        }
        mediaPlayer = null
        runCatching { vibrator?.cancel() }
        vibrator = null
        wakeLock?.let { lock ->
            if (lock.isHeld) lock.release()
        }
        wakeLock = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        SleepNotifications.cancelReminder(this)
    }

    override fun onDestroy() {
        if (alerting) {
            alerting = false
            sendBroadcast(Intent(ACTION_DISMISS_REMINDER).setPackage(packageName))
        }
        cleanup()
        super.onDestroy()
    }

    companion object {
        const val ACTION_DISMISS_REMINDER = "com.earlysleep.app.action.DISMISS_REMINDER"

        private const val ACTION_START = "com.earlysleep.app.action.SHOW_REMINDER"
        private const val ACTION_STOP = "com.earlysleep.app.action.STOP_REMINDER"
        private const val ALERT_TIMEOUT_MS = 3 * 60_000L

        fun show(context: Context) {
            runCatching {
                ContextCompat.startForegroundService(
                    context,
                    Intent(context, ReminderService::class.java).setAction(ACTION_START)
                )
            }.onFailure {
                android.util.Log.w("EarlySleep", "Using notification fallback", it)
                runCatching {
                    context.getSystemService(android.app.NotificationManager::class.java)?.notify(
                        SleepNotifications.REMINDER_NOTIFICATION_ID,
                        SleepNotifications.buildReminderNotification(context))
                }
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, ReminderService::class.java))
        }
    }
}
