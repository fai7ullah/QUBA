package com.quba.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * QUBA small home-screen widget (2x2): a "Next prayer" label, the next
 * prayer's name and its time.
 *
 * Reads the same SharedPreferences keys as [QubaWidgetProvider]; the
 * data is pushed from Dart by HomeWidgetService, which also asks this
 * provider to refresh. Colours come from resources (values /
 * values-night), so the widget follows the system light/dark theme.
 */
class QubaWidgetSmallProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.quba_widget_small).apply {
                // Tapping the widget opens the app.
                val pendingIntent =
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
                setOnClickPendingIntent(R.id.widget_container, pendingIntent)

                // Plain-English fallbacks show only before the app has
                // ever pushed data.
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
                    R.id.widget_next_prayer_time,
                    widgetData.getString(QubaWidgetProvider.KEY_NEXT_PRAYER_TIME, null)
                        ?: "",
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
