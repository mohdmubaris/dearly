package app.dearly.dearly.widget

import android.app.PendingIntent
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import app.dearly.dearly.MainActivity
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

object WidgetData {
    const val DEFAULT_ACCENT = 0xFFE8365D.toInt()
    const val DEFAULT_ACCENT2 = 0xFFFF8F70.toInt()

    fun prefs(context: Context): SharedPreferences = HomeWidgetPlugin.getData(context)

    fun text(prefs: SharedPreferences, key: String): String =
        runCatching { prefs.getString(key, null) }.getOrNull()?.trim().orEmpty()

    fun started(prefs: SharedPreferences): Boolean = text(prefs, "names").isNotEmpty()

    fun color(hex: String, fallback: Int): Int =
        if (hex.isEmpty()) fallback else runCatching { Color.parseColor(hex) }.getOrDefault(fallback)

    fun accent(prefs: SharedPreferences): Int = color(text(prefs, "accent"), DEFAULT_ACCENT)

    fun accent2(prefs: SharedPreferences): Int {
        val fallback = if (text(prefs, "accent").isEmpty()) DEFAULT_ACCENT2 else accent(prefs)
        return color(text(prefs, "accent2"), fallback)
    }

    fun openApp(context: Context, path: String): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("dearly://$path"))
}
