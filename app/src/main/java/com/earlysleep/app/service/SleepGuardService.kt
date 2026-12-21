package com.earlysleep.app.service

import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.IBinder
import androidx.core.content.ContextCompat
import com.earlysleep.app.alarm.SleepAlarmScheduler
import com.earlysleep.app.data.SleepPrefs
import com.earlysleep.app.notifications.SleepNotifications
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

/**
 * 常驻前台服务：用一条低优先级通知维持进程优先级，降低被系统/厂商后台清理的概率。
 * 服务本身不轮询、不持有 WakeLock，只在创建时校正一次闹钟。
 */
class SleepGuardService : Service() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        SleepNotifications.createChannels(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(
            SleepNotifications.GUARD_NOTIFICATION_ID,
            SleepNotifications.buildGuardNotification(this)
        )
        running = true
        scope.launch {
            val prefs = SleepPrefs(applicationContext)
            if (!prefs.guardEnabled.first() || !prefs.remindersEnabled.first()) {
                stopSelf()
                return@launch
            }
            if (prefs.remindersEnabled.first()) {
                SleepAlarmScheduler.scheduleDaily(applicationContext)
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        running = false
        scope.cancel()
        super.onDestroy()
    }

    companion object {
        @Volatile var running = false
            private set

        fun start(context: Context) {
            runCatching {
                ContextCompat.startForegroundService(
                    context,
                    Intent(context, SleepGuardService::class.java)
                )
            }.onFailure { android.util.Log.w("EarlySleep", "Guard start failed", it) }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, SleepGuardService::class.java))
        }
    }
}
