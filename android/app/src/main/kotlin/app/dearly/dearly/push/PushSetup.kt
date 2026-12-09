package app.dearly.dearly.push

import android.annotation.TargetApi
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.util.Log
import app.dearly.dearly.R
import app.dearly.dearly.widget.WidgetData
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions

object PushSetup {
    private const val TAG = "OurlyPush"

    const val PARTNER = "partner"
    const val QUIET = "quiet"
    const val NEED_YOU = "touch_needyou"

    private class Channel(
        val id: String,
        val name: Int,
        val description: Int,
        val importance: Int,
        val vibration: LongArray?,
        val silent: Boolean = false,
    )

    private val channels = listOf(
        Channel(PARTNER, R.string.push_channel_partner, R.string.push_channel_partner_desc, NotificationManager.IMPORTANCE_HIGH, null),
        Channel(
            "touch_thinking",
            R.string.push_channel_thinking,
            R.string.push_channel_touch_desc,
            NotificationManager.IMPORTANCE_DEFAULT,
            longArrayOf(0, 40, 150, 40),
        ),
        Channel(
            "touch_heartbeat",
            R.string.push_channel_heartbeat,
            R.string.push_channel_touch_desc,
            NotificationManager.IMPORTANCE_DEFAULT,
            longArrayOf(0, 90, 80, 60, 770, 90, 80, 60, 770, 90, 80, 60),
        ),
        Channel(
            "touch_good",
            R.string.push_channel_good,
            R.string.push_channel_touch_desc,
            NotificationManager.IMPORTANCE_DEFAULT,
            longArrayOf(0, 40, 70, 50, 60, 70),
        ),
        Channel(
            NEED_YOU,
            R.string.push_channel_needyou,
            R.string.push_channel_needyou_desc,
            NotificationManager.IMPORTANCE_HIGH,
            longArrayOf(0, 420, 100, 100, 40, 100, 540, 420, 100, 100, 40, 100, 540, 420, 100, 100, 40, 100),
        ),
        Channel(
            "touch_callme",
            R.string.push_channel_callme,
            R.string.push_channel_touch_desc,
            NotificationManager.IMPORTANCE_DEFAULT,
            longArrayOf(0, 60, 90, 90, 80, 140, 70, 220, 60, 420),
        ),
        Channel(QUIET, R.string.push_channel_quiet, R.string.push_channel_quiet_desc, NotificationManager.IMPORTANCE_LOW, null, true),
    )

    private fun channel(id: String?): Channel = channels.firstOrNull { it.id == id } ?: channels.first()

    private fun value(context: Context, id: Int): String =
        runCatching { context.getString(id) }.getOrDefault("").trim()

    fun options(context: Context): FirebaseOptions? {
        val appId = value(context, R.string.google_app_id)
        val apiKey = value(context, R.string.google_api_key)
        val projectId = value(context, R.string.project_id)
        val senderId = value(context, R.string.gcm_defaultSenderId)
        if (appId.isEmpty() || apiKey.isEmpty() || projectId.isEmpty() || senderId.isEmpty()) return null
        return FirebaseOptions.Builder()
            .setApplicationId(appId)
            .setApiKey(apiKey)
            .setProjectId(projectId)
            .setGcmSenderId(senderId)
            .build()
    }

    fun ensure(context: Context): Boolean {
        return try {
            if (FirebaseApp.getApps(context).isNotEmpty()) return true
            val options = options(context)
            if (options == null) {
                Log.i(TAG, "Push is not configured for this build, skipping Firebase")
                return false
            }
            FirebaseApp.initializeApp(context.applicationContext, options)
            true
        } catch (e: Exception) {
            Log.w(TAG, "Firebase could not start", e)
            false
        }
    }

    fun createChannels(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        try {
            createChannelsOreo(context)
        } catch (e: Exception) {
            Log.w(TAG, "Notification channels not created", e)
        }
    }

    @TargetApi(26)
    private fun createChannelsOreo(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val sound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        channels.forEach { spec ->
            val channel = NotificationChannel(spec.id, context.getString(spec.name), spec.importance)
            channel.description = context.getString(spec.description)
            channel.setShowBadge(!spec.silent)
            if (spec.silent) {
                channel.setSound(null, null)
                channel.enableVibration(false)
            } else {
                channel.setSound(sound, attributes)
                channel.enableVibration(true)
                spec.vibration?.let { channel.vibrationPattern = it }
            }
            manager.createNotificationChannel(channel)
        }
    }

    fun show(context: Context, data: Map<String, String>) {
        try {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            if (!manager.areNotificationsEnabled()) return
            createChannels(context)
            val title = data["title"].orEmpty().trim()
            val body = data["body"].orEmpty().trim()
            if (title.isEmpty() && body.isEmpty()) return
            val spec = channel(data["channel"])
            val kind = data["kind"].orEmpty().ifEmpty { "partner" }
            val target = data["target"].orEmpty().ifEmpty { "home" }
            val builder = builder(context, spec)
                .setSmallIcon(R.drawable.ic_stat_dearly)
                .setColor(WidgetData.accent(WidgetData.prefs(context)))
                .setContentTitle(title.ifEmpty { body })
                .setAutoCancel(true)
                .setShowWhen(true)
                .setWhen(System.currentTimeMillis())
                .setContentIntent(WidgetData.openApp(context, target))
            if (title.isNotEmpty() && body.isNotEmpty()) {
                builder.setContentText(body)
                builder.setStyle(Notification.BigTextStyle().bigText(body))
            }
            if (kind == "message") builder.setCategory(Notification.CATEGORY_MESSAGE)
            val key = data["group"].orEmpty().ifEmpty { data["item"].orEmpty() }.ifEmpty { "$kind|$title|$body" }
            manager.notify(kind, key.hashCode(), builder.build())
        } catch (e: Exception) {
            Log.w(TAG, "Notification not shown", e)
        }
    }

    private fun builder(context: Context, spec: Channel): Notification.Builder {
        if (Build.VERSION.SDK_INT >= 26) return Notification.Builder(context, spec.id)
        return legacy(context, spec)
    }

    @Suppress("DEPRECATION")
    private fun legacy(context: Context, spec: Channel): Notification.Builder {
        val builder = Notification.Builder(context)
        if (spec.silent) {
            builder.setPriority(Notification.PRIORITY_LOW)
            return builder
        }
        builder.setPriority(
            if (spec.importance >= NotificationManager.IMPORTANCE_HIGH) Notification.PRIORITY_HIGH else Notification.PRIORITY_DEFAULT,
        )
        builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
        builder.setVibrate(spec.vibration ?: longArrayOf(0, 250, 150, 250))
        return builder
    }
}
