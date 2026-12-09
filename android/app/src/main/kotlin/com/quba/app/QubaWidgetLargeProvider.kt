package com.quba.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * QUBA large home-screen widget (4x4): the day's six times (Fajr,
 * Sunrise, Dhuhr, Asr, Maghrib, Isha) with the next one highlighted,
 * plus the "Next prayer" header, the Hijri date and the countdown.
 *
 * Data comes from Dart (HomeWidgetService): prayer_name_0..5,
 * prayer_time_0..5, next_index (0..5; stored as a string) and the
 * shared header keys. After Isha the app pushes TOMORROW's times with
 * Fajr (index 0) highlighted.
 *
 * Every row has a normal and a highlighted variant in the layout; this
 * provider only toggles which one is visible, so no colours are set
 * from code and both variants stay theme-aware (values / values-night).
 */
class QubaWidgetLargeProvider : HomeWidgetProvider() {

    companion object {
        // Keep these in sync with HomeWidgetService in Dart.
        const val KEY_PRAYER_NAME_PREFIX = "prayer_name_"
        const val KEY_PRAYER_TIME_PREFIX = "prayer_time_"
        const val KEY_NEXT_INDEX = "next_index"
        const val ROWS = 6

        private val FALLBACK_NAMES =
            arrayOf("Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha")

        private val ROW_IDS = intArrayOf(
            R.id.row_0, R.id.row_1, R.id.row_2, R.id.row_3, R.id.row_4, R.id.row_5,
        )
        private val ROW_HL_IDS = intArrayOf(
            R.id.row_0_hl, R.id.row_1_hl, R.id.row_2_hl,
            R.id.row_3_hl, R.id.row_4_hl, R.id.row_5_hl,
        )
        private val NAME_IDS = intArrayOf(
            R.id.name_0, R.id.name_1, R.id.name_2, R.id.name_3, R.id.name_4, R.id.name_5,
        )
        private val NAME_HL_IDS = intArrayOf(
            R.id.name_0_hl, R.id.name_1_hl, R.id.name_2_hl,
            R.id.name_3_hl, R.id.name_4_hl, R.id.name_5_hl,
        )
        private val TIME_IDS = intArrayOf(
            R.id.time_0, R.id.time_1, R.id.time_2, R.id.time_3, R.id.time_4, R.id.time_5,
        )
        private val TIME_HL_IDS = intArrayOf(
            R.id.time_0_hl, R.id.time_1_hl, R.id.time_2_hl,
            R.id.time_3_hl, R.id.time_4_hl, R.id.time_5_hl,
        )
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        // -1 (no data yet / unparsable) highlights nothing.
        val nextIndex =
            widgetData.getString(KEY_NEXT_INDEX, null)?.toIntOrNull()?.takeIf { it in 0 until ROWS }
                ?: -1

        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.quba_widget_large).apply {
                // Tapping the widget opens the app.
                val pendingIntent =
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
                setOnClickPendingIntent(R.id.widget_container, pendingIntent)

                // Header. Plain-English fallbacks show only before the
                // app has ever pushed data.
                setTextViewText(
                    R.id.widget_label,
                    widgetData.getString(QubaWidgetProvider.KEY_LABEL_NEXT, null)
                        ?: "Next prayer",
                )
                setTextViewText(
                    R.id.widget_next_prayer_name,
                    widgetData.getString(QubaWidgetProvider.KEY_NEXT_PRAYER_NAME, null)
                        ?: "QUBA",
                )
                setTextViewText(
                    R.id.widget_hijri,
                    widgetData.getString(QubaWidgetProvider.KEY_HIJRI, null) ?: "",
                )
                setTextViewText(
                    R.id.widget_countdown,
                    widgetData.getString(QubaWidgetProvider.KEY_COUNTDOWN, null)
                        ?: "Open QUBA to update",
                )

                // Rows: fill both variants, then show exactly one.
                for (i in 0 until ROWS) {
                    val name = widgetData.getString(KEY_PRAYER_NAME_PREFIX + i, null)
                        ?: FALLBACK_NAMES[i]
                    val time = widgetData.getString(KEY_PRAYER_TIME_PREFIX + i, null) ?: "--:--"
                    setTextViewText(NAME_IDS[i], name)
                    setTextViewText(TIME_IDS[i], time)
                    setTextViewText(NAME_HL_IDS[i], name)
                    setTextViewText(TIME_HL_IDS[i], time)
                    val highlighted = i == nextIndex
                    setViewVisibility(ROW_IDS[i], if (highlighted) View.GONE else View.VISIBLE)
                    setViewVisibility(ROW_HL_IDS[i], if (highlighted) View.VISIBLE else View.GONE)
                }
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
