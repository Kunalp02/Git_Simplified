package com.upitracker.upi_tracker

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class UpiNotificationCaptureService : NotificationListenerService() {

    companion object {
        @Volatile
        private var instance: UpiNotificationCaptureService? = null

        fun snapshotActiveNotifications(): List<Map<String, Any>> {
            val service = instance ?: return emptyList()
            val active = service.activeNotifications ?: return emptyList()
            return active.mapNotNull { sbn -> notificationToMap(sbn) }
        }

        private fun notificationToMap(sbn: StatusBarNotification): Map<String, Any>? {
            val notification = sbn.notification ?: return null
            val extras = notification.extras

            val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
            val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
            val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString() ?: ""
            val combinedText = when {
                text.isNotEmpty() && bigText.isNotEmpty() && text != bigText -> "$text $bigText"
                bigText.isNotEmpty() -> bigText
                else -> text
            }

            return mapOf(
                "id" to sbn.key,
                "packageName" to sbn.packageName,
                "title" to title,
                "text" to combinedText,
                "postTimeMs" to sbn.postTime,
            )
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        instance = this
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        if (instance == this) {
            instance = null
        }
    }
}
