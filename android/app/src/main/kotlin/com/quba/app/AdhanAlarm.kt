package com.quba.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.KeyguardManager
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
        // A snoozed Adhan that has not played yet survives a reboot too.
        val snoozed = item(ctx, SNOOZE_INDEX)
        if (snoozed != null && snoozed.optLong("at", 0L) > System.currentTimeMillis()) {
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = pending(ctx, SNOOZE_INDEX, PendingIntent.FLAG_UPDATE_CURRENT)
            if (pi != null) setAlarm(ctx, am, snoozed.optLong("at", 0L), pi)
        }
    }

    /** Snoozed Adhan: its own slot (request code REQ_BASE + 98). */
    const val SNOOZE_INDEX = 98
    const val SNOOZE_MS = 5 * 60_000L

    /** Re-plays [item] once, [SNOOZE_MS] from now. */
    fun scheduleSnooze(ctx: Context, item: JSONObject): Boolean {
        val copy = JSONObject(item.toString()).put("at", System.currentTimeMillis() + SNOOZE_MS)
        prefs(ctx).edit().putString("snooze", copy.toString()).apply()
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pending(ctx, SNOOZE_INDEX, PendingIntent.FLAG_UPDATE_CURRENT) ?: return false
        return setAlarm(ctx, am, copy.optLong("at", 0L), pi)
    }

    /** The Adhan playing now (so Snooze works even from a fresh service). */
    fun setCurrent(ctx: Context, item: JSONObject?) {
        val e = prefs(ctx).edit()
        if (item == null) e.remove("current") else e.putString("current", item.toString())
        e.apply()
    }

    fun current(ctx: Context): JSONObject? = try {
        prefs(ctx).getString("current", null)?.let { JSONObject(it) }
    } catch (_: Exception) {
        null
    }

    /**
     * Localised labels and the app theme for the native Adhan screen and
     * notification actions, sent from Dart ("setUi"). Keys: stop, snooze,
     * snoozed, heading, theme ('light' | 'dark' | 'system').
     */
    fun setUi(ctx: Context, ui: Map<String, String>) {
        val o = JSONObject()
        for ((k, v) in ui) o.put(k, v)
        prefs(ctx).edit().putString("ui", o.toString()).apply()
    }

    fun ui(ctx: Context, key: String, fallback: String): String {
        return try {
            val o = JSONObject(prefs(ctx).getString("ui", null) ?: return fallback)
            o.optString(key, "").ifEmpty { fallback }
        } catch (_: Exception) {
            fallback
        }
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
        if (index == TEST_INDEX || index == SNOOZE_INDEX) {
            val key = if (index == TEST_INDEX) "test" else "snooze"
            return try {
                JSONObject(prefs(ctx).getString(key, null) ?: return null)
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
            .putExtra("prayer", item.optString("prayer"))
            .putExtra("time", item.optString("time"))
            .putExtra("at", item.optLong("at", 0L))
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
            "android.intent.action.QUICKBOOT_POWERON" -> {
                AdhanAlarm.restoreAfterBoot(context)
                PrayerCountdown.refresh(context)
            }
        }
    }
}

class AdhanService : Service() {
    companion object {
        const val ACTION_PLAY = "com.quba.app.ADHAN_PLAY"
        const val ACTION_STOP = "com.quba.app.ADHAN_STOP"
        const val ACTION_SNOOZE = "com.quba.app.ADHAN_SNOOZE"

        /** Sent (to this app only) when the Adhan stops for any reason. */
        const val ACTION_ENDED = "com.quba.app.ADHAN_ENDED"

        /** True while an Adhan is playing (read by [AdhanActivity]). */
        @Volatile
        var playing = false
        /** Silent channel: the sound comes from the player, not the channel. */
        const val CHANNEL = "prayer_adhan_player_v1"
        const val NOTIF_ID = 7790
    }

