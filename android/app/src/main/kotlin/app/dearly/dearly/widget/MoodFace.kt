package app.dearly.dearly.widget

import android.graphics.Bitmap
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader

object MoodFace {
    private const val INK = 0xFF1A1426.toInt()
    private const val TEAR = 0xFF8FD3FF.toInt()

    fun color(mood: String): Int = when (mood) {
        "loved" -> 0xFFFF6FB8.toInt()
        "happy" -> 0xFFFFC93C.toInt()
        "calm" -> 0xFF4FCB8E.toInt()
        "excited" -> 0xFFFF9045.toInt()
        "missing" -> 0xFFB48CF0.toInt()
        "tired" -> 0xFF8A90E0.toInt()
        "stressed" -> 0xFFF2605C.toInt()
        else -> 0xFF55AAF2.toInt()
    }

    private fun box(cx: Float, cy: Float, w: Float, h: Float) = RectF(cx - w / 2f, cy - h / 2f, cx + w / 2f, cy + h / 2f)

    private fun alpha(color: Int, amount: Float): Int =
        Color.argb((255 * amount).toInt().coerceIn(0, 255), Color.red(color), Color.green(color), Color.blue(color))

    private fun blurred(radius: Float): BlurMaskFilter? =
        if (radius > 0.5f) BlurMaskFilter(radius, BlurMaskFilter.Blur.NORMAL) else null

    fun draw(mood: String, color: Int, sizePx: Int): Bitmap {
        val size = sizePx.coerceIn(48, 360)
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val r = size / 2f
        val cx = r
        val cy = r

        val deep = WidgetData.blend(color, Color.BLACK, 0.16f)
        val ink = WidgetData.blend(color, INK, 0.78f)

        canvas.drawCircle(cx, cy + r * 0.12f, r * 0.86f, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = alpha(color, 0.45f)
            maskFilter = blurred(r * 0.26f)
        })

        val bodyRadius = r * 0.9f
        canvas.drawCircle(cx, cy, bodyRadius, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                cx,
                cy + 0.42f * bodyRadius,
                0.98f * bodyRadius,
                intArrayOf(
                    deep,
                    color,
                    WidgetData.blend(color, Color.WHITE, 0.5f),
                    WidgetData.blend(color, Color.WHITE, 0.72f),
                ),
                floatArrayOf(0f, 0.36f, 0.78f, 1f),
                Shader.TileMode.CLAMP,
            )
            maskFilter = blurred(r * 0.035f)
        })

        canvas.drawOval(box(cx - r * 0.28f, cy - r * 0.48f, r * 0.72f, r * 0.38f), Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = alpha(Color.WHITE, 0.55f)
            maskFilter = blurred(r * 0.14f)
        })

        canvas.drawArc(box(cx, cy, r * 1.52f, r * 1.52f), 39.6f, 100.8f, false, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = alpha(Color.WHITE, 0.62f)
            style = Paint.Style.STROKE
            strokeWidth = r * 0.12f
            strokeCap = Paint.Cap.ROUND
            maskFilter = blurred(r * 0.08f)
        })

        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = ink }
        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = ink
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
            strokeWidth = r * 0.1f
        }

        val lx = cx - r * 0.32f
        val rx = cx + r * 0.32f
        val ey = cy - r * 0.18f
        val mx = cx
        val my = cy + r * 0.22f

        fun oval(x: Float, y: Float, w: Float, h: Float) = canvas.drawOval(box(x, y, r * w * 2f, r * h * 2f), fill)

        fun dome(x: Float) = canvas.drawArc(box(x, ey + r * 0.05f, r * 0.32f, r * 0.3f), 180f, 180f, true, fill)

        fun sleepy(x: Float) = canvas.drawArc(box(x, ey - r * 0.04f, r * 0.3f, r * 0.22f), 8.6f, 162.8f, false, line)

        fun smile(width: Float, depth: Float) =
            canvas.drawArc(box(mx, my - r * 0.1f, r * width, r * depth), 20.05f, 139.9f, false, line)

        fun frown(width: Float) =
            canvas.drawArc(box(mx, my + r * 0.12f, r * width, r * 0.3f), 205.8f, 128.4f, false, line)

        fun sparkle(x: Float) = canvas.drawCircle(x - r * 0.04f, ey - r * 0.08f, r * 0.05f, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = Color.WHITE
        })

        fun heart(x: Float) {
            val s = r * 0.2f
            val path = Path().apply {
                moveTo(x, ey + s * 0.9f)
                cubicTo(x - s * 1.4f, ey - s * 0.1f, x - s * 0.7f, ey - s * 1.2f, x, ey - s * 0.4f)
                cubicTo(x + s * 0.7f, ey - s * 1.2f, x + s * 1.4f, ey - s * 0.1f, x, ey + s * 0.9f)
                close()
            }
            canvas.drawPath(path, fill)
        }

        fun brows(worried: Boolean) {
            val dy = -r * 0.36f
            val tilt = if (worried) r * 0.08f else -r * 0.08f
            canvas.drawLine(lx - r * 0.13f, ey + dy + tilt, lx + r * 0.12f, ey + dy - tilt, line)
            canvas.drawLine(rx - r * 0.12f, ey + dy - tilt, rx + r * 0.13f, ey + dy + tilt, line)
        }

        when (mood) {
            "loved" -> {
                heart(lx)
                heart(rx)
                smile(0.5f, 0.36f)
            }
            "happy" -> {
                dome(lx)
                dome(rx)
                smile(0.62f, 0.5f)
            }
            "calm" -> {
                sleepy(lx)
                sleepy(rx)
                smile(0.36f, 0.26f)
            }
            "excited" -> {
                oval(lx, ey, 0.15f, 0.2f)
                oval(rx, ey, 0.15f, 0.2f)
                sparkle(lx)
                sparkle(rx)
                canvas.drawArc(box(mx, my - r * 0.06f, r * 0.56f, r * 0.46f), 0f, 180f, true, fill)
            }
            "missing" -> {
                oval(lx, ey, 0.13f, 0.18f)
                oval(rx, ey, 0.13f, 0.18f)
                brows(true)
                canvas.drawOval(box(rx + r * 0.1f, ey + r * 0.3f, r * 0.12f, r * 0.18f), Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    this.color = TEAR
                })
                frown(0.3f)
            }
            "tired" -> {
                canvas.drawLine(lx - r * 0.13f, ey, lx + r * 0.13f, ey, line)
                canvas.drawLine(rx - r * 0.13f, ey, rx + r * 0.13f, ey, line)
                canvas.drawOval(box(mx, my - r * 0.02f, r * 0.18f, r * 0.22f), fill)
            }
            "stressed" -> {
                oval(lx, ey, 0.12f, 0.17f)
                oval(rx, ey, 0.12f, 0.17f)
                brows(false)
                val wave = Path().apply { moveTo(mx - r * 0.3f, my) }
                for (i in 0 until 4) {
                    val x = mx - r * 0.3f + r * 0.15f * (i + 1)
                    wave.lineTo(x, my + if (i % 2 == 0) -r * 0.07f else r * 0.07f)
                }
                canvas.drawPath(wave, line)
            }
            else -> {
                oval(lx, ey, 0.13f, 0.18f)
                oval(rx, ey, 0.13f, 0.18f)
                frown(0.42f)
            }
        }
        return bitmap
    }
}
