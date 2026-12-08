package com.quba.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import org.json.JSONArray
import org.json.JSONObject

/**
 * Native Adhan alarms.
 *
 * Some OEM builds (ColorOS/OPPO, MIUI) show a scheduled notification but
 * drop its channel sound. So the Adhan is played by QUBA itself, like a
 * clock alarm: AlarmManager.setAlarmClock fires [AdhanAlarmReceiver],
 * which starts [AdhanService]. The service shows the prayer notification
 * (with a Stop button) and plays the raw Adhan with MediaPlayer on the
 * ALARM stream, then stops itself when the Adhan ends.
 *
 * Dart sends every upcoming prayer through the "quba/adhan_alarm"
 * channel; they are persisted so [AdhanBootReceiver] can re-register
 * them after a reboot or an app update.
 */
object AdhanAlarm {
    private const val PREFS = "quba_adhan_alarm"
    private const val KEY_ITEMS = "items"
    private const val KEY_COUNT = "count"

    const val ACTION_FIRE = "com.quba.app.ADHAN_FIRE"
    const val EXTRA_INDEX = "index"

    /** Request codes 7800..7899, never shared with other alarms. */
    private const val REQ_BASE = 7800
    const val MAX = 80

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Replace every Adhan alarm. Returns how many were registered. */
    fun schedule(ctx: Context, items: List<JSONObject>): Int {
        cancelAll(ctx)
        val now = System.currentTimeMillis()
        val keep = items
            .filter { it.optLong("at", 0L) > now }
            .sortedBy { it.optLong("at") }
            .take(MAX)
        val arr = JSONArray()
        keep.forEach { arr.put(it) }
        prefs(ctx).edit()
            .putString(KEY_ITEMS, arr.toString())
            .putInt(KEY_COUNT, keep.size)
            .apply()
        return register(ctx, keep)
    }

    fun disable(ctx: Context) {
        cancelAll(ctx)
        prefs(ctx).edit().remove(KEY_ITEMS).putInt(KEY_COUNT, 0).apply()
    }

    fun restoreAfterBoot(ctx: Context) {
        register(ctx, stored(ctx))
    }

    const val TEST_INDEX = 99

    /** One-off test Adhan, independent of the prayer list. */
    fun scheduleTest(ctx: Context, item: JSONObject): Boolean {
        prefs(ctx).edit().putString("test", item.toString()).apply()
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pending(ctx, TEST_INDEX, PendingIntent.FLAG_UPDATE_CURRENT) ?: return false
        return setAlarm(ctx, am, item.optLong("at", 0L), pi)
    }

    fun item(ctx: Context, index: Int): JSONObject? {
        if (index == TEST_INDEX) {
            return try {
                JSONObject(prefs(ctx).getString("test", null) ?: return null)
            } catch (_: Exception) {
                null
            }
        }
        val list = stored(ctx)
        return if (index in list.indices) list[index] else null
    }

    private fun stored(ctx: Context): List<JSONObject> {
        val out = ArrayList<JSONObject>()
        try {
            val arr = JSONArray(prefs(ctx).getString(KEY_ITEMS, "[]") ?: "[]")
            for (i in 0 until arr.length()) out.add(arr.getJSONObject(i))
        } catch (_: Exception) {
        }
        return out
    }

    private fun register(ctx: Context, items: List<JSONObject>): Int {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        var n = 0
        items.forEachIndexed { i, it ->
            val at = it.optLong("at", 0L)
            if (at <= now || i >= MAX) return@forEachIndexed
            val pi = pending(ctx, i, PendingIntent.FLAG_UPDATE_CURRENT) ?: return@forEachIndexed
            if (setAlarm(ctx, am, at, pi)) n++
        }
        return n
    }

    private fun cancelAll(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until MAX) {
            val pi = pending(ctx, i, PendingIntent.FLAG_NO_CREATE) ?: continue
            try {
                am.cancel(pi)
            } catch (_: Exception) {
            }
            pi.cancel()
        }
    }

    private fun immutable(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

    private fun pending(ctx: Context, index: Int, flags: Int): PendingIntent? {
        val intent = Intent(ctx, AdhanAlarmReceiver::class.java)
            .setAction(ACTION_FIRE)
            .putExtra(EXTRA_INDEX, index)
        return PendingIntent.getBroadcast(ctx, REQ_BASE + index, intent, flags or immutable())
    }

    fun openAppIntent(ctx: Context): PendingIntent {
        val open = Intent(ctx, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            ctx, 7799, open, PendingIntent.FLAG_UPDATE_CURRENT or immutable()
        )
    }

    /** Alarm-clock first (never delayed by OEM battery savers), then exact, then inexact. */
    private fun setAlarm(ctx: Context, am: AlarmManager, at: Long, pi: PendingIntent): Boolean {
        val exactOk = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
        if (exactOk) {
            try {
                am.setAlarmClock(AlarmManager.AlarmClockInfo(at, openAppIntent(ctx)), pi)
                return true
            } catch (_: Exception) {
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
                }
                return true
            } catch (_: Exception) {
            }
        }
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, at, pi)
            }
            true
        } catch (_: Exception) {
            false
        }
    }
}

