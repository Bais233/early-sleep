package com.earlysleep.app

import android.app.TimePickerDialog
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import com.earlysleep.app.alarm.SleepAlarmScheduler as Alarm
import com.earlysleep.app.data.SleepPrefs
import com.earlysleep.app.notifications.SleepNotifications
import com.earlysleep.app.service.SleepGuardService as Guard
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.first

class MainActivity : FlutterActivity() {
    private val scope = MainScope()
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val app = applicationContext
        val prefs = SleepPrefs(app)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.earlysleep.app/alarm")
            .setMethodCallHandler { call, result ->
                scope.launch {
                    try {
                        when (call.method) {
                            "daily" -> prefs.setRemindersEnabled(call.arguments as Boolean)
                            "guard" -> prefs.setGuardEnabled(call.arguments as Boolean)
                            "test" -> Alarm.scheduleTest(app, 15L)
                            "battery" -> startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            "notifications" -> startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                            "pick" -> {
                                val m = Alarm.minutes(app)
                                val picker = TimePickerDialog(this@MainActivity, { _, h, minute ->
                                    app.getSharedPreferences("clock", 0).edit().putInt("minutes", h*60+minute).apply()
                                    result.success(true)
                                }, m/60, m%60, true)
                                picker.setOnCancelListener { result.success(false) }
                                picker.show()
                                return@launch
                            }
                            "sync", "status" -> Unit
                            else -> { result.notImplemented(); return@launch }
                        }
                        val daily = prefs.remindersEnabled.first()
                        val guard = prefs.guardEnabled.first()
                        if (call.method in listOf("sync", "daily", "guard")) {
                            if (daily) Alarm.scheduleDaily(app)
                            else if (call.method == "daily") Alarm.cancel(app)
                            if (daily && guard) Guard.start(app) else Guard.stop(app)
                        }
                        result.success(mapOf(
                            "daily" to daily, "guard" to guard, "time" to Alarm.label(app),
                            "next" to Alarm.nextTrigger(app).toInstant().toEpochMilli(),
                            "notifications" to SleepNotifications.areNotificationsAvailable(app),
                            "battery" to (app.getSystemService(PowerManager::class.java)?.isIgnoringBatteryOptimizations(packageName) == true)
                        ))
                    } catch (e: Exception) {
                        result.error("alarm", e.message, null)
                    }
                }
            }
    }
    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }
}