    private var player: MediaPlayer? = null
    private var wake: PowerManager.WakeLock? = null
    private var lastTitle = ""
    private var lastBody = ""
    private var current: JSONObject? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            finish(keepAlert = false)
            return START_NOT_STICKY
        }
        if (intent?.action == ACTION_SNOOZE) {
            val item = current ?: AdhanAlarm.current(this)
            if (item != null) AdhanAlarm.scheduleSnooze(this, item)
            finish(keepAlert = false)
            return START_NOT_STICKY
        }
        val title = intent?.getStringExtra("title").orEmpty().ifEmpty { "QUBA" }
        val body = intent?.getStringExtra("body").orEmpty()
        val raw = intent?.getStringExtra("raw").orEmpty()
        val prayer = intent?.getStringExtra("prayer").orEmpty()
        val time = intent?.getStringExtra("time").orEmpty()
        val at = intent?.getLongExtra("at", 0L) ?: 0L
        lastTitle = title
        lastBody = body
        val item = JSONObject()
            .put("at", if (at > 0L) at else System.currentTimeMillis())
            .put("raw", raw)
            .put("title", title)
            .put("body", body)
            .put("prayer", prayer)
            .put("time", time)
        current = item
        AdhanAlarm.setCurrent(this, item)
        playing = true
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
            playing = false
            AdhanAlarm.setCurrent(this, null)
            stopSelf()
            return START_NOT_STICKY
        }
        if (!play(raw)) {
            finish()
        } else {
            showScreenIfLocked()
        }
        return START_NOT_STICKY
    }

    /** The full-screen Adhan screen (AdhanActivity) for this Adhan. */
    private fun screenIntent(): Intent {
        val item = current
        return Intent(this, AdhanActivity::class.java)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_NO_USER_ACTION or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            .putExtra("title", lastTitle)
            .putExtra("body", lastBody)
            .putExtra("prayer", item?.optString("prayer").orEmpty())
            .putExtra("time", item?.optString("time").orEmpty())
            .putExtra("at", item?.optLong("at", 0L) ?: 0L)
    }

    /**
     * The notification's full-screen intent normally opens the screen on
     * a locked phone. Some OEM builds (ColorOS) only show a heads-up, so
     * when the phone is locked or the screen is off we also try to open
     * it directly. Android 10+ may refuse a background start; that is
     * fine, the notification is still there.
     */
    private fun showScreenIfLocked() {
        try {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (km.isKeyguardLocked || !pm.isInteractive) {
                startActivity(screenIntent())
            }
        } catch (_: Exception) {
        }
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
        val snooze = PendingIntent.getService(
            this, 7792,
            Intent(this, AdhanService::class.java).setAction(ACTION_SNOOZE),
            PendingIntent.FLAG_UPDATE_CURRENT or immutable
        )
        val stopLabel = AdhanAlarm.ui(this, "stop", "Stop")
        val snoozeLabel = AdhanAlarm.ui(this, "snooze", "Snooze 5 min")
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
                    // Alarm-style: opens AdhanActivity over the lock screen.
                    val screen = PendingIntent.getActivity(
                        this@AdhanService, 7793, screenIntent(),
                        PendingIntent.FLAG_UPDATE_CURRENT or immutable
                    )
                    setFullScreenIntent(screen, true)
                    addAction(Notification.Action.Builder(0, stopLabel, stop).build())
                    addAction(Notification.Action.Builder(0, snoozeLabel, snooze).build())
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

    /** Tells an open AdhanActivity that the Adhan is over. */
    private fun announceEnded() {
        playing = false
        current = null
        AdhanAlarm.setCurrent(this, null)
        try {
            sendBroadcast(Intent(ACTION_ENDED).setPackage(packageName))
        } catch (_: Exception) {
        }
    }

    private fun finish(keepAlert: Boolean = true) {
        announceEnded()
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
        if (playing) announceEnded()
        stopPlayer()
        try {
            wake?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
