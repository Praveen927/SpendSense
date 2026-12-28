package com.pk_solutions.money_manager

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.LocalDate
import java.time.format.TextStyle
import java.util.Locale

/** Home-screen widget: today's and this month's spend and a 7-day bar chart. Tap opens a new entry. */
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

        val zero = widgetData.getString("zero", null) ?: "₹0"
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.spend_widget).apply {
                setTextViewText(R.id.widget_today, dayAmount ?: zero)
                setTextViewText(R.id.widget_month, monthAmount ?: zero)
                setImageViewBitmap(R.id.widget_chart, chart(widgetData.getString("week", null), now))
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(
                        context, MainActivity::class.java, Uri.parse("moneymanager://new"),
                    ),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /** Seven bars, oldest to today. [week] is "yyyy-MM-dd:amount,..."; a missing day is zero. */
    private fun chart(week: String?, today: LocalDate): Bitmap {
        val spend = HashMap<String, Double>()
        week?.split(",")?.forEach {
            val p = it.split(":")
            if (p.size == 2) p[1].toDoubleOrNull()?.let { v -> spend[p[0]] = v }
        }
        val days = (6 downTo 0).map { today.minusDays(it.toLong()) }
        val values = days.map { spend[it.toString()] ?: 0.0 }
        val max = (values.maxOrNull() ?: 0.0).coerceAtLeast(1.0)

        val w = 700
        val h = 140
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val bar = Paint(Paint.ANTI_ALIAS_FLAG)
        val label = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = 0xFFA9AEC4.toInt()
            textSize = 28f
            textAlign = Paint.Align.CENTER
        }
        val slot = w / 7f
        val barW = slot * 0.46f
        val chartH = h - 40f
        values.forEachIndexed { i, v ->
            val bh = if (v > 0) maxOf(8f, (v / max).toFloat() * chartH) else 8f
            bar.color = when {
                v <= 0 -> 0x33FFFFFF
                i == 6 -> 0xFFF5F6FA.toInt()
                else -> 0xCC5CC9FB.toInt()
            }
            val cx = slot * i + slot / 2
            c.drawRoundRect(RectF(cx - barW / 2, chartH - bh, cx + barW / 2, chartH), barW / 2, barW / 2, bar)
            val name = days[i].dayOfWeek.getDisplayName(TextStyle.NARROW, Locale.getDefault())
            c.drawText(name, cx, h - 6f, label)
        }
        return bmp
    }
}
