package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class NextDayWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val accent = WidgetData.accent(prefs)
        val title = WidgetData.text(prefs, "next_title")
        val countdown = WidgetData.text(prefs, "next_when")
        val date = WidgetData.text(prefs, "next_date")
        val empty = title.isEmpty()
        val (_, h) = WidgetUi.size(manager, widgetId, 110, 110)

        val views = RemoteViews(context.packageName, R.layout.widget_next_day)
        views.setInt(R.id.icon, "setColorFilter", accent)
        views.setTextColor(R.id.caption, accent)
        views.setTextColor(R.id.countdown, accent)
        WidgetUi.line(views, R.id.title, title)
        views.setInt(R.id.title, "setMaxLines", if (h >= 150) 2 else 1)
        WidgetUi.line(views, R.id.countdown, if (empty) "" else countdown)
        WidgetUi.line(views, R.id.date, if (empty) "" else date)
        WidgetUi.line(
            views,
            R.id.empty,
            when {
                !empty -> ""
                WidgetData.started(prefs) -> context.getString(R.string.widget_next_day_empty)
                else -> context.getString(R.string.widget_fallback)
            },
        )

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "days"))
        manager.updateAppWidget(widgetId, views)
    }
}