class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != AdhanAlarm.ACTION_FIRE) return
        val item = AdhanAlarm.item(context, intent.getIntExtra(AdhanAlarm.EXTRA_INDEX, -1)) ?: return
        // A late alarm (phone was off) more than 10 minutes after the
        // prayer started would only be noise.
        if (System.currentTimeMillis() - item.optLong("at", 0L) > 10 * 60_000L) return
        val svc = Intent(context, AdhanService::class.java)
            .setAction(AdhanService.ACTION_PLAY)
            .putExtra("raw", item.optString("raw"))
            .putExtra("title", item.optString("title"))
            .putExtra("body", item.optString("body"))
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(svc)
            } else {
                context.startService(svc)
            }
        } catch (_: Exception) {
        }
    }
}

class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON" -> AdhanAlarm.restoreAfterBoot(context)
        }
    }
}

class AdhanService : Service() {
    companion object {
        const val ACTION_PLAY = "com.quba.app.ADHAN_PLAY"
        const val ACTION_STOP = "com.quba.app.ADHAN_STOP"
        /** Silent channel: the sound comes from the player, not the channel. */
        const val CHANNEL = "prayer_adhan_player_v1"
        const val NOTIF_ID = 7790
    }

    private var player: MediaPlayer? = null
    private var wake: PowerManager.WakeLock? = null
    private var lastTitle = ""
    private var lastBody = ""

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            finish(keepAlert = false)
            return START_NOT_STICKY
        }
        val title = intent?.getStringExtra("title").orEmpty().ifEmpty { "QUBA" }
        val body = intent?.getStringExtra("body").orEmpty()
        val raw = intent?.getStringExtra("raw").orEmpty()
        lastTitle = title
        lastBody = body
        val notif = buildNotification(title, body, ongoing = true)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(NOTIF_ID, notif)
            }
        } catch (_: Exception) {
            // Could not go foreground: still show the alert, then stop.
            try {
                (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(NOTIF_ID + 1, buildNotification(title, body, ongoing = false))
            } catch (_: Exception) {
            }
            stopSelf()
            return START_NOT_STICKY
        }
        if (!play(raw)) finish()
        return START_NOT_STICKY
    }

    private fun play(raw: String): Boolean {
        stopPlayer()
        if (raw.isEmpty()) return false
        val id = resources.getIdentifier(raw, "raw", packageName)
        if (id == 0) return false
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wake = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "quba:adhan").apply {
                acquire(6 * 60_000L)
            }
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            val afd = resources.openRawResourceFd(id)
            try {
                mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            } finally {
                afd.close()
            }
            mp.setOnCompletionListener { finish() }
            mp.setOnErrorListener { _, _, _ -> finish(); true }
            mp.prepare()
            // Alarm stream muted: raise it to a modest level so the Adhan is heard.
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (audio.getStreamVolume(AudioManager.STREAM_ALARM) == 0) {
                try {
                    val max = audio.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                    audio.setStreamVolume(AudioManager.STREAM_ALARM, (max * 0.6).toInt().coerceAtLeast(1), 0)
                } catch (_: Exception) {
                }
            }
            mp.start()
            player = mp
            true
        } catch (_: Exception) {
            stopPlayer()
            false
        }
    }

    private fun buildNotification(title: String, body: String, ongoing: Boolean): Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(CHANNEL) == null) {
            val ch = NotificationChannel(CHANNEL, "Adhan", NotificationManager.IMPORTANCE_HIGH)
            ch.setSound(null, null)
            ch.enableVibration(true)
            ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(ch)
        }
        val immutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val stop = PendingIntent.getService(
            this, 7791,
            Intent(this, AdhanService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or immutable
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_MAX)
        }
        val icon = applicationInfo.icon
        @Suppress("DEPRECATION")
        return b.setSmallIcon(icon)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(AdhanAlarm.openAppIntent(this))
            .apply {
                if (ongoing) {
                    setDeleteIntent(stop)
                    setOngoing(true)
                    addAction(Notification.Action.Builder(0, "Stop", stop).build())
                } else {
                    setAutoCancel(true)
                }
            }
            .build()
    }

    private fun stopPlayer() {
        val mp = player ?: return
        player = null
        try {
            mp.stop()
        } catch (_: Exception) {
        }
        try {
            mp.release()
        } catch (_: Exception) {
        }
    }

    private fun finish(keepAlert: Boolean = true) {
        stopPlayer()
        try {
            wake?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {
        }
        wake = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        // Adhan finished on its own: leave a plain, dismissable prayer alert.
        if (keepAlert && lastTitle.isNotEmpty()) {
            try {
                (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(NOTIF_ID + 1, buildNotification(lastTitle, lastBody, ongoing = false))
            } catch (_: Exception) {
            }
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopPlayer()
        try {
            wake?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
