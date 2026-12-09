package app.dearly.dearly.widget

import android.app.PendingIntent
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import app.dearly.dearly.MainActivity
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

object WidgetData {
    const val DEFAULT_ACCENT = 0xFFE8365D.toInt()
    const val DEFAULT_ACCENT2 = 0xFFFF8F70.toInt()

    fun prefs(context: Context): SharedPreferences = HomeWidgetPlugin.getData(context)

    fun text(prefs: SharedPreferences, key: String): String =
        runCatching { prefs.getString(key, null) }.getOrNull()?.trim().orEmpty()

    fun number(prefs: SharedPreferences, key: String): Int = text(prefs, key).toIntOrNull() ?: 0

    fun started(prefs: SharedPreferences): Boolean {
        val ready = text(prefs, "ready")
        return if (ready.isNotEmpty()) ready == "1" else text(prefs, "names").isNotEmpty()
    }

    fun color(hex: String, fallback: Int): Int =
        if (hex.isEmpty()) fallback else runCatching { Color.parseColor(hex) }.getOrDefault(fallback)

    fun accent(prefs: SharedPreferences): Int = color(text(prefs, "accent"), DEFAULT_ACCENT)

    fun accent2(prefs: SharedPreferences): Int {
        val fallback = if (text(prefs, "accent").isEmpty()) DEFAULT_ACCENT2 else accent(prefs)
        return color(text(prefs, "accent2"), fallback)
    }

    fun blend(from: Int, to: Int, amount: Float): Int {
        val t = amount.coerceIn(0f, 1f)
        fun mix(a: Int, b: Int): Int = (a + (b - a) * t).toInt().coerceIn(0, 255)
        return Color.argb(
            mix(Color.alpha(from), Color.alpha(to)),
            mix(Color.red(from), Color.red(to)),
            mix(Color.green(from), Color.green(to)),
            mix(Color.blue(from), Color.blue(to)),
        )
    }

    fun soft(color: Int): Int = blend(color, Color.WHITE, 0.35f)

    fun openApp(context: Context, path: String): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("dearly://$path"))

    fun sendLove(context: Context, type: String): PendingIntent =
        HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("dearly://love?type=$type"))
}
