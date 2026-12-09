package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class LoveWidgetReceiver : DearlyProvider() {
    private class Chip(val type: String, val view: Int, val icon: Int, val label: Int)

    private val chips = listOf(
        Chip("heart", R.id.love_heart, R.id.love_heart_icon, R.id.love_heart_label),
        Chip("hug", R.id.love_hug, R.id.love_hug_icon, R.id.love_hug_label),
        Chip("kiss", R.id.love_kiss, R.id.love_kiss_icon, R.id.love_kiss_label),
        Chip("thinking", R.id.love_thinking, R.id.love_thinking_icon, R.id.love_thinking_label),
    )

    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val ready = WidgetData.started(prefs) && WidgetData.text(prefs, "love_ready") == "1"
        val status = WidgetData.text(prefs, "love_status")
        val note = WidgetData.text(prefs, "love_note")
        val hint = WidgetData.text(prefs, "love_hint")
        val (w, h) = WidgetUi.size(manager, widgetId, 110, 110)
        val wide = w >= 240

        val views = RemoteViews(context.packageName, if (wide) R.layout.widget_love_wide else R.layout.widget_love)
        val accent = WidgetUi.chrome(views, prefs)
        val soft = WidgetData.soft(accent)
        val labels = if (wide) h >= 100 else h >= 150
        chips.forEach { chip ->
            views.setInt(chip.icon, "setColorFilter", soft)
            WidgetUi.show(views, chip.label, labels)
            if (ready) {
                views.setOnClickPendingIntent(chip.view, WidgetData.sendLove(context, chip.type))
            } else {
                views.setOnClickPendingIntent(chip.view, WidgetData.openApp(context, "love"))
            }
        }

        val line = when {
            status.isNotEmpty() && note.isNotEmpty() -> "$status · $note"
            status.isNotEmpty() -> status
            ready -> hint
            else -> hint.ifEmpty { context.getString(R.string.widget_fallback) }
        }
        WidgetUi.line(views, R.id.status, line)
        views.setTextColor(R.id.status, if (status.isNotEmpty()) soft else context.getColor(R.color.widget_muted))

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "love"))
        manager.updateAppWidget(widgetId, views)
    }
}
