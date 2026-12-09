package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class NextDayWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val title = WidgetData.text(prefs, "next_title")
        val countdown = WidgetData.text(prefs, "next_when")
        val date = WidgetData.text(prefs, "next_date")
        val empty = title.isEmpty()
        val (_, h) = WidgetUi.size(manager, widgetId, 110, 110)

        val views = RemoteViews(context.packageName, R.layout.widget_next_day)
        val accent = WidgetUi.chrome(views, prefs)
        views.setTextColor(R.id.countdown, WidgetData.soft(accent))
        WidgetUi.line(views, R.id.title, title)
        views.setInt(R.id.title, "setMaxLines", if (h >= 150) 2 else 1)
        WidgetUi.line(views, R.id.countdown, if (empty) "" else countdown)
        WidgetUi.line(views, R.id.date, if (empty) "" else date)
        WidgetUi.line(views, R.id.empty, if (empty) WidgetUi.empty(context, prefs, R.string.widget_next_day_empty) else "")

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "days"))
        manager.updateAppWidget(widgetId, views)
    }
}
