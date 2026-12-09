package app.dearly.dearly.push

import android.app.NotificationManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

object PushBridge {
    private const val TAG = "OurlyPush"
    private const val NAME = "app.dearly/push"

    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        PushSetup.createChannels(app)
        val next = MethodChannel(messenger, NAME)
        next.setMethodCallHandler { call, result ->
            when (call.method) {
                "getToken" -> token(app, result)
                "requestPermission" -> result.success(enabled(app))
                "available" -> result.success(PushSetup.options(app) != null)
                "takeActions" -> result.success(emptyList<Any>())
                else -> result.notImplemented()
            }
        }
        channel = next
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    fun tokenChanged(token: String) {
        main.post {
            try {
                channel?.invokeMethod("token", token)
            } catch (e: Exception) {
                Log.w(TAG, "Token not passed to Ourly", e)
            }
        }
    }

    private fun enabled(context: Context): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        return manager.areNotificationsEnabled()
    }

    private fun token(context: Context, result: MethodChannel.Result) {
        if (!PushSetup.ensure(context)) {
            result.success(null)
            return
        }
        try {
            FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                val value = if (task.isSuccessful) task.result else null
                if (!task.isSuccessful) Log.w(TAG, "Push token unavailable", task.exception)
                result.success(value)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Push token unavailable", e)
            result.success(null)
        }
    }
}
