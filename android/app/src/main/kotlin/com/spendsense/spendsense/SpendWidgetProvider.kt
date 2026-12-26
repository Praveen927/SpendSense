package com.spendsense.spendsense

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.LocalDate

/** Home-screen widget: today's and this month's spend. Tap opens a new entry. */
class SpendWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = LocalDate.now()
        val today = now.toString() // yyyy-MM-dd, same format the app saves
        val month = today.substring(0, 7)
        // The app only refreshes the numbers when it runs, so after midnight
        // (or a new month) the saved totals belong to the past: show zero.
        val dayAmount =
            if (widgetData.getString("day", null) == today)
                widgetData.getString("today", null) else null
        val monthAmount =
            if (widgetData.getString("monthKey", null) == month)
                widgetData.getString("month", null) else null

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.spend_widget).apply {
                setTextViewText(R.id.widget_today, dayAmount ?: "₹0")
                setTextViewText(R.id.widget_month, monthAmount ?: "₹0")
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(
                        context, MainActivity::class.java, Uri.parse("spendsense://new"),
                    ),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
