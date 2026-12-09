package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import app.dearly.dearly.R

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

    fun show(views: RemoteViews, viewId: Int, visible: Boolean) {
        views.setViewVisibility(viewId, if (visible) View.VISIBLE else View.GONE)
    }

    fun chrome(views: RemoteViews, prefs: SharedPreferences): Int {
        val accent = WidgetData.accent(prefs)
        views.setInt(R.id.glow, "setColorFilter", accent)
        views.setInt(R.id.icon, "setColorFilter", WidgetData.soft(accent))
        views.setTextColor(R.id.caption, WidgetData.soft(accent))
        return accent
    }

    fun empty(context: Context, prefs: SharedPreferences, message: Int): String =
        context.getString(if (WidgetData.started(prefs)) message else R.string.widget_fallback)

    fun px(context: Context, dp: Int): Int = (dp * context.resources.displayMetrics.density).toInt()
}
