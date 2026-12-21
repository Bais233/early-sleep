package com.earlysleep.app.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.earlysleep.app.data.SleepPrefs
import com.earlysleep.app.service.SleepGuardService
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

/**
 * 开机、修改时间、修改时区、应用更新后恢复每日提醒与后台守护。
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val appContext = context.applicationContext
        val pendingResult = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
                    appContext.getSharedPreferences("clock", 0).edit().remove("testAt").apply()
                }
                val prefs = SleepPrefs(appContext)
                if (prefs.remindersEnabled.first()) {
                    SleepAlarmScheduler.scheduleDaily(appContext)
                }
                if (prefs.remindersEnabled.first() && prefs.guardEnabled.first()) {
                    SleepGuardService.start(appContext)
                }
            } finally {
                pendingResult.finish()
            }
        }
    }
}
