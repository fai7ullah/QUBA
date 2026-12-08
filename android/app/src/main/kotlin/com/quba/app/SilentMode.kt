package com.quba.app

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.media.AudioManager
import android.os.Build
import org.json.JSONArray

/**
 * Auto-silent during prayer.
 *
 * Dart computes the prayer windows ([start, end] in epoch millis) and
 * hands them over through the "quba/silent" MethodChannel. Each window
 * gets two AlarmManager alarms that fire [SilentModeReceiver]:
 *  - START: if the ringer is NORMAL, remember that and switch it to
 *    vibrate (or silent). A phone the user already silenced is left
 *    alone, and is therefore never "restored" either.
 *  - END: put the ringer back to what it was, but only when it is still
 *    in the mode we set (a manual change in between always wins).
 *
 * Changing the ringer needs Do Not Disturb (notification policy) access
 * on Android 7+; without it START does nothing. Windows are persisted so
 * [SilentModeBootReceiver] can re-register them after a reboot.
 */
object SilentMode {
    private const val PREFS = "quba_silent_mode"
    private const val KEY_WINDOWS = "windows"
    private const val KEY_MODE = "mode"
    private const val KEY_ACTIVE = "active"
    private const val KEY_PREV = "prev_ringer"
    private const val KEY_SET = "set_ringer"
    private const val KEY_UNTIL = "active_until"

    const val ACTION_START = "com.quba.app.SILENT_START"
    const val ACTION_END = "com.quba.app.SILENT_END"
    const val EXTRA_END = "end"

    /** Request codes 7700..7779: two per window, never shared with others. */
    private const val REQ_BASE = 7700
    const val MAX_WINDOWS = 40

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun hasAccess(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.isNotificationPolicyAccessGranted
    }

    /** Replace every registered window with [windows]. */
    fun schedule(ctx: Context, windows: List<LongArray>, mode: String) {
        cancelAlarms(ctx)
        val now = System.currentTimeMillis()
        val keep = windows
            .filter { it.size == 2 && it[1] > it[0] && it[1] > now }
            .sortedBy { it[0] }
            .take(MAX_WINDOWS)
        val arr = JSONArray()
        for (w in keep) {
            arr.put(JSONArray().put(w[0]).put(w[1]))
        }
        prefs(ctx).edit()
            .putString(KEY_WINDOWS, arr.toString())
            .putString(KEY_MODE, if (mode == "silent") "silent" else "vibrate")
            .apply()
        register(ctx, keep)
    }

    /** Feature turned off: drop every alarm and restore the ringer now. */
    fun disable(ctx: Context) {
        cancelAlarms(ctx)
        prefs(ctx).edit().remove(KEY_WINDOWS).apply()
        end(ctx)
    }

    /** After a reboot: finish a window that ended while off, re-register the rest. */
    fun restoreAfterBoot(ctx: Context) {
        val p = prefs(ctx)
        if (p.getBoolean(KEY_ACTIVE, false) &&
            p.getLong(KEY_UNTIL, 0L) <= System.currentTimeMillis()
        ) {
            end(ctx)
        }
        register(ctx, storedWindows(ctx))
    }

    private fun storedWindows(ctx: Context): List<LongArray> {
        val out = ArrayList<LongArray>()
        try {
            val arr = JSONArray(prefs(ctx).getString(KEY_WINDOWS, "[]") ?: "[]")
            for (i in 0 until arr.length()) {
                val w = arr.getJSONArray(i)
                out.add(longArrayOf(w.getLong(0), w.getLong(1)))
            }
        } catch (_: Exception) {
        }
        return out
    }

