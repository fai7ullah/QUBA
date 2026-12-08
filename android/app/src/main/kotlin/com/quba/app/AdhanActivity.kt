package com.quba.app

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import java.text.DateFormat
import java.util.Date

/**
 * Full-screen Adhan screen, shown over the lock screen like the Clock
 * app's alarm screen while [AdhanService] plays the Adhan. Opened by the
 * Adhan notification's full-screen intent (and directly by the service
 * when the phone is locked). Stop ends the Adhan; Snooze ends it and
 * plays it again in 5 minutes. Closes itself when the Adhan ends.
 *
 * Built in code (no XML layout) in QUBA's cream / emerald / gold look,
 * with a night variant that follows the app's theme setting.
 */
class AdhanActivity : Activity() {
    private var endedReceiver: BroadcastReceiver? = null
    private var dark = true

    private var prayerView: TextView? = null
    private var timeView: TextView? = null
    private var bodyView: TextView? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showOverLockScreen()
        // Opened late (the Adhan already ended): nothing to show.
        if (!AdhanService.playing) {
            finish()
            return
        }
        dark = isDark()
        setupSystemBars()
        setContentView(buildLayout())
        bind(intent)
        listenForEnd()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        bind(intent)
    }

    override fun onResume() {
        super.onResume()
        if (!AdhanService.playing) finish()
    }

    override fun onDestroy() {
        endedReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        endedReceiver = null
        super.onDestroy()
    }

    // ------------------------------------------------------------------
    // Window: over the lock screen, screen on, kept on.
    // ------------------------------------------------------------------

    private fun showOverLockScreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    @Suppress("DEPRECATION")
    private fun setupSystemBars() {
        val w = window
        w.statusBarColor = Color.TRANSPARENT
        w.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            w.setDecorFitsSystemWindows(false)
            val light = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or
                WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            w.insetsController?.setSystemBarsAppearance(if (dark) 0 else light, light)
        } else {
            var flags = View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
            if (!dark) {
                flags = flags or View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    flags = flags or View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR
                }
            }
            w.decorView.systemUiVisibility = flags
        }
    }

    /** The app's theme setting (sent from Dart), else the system's. */
    private fun isDark(): Boolean {
        return when (AdhanAlarm.ui(this, "theme", "dark")) {
            "light" -> false
            "system" -> (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                Configuration.UI_MODE_NIGHT_YES
            else -> true
        }
    }

    private fun listenForEnd() {
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action == AdhanService.ACTION_ENDED) finish()
            }
        }
        val filter = IntentFilter(AdhanService.ACTION_ENDED)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(r, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(r, filter)
            }
            endedReceiver = r
        } catch (_: Exception) {
        }
    }

    // ------------------------------------------------------------------
    // Content
    // ------------------------------------------------------------------

    private fun bind(i: Intent) {
        val title = i.getStringExtra("title").orEmpty()
        val prayer = i.getStringExtra("prayer").orEmpty().ifEmpty {
            // "QUBA — Asr" -> "Asr"
            val dash = title.lastIndexOf('—')
            if (dash >= 0) title.substring(dash + 1).trim() else title
        }.ifEmpty { "QUBA" }
        val at = i.getLongExtra("at", 0L)
        val time = i.getStringExtra("time").orEmpty().ifEmpty {
            try {
                android.text.format.DateFormat.getTimeFormat(this)
                    .format(Date(if (at > 0L) at else System.currentTimeMillis()))
            } catch (_: Exception) {
                DateFormat.getTimeInstance(DateFormat.SHORT).format(Date())
            }
        }
        prayerView?.text = prayer
        timeView?.text = time
        val body = i.getStringExtra("body").orEmpty()
        bodyView?.text = body
        bodyView?.visibility = if (body.isEmpty()) View.GONE else View.VISIBLE
    }

    private fun stopAdhan() {
        try {
            startService(Intent(this, AdhanService::class.java).setAction(AdhanService.ACTION_STOP))
        } catch (_: Exception) {
        }
        finish()
    }

    private fun snoozeAdhan() {
        try {
            startService(Intent(this, AdhanService::class.java).setAction(AdhanService.ACTION_SNOOZE))
            Toast.makeText(
                this,
                AdhanAlarm.ui(this, "snoozed", "Adhan snoozed for 5 minutes"),
                Toast.LENGTH_SHORT
            ).show()
        } catch (_: Exception) {
        }
        finish()
    }

    // ------------------------------------------------------------------
    // Layout (code-built)
    // ------------------------------------------------------------------

    private fun dp(v: Float): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, resources.displayMetrics).toInt()

    private val emerald = Color.parseColor("#075B43")
    private val emeraldDeep = Color.parseColor("#05432F")
    private val gold = Color.parseColor("#C9A45C")
    private val goldLight = Color.parseColor("#E6CB8E")

    private fun ink(): Int = if (dark) Color.parseColor("#F6EDDA") else Color.parseColor("#14201A")
    private fun muted(): Int = if (dark) Color.parseColor("#C9BEA4") else Color.parseColor("#6A6A5C")
    private fun accent(): Int = if (dark) Color.parseColor("#F0D592") else emerald

    private fun background(): Drawable {
        val base = GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            if (dark) {
                intArrayOf(Color.parseColor("#04130E"), Color.parseColor("#071E16"), Color.parseColor("#0A2A20"))
            } else {
                intArrayOf(Color.parseColor("#FCF8F2"), Color.parseColor("#F8F0E5"), Color.parseColor("#F4EADB"))
            }
        )
        // Soft gold glow behind the artwork.
        val glow = GradientDrawable()
        glow.gradientType = GradientDrawable.RADIAL_GRADIENT
        glow.colors = intArrayOf(
            if (dark) Color.parseColor("#33C9A45C") else Color.parseColor("#40E6CB8E"),
            Color.TRANSPARENT
        )
        glow.gradientRadius = resources.displayMetrics.widthPixels * 0.75f
        glow.setGradientCenter(0.5f, 0.32f)
        return LayerDrawable(arrayOf<Drawable>(base, glow))
    }

    private fun text(sizeSp: Float, color: Int, bold: Boolean = false, serif: Boolean = false): TextView {
        val t = TextView(this)
        t.setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp)
        t.setTextColor(color)
        t.gravity = Gravity.CENTER
        val family = if (serif) Typeface.SERIF else Typeface.SANS_SERIF
        t.typeface = Typeface.create(family, if (bold) Typeface.BOLD else Typeface.NORMAL)
        return t
    }

    private fun wrap(): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT)

    private fun buildLayout(): View {
        val root = FrameLayout(this)
        root.background = background()
        root.fitsSystemWindows = true

        val col = LinearLayout(this)
        col.orientation = LinearLayout.VERTICAL
        col.gravity = Gravity.CENTER_HORIZONTAL
        col.setPadding(dp(28f), dp(20f), dp(28f), dp(24f))
        root.addView(
            col,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT)
        )

        // Top: brand + heading.
        val brand = text(13f, gold, bold = true)
        brand.text = "QUBA"
        brand.letterSpacing = 0.35f
        col.addView(brand, wrap())

        val heading = text(15f, muted())
        heading.text = AdhanAlarm.ui(this, "heading", "It is time for prayer")
        heading.setPadding(0, dp(6f), 0, 0)
        col.addView(heading, wrap())

        // Middle: artwork, prayer name, time (centred in the free space).
        val middle = LinearLayout(this)
        middle.orientation = LinearLayout.VERTICAL
        middle.gravity = Gravity.CENTER
        col.addView(middle, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))

        val dm = resources.displayMetrics
        val screenH = dm.heightPixels / dm.density
        val artH = minOf(300f, screenH * 0.30f)
        val artW = artH * 0.8f
        val frame = FrameLayout(this)
        val frameBg = GradientDrawable()
        frameBg.cornerRadius = dp(artW / 2f).toFloat()
        frameBg.setColor(if (dark) Color.parseColor("#0E2B21") else Color.parseColor("#FFFDF9"))
        frameBg.setStroke(dp(2f), gold)
        frame.background = frameBg
        frame.setPadding(dp(5f), dp(5f), dp(5f), dp(5f))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            frame.outlineSpotShadowColor = if (dark) Color.BLACK else emerald
        }
        frame.elevation = dp(10f).toFloat()
        val art = ImageView(this)
        art.scaleType = ImageView.ScaleType.CENTER_CROP
        art.setImageResource(R.drawable.quba_adhan_art)
        // Arch shape: round top, softer bottom corners.
        val clip = GradientDrawable()
        val top = dp(artW / 2f - 5f).toFloat()
        val bottom = dp(22f).toFloat()
        clip.cornerRadii = floatArrayOf(top, top, top, top, bottom, bottom, bottom, bottom)
        clip.setColor(Color.BLACK)
        art.background = clip
        art.clipToOutline = true
        frame.addView(
            art,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT)
        )
        // The frame itself is an arch too.
        frameBg.cornerRadii = floatArrayOf(
            dp(artW / 2f).toFloat(), dp(artW / 2f).toFloat(),
            dp(artW / 2f).toFloat(), dp(artW / 2f).toFloat(),
            dp(27f).toFloat(), dp(27f).toFloat(),
            dp(27f).toFloat(), dp(27f).toFloat()
        )
        middle.addView(frame, LinearLayout.LayoutParams(dp(artW), dp(artH)))

        val prayer = text(46f, accent(), bold = true, serif = true)
        prayer.setPadding(0, dp(22f), 0, 0)
        prayer.maxLines = 2
        prayerView = prayer
        middle.addView(prayer, wrap())

        // Small gold ornament: line - diamond - line.
        val orn = LinearLayout(this)
        orn.orientation = LinearLayout.HORIZONTAL
        orn.gravity = Gravity.CENTER_VERTICAL
        val lineL = View(this)
        lineL.setBackgroundColor(gold)
        lineL.alpha = 0.7f
        orn.addView(lineL, LinearLayout.LayoutParams(dp(36f), dp(1f)))
        val diamond = View(this)
        val dBg = GradientDrawable()
        dBg.setColor(gold)
        diamond.background = dBg
        diamond.rotation = 45f
        val dLp = LinearLayout.LayoutParams(dp(7f), dp(7f))
        dLp.setMargins(dp(10f), 0, dp(10f), 0)
        orn.addView(diamond, dLp)
        val lineR = View(this)
        lineR.setBackgroundColor(gold)
        lineR.alpha = 0.7f
        orn.addView(lineR, LinearLayout.LayoutParams(dp(36f), dp(1f)))
        val ornLp = wrap()
        ornLp.setMargins(0, dp(10f), 0, dp(10f))
        middle.addView(orn, ornLp)

        val time = text(24f, if (dark) goldLight else Color.parseColor("#A07F3C"), bold = true)
        timeView = time
        middle.addView(time, wrap())

        val body = text(15f, muted())
        body.setPadding(dp(8f), dp(8f), dp(8f), 0)
        bodyView = body
        middle.addView(body, wrap())

        // Bottom: Snooze (outlined gold) and Stop (filled emerald).
        val snooze = button(
            AdhanAlarm.ui(this, "snooze", "Snooze 5 min"),
            fill = if (dark) Color.parseColor("#1A1F8A5E") else Color.parseColor("#B3FFFFFF"),
            stroke = gold,
            textColor = if (dark) goldLight else emeraldDeep
        )
        snooze.setOnClickListener { snoozeAdhan() }
        val sLp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(60f))
        sLp.setMargins(0, dp(12f), 0, dp(12f))
        col.addView(snooze, sLp)

        val stop = button(
            AdhanAlarm.ui(this, "stop", "Stop"),
            fill = emerald,
            stroke = if (dark) gold else emerald,
            textColor = Color.WHITE
        )
        stop.setOnClickListener { stopAdhan() }
        stop.elevation = dp(6f).toFloat()
        col.addView(stop, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(64f)))

        return root
    }

    private fun button(label: String, fill: Int, stroke: Int, textColor: Int): TextView {
        val b = text(18f, textColor, bold = true)
        b.text = label
        b.isClickable = true
        b.isFocusable = true
        b.maxLines = 1
        val bg = GradientDrawable()
        bg.cornerRadius = dp(32f).toFloat()
        bg.setColor(fill)
        bg.setStroke(dp(1.5f), stroke)
        b.background = RippleDrawable(
            ColorStateList.valueOf(if (dark) Color.parseColor("#33F0D592") else Color.parseColor("#33075B43")),
            bg,
            null
        )
        b.contentDescription = label
        return b
    }
}
