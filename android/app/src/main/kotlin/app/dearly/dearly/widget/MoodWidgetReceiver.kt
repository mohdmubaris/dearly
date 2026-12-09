package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class MoodWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val id = WidgetData.text(prefs, "mood_id")
        val line = WidgetData.text(prefs, "mood_line")
        val whenText = WidgetData.text(prefs, "mood_when")
        val empty = id.isEmpty()
        val (w, h) = WidgetUi.size(manager, widgetId, 110, 110)
        val wide = w >= 220

        val views = RemoteViews(context.packageName, if (wide) R.layout.widget_mood_wide else R.layout.widget_mood)
        val accent = WidgetUi.chrome(views, prefs)
        if (!empty) {
            val tint = WidgetData.color(WidgetData.text(prefs, "mood_color"), MoodFace.color(id))
            views.setInt(R.id.glow, "setColorFilter", tint)
            val faceDp = if (wide) minOf(h - 28, 96) else minOf(w - 28, h - 70, 96)
            val face = MoodFace.draw(id, tint, WidgetUi.px(context, faceDp.coerceAtLeast(36)))
            views.setImageViewBitmap(R.id.face, face)
        } else {
            views.setInt(R.id.glow, "setColorFilter", accent)
        }
        WidgetUi.show(views, R.id.face, !empty)
        WidgetUi.line(views, R.id.line, if (empty) "" else line)
        WidgetUi.line(views, R.id.stamp, if (empty || (!wide && h < 130)) "" else whenText)
        WidgetUi.line(views, R.id.empty, if (empty) WidgetUi.empty(context, prefs, R.string.widget_mood_empty) else "")

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "mood"))
        manager.updateAppWidget(widgetId, views)
    }
}