    private fun register(ctx: Context, windows: List<LongArray>) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        windows.forEachIndexed { i, w ->
            if (i >= MAX_WINDOWS) return@forEachIndexed
            if (w[1] <= now) return@forEachIndexed
            if (w[0] > now) {
                pending(ctx, ACTION_START, REQ_BASE + i * 2, w[1], PendingIntent.FLAG_UPDATE_CURRENT)
                    ?.let { setAlarm(am, w[0], it) }
            }
            pending(ctx, ACTION_END, REQ_BASE + i * 2 + 1, w[1], PendingIntent.FLAG_UPDATE_CURRENT)
                ?.let { setAlarm(am, w[1], it) }
        }
    }

    private fun cancelAlarms(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until MAX_WINDOWS) {
            for ((action, req) in listOf(
                ACTION_START to REQ_BASE + i * 2,
                ACTION_END to REQ_BASE + i * 2 + 1,
            )) {
                val pi = pending(ctx, action, req, 0L, PendingIntent.FLAG_NO_CREATE)
                if (pi != null) {
                    try {
                        am.cancel(pi)
                    } catch (_: Exception) {
                    }
                    pi.cancel()
                }
            }
        }
    }

    private fun immutable(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

    private fun pending(
        ctx: Context,
        action: String,
        requestCode: Int,
        end: Long,
        flags: Int,
    ): PendingIntent? {
        val intent = Intent(ctx, SilentModeReceiver::class.java)
            .setAction(action)
            .putExtra(EXTRA_END, end)
        return PendingIntent.getBroadcast(ctx, requestCode, intent, flags or immutable())
    }

    private fun setAlarm(am: AlarmManager, at: Long, pi: PendingIntent) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (_: SecurityException) {
            try {
                am.set(AlarmManager.RTC_WAKEUP, at, pi)
            } catch (_: Exception) {
            }
        }
    }

    /** Window started: silence a phone that is currently ringing normally. */
    fun start(ctx: Context, end: Long) {
        if (end <= System.currentTimeMillis()) return
        if (!hasAccess(ctx)) return
        val p = prefs(ctx)
        if (p.getBoolean(KEY_ACTIVE, false)) {
            // Overlapping windows: extend the current one.
            if (end > p.getLong(KEY_UNTIL, 0L)) p.edit().putLong(KEY_UNTIL, end).apply()
            return
        }
        val audio = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        val target = if (p.getString(KEY_MODE, "vibrate") == "silent") {
            AudioManager.RINGER_MODE_SILENT
        } else {
            AudioManager.RINGER_MODE_VIBRATE
        }
        try {
            audio.ringerMode = target
        } catch (_: SecurityException) {
            return
        }
        p.edit()
            .putBoolean(KEY_ACTIVE, true)
            .putInt(KEY_PREV, AudioManager.RINGER_MODE_NORMAL)
            .putInt(KEY_SET, audio.ringerMode)
            .putLong(KEY_UNTIL, end)
            .apply()
    }

    /** Window ended: restore the ringer unless the user changed it meanwhile. */
    fun end(ctx: Context) {
        val p = prefs(ctx)
        if (!p.getBoolean(KEY_ACTIVE, false)) return
        val audio = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (audio.ringerMode == p.getInt(KEY_SET, -1)) {
            try {
                audio.ringerMode = p.getInt(KEY_PREV, AudioManager.RINGER_MODE_NORMAL)
            } catch (_: SecurityException) {
            }
        }
        p.edit().putBoolean(KEY_ACTIVE, false).remove(KEY_SET).remove(KEY_UNTIL).apply()
    }

    /** END alarm for a window that an overlapping one extended: wait for the later end. */
    fun endIfDue(ctx: Context) {
        val until = prefs(ctx).getLong(KEY_UNTIL, 0L)
        if (until > System.currentTimeMillis() + 60_000L) return
        end(ctx)
    }
}

class SilentModeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            SilentMode.ACTION_START ->
                SilentMode.start(context, intent.getLongExtra(SilentMode.EXTRA_END, 0L))
            SilentMode.ACTION_END -> SilentMode.endIfDue(context)
        }
    }
}

class SilentModeBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON" -> SilentMode.restoreAfterBoot(context)
        }
    }
}
