package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class TogetherWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val names = WidgetData.text(prefs, "names")
        val days = WidgetData.text(prefs, "days")
        val label = WidgetData.text(prefs, "days_label")
        val since = WidgetData.text(prefs, "since")
        val empty = days.isEmpty()

        val views = RemoteViews(context.packageName, R.layout.widget_together)
        views.setInt(R.id.bg_base, "setColorFilter", WidgetData.accent(prefs))
        views.setInt(R.id.bg_blend, "setColorFilter", WidgetData.accent2(prefs))
        views.setTextViewText(R.id.names, names.ifEmpty { context.getString(R.string.widget_brand) })
        WidgetUi.line(views, R.id.days, days)
        WidgetUi.line(views, R.id.days_label, if (empty) "" else label)
        WidgetUi.line(views, R.id.since, if (empty) "" else since)
        WidgetUi.line(
            views,
            R.id.empty,
            if (empty) label.ifEmpty { context.getString(R.string.widget_fallback) } else "",
        )

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "home"))
        manager.updateAppWidget(widgetId, views)
    }
}
