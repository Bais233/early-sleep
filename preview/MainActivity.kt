package com.earlysleep.app

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.TimePickerDialog
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import com.earlysleep.app.alarm.SleepAlarmScheduler as Alarm
import com.earlysleep.app.data.SleepPrefs
import com.earlysleep.app.notifications.SleepNotifications
import com.earlysleep.app.service.AlarmSound
import com.earlysleep.app.service.ReminderService
import com.earlysleep.app.service.SleepGuardService as Guard
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.first

class MainActivity : FlutterActivity() {
    private val scope = MainScope()
    private val audition by lazy { AlarmSound(this) }

    private fun open(intent: Intent) {
        try {
            startActivity(intent)
        } catch (_: android.content.ActivityNotFoundException) {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        volumeControlStream = AudioManager.STREAM_ALARM
        val app = applicationContext
        val prefs = SleepPrefs(app)
        val clock = app.getSharedPreferences("clock", 0)
        val audio = checkNotNull(app.getSystemService(AudioManager::class.java))
        val alarms = checkNotNull(app.getSystemService(AlarmManager::class.java))
        val notices = checkNotNull(app.getSystemService(NotificationManager::class.java))
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.earlysleep.app/alarm")
        channel.setMethodCallHandler { call, result ->
            scope.launch {
                try {
                    when (call.method) {
                        "daily" -> prefs.setRemindersEnabled(call.arguments as Boolean)
                        "guard" -> prefs.setGuardEnabled(call.arguments as Boolean)
                        "vibrate" -> clock.edit().putBoolean("vibrate", call.arguments as Boolean).apply()
                        "tone" -> {
                            val tone = call.arguments as String
                            require(tone == "star" || tone == "wood")
                            audition.stop()
                            clock.edit().putString("tone", tone).apply()
                        }
                        "preview" -> {
                            check(!ReminderService.active)
                            audition.play(loop = false) {
                                if (it == "failed" && !isDestroyed) channel.invokeMethod("previewError", null)
                            }
                        }
                        "silence" -> audition.stop()
                        "test" -> {
                            check(!ReminderService.active)
                            audition.stop()
                            Alarm.scheduleTest(app, 15L)
                        }
                        "cancelTest" -> Alarm.cancelTest(app)
                        "stop", "snooze" -> {
                            if (call.method == "snooze") Alarm.scheduleSnooze(app)
                            ReminderService.stop(app)
                        }
                        "battery" -> open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        "volume" -> open(Intent(Settings.ACTION_SOUND_SETTINGS))
                        "exact" -> if (Build.VERSION.SDK_INT >= 31) {
                            open(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
                        }
                        "notifications" -> {
                            if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                                android.content.pm.PackageManager.PERMISSION_GRANTED &&
                                !clock.getBoolean("requested", false)) {
                                clock.edit().putBoolean("requested", true).apply()
                                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 1)
                            } else {
                                open(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                            }
                        }
                        "pick" -> {
                            val m = Alarm.minutes(app)
                            val picker = TimePickerDialog(this@MainActivity, { _, h, minute ->
                                clock.edit().putInt("minutes", h * 60 + minute).apply()
                                result.success(true)
                            }, m / 60, m % 60, true)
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
                    val vol = audio.getStreamVolume(AudioManager.STREAM_ALARM)
                    result.success(mapOf(
                        "daily" to daily, "guard" to guard, "running" to Guard.running,
                        "time" to Alarm.label(app), "next" to Alarm.nextTrigger(app).toInstant().toEpochMilli(),
                        "notifications" to SleepNotifications.areNotificationsAvailable(app),
                        "battery" to (app.getSystemService(PowerManager::class.java)?.isIgnoringBatteryOptimizations(packageName) == true),
                        "exact" to Alarm.canScheduleExact(alarms),
                        "tone" to clock.getString("tone", "star"),
                        "vibrate" to clock.getBoolean("vibrate", true),
                        "volume" to vol, "max" to audio.getStreamMaxVolume(AudioManager.STREAM_ALARM),
                        "dnd" to (notices.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL),
                        "testAt" to clock.getLong("testAt", 0),
                        "last" to clock.getString("last", ""),
                        "wasTest" to clock.getBoolean("wasTest", false),
                        "firedAt" to clock.getLong("firedAt", 0),
                        "active" to ReminderService.active
                    ))
                    if (call.method == "test") moveTaskToBack(true)
                } catch (e: Exception) {
                    result.error("alarm", e.message, null)
                }
            }
        }
    }

    override fun onStop() {
        audition.stop()
        super.onStop()
    }

    override fun onDestroy() {
        audition.stop()
        scope.cancel()
        super.onDestroy()
    }
}
