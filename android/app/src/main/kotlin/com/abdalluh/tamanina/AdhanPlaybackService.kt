package com.abdalluh.tamanina

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import java.io.File
import kotlin.math.roundToInt
import org.json.JSONObject

class AdhanPlaybackService : Service() {
    private var player: MediaPlayer? = null
    private var focusRequest: AudioFocusRequest? = null
    private val audio by lazy { getSystemService(AudioManager::class.java) }
    private var event: AdhanAlarm? = null

    /**
     * With the screen off, Android gives the volume keys only to a playing media
     * session. This one plays on the alarm stream, so the keys set the adhan's
     * loudness from the lock screen or a pocket. It also takes headset buttons.
     */
    private var session: MediaSession? = null

    /** MediaPlayer fails for good when its duration is read before this is true. */
    private var prepared = false
    private var paused = false
    private var interruptedAt: Long? = null
    private val handler = Handler(Looper.getMainLooper())
    private val abandon = Runnable {
        AdhanLog.record(this, "service: stopped after a long pause")
        stopSelf()
    }
    private val onFocusChange = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            // Another app opening takes focus for good, and that used to cut the adhan
            // after its first words. Like an alarm it goes on until it ends or the
            // user stops it; calls send a transient loss and still pause it.
            AudioManager.AUDIOFOCUS_LOSS -> AdhanLog.record(this, "service: another app took audio focus")
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> if (pausePlayback()) {
                interruptedAt = SystemClock.elapsedRealtime()
            }
            AudioManager.AUDIOFOCUS_GAIN -> interruptedAt?.let { since ->
                // A short interruption continues; after a long call the moment has passed.
                if (SystemClock.elapsedRealtime() - since <= RESUME_WINDOW_MS) resumePlayback()
                else stopSelf()
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || intent.action in setOf(STOP, PAUSE, RESUME)) {
            when {
                intent == null || intent.action == STOP || player == null -> stopSelf()
                intent.action == PAUSE -> pausePlayback()
                else -> resumePlayback()
            }
            return START_NOT_STICKY
        }
        val event = runCatching {
            AdhanAlarm.decode(JSONObject(intent.getStringExtra(EVENT) ?: ""))
        }.getOrNull()
        if (event == null || !canPlaySound(this)) {
            event?.let { showAlert(this, it, withSound = true) }
            AdhanLog.record(this, "service: cannot play (alarm volume is zero or event invalid)")
            stopSelf()
            return START_NOT_STICKY
        }

