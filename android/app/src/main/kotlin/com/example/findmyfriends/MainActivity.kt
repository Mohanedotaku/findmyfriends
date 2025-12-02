package com.example.findmyfriends

import android.Manifest
import android.content.pm.PackageManager
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val channelName = "direct_sms"
    private val smsRequestCode = 1001
    private val receiveSmsRequestCode = 1002
    private var pendingPhone: String? = null
    private var pendingMessage: String? = null
    private var pendingResult: MethodChannel.Result? = null
    private var receiveSmsResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        
        // Set up SMS receiver reference
        SmsReceiver.methodChannel = channel
        
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "send" -> {
                    val phone = call.argument<String>("phone")
                    val message = call.argument<String>("message")
                    if (phone.isNullOrBlank() || message.isNullOrBlank()) {
                        result.error("bad_args", "phone and message required", null)
                        return@setMethodCallHandler
                    }
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
                        pendingPhone = phone
                        pendingMessage = message
                        pendingResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.SEND_SMS), smsRequestCode)
                    } else {
                        sendDirectSms(phone, message, result)
                    }
                }
                "requestReceiveSmsPermission" -> {
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECEIVE_SMS) != PackageManager.PERMISSION_GRANTED) {
                        receiveSmsResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECEIVE_SMS, Manifest.permission.READ_SMS), receiveSmsRequestCode)
                    } else {
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun sendDirectSms(phone: String, message: String, result: MethodChannel.Result) {
        try {
            val manager = SmsManager.getDefault()
            manager.sendTextMessage(phone, null, message, null, null)
            result.success(true)
        } catch (e: Exception) {
            result.error("send_failed", e.localizedMessage, null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            smsRequestCode -> {
                val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
                val phone = pendingPhone
                val message = pendingMessage
                val result = pendingResult
                pendingPhone = null
                pendingMessage = null
                pendingResult = null
                if (granted && phone != null && message != null && result != null) {
                    sendDirectSms(phone, message, result)
                } else {
                    result?.error("perm_denied", "SEND_SMS denied", null)
                }
            }
            receiveSmsRequestCode -> {
                val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
                val result = receiveSmsResult
                receiveSmsResult = null
                if (granted) {
                    result?.success(true)
                } else {
                    result?.error("perm_denied", "RECEIVE_SMS denied", null)
                }
            }
        }
    }
}
