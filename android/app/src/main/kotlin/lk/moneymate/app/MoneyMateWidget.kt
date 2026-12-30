package lk.moneymate.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray

/**
 * Draws the JSON row list that Flutter writes, so whatever is switched on in
 * Settings -> Home screen widget is exactly what appears here.
 * onAppWidgetOptionsChanged() re-renders when a resize handle is released.
 */
class MoneyMateWidget : AppWidgetProvider() {

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        updateForAll(context)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        updateAppWidget(context, appWidgetManager, appWidgetId)
    }

    companion object {
        private const val PREFS = "FlutterSharedPreferences"

        fun updateForAll(context: Context): Int {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MoneyMateWidget::class.java)
            )
            for (id in ids) updateAppWidget(context, manager, id)
            return ids.size
        }

        fun updateAppWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.money_mate_widget)

            views.setTextViewText(
                R.id.widget_title,
                prefs.getString("flutter.moneymate.widget.title", "MoneyMate") ?: "MoneyMate"
            )
            views.setTextViewText(
                R.id.widget_subtitle,
                prefs.getString("flutter.moneymate.widget.budget", "") ?: ""
            )

            val opts = manager.getAppWidgetOptions(appWidgetId)
            var heightDp = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            if (heightDp <= 0) {
                heightDp = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            }
            if (heightDp <= 0) heightDp = 140
            val fits = ((heightDp - 62) / 26).coerceIn(1, 8)

            views.removeAllViews(R.id.widget_rows)
            var drawn = 0
            val rowsJson = prefs.getString("flutter.moneymate.widget.rows", null)
            if (rowsJson != null) {
                try {
                    val arr = JSONArray(rowsJson)
                    val limit = if (arr.length() < fits) arr.length() else fits
                    for (i in 0 until limit) {
                        val o = arr.getJSONObject(i)
                        val row = RemoteViews(
                            context.packageName, R.layout.money_mate_widget_row
                        )
                        row.setTextViewText(R.id.row_label, o.optString("l"))
                        row.setTextViewText(R.id.row_value, o.optString("v"))
                        if (i == 0) {
                            row.setTextViewTextSize(
                                R.id.row_value,
                                TypedValue.COMPLEX_UNIT_SP,
                                22f
                            )
                        }
                        views.addView(R.id.widget_rows, row)
                        drawn++
                    }
                } catch (e: Exception) {
                    // corrupt payload -> fall through to the placeholder row
                }
            }
            if (drawn == 0) {
                val row = RemoteViews(
                    context.packageName, R.layout.money_mate_widget_row
                )
                row.setTextViewText(R.id.row_label, "Spent")
                row.setTextViewText(R.id.row_value, "Open the app")
                views.addView(R.id.widget_rows, row)
            }

            val showProgress =
                (prefs.getString("flutter.moneymate.widget.showProgress", "1") ?: "1") != "0"
            views.setViewVisibility(
                R.id.widget_progress,
                if (showProgress) View.VISIBLE else View.GONE
            )
            val progress = prefs.getString("flutter.moneymate.widget.progress", "0")
                ?.toIntOrNull() ?: 0
            views.setProgressBar(
                R.id.widget_progress, 1000, progress.coerceIn(0, 1000), false
            )

            val openApp = Intent(context, MainActivity::class.java)
            openApp.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(context, 0, openApp, flags)
            )

            manager.updateAppWidget(appWidgetId, views)
        }
    }
}