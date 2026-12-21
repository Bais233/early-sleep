package com.earlysleep.app.service

import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.*
import android.util.Log
import androidx.core.content.ContextCompat
import com.earlysleep.app.notifications.SleepNotifications as Notices

/** Runs without a Flutter engine or visible Activity. The notification owns stop/snooze. */
class ReminderService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val sound by lazy { AlarmSound(this) }
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val test = intent?.getBooleanExtra("test", false) == true
        if (active && test) return START_NOT_STICKY
        try {
            startForeground(Notices.REMINDER_NOTIFICATION_ID, Notices.buildReminderNotification(this, test))
        } catch (e: Exception) {
            Log.w("EarlySleep", "Foreground start rejected", e)
            fallback(this, test)
            stopSelf()
            return START_NOT_STICKY
        }
        handler.removeCallbacksAndMessages(null)
        val timeout = if (test) 20_000L else 180_000L
        handler.postDelayed({ stopSelf() }, timeout)
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = getSystemService(PowerManager::class.java)
            ?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "EarlySleep:Reminder")
            ?.apply { acquire(timeout + 5000) }
        active = true
        val prefs = getSharedPreferences("clock", 0)
        sound.play(loop = true) { status ->
            val muted = getSystemService(AudioManager::class.java)?.getStreamVolume(AudioManager.STREAM_ALARM) == 0
            record(this, test, if (muted) "muted" else status)
            if (status == "failed" && !muted) Notices.backup(this, test)
        }
        if (prefs.getBoolean("vibrate", true)) {
            @Suppress("DEPRECATION")
            vibrator = if (Build.VERSION.SDK_INT >= 31) {
                getSystemService(VibratorManager::class.java)?.defaultVibrator
            } else getSystemService(Vibrator::class.java)
            runCatching {
                vibrator?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 320, 200, 320, 2400), 0),
                    AlarmSound.attributes)
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        if (active) {
            active = false
            sound.stop()
            runCatching { vibrator?.cancel() }
            wakeLock?.let { if (it.isHeld) it.release() }
            stopForeground(STOP_FOREGROUND_REMOVE)
            Notices.cancelReminder(this)
            sendBroadcast(Intent(ACTION_DISMISS_REMINDER).setPackage(packageName))
        }
        super.onDestroy()
    }

    companion object {
        const val ACTION_DISMISS_REMINDER = "com.earlysleep.app.action.DISMISS_REMINDER"
        @Volatile var active = false
            private set

        private fun record(context: Context, test: Boolean, state: String) {
            val edit = context.getSharedPreferences("clock", 0).edit()
                .putString("last", state).putLong("firedAt", System.currentTimeMillis())
                .putBoolean("wasTest", test)
            if (test) edit.remove("testAt")
            edit.apply()
        }

        private fun fallback(context: Context, test: Boolean) {
            val shown = Notices.backup(context, test)
            record(context, test, if (shown) "backup" else "failed")
        }

        fun show(context: Context, test: Boolean = false) {
            record(context, test, "received")
            try {
                checkNotNull(ContextCompat.startForegroundService(context,
                    Intent(context, ReminderService::class.java).putExtra("test", test)))
            } catch (e: Exception) {
                Log.w("EarlySleep", "Posting backup notification", e)
                fallback(context, test)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, ReminderService::class.java))
            Notices.cancelReminder(context)
        }
    }
}
