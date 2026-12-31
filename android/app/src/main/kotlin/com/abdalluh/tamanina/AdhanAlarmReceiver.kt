package com.abdalluh.tamanina

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.media.AudioManager
import android.os.Build
import android.os.PowerManager
import android.os.UserManager
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject

internal data class AdhanAlarm(
    val id: Int,
    val at: Long,
    val title: String,
    val stopLabel: String,
    val volume: Float,
    val vibrate: Boolean,
    val route: String = "/prayer-times",
    val soundPath: String? = null,
    val pauseLabel: String? = null,
    val resumeLabel: String? = null,
) {
    fun encode() = JSONObject().apply {
        soundPath?.let { put("soundPath", it) }
        pauseLabel?.let { put("pauseLabel", it) }
        resumeLabel?.let { put("resumeLabel", it) }
    }.put("id", id).put("at", at).put("title", title)
        .put("stopLabel", stopLabel).put("volume", volume.toDouble()).put("vibrate", vibrate)
        .put("route", route)

    companion object {
        fun decode(json: JSONObject) = AdhanAlarm(
            json.getInt("id"), json.getLong("at"), json.getString("title"),
            json.getString("stopLabel"), json.getDouble("volume").toFloat().coerceIn(0f, 1f),
            json.getBoolean("vibrate"), json.optString("route", "/prayer-times"),
            json.optString("soundPath", "").ifEmpty { null },
            json.optString("pauseLabel", "").ifEmpty { null },
            json.optString("resumeLabel", "").ifEmpty { null },
        )
    }
}

/**
 * Preferences that can be read before the first unlock after a restart. A phone
 * that updates itself overnight is still locked at Fajr, and must sound anyway.
 */
private fun bootPreferences(context: Context, name: String): SharedPreferences {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
        return context.getSharedPreferences(name, Context.MODE_PRIVATE)
    }
    val storage = context.createDeviceProtectedStorageContext()
    val target = storage.getSharedPreferences(name, Context.MODE_PRIVATE)
    // Earlier versions kept these where they need the phone to be unlocked.
    if (target.all.isEmpty() && context.getSystemService(UserManager::class.java).isUserUnlocked) {
        storage.moveSharedPreferencesFrom(context, name)
        return storage.getSharedPreferences(name, Context.MODE_PRIVATE)
    }
    return target
}

/** Keeps the last few adhan outcomes so the app can show why nothing played. */
internal object AdhanLog {
    private const val KEY = "log"

    private fun prefs(context: Context) = bootPreferences(context, "tamanina_adhan_log")

    fun record(context: Context, message: String) {
        runCatching {
            val old = JSONArray(prefs(context).getString(KEY, "[]") ?: "[]")
            val next = JSONArray()
            next.put(JSONObject().put("at", System.currentTimeMillis()).put("message", message))
            for (i in 0 until minOf(old.length(), 7)) next.put(old.getJSONObject(i))
            prefs(context).edit().putString(KEY, next.toString()).apply()
        }
        Log.i("TamaninaAdhan", message)
    }

    fun read(context: Context): List<Map<String, Any>> = runCatching {
        val array = JSONArray(prefs(context).getString(KEY, "[]") ?: "[]")
        List(array.length()) {
            val item = array.getJSONObject(it)
            mapOf<String, Any>("at" to item.getLong("at"), "message" to item.getString("message"))
        }
    }.getOrDefault(emptyList())
}

internal object AdhanAlarms {
    const val FIRE = "com.abdalluh.tamanina.ADHAN_FIRE"
    const val EVENT_ID = "eventId"
    const val EVENT_TIME = "eventTime"
    private const val QUEUE = "queue"
    private const val EXACT = "exact"

    /** The shortest window Android accepts for an inexact alarm. */
    private const val AWAKE_WINDOW_MS = 10 * 60_000L
    private const val AWAKE_OFFSET = 1_000_000

    private fun prefs(context: Context) = bootPreferences(context, "tamanina_adhan_alarms")

    /**
     * Whether the alarms can ring on time and start playback by themselves. New
     * installs on Android 14 and later start without this permission.
     */
    fun exactAllowed(context: Context): Boolean = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
        context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