        MainActivity.showAdhanOverLockScreen(this)
        val notification = notification(this, event, playing = true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(PLAYBACK_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(PLAYBACK_ID, notification)
        }
        releaseAudio()
        this.event = event
        instance = this
        openSession(event)
        // An alarm must sound even when another app holds audio focus or Android
        // refuses the request (it does on some phones), so a denial is only logged.
        val focused = takeFocus()
        AdhanLog.record(
            this,
            if (focused) "service: audio focus granted" else "service: audio focus denied, playing anyway",
        )
        try {
            val playback = MediaPlayer().also {
                player = it
                active = it
            }
            playback.setAudioAttributes(attributes)
            playback.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            val downloaded = event.soundPath?.let(::File)?.takeIf { it.isFile && it.length() > 0 }
            if (downloaded != null) {
                playback.setDataSource(downloaded.absolutePath)
            } else {
                assets.openFd("flutter_assets/assets/audio/adhan/adhan_local.mp3").use { asset ->
                    playback.setDataSource(asset.fileDescriptor, asset.startOffset, asset.length)
                }
            }
            setVolume(event.volume)
            playback.setOnPreparedListener {
                prepared = true
                it.start()
                publishSessionState()
                AdhanLog.record(this, "service: adhan is playing")
            }
            playback.setOnCompletionListener {
                AdhanLog.record(this, "service: adhan finished")
                showAlert(this, event, withSound = false)
                stopSelf()
            }
            playback.setOnErrorListener { _, what, extra ->
                AdhanLog.record(this, "service: player error $what/$extra")
                showAlert(this, event, withSound = true)
                stopSelf()
                true
            }
            playback.prepareAsync()
        } catch (error: Exception) {
            AdhanLog.record(this, "service: could not play (${error.javaClass.simpleName})")
            showAlert(this, event, withSound = true)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun pausePlayback(): Boolean {
        val playback = player ?: return false
        if (!prepared || paused) return false
        return runCatching {
            playback.pause()
            paused = true
            handler.postDelayed(abandon, MAX_PAUSE_MS)
            refreshNotification()
            publishSessionState()
            AdhanLog.record(this, "service: paused")
        }.isSuccess
    }

    private fun resumePlayback(): Boolean {
        val playback = player ?: return false
        if (!prepared || !paused) return false
        return runCatching {
            handler.removeCallbacks(abandon)
            interruptedAt = null
            playback.start()
            paused = false
            refreshNotification()
            publishSessionState()
            AdhanLog.record(this, "service: resumed")
        }.isSuccess
    }

    private fun refreshNotification() {
        val current = event ?: return
        getSystemService(NotificationManager::class.java)
            .notify(PLAYBACK_ID, notification(this, current, playing = true, paused = paused, launch = false))
    }

    private fun takeFocus(): Boolean {
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attributes).setOnAudioFocusChangeListener(onFocusChange).build()
            focusRequest = request
            audio.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(onFocusChange, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
        return result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun openSession(event: AdhanAlarm) {
        session = runCatching {
            MediaSession(this, "TamaninaAdhan").apply {
                setPlaybackToLocal(attributes)
                setMetadata(
                    MediaMetadata.Builder()
                        .putString(MediaMetadata.METADATA_KEY_TITLE, event.title).build(),
                )
                setCallback(object : MediaSession.Callback() {
                    override fun onPlay() {
                        resumePlayback()
                    }

                    override fun onPause() {
                        pausePlayback()
                    }

                    override fun onStop() {
                        stopSelf()
                    }
                })
                isActive = true
            }
        }.onFailure { AdhanLog.record(this, "service: no media session (${it.javaClass.simpleName})") }
            .getOrNull()
        publishSessionState()
    }

    private fun publishSessionState() {
        val current = session ?: return
        val position = runCatching { player?.takeIf { prepared }?.currentPosition?.toLong() }.getOrNull() ?: 0L
        runCatching {
            current.setPlaybackState(
                PlaybackState.Builder()
                    .setActions(
                        PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
                            PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP,
                    )
                    // Playing while it loads too, so the keys work from the first second.
                    .setState(
                        if (paused) PlaybackState.STATE_PAUSED else PlaybackState.STATE_PLAYING,
                        position,
                        if (paused) 0f else 1f,
                    ).build(),
            )
        }
    }

    private fun releaseAudio() {
        session?.let {
            runCatching {
                it.isActive = false
                it.release()
            }
        }
        session = null
        if (active === player) active = null
        if (instance === this) instance = null
        handler.removeCallbacks(abandon)
        prepared = false
        paused = false
        interruptedAt = null
        player?.release()
        player = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let(audio::abandonAudioFocusRequest)
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(onFocusChange)
        }
    }

    override fun onDestroy() {
        releaseAudio()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    companion object {
        private const val EVENT = "adhanEvent"
        private const val STOP = "com.abdalluh.tamanina.STOP_ADHAN"
        private const val PAUSE = "com.abdalluh.tamanina.PAUSE_ADHAN"
        private const val RESUME = "com.abdalluh.tamanina.RESUME_ADHAN"
        private const val RESUME_WINDOW_MS = 60_000L
        private const val MAX_PAUSE_MS = 10 * 60_000L
        private const val PLAYBACK_ID = 22000
        private const val PLAYBACK_CHANNEL = "tamanina_adhan_playback"
        private const val FALLBACK_CHANNEL = "tamanina_adhan_fallback_full"

        /** Played only the first 21 seconds. A channel's sound cannot be changed. */
        private const val OLD_FALLBACK_CHANNEL = "tamanina_adhan_fallback_alarm"
        internal const val EXTRA_ALARM_LAUNCH = "adhanAlarmLaunch"
        @Volatile private var active: MediaPlayer? = null
        @Volatile private var instance: AdhanPlaybackService? = null
        private var activeVolume = 1f
        // The alarm stream keeps the adhan audible when the phone is on silent or
        // vibrate, like an alarm clock.
        private val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()

        internal fun start(context: Context, event: AdhanAlarm): Boolean = runCatching {
            val intent = Intent(context, AdhanPlaybackService::class.java)
                .putExtra(EVENT, event.encode().toString())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent)
            else context.startService(intent)
        }.onFailure {
            Log.w("TamaninaAdhan", "Background playback could not start", it)
            AdhanLog.record(context, "start failed: ${it.javaClass.simpleName}")
        }.isSuccess

        /**
         * Playback state for the full-screen adhan UI. [active] stays true while the
         * adhan is loading or paused, so the screen can tell a pause from the end.
         */
        internal fun status(context: Context): Map<String, Any> {
            val service = instance
            val player = service?.player?.takeIf { service.prepared }
            val audio = context.getSystemService(AudioManager::class.java)
            return mapOf(
                "active" to (service != null),
                "playing" to (runCatching { player?.isPlaying }.getOrNull() == true),
                "paused" to (service?.paused == true),
                "positionMs" to (runCatching { player?.currentPosition }.getOrNull() ?: 0),
                "durationMs" to (runCatching { player?.duration }.getOrNull() ?: 0),
                "volume" to activeVolume.toDouble(),
                "alarmVolume" to audio.getStreamVolume(AudioManager.STREAM_ALARM),
                "alarmVolumeMax" to audio.getStreamMaxVolume(AudioManager.STREAM_ALARM),
            )
        }

        /** An adhan is playing or paused. */
        internal val isPlaying: Boolean get() = instance != null

        internal fun pause(): Boolean = instance?.pausePlayback() == true

        internal fun resume(): Boolean = instance?.resumePlayback() == true

        internal fun seekTo(positionMs: Int): Boolean {
            val service = instance?.takeIf { it.prepared } ?: return false
            val player = service.player ?: return false
            return runCatching { player.seekTo(positionMs.coerceIn(0, player.duration)) }.isSuccess
        }

        /** Sets the phone's alarm volume from 0 to 1. Returns false when the system refuses. */
        internal fun setAlarmVolume(context: Context, level: Float): Boolean = runCatching {
            val audio = context.getSystemService(AudioManager::class.java)
            val max = audio.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            audio.setStreamVolume(
                AudioManager.STREAM_ALARM,
                (level.coerceIn(0f, 1f) * max).roundToInt().coerceAtLeast(1),
                0,
            )
        }.isSuccess

        internal fun setVolume(level: Float): Boolean {
            val player = active ?: return false
            val volume = level.coerceIn(0f, 1f)
            return runCatching {
                player.setVolume(volume, volume)
                activeVolume = volume
            }.isSuccess
        }

        /**
         * Steps this adhan's own volume. Once it is at full volume, volume-up raises the
         * phone's alarm volume, since a quiet alarm stream caps how loud it can get.
         */
        internal fun adjustVolume(context: Context, step: Float) {
            if (step > 0 && activeVolume >= 1f) {
                runCatching {
                    context.getSystemService(AudioManager::class.java).adjustStreamVolume(
                        AudioManager.STREAM_ALARM,
                        AudioManager.ADJUST_RAISE,
                        AudioManager.FLAG_SHOW_UI,
                    )
                }
            } else {
                setVolume(activeVolume + step)
            }
        }

        internal fun stop(context: Context) {
            runCatching {
                context.startService(
                    Intent(context, AdhanPlaybackService::class.java).setAction(STOP),
                )
            }
        }

        private fun routeIntent(context: Context, event: AdhanAlarm, follow: Boolean): Intent {
            val uri = Uri.parse("tamanina://open${event.route}").buildUpon().apply {
                if (follow) appendQueryParameter("follow", "1")
            }.build()
            return Intent(Intent.ACTION_VIEW, uri, context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }

        /** The adhan plays on the alarm stream, so only an alarm volume of zero silences it. */
        internal fun canPlaySound(context: Context): Boolean =
            context.getSystemService(AudioManager::class.java)
                .getStreamVolume(AudioManager.STREAM_ALARM) > 0

        /**
         * Posts the prayer-time notification. With [withSound] it plays the whole
         * bundled adhan on the alarm stream, for when the service could not play.
         */
        internal fun showAlert(context: Context, event: AdhanAlarm, withSound: Boolean) {
            val manager = context.getSystemService(NotificationManager::class.java)
            if (manager.areNotificationsEnabled()) {
                manager.notify(event.id, notification(context, event, playing = false, withSound = withSound))
            }
        }

        private fun action(context: Context, label: String, action: String) =
            Notification.Action.Builder(
                null,
                label,
                PendingIntent.getService(
                    context, PLAYBACK_ID,
                    Intent(context, AdhanPlaybackService::class.java).setAction(action),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            ).build()

        private fun channelId(vibrate: Boolean) =
            if (vibrate) "${PLAYBACK_CHANNEL}_vibration" else PLAYBACK_CHANNEL

        private fun notification(
            context: Context,
            event: AdhanAlarm,
            playing: Boolean,
            withSound: Boolean = false,
            paused: Boolean = false,
            launch: Boolean = true,
        ): Notification {
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(NotificationManager::class.java)
                val channelId = when {
                    withSound -> FALLBACK_CHANNEL
                    else -> channelId(event.vibrate)
                }
                val channel = NotificationChannel(
                    channelId,
                    context.getString(R.string.adhan_alert_channel),
                    NotificationManager.IMPORTANCE_HIGH,
                )
                if (withSound) {
                    channel.setSound(
                        Uri.parse("android.resource://${context.packageName}/${R.raw.adhan_full}"),
                        attributes,
                    )
                    manager.deleteNotificationChannel(OLD_FALLBACK_CHANNEL)
                    channel.enableVibration(true)
                } else {
                    channel.setSound(null, null)
                    channel.enableVibration(event.vibrate)
                }
                manager.createNotificationChannel(channel)
                Notification.Builder(context, channelId)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH)
            }
            val open = PendingIntent.getActivity(
                context, PLAYBACK_ID,
                if (playing) routeIntent(context, event, follow = true)
                else Intent(Intent.ACTION_VIEW, Uri.parse("tamanina://open/prayer-times"), context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            builder.setSmallIcon(R.drawable.ic_notification).setContentTitle(event.title)
                .setContentIntent(open).setOnlyAlertOnce(true).setAutoCancel(!playing)
                .setOngoing(playing)
                .setCategory(if (playing) Notification.CATEGORY_ALARM else Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
            if (playing) {
                // Shows the adhan screen over the lock screen. Android falls back to a
                // heads-up notification when the device is in use or the app is not allowed.
                // Pausing only updates the notification, so it must not open the screen again.
                if (launch) {
                    val full = PendingIntent.getActivity(
                        context, PLAYBACK_ID + 1,
                        routeIntent(context, event, follow = true).putExtra(EXTRA_ALARM_LAUNCH, true),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    )
                    builder.setFullScreenIntent(full, true)
                }
                val toggle = if (paused) event.resumeLabel ?: context.getString(R.string.adhan_resume)
                else event.pauseLabel ?: context.getString(R.string.adhan_pause)
                builder.addAction(action(context, toggle, if (paused) RESUME else PAUSE))
                builder.addAction(action(context, event.stopLabel, STOP))
            }
            return builder.build()
        }
    }
}
