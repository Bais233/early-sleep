package com.earlysleep.app.ui

import android.app.Activity
import android.content.*
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.WindowManager
import android.widget.*
import androidx.core.content.ContextCompat
import com.earlysleep.app.alarm.SleepReminderReceiver
import com.earlysleep.app.service.ReminderService

class ReminderActivity : Activity() {
    private val dismiss = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = finish()
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        setShowWhenLocked(true)
        setTurnScreenOn(true)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        ContextCompat.registerReceiver(this, dismiss, IntentFilter(ReminderService.ACTION_DISMISS_REMINDER),
            ContextCompat.RECEIVER_NOT_EXPORTED)
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(0xff323964.toInt(), 0xff0c1226.toInt()))
        }
        layout.addView(TextClock(this).apply {
            format12Hour = "HH:mm"; format24Hour = "HH:mm"
            textSize = 66f; setTextColor(-1)
        })
        layout.addView(TextView(this).apply {
            text = "放下手机，晚安。"; textSize = 22f; setTextColor(0xffd2dafa.toInt())
            setPadding(0, 12, 0, 100)
        })
        fun action(label: String, event: String, color: Int) {
            layout.addView(Button(this).apply {
                text = label
                setTextColor(0xff141932.toInt())
                background = GradientDrawable().apply { setColor(color); cornerRadius = 200f }
                setOnClickListener {
                    sendBroadcast(Intent(this@ReminderActivity, SleepReminderReceiver::class.java).setAction(event))
                    finish()
                }
            }, LinearLayout.LayoutParams((resources.displayMetrics.widthPixels * 0.72).toInt(), -2).apply { topMargin = 32 })
        }
        action("知道了", SleepReminderReceiver.ACTION_ACKNOWLEDGE, 0xff9ae6d6.toInt())
        action("再等 10 分钟", SleepReminderReceiver.ACTION_SNOOZE, 0xffccd5ff.toInt())
        setContentView(ScrollView(this).apply { isFillViewport = true; addView(layout) })
    }
    override fun onDestroy() {
        unregisterReceiver(dismiss)
        super.onDestroy()
    }
}
