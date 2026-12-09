package app.dearly.dearly.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.widget.RemoteViews
import app.dearly.dearly.R
import java.io.File

class MemoryWidgetReceiver : DearlyProvider() {
    override fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = WidgetData.prefs(context)
        val caption = WidgetData.text(prefs, "memory_caption")
        val title = WidgetData.text(prefs, "memory_title")
        val stamp = WidgetData.text(prefs, "memory_when")
        val empty = title.isEmpty()
        val (w, h) = WidgetUi.size(manager, widgetId, 110, 110)
        val picture = if (empty) null else photo(context, WidgetData.text(prefs, "memory_photo"), w, h)

        val views = RemoteViews(context.packageName, R.layout.widget_memory)
        val accent = WidgetUi.chrome(views, prefs)
        if (picture != null) {
            views.setImageViewBitmap(R.id.photo, picture)
            views.setInt(R.id.icon, "setColorFilter", Color.WHITE)
            views.setTextColor(R.id.caption, Color.WHITE)
        }
        WidgetUi.show(views, R.id.photo, picture != null)
        WidgetUi.show(views, R.id.scrim, picture != null)
        WidgetUi.show(views, R.id.glow, picture == null)
        views.setTextViewText(R.id.caption, caption.ifEmpty { context.getString(R.string.widget_memory_caption) })
        WidgetUi.line(views, R.id.title, title)
        views.setInt(R.id.title, "setMaxLines", if (h >= 150) 2 else 1)
        WidgetUi.line(views, R.id.stamp, if (empty) "" else stamp)
        views.setTextColor(R.id.stamp, if (picture != null) 0xE6FFFFFF.toInt() else WidgetData.soft(accent))
        WidgetUi.line(views, R.id.empty, if (empty) WidgetUi.empty(context, prefs, R.string.widget_memory_empty) else "")

        views.setOnClickPendingIntent(R.id.root, WidgetData.openApp(context, "moments"))
        manager.updateAppWidget(widgetId, views)
    }

    private fun photo(context: Context, path: String, widthDp: Int, heightDp: Int): Bitmap? {
        if (path.isEmpty() || widthDp <= 0 || heightDp <= 0) return null
        return try {
            val file = File(path)
            if (!file.isFile) return null
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.path, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

            val density = context.resources.displayMetrics.density
            var outW = (widthDp * density).toInt().coerceAtLeast(1)
            var outH = (heightDp * density).toInt().coerceAtLeast(1)
            if (outW > MAX_SIDE) {
                outH = (outH * MAX_SIDE / outW).coerceAtLeast(1)
                outW = MAX_SIDE
            }
            if (outH > MAX_SIDE) {
                outW = (outW * MAX_SIDE / outH).coerceAtLeast(1)
                outH = MAX_SIDE
            }

            var sample = 1
            while (bounds.outWidth / (sample * 2) >= outW && bounds.outHeight / (sample * 2) >= outH) sample *= 2
            val source = BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample })
                ?: return null

            val scale = maxOf(outW / source.width.toFloat(), outH / source.height.toFloat())
            val matrix = Matrix().apply {
                setScale(scale, scale)
                postTranslate((outW - source.width * scale) / 2f, (outH - source.height * scale) / 2f)
            }
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                shader = BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply { setLocalMatrix(matrix) }
            }
            val out = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
            val radius = CORNER_DP * outW / widthDp.toFloat()
            Canvas(out).drawRoundRect(RectF(0f, 0f, outW.toFloat(), outH.toFloat()), radius, radius, paint)
            source.recycle()
            out
        } catch (e: Exception) {
            null
        } catch (e: OutOfMemoryError) {
            null
        }
    }

    private companion object {
        const val MAX_SIDE = 640
        const val CORNER_DP = 24f
    }
}