    private fun parse(payload: String): List<AdhanAlarm> {
        val json = JSONArray(payload)
        return List(json.length()) { AdhanAlarm.decode(json.getJSONObject(it)) }
    }

    private fun saved(context: Context): List<AdhanAlarm> =
        runCatching { parse(prefs(context).getString(QUEUE, "[]") ?: "[]") }
            .getOrDefault(emptyList())

    private fun save(context: Context, events: List<AdhanAlarm>): Boolean =
        prefs(context).edit().putString(QUEUE, JSONArray(events.map { it.encode() }).toString()).commit()

    fun replace(context: Context, payload: String): List<Int> {
        val previous = saved(context).associateBy { it.id }
        val now = System.currentTimeMillis()
        val next = parse(payload).filter { it.at > now }
        val intact = isIntact(context, previous.values.filter { it.at > now })
        val active = next.filter { event ->
            (intact && previous[event.id] == event) || schedule(context, event)
        }
        prefs(context).edit().putBoolean(EXACT, exactAllowed(context)).apply()
        val ids = active.map { it.id }.toSet()
        // A refresh of the prayer plan must not cancel a test the user just started.
        val test = previous[TEST_ID]?.takeIf { it.at > System.currentTimeMillis() }
        previous.keys.filterNot { it in ids || it == test?.id }.forEach { cancel(context, it) }
        check(save(context, active + listOfNotNull(test))) { "Could not persist adhan alarms" }
        if (active.isEmpty() && test == null) context.stopService(Intent(context, AdhanPlaybackService::class.java))
        return active.map { it.id }
    }

    /**
     * Whether the saved alarms are still registered with Android. It drops them
     * all when the app is force-stopped, which some phones do by themselves, and
     * when the exact-alarm permission changes.
     */
    private fun isIntact(context: Context, future: Collection<AdhanAlarm>): Boolean {
        val first = future.minByOrNull { it.at } ?: return true
        return prefs(context).getBoolean(EXACT, false) == exactAllowed(context) &&
            pending(context, first.id) != null
    }

    fun restore(context: Context) {
        val future = saved(context).filter { it.at > System.currentTimeMillis() }
        future.forEach { schedule(context, it) }
        save(context, future)
        prefs(context).edit().putBoolean(EXACT, exactAllowed(context)).apply()
    }

    fun consume(context: Context, intent: Intent): AdhanAlarm? {
        val queue = saved(context)
        val id = intent.getIntExtra(EVENT_ID, -1)
        val at = intent.getLongExtra(EVENT_TIME, -1)
        val event = queue.firstOrNull { it.id == id && it.at == at } ?: return null
        save(context, queue.filterNot { it.id == id })
        cancel(context, id)
        return event
    }

    private fun intent(context: Context) =
        Intent(context, AdhanAlarmReceiver::class.java).setAction(FIRE)

    private fun operation(context: Context, event: AdhanAlarm, code: Int = event.id) =
        PendingIntent.getBroadcast(
            context, code, intent(context).putExtra(EVENT_ID, event.id)
                .putExtra(EVENT_TIME, event.at),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    /**
     * Uses an alarm-clock alarm, which fires on time in Doze and lets the service
     * start and play in the background.
     *
     * Without the exact-alarm permission Android refuses it. Two plain alarms then
     * share the work, and whichever comes first is used: one keeps to ten minutes
     * while the phone is awake, the other still fires in Doze but may be an hour
     * late. The adhan then plays as the sound of a notification.
     */
    private fun schedule(context: Context, event: AdhanAlarm): Boolean {
        val operation = operation(context, event)
        val show = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val alarms = context.getSystemService(AlarmManager::class.java)
        return runCatching {
            if (exactAllowed(context)) {
                pending(context, event.id + AWAKE_OFFSET)?.let(alarms::cancel)
                alarms.setAlarmClock(AlarmManager.AlarmClockInfo(event.at, show), operation)
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, event.at, operation)
                alarms.setWindow(
                    AlarmManager.RTC_WAKEUP, event.at, AWAKE_WINDOW_MS,
                    operation(context, event, event.id + AWAKE_OFFSET),
                )
            }
        }.onFailure { AdhanLog.record(context, "schedule failed: ${it.javaClass.simpleName}") }.isSuccess
    }

