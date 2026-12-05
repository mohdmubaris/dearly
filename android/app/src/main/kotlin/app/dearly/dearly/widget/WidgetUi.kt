package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.view.View
import android.widget.RemoteViews

object WidgetUi {
    fun size(manager: AppWidgetManager, widgetId: Int, defaultWidth: Int, defaultHeight: Int): Pair<Int, Int> {
        val o = manager.getAppWidgetOptions(widgetId)
        val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        return (if (w > 0) w else defaultWidth) to (if (h > 0) h else defaultHeight)
    }

    fun line(views: RemoteViews, viewId: Int, text: String) {
        views.setTextViewText(viewId, text)
        views.setViewVisibility(viewId, if (text.isEmpty()) View.GONE else View.VISIBLE)
    }
}
