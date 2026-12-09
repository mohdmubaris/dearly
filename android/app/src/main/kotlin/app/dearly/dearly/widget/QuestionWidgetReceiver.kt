package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import app.dearly.dearly.R

class QuestionWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val question = WidgetData.text(prefs, "question")
        val state = WidgetData.text(prefs, "question_state")
        val status = WidgetData.text(prefs, "question_status")
        val empty = question.isEmpty()
        val (_, h) = WidgetUi.size(manager, widgetId, 110, 110)

        val views = RemoteViews(context.packageName, R.layout.widget_question)
        val accent = WidgetUi.chrome(views, prefs)
        val soft = WidgetData.soft(accent)
        WidgetUi.line(views, R.id.question, question)
        views.setInt(R.id.question, "setMaxLines", ((h - 66) / 20).coerceIn(2, 8))
        WidgetUi.line(views, R.id.state, if (empty) "" else state)
        val highlight = status == "partner" || status == "both"
        views.setTextColor(R.id.state, if (highlight) soft else context.getColor(R.color.widget_muted))
        WidgetUi.show(views, R.id.state_dot, !empty && highlight)
        views.setInt(R.id.state_dot, "setColorFilter", soft)
        WidgetUi.line(views, R.id.empty, if (empty) WidgetUi.empty(context, prefs, R.string.widget_question_empty) else "")

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "question"))
        manager.updateAppWidget(widgetId, views)
    }
}