    const val TEST_ID = 999001

    /** Schedules an adhan about ten seconds from now to check the whole chain. */
    fun scheduleTest(
        context: Context,
        title: String,
        stopLabel: String,
        volume: Double,
        pauseLabel: String? = null,
        resumeLabel: String? = null,
    ): Boolean {
        val event = AdhanAlarm(
            TEST_ID, System.currentTimeMillis() + 10_000, title, stopLabel,
            volume.toFloat().coerceIn(0f, 1f), true,
            "/adhan?prayer=Test&arabic=%D8%A7%D8%AE%D8%AA%D8%A8%D8%A7%D8%B1&fajr=false",
            pauseLabel = pauseLabel,
            resumeLabel = resumeLabel,
        )
        save(context, saved(context).filterNot { it.id == TEST_ID } + event)
        val ok = schedule(context, event)
        AdhanLog.record(context, if (ok) "test scheduled for 10s" else "test could not be scheduled")
        return ok
    }

    fun diagnostics(context: Context): Map<String, Any?> {
        val notifications = context.getSystemService(NotificationManager::class.java)
        val audio = context.getSystemService(AudioManager::class.java)
        val power = context.getSystemService(PowerManager::class.java)
        val queue = saved(context)
        return mapOf(
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "sdk" to Build.VERSION.SDK_INT,
            "notificationsEnabled" to notifications.areNotificationsEnabled(),
            "exactAlarmsAllowed" to exactAllowed(context),
            "fullScreenAllowed" to (Build.VERSION.SDK_INT < 34 || notifications.canUseFullScreenIntent()),
            "interruptionFilter" to notifications.currentInterruptionFilter,
            "ringerMode" to audio.ringerMode,
            "alarmVolume" to audio.getStreamVolume(AudioManager.STREAM_ALARM),
            "alarmVolumeMax" to audio.getStreamMaxVolume(AudioManager.STREAM_ALARM),
            "batteryUnrestricted" to power.isIgnoringBatteryOptimizations(context.packageName),
            "scheduled" to queue.size,
            "nextAt" to queue.minOfOrNull { it.at },
            "log" to AdhanLog.read(context),
        )
    }

    private fun pending(context: Context, id: Int): PendingIntent? = PendingIntent.getBroadcast(
        context, id, intent(context),
        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun cancel(context: Context, id: Int) {
        for (code in listOf(id, id + AWAKE_OFFSET)) {
            val operation = pending(context, code) ?: continue
            context.getSystemService(AlarmManager::class.java).cancel(operation)
            operation.cancel()
        }
    }
}

class AdhanAlarmReceiver : BroadcastReceiver() {
    private companion object {
        /** After this the adhan is no longer a call to prayer, only a reminder. */
        const val PLAY_WITHIN_SECONDS = 180
        const val REMIND_WITHIN_SECONDS = 30 * 60
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_LOCKED_BOOT_COMPLETED, Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED -> AdhanAlarms.restore(context)
            AdhanAlarms.FIRE -> {
                // The second of two inexact alarms finds its prayer already handled.
                val event = AdhanAlarms.consume(context, intent) ?: return
                val lateSeconds = (System.currentTimeMillis() - event.at) / 1000
                if (lateSeconds > PLAY_WITHIN_SECONDS) {
                    AdhanLog.record(context, "alarm for ${event.title} came ${lateSeconds}s late: no adhan")
                    if (lateSeconds <= REMIND_WITHIN_SECONDS) {
                        AdhanPlaybackService.showAlert(context, event, withSound = false)
                    }
                    return
                }
                val canPlay = AdhanPlaybackService.canPlaySound(context)
                val started = canPlay && AdhanPlaybackService.start(context, event)
                AdhanLog.record(
                    context,
                    if (started) "${event.title}: playback service started"
                    else "${event.title}: fallback notification (alarm volume ok=$canPlay)",
                )
                if (!started) AdhanPlaybackService.showAlert(context, event, withSound = true)
            }
        }
    }
}
