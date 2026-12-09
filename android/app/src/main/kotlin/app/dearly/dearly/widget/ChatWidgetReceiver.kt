package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class ChatWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val unread = WidgetData.number(prefs, "chat_unread")
        val from = WidgetData.text(prefs, "chat_from")
        val last = WidgetData.text(prefs, "chat_last")
        val stamp = WidgetData.text(prefs, "chat_when")
        val empty = last.isEmpty()
        val (_, h) = WidgetUi.size(manager, widgetId, 110, 110)

        val views = RemoteViews(context.packageName, R.layout.widget_chat)
        val accent = WidgetUi.chrome(views, prefs)
        WidgetUi.show(views, R.id.badge, unread > 0)
        views.setInt(R.id.badge_bg, "setColorFilter", accent)
        views.setTextViewText(R.id.badge_count, if (unread > 99) "99+" else unread.toString())
        views.setTextColor(R.id.from, WidgetData.soft(accent))
        WidgetUi.line(views, R.id.from, if (empty) "" else from)
        WidgetUi.line(views, R.id.last, last)
        views.setInt(R.id.last, "setMaxLines", ((h - 74) / 19).coerceIn(1, 8))
        WidgetUi.line(views, R.id.stamp, if (empty || h < 120) "" else stamp)
        WidgetUi.line(views, R.id.empty, if (empty) WidgetUi.empty(context, prefs, R.string.widget_chat_empty) else "")

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "chat"))
        manager.updateAppWidget(widgetId, views)
    }
}
