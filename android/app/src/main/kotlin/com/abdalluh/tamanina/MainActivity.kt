package com.abdalluh.tamanina

import android.app.KeyguardManager
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.KeyEvent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class MainActivity : AudioServiceActivity() {
    private var adhanVolumeKeyOwner: Int? = null

    companion object {
        private var open: WeakReference<MainActivity>? = null

        /**
         * Lets an app that was left open behind the lock screen show the adhan.
         * Android delivers the launch intent only to a visible activity, so one
         * hidden by the lock screen would never see it. Call on the main thread.
         */
        fun showAdhanOverLockScreen(context: Context) {
            val activity = open?.get() ?: return
            if (context.getSystemService(KeyguardManager::class.java)?.isKeyguardLocked != true) return
            // Without the full-screen launch, the phone would wake to whatever page was open.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
                !context.getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
            ) return
            activity.showOverLockScreen(true)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        open = WeakReference(this)
        applyLockScreenMode(intent)
    }

    override fun onDestroy() {
        if (open?.get() === this) open = null
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        applyLockScreenMode(intent)
    }

    override fun onStop() {
        super.onStop()
        // The screen turning off during the adhan also stops the activity. Waking the
        // phone should show the adhan again, not the plain lock screen.
        if (!AdhanPlaybackService.isPlaying) showOverLockScreen(false)
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (adhanVolumeKeyOwner != null) {
            val step = when (event.keyCode) {
                KeyEvent.KEYCODE_VOLUME_DOWN -> -0.1f
                KeyEvent.KEYCODE_VOLUME_UP -> 0.1f
                else -> 0f
            }
            if (step != 0f) {
                // Some devices route the keys to media despite the window's
                // stream hint. Adjust this adhan without changing other alarms.
                if (event.action == KeyEvent.ACTION_DOWN) {
                    AdhanPlaybackService.adjustVolume(this, step)
                }
                return true
            }
        }
        return super.dispatchKeyEvent(event)
    }

    // Only the adhan full-screen launch may appear over the lock screen.
    private fun applyLockScreenMode(intent: Intent?) {
        showOverLockScreen(intent?.getBooleanExtra(AdhanPlaybackService.EXTRA_ALARM_LAUNCH, false) == true)
    }

    private fun showOverLockScreen(show: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(show)
            setTurnScreenOn(show)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.abdalluh.tamanina/adhan_alarms"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "replace" -> runCatching {
                    AdhanAlarms.replace(applicationContext, call.arguments as String)
                }.onSuccess { result.success(it) }.onFailure {
                    result.error("adhan_schedule", "Could not save adhan alarms", null)
                }
                "status" -> result.success(AdhanPlaybackService.status(applicationContext))
                "pause" -> result.success(AdhanPlaybackService.pause())
                "resume" -> result.success(AdhanPlaybackService.resume())
                "seek" -> {
                    val position = (call.arguments as? Number)?.toInt()
                    result.success(position != null && AdhanPlaybackService.seekTo(position))
                }
                "setAlarmVolume" -> {
                    val level = (call.arguments as? Number)?.toFloat()
                    result.success(
                        level != null && AdhanPlaybackService.setAlarmVolume(applicationContext, level),
                    )
                }
                "setAlarmVolumeKeys" -> {
                    val owner = call.argument<Int>("owner")
                    if (owner != null) {
                        if (call.argument<Boolean>("enabled") == true) {
                            adhanVolumeKeyOwner = owner
                            volumeControlStream = AudioManager.STREAM_ALARM
                        } else if (adhanVolumeKeyOwner == owner) {
                            // An outgoing screen can be disposed after its replacement opens.
                            adhanVolumeKeyOwner = null
                            volumeControlStream = AudioManager.USE_DEFAULT_STREAM_TYPE
                        }
                    }
                    result.success(null)
                }
                "setVolume" -> {
                    val level = (call.arguments as? Number)?.toFloat()
                    result.success(level != null && AdhanPlaybackService.setVolume(level))
                }
                "diagnostics" -> result.success(AdhanAlarms.diagnostics(applicationContext))
                "scheduleTest" -> {
                    val args = call.arguments as? Map<*, *>
                    result.success(
                        AdhanAlarms.scheduleTest(
                            applicationContext,
                            args?.get("title") as? String ?: "Adhan test",
                            args?.get("stopLabel") as? String ?: "Stop",
                            (args?.get("volume") as? Number)?.toDouble() ?: 1.0,
                            args?.get("pauseLabel") as? String,
                            args?.get("resumeLabel") as? String,
                        ),
                    )
                }
                "openBatterySettings" -> {
                    runCatching {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    }.onFailure {
                        runCatching {
                            startActivity(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
                            )
                        }
                    }
                    result.success(null)
                }
                "stop" -> {
                    AdhanPlaybackService.stop(applicationContext)
                    result.success(null)
                }
                "closeOverLockScreen" -> {
                    showOverLockScreen(false)
                    val locked = getSystemService(KeyguardManager::class.java)?.isKeyguardLocked == true
                    if (locked) finishAndRemoveTask()
                    result.success(locked)
                }
                "canUseFullScreenIntent" -> result.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
                        getSystemService(NotificationManager::class.java).canUseFullScreenIntent(),
                )
                "openFullScreenIntentSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        runCatching {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                    Uri.parse("package:$packageName"),
                                ),
                            )
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.abdalluh.tamanina/home_widgets"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "publish" -> {
                    val payload = call.arguments as? String
                    if (payload == null) {
                        result.error("invalid_data", "Widget data must be a JSON string", null)
                    } else {
                        WorshipWidgetProvider.publish(applicationContext, payload)
                        result.success(null)
                    }
                }
                "publishStreak" -> {
                    (call.arguments as? String)?.let {
                        WorshipWidgetProvider.publishStreak(applicationContext, it)
                    }
                    result.success(null)
                }
                "prayerBoard" -> {
                    PrayerBoard.setEnabled(applicationContext, call.arguments == true)
                    result.success(null)
                }
                "publishTasbeeh" -> {
                    val count = call.arguments as? Int
                    if (count == null) {
                        result.error("invalid_count", "Tasbeeh count must be an integer", null)
                    } else {
                        WorshipWidgetProvider.publishTasbeeh(applicationContext, count)
                        result.success(null)
                    }
                }
                "pin" -> {
                    val manager = AppWidgetManager.getInstance(this)
                    val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        manager.isRequestPinAppWidgetSupported
                    val kind = WorshipWidgetKind.entries.firstOrNull {
                        it.name.equals(call.arguments as? String, ignoreCase = true)
                    } ?: WorshipWidgetKind.PRAYER
                    result.success(supported && manager.requestPinAppWidget(
                        WorshipWidgetProvider.component(this, kind), null, null
                    ))
                }
                else -> result.notImplemented()
            }
        }
    }
}
