package com.abdalluh.tamanina

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * The quiet notification that stays in the shade: the current prayer, the time
 * left to the next one and today's times.
 *
 * Android counts the clocks by itself, so nothing runs in the background. The
 * notification is only drawn again when a prayer time comes and at midnight.
 */
internal object PrayerBoard {
    const val REFRESH = "com.abdalluh.tamanina.PRAYER_BOARD_REFRESH"
    private const val CHANNEL = "tamanina_prayer_board"
    private const val ID = 22100
    private const val ENABLED = "prayer_board"
    private const val WINDOW_MS = 10 * 60_000L

    private fun prefs(context: Context) =
        context.getSharedPreferences("worship_widget", Context.MODE_PRIVATE)

    fun setEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(ENABLED, enabled).apply()
        refresh(context)
    }

    fun refresh(context: Context) {
        val notifications = context.getSystemService(NotificationManager::class.java)
        val alarms = context.getSystemService(AlarmManager::class.java)
        val now = System.currentTimeMillis()
        val snapshot = WorshipWidgetProvider.state(context)
        val next = snapshot.prayers.firstOrNull { it.at > now }
        // Off until the app has asked for it once, so an update alone shows nothing.
        if (!prefs(context).getBoolean(ENABLED, false) || next == null) {
            notifications.cancel(ID)
            alarms.cancel(refreshIntent(context))
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    if (snapshot.arabic) "شريط مواقيت الصلاة" else "Prayer times bar",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    setShowBadge(false)
                    enableVibration(false)
                    setSound(null, null)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                },
            )
        }
        val current = snapshot.prayers.lastOrNull { it.at <= now } ?: snapshot.previous
        notifications.notify(ID, build(context, snapshot, current, next, now))
        schedule(context, alarms, snapshot, next.at, now)
    }

    private fun build(
        context: Context, snapshot: WorshipWidgetProvider.Snapshot,
        current: WorshipWidgetProvider.Prayer?, next: WorshipWidgetProvider.Prayer, now: Long,
    ): Notification {
        val arabic = snapshot.arabic
        val format = WorshipWidgetProvider.clock(context, snapshot)
        fun views(layout: Int) = RemoteViews(context.packageName, layout).apply {
            setInt(
                R.id.board, "setLayoutDirection",
                if (arabic) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR,
            )
            setViewVisibility(R.id.board_current, if (current == null) View.GONE else View.VISIBLE)
            if (current != null) {
                setTextViewText(R.id.board_current_name, if (arabic) "صلاة ${current.name}" else current.name)
                setChronometer(
                    R.id.board_elapsed, SystemClock.elapsedRealtime() - (now - current.at),
                    if (arabic) "منذ %s" else "%s ago", true,
                )
            }
            setTextViewText(
                R.id.board_next_name,
                if (arabic) "${next.name} ${format.format(Date(next.at))}"
                else "${next.name} at ${format.format(Date(next.at))}",
            )
            setChronometerCountDown(R.id.board_countdown, true)
        }
        val remaining = SystemClock.elapsedRealtime() + (next.at - now)
        val compact = views(R.layout.prayer_board_compact).apply {
            setChronometer(R.id.board_countdown, remaining, if (arabic) "بعد %s" else "in %s", true)
        }
        val expanded = views(R.layout.prayer_board_expanded).apply {
            setChronometer(R.id.board_countdown, remaining, null, true)
            bindTimes(context, this, snapshot, current, next, now, format)
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }
        fun action(icon: Int, title: String, code: Int, route: String) = Notification.Action.Builder(
            Icon.createWithResource(context, icon), title, open(context, code, route),
        ).build()
        return builder
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(context.getColor(R.color.worship_widget_gold))
            // Read by watches and by screen readers instead of the custom views.
            .setContentTitle(
                if (arabic) "الصلاة القادمة: ${next.name}" else "Next prayer: ${next.name}",
            )
            .setContentText(format.format(Date(next.at)))
            .setCustomContentView(compact)
            .setCustomBigContentView(expanded)
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setContentIntent(open(context, 1, "prayer-times"))
            .addAction(
                action(
                    R.drawable.ic_widget_prayer,
                    if (arabic) "تحديث الموقع" else "Update location", 2,
                    "prayer-times?refresh=location",
                ),
            )
            .addAction(
                action(
                    R.drawable.ic_widget_prayer,
                    if (arabic) "مواقيت الصلاة" else "Prayer times", 3, "prayer-times",
                ),
            )
            .setCategory(Notification.CATEGORY_STATUS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setLocalOnly(true)
            .build()
    }

    private fun bindTimes(
        context: Context, views: RemoteViews, snapshot: WorshipWidgetProvider.Snapshot,
        current: WorshipWidgetProvider.Prayer?, next: WorshipWidgetProvider.Prayer,
        now: Long, format: SimpleDateFormat,
    ) {
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).apply { timeZone = snapshot.zone }
        fun on(at: Long) = snapshot.prayers.filter { day.format(Date(it.at)) == day.format(Date(at)) }
        val today = on(now)
        // Before Fajr last night's Isha is not in today's row, so Fajr is marked.
        val marked = today.firstOrNull { it.at == current?.at } ?: next
        views.removeAllViews(R.id.board_times)
        for (prayer in today.ifEmpty { on(next.at) }.take(5)) {
            val cell = RemoteViews(context.packageName, R.layout.worship_widget_prayer_cell)
            val time = format.format(Date(prayer.at))
            cell.setTextViewText(R.id.widget_prayer_name, prayer.name)
            cell.setTextViewText(R.id.widget_prayer_time, time)
            cell.setContentDescription(R.id.widget_prayer_cell, "${prayer.name}: $time")
            if (prayer == marked) {
                cell.setInt(R.id.widget_prayer_cell, "setBackgroundResource", R.drawable.worship_widget_selection)
                cell.setTextColor(R.id.widget_prayer_time, context.getColor(R.color.worship_widget_gold))
            }
            views.addView(R.id.board_times, cell)
        }
    }

    private fun open(context: Context, code: Int, route: String): PendingIntent = PendingIntent.getActivity(
        context, ID + code,
        Intent(Intent.ACTION_VIEW, Uri.parse("tamanina://open/$route"), context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun refreshIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, ID, Intent(context, PrayerBoardReceiver::class.java).setAction(REFRESH),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Draws again at the next prayer or at midnight, without waking a sleeping phone. */
    private fun schedule(
        context: Context, alarms: AlarmManager, snapshot: WorshipWidgetProvider.Snapshot,
        next: Long, now: Long,
    ) {
        val midnight = Calendar.getInstance(snapshot.zone).apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 1)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.DAY_OF_MONTH, 1)
        }.timeInMillis
        val at = minOf(next, midnight)
        val intent = refreshIntent(context)
        runCatching {
            if (AdhanAlarms.exactAllowed(context)) {
                alarms.setExact(AlarmManager.RTC, at, intent)
            } else {
                alarms.setWindow(AlarmManager.RTC, at, WINDOW_MS, intent)
            }
        }.onFailure { alarms.set(AlarmManager.RTC, at, intent) }
    }
}

class PrayerBoardReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = PrayerBoard.refresh(context)
}
