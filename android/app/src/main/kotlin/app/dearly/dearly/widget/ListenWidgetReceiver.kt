package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class ListenWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val title = WidgetData.text(prefs, "listen_title")
        val artist = WidgetData.text(prefs, "listen_artist")
        val state = WidgetData.text(prefs, "listen_state")
        val empty = title.isEmpty() && state.isEmpty()
        val (w, _) = WidgetUi.size(manager, widgetId, 110, 110)

        val views = RemoteViews(context.packageName, R.layout.widget_listen)
        val accent = WidgetUi.chrome(views, prefs)
        views.setInt(R.id.disc_bg, "setColorFilter", accent)
        WidgetUi.show(views, R.id.disc, !empty && w >= 160)
        WidgetUi.show(views, R.id.track, !empty)
        WidgetUi.line(views, R.id.title, title.ifEmpty { context.getString(R.string.widget_listen_untitled) })
        WidgetUi.line(views, R.id.artist, artist)
        views.setTextColor(R.id.state, WidgetData.soft(accent))
        WidgetUi.line(views, R.id.state, if (empty) "" else state)
        WidgetUi.line(views, R.id.empty, if (empty) WidgetUi.empty(context, prefs, R.string.widget_listen_empty) else "")

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "listen"))
        manager.updateAppWidget(widgetId, views)
    }
}
