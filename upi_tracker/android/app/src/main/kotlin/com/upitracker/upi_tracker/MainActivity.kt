package com.upitracker.upi_tracker

import android.net.Uri
import android.provider.Telephony
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val notificationChannel = "com.upitracker.upi_tracker/notifications"
    private val smsChannel = "com.upitracker.upi_tracker/sms"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, notificationChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getActiveNotifications" -> {
                        result.success(UpiNotificationCaptureService.snapshotActiveNotifications())
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInboxMessages" -> {
                        val sinceMs = call.argument<Long>("sinceMs") ?: 0L
                        val untilMs = call.argument<Long>("untilMs") ?: Long.MAX_VALUE
                        result.success(readInboxMessages(sinceMs, untilMs))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun readInboxMessages(sinceMs: Long, untilMs: Long): List<Map<String, Any>> {
        val messages = mutableListOf<Map<String, Any>>()
        val seen = HashSet<String>()

        readFromUri(
            uri = Uri.parse("content://sms/inbox"),
            sinceMs = sinceMs,
            untilMs = untilMs,
            messages = messages,
            seen = seen,
        )

        readFromUri(
            uri = Telephony.Sms.CONTENT_URI,
            sinceMs = sinceMs,
            untilMs = untilMs,
            messages = messages,
            seen = seen,
            inboxOnly = true,
        )

        return messages.sortedBy { it["dateMs"] as Long }
    }

    private fun readFromUri(
        uri: Uri,
        sinceMs: Long,
        untilMs: Long,
        messages: MutableList<Map<String, Any>>,
        seen: HashSet<String>,
        inboxOnly: Boolean = false,
    ) {
        val projection = arrayOf(
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE,
            Telephony.Sms.TYPE,
        )

        val selection = if (inboxOnly) {
            "${Telephony.Sms.DATE} >= ? AND ${Telephony.Sms.DATE} < ? AND ${Telephony.Sms.TYPE} = ?"
        } else {
            "${Telephony.Sms.DATE} >= ? AND ${Telephony.Sms.DATE} < ?"
        }

        val selectionArgs = if (inboxOnly) {
            arrayOf(
                sinceMs.toString(),
                untilMs.toString(),
                Telephony.Sms.MESSAGE_TYPE_INBOX.toString(),
            )
        } else {
            arrayOf(sinceMs.toString(), untilMs.toString())
        }

        val cursor = contentResolver.query(
            uri,
            projection,
            selection,
            selectionArgs,
            "${Telephony.Sms.DATE} ASC",
        )

        cursor?.use {
            val addressIndex = it.getColumnIndex(Telephony.Sms.ADDRESS)
            val bodyIndex = it.getColumnIndex(Telephony.Sms.BODY)
            val dateIndex = it.getColumnIndex(Telephony.Sms.DATE)

            while (it.moveToNext()) {
                val body = if (bodyIndex >= 0) it.getString(bodyIndex) ?: "" else ""
                if (body.isBlank()) continue

                val address = if (addressIndex >= 0) it.getString(addressIndex) ?: "" else ""
                val dateMs = if (dateIndex >= 0) it.getLong(dateIndex) else 0L
                val key = "$address|$dateMs|$body"
                if (seen.contains(key)) continue
                seen.add(key)

                messages.add(
                    mapOf(
                        "address" to address,
                        "body" to body,
                        "dateMs" to dateMs,
                    ),
                )
            }
        }
    }
}
