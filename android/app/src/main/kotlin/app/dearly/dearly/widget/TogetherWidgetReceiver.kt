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
        val goal = WidgetData.text(prefs, "days_goal")
        val progress = WidgetData.text(prefs, "days_progress")
        val empty = days.isEmpty()
        val (_, height) = WidgetUi.size(manager, widgetId, 110, 110)

        val views = RemoteViews(context.packageName, R.layout.widget_together)
        views.setTextViewText(R.id.names, names.ifEmpty { context.getString(R.string.widget_brand) })
        WidgetUi.line(views, R.id.days, days)
        WidgetUi.line(views, R.id.days_label, if (empty) "" else label)
        WidgetUi.line(views, R.id.since, if (empty || height < 120) "" else since)
        WidgetUi.line(views, R.id.goal, if (empty) "" else goal)
        val showProgress = !empty && progress.isNotEmpty()
        WidgetUi.show(views, R.id.progress, showProgress)
        if (showProgress) {
            views.setProgressBar(R.id.progress, 100, progress.toIntOrNull()?.coerceIn(0, 100) ?: 0, false)
        }
        WidgetUi.line(
            views,
            R.id.empty,
            if (empty) label.ifEmpty { context.getString(R.string.widget_fallback) } else "",
        )

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "home"))
        manager.updateAppWidget(widgetId, views)
    }
}
