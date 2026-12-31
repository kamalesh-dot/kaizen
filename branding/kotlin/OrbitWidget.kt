package com.personal.life_tracker

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class OrbitWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, views(context)) }
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(ComponentName(context, OrbitWidget::class.java))
                .forEach { manager.updateAppWidget(it, views(context)) }
        }

        private fun views(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            fun list(key: String): JSONArray = try {
                JSONArray(prefs.getString("flutter.$key", null) ?: "[]")
            } catch (e: Exception) {
                JSONArray()
            }

            val saved = prefs.getString("flutter.widgetScore", "") ?: ""
            val score = if (saved.startsWith("$today:")) saved.substringAfter(":") else "0"
            val plans = list("plans")
            val top = (0 until plans.length()).map { plans.getJSONObject(it) }
                .filter { it.optString("top") == today }
                .joinToString("\n") {
                    val done = it.optJSONArray("done")
                    val ticked = done != null && (0 until done.length()).any { n -> done.getString(n) == today }
                    (if (ticked) "✓ " else "• ") + it.optString("n")
                }
            val water = list("glasses")
            var glasses = 0
            for (n in 0 until water.length()) {
                val e = water.getJSONObject(n)
                if (e.optString("d") == today) glasses += e.optInt("v")
            }

            val views = RemoteViews(context.packageName, R.layout.orbit_widget)
            views.setTextViewText(R.id.widget_score, "Score $score%")
            views.setTextViewText(R.id.widget_top, top.ifEmpty { "Star your Top 3 in Orbit" })
            views.setTextViewText(R.id.widget_water, "Water $glasses of 8")
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: Intent()
            views.setOnClickPendingIntent(R.id.widget_root,
                PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE))
            return views
        }
    }
}
