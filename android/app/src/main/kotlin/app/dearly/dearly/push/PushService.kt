package app.dearly.dearly.push

import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class PushService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        PushBridge.tokenChanged(token)
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val data = HashMap(message.data)
        val notification = message.notification
        if (notification != null) {
            if (data["title"].isNullOrEmpty()) notification.title?.let { data["title"] = it }
            if (data["body"].isNullOrEmpty()) notification.body?.let { data["body"] = it }
        }
        PushSetup.show(applicationContext, data)
    }
}
