package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class NoteWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val accent = WidgetData.accent(prefs)
        val note = WidgetData.text(prefs, "note")
        val from = WidgetData.text(prefs, "note_from")
        val mood = WidgetData.text(prefs, "mood")
        val empty = note.isEmpty()
        val (_, h) = WidgetUi.size(manager, widgetId, 110, 110)
        val used = 54 + (if (from.isEmpty()) 0 else 20) + (if (mood.isEmpty()) 0 else 17)

        val views = RemoteViews(context.packageName, R.layout.widget_note)
        views.setInt(R.id.icon, "setColorFilter", accent)
        views.setTextColor(R.id.caption, accent)
        views.setTextColor(R.id.from, accent)
        WidgetUi.line(views, R.id.note, note)
        views.setInt(R.id.note, "setMaxLines", ((h - used) / 21).coerceIn(1, 12))
        WidgetUi.line(views, R.id.from, if (empty) "" else from)
        WidgetUi.line(views, R.id.mood, if (empty) "" else mood)
        WidgetUi.line(
            views,
            R.id.empty,
            when {
                !empty -> ""
                WidgetData.started(prefs) -> context.getString(R.string.widget_note_empty)
                else -> context.getString(R.string.widget_fallback)
            },
        )

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "notes"))
        manager.updateAppWidget(widgetId, views)
    }
}
