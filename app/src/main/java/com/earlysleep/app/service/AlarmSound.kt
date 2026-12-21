package com.earlysleep.app.service

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.earlysleep.app.R

/** A short audition and the actual alarm use the same output, format and audio stream. */
class AlarmSound(context: Context) {
    private val app = context.applicationContext
    private val manager = app.getSystemService(AudioManager::class.java)
    private val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        .setAudioAttributes(attributes)
        .setOnAudioFocusChangeListener { /* The system controls mix and call policies. */ }
        .build()
    private var player: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())
    private var holdingFocus = false

    fun play(loop: Boolean, status: (String) -> Unit) {
        stop()
        val selected = if (app.getSharedPreferences("clock", 0).getString("tone", "") == "wood")
            R.raw.woodland else R.raw.starlight
        val other = if (selected == R.raw.starlight) R.raw.woodland else R.raw.starlight

        fun start(index: Int) {
            if (index == 3) {
                stop()
                status("failed")
                return
            }
            val next = runCatching { MediaPlayer() }.getOrNull()
            if (next == null) {
                stop()
                status("failed")
                return
            }
            player = next
            fun retry() {
                if (player !== next) return
                releasePlayer()
                start(index + 1)
            }
            try {
                next.setAudioAttributes(attributes)
                next.setOnErrorListener { _, what, extra ->
                    Log.w("EarlySleep", "Alarm player error: $what / $extra")
                    retry()
                    true
                }
                next.setOnPreparedListener {
                    if (player !== next) return@setOnPreparedListener
                    handler.removeCallbacksAndMessages(null)
                    if (!holdingFocus) holdingFocus = runCatching {
                        manager?.requestAudioFocus(focus) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
                    }.getOrDefault(false)
                    runCatching { next.start() }.onFailure {
                        retry()
                        return@setOnPreparedListener
                    }
                    status(if (index == 0) "started" else "alternate")
                }
                next.setOnCompletionListener { if (!loop && player === next) stop() }
                if (index < 2) {
                    val res = if (index == 0) selected else other
                    app.resources.openRawResourceFd(res).use {
                        next.setDataSource(it.fileDescriptor, it.startOffset, it.length)
                    }
                } else {
                    next.setDataSource(app, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM))
                }
                next.isLooping = loop
                handler.postDelayed({ retry() }, 2500)
                next.prepareAsync()
            } catch (e: Exception) {
                Log.w("EarlySleep", "Trying alternate audio source", e)
                retry()
            }
        }
        start(0)
    }

    private fun releasePlayer() {
        handler.removeCallbacksAndMessages(null)
        val old = player
        player = null
        old?.release()
    }

    fun stop() {
        releasePlayer()
        if (holdingFocus) runCatching { manager?.abandonAudioFocusRequest(focus) }
        holdingFocus = false
    }

    companion object {
        val attributes: AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }
}
