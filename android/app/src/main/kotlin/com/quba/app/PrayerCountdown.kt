package com.quba.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * Optional live next-prayer countdown in the notification bar (Settings,
 * off by default): one silent, low-importance, ongoing notification
 * "Next: Asr 3:42 PM" whose header shows a live countdown Chronometer
 * (setUsesChronometer + setChronometerCountDown, setWhen = prayer time).
 *
 * Dart sends the upcoming prayers ({at, title, body}, texts already
 * localised) through the "quba/adhan_alarm" channel. Natively, one
 * AlarmManager alarm at the next prayer time fires
 * [PrayerCountdownReceiver], which re-posts the notification for the
 * following prayer and sets the next alarm, so it rolls on without the
 * app or a foreground service. [AdhanBootReceiver] restores it after a
 * reboot.
 */
object PrayerCountdown {
    private const val PREFS = "quba_prayer_countdown"
    private const val KEY_ITEMS = "items"
    private const val KEY_ON = "on"
    private const val KEY_CH_NAME = "channel_name"
    private const val KEY_CH_DESC = "channel_desc"

    const val ACTION_ROLL = "com.quba.app.COUNTDOWN_ROLL"
    const val CHANNEL = "prayer_countdown_v1"
    const val NOTIF_ID = 7920

    /** Request code of the roll alarm; 7920..7929 are reserved for this. */
    private const val REQ_ROLL = 7921
    private const val REQ_OPEN = 7922
    private const val MAX = 60

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Turn the countdown on with [items] and show it now. Returns how many were kept. */
    fun schedule(ctx: Context, items: List<JSONObject>, channelName: String, channelDesc: String): Int {
        val now = System.currentTimeMillis()
        val keep = items
            .filter { it.optLong("at", 0L) > now }
            .sortedBy { it.optLong("at") }
            .take(MAX)
        val arr = JSONArray()
        keep.forEach { arr.put(it) }
        prefs(ctx).edit()
            .putBoolean(KEY_ON, true)
            .putString(KEY_ITEMS, arr.toString())
            .putString(KEY_CH_NAME, channelName)
            .putString(KEY_CH_DESC, channelDesc)
            .apply()
        refresh(ctx)
        return keep.size
    }

    /** Turn it off: remove the notification and the roll alarm. */
    fun disable(ctx: Context) {
        prefs(ctx).edit().putBoolean(KEY_ON, false).remove(KEY_ITEMS).apply()
        cancelAlarm(ctx)
        try {
            nm(ctx).cancel(NOTIF_ID)
        } catch (_: Exception) {
        }
    }

    /**
     * Post the notification for the next prayer still ahead and set the
     * alarm that rolls it on. Safe to call any time (boot, alarm, Dart).
     */
    fun refresh(ctx: Context) {
        if (!prefs(ctx).getBoolean(KEY_ON, false)) return
        val now = System.currentTimeMillis()
        val next = stored(ctx).firstOrNull { it.optLong("at", 0L) > now + 1_000L }
        if (next == null) {
            // Nothing left (app not opened for a week): hide until Dart
            // sends a fresh list.
            cancelAlarm(ctx)
            try {
                nm(ctx).cancel(NOTIF_ID)
            } catch (_: Exception) {
            }
            return
        }
        val at = next.optLong("at", 0L)
        try {
            nm(ctx).notify(NOTIF_ID, build(ctx, next.optString("title"), next.optString("body"), at))
        } catch (_: Exception) {
            // Notifications blocked (POST_NOTIFICATIONS denied): nothing to show.
        }
        setAlarm(ctx, at + 500L)
    }

    private fun stored(ctx: Context): List<JSONObject> {
        val out = ArrayList<JSONObject>()
        try {
            val arr = JSONArray(prefs(ctx).getString(KEY_ITEMS, "[]") ?: "[]")
            for (i in 0 until arr.length()) out.add(arr.getJSONObject(i))
        } catch (_: Exception) {
        }
        out.sortBy { it.optLong("at", 0L) }
        return out
    }

    private fun nm(ctx: Context): NotificationManager =
        ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun immutable(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

    private fun build(ctx: Context, title: String, body: String, at: Long): Notification {
        val nm = nm(ctx)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(CHANNEL) == null) {
            val p = prefs(ctx)
            val ch = NotificationChannel(
                CHANNEL,
                (p.getString(KEY_CH_NAME, null) ?: "").ifEmpty { "Next prayer countdown" },
                NotificationManager.IMPORTANCE_LOW
            )
            ch.description = p.getString(KEY_CH_DESC, null) ?: ""
            ch.setSound(null, null)
            ch.enableVibration(false)
            ch.enableLights(false)
            ch.setShowBadge(false)
            ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(ch)
        }
        val open = Intent(ctx, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val openPi = PendingIntent.getActivity(
            ctx, REQ_OPEN, open, PendingIntent.FLAG_UPDATE_CURRENT or immutable()
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(ctx, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(ctx).setPriority(Notification.PRIORITY_LOW)
        }
        b.setSmallIcon(ctx.applicationInfo.icon)
            .setContentTitle(title.ifEmpty { "QUBA" })
            .setContentIntent(openPi)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setLocalOnly(true)
            .setShowWhen(true)
            .setWhen(at)
            .setUsesChronometer(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (body.isNotEmpty()) b.setContentText(body)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            b.setChronometerCountDown(true)
        }
        return b.build()
    }

    private fun rollIntent(ctx: Context, flags: Int): PendingIntent? {
        val i = Intent(ctx, PrayerCountdownReceiver::class.java).setAction(ACTION_ROLL)
        return PendingIntent.getBroadcast(ctx, REQ_ROLL, i, flags or immutable())
    }

    private fun cancelAlarm(ctx: Context) {
        val pi = rollIntent(ctx, PendingIntent.FLAG_NO_CREATE) ?: return
        try {
            (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pi)
        } catch (_: Exception) {
        }
        pi.cancel()
    }

    /** Exact when allowed (no alarm-clock icon: this is not an alarm), else inexact. */
    private fun setAlarm(ctx: Context, at: Long) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = rollIntent(ctx, PendingIntent.FLAG_UPDATE_CURRENT) ?: return
        val exactOk = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
        if (exactOk) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
                }
                return
            } catch (_: Exception) {
            }
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (_: Exception) {
        }
    }
}

/** Rolls the countdown to the next prayer (and re-syncs after a clock change). */
class PrayerCountdownReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            PrayerCountdown.ACTION_ROLL,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> PrayerCountdown.refresh(context)
        }
    }
}
