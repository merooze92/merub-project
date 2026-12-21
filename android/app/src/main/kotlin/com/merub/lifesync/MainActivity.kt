package com.merub.lifesync

import android.content.Intent
import android.Manifest
import android.content.pm.PackageManager
import android.provider.Telephony
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val approved by lazy {
        @Suppress("DEPRECATION")
        packageManager.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
            .requestedPermissions?.contains(Manifest.permission.READ_SMS) == true
    }
    private fun granted() = approved &&
        checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4921) {
            permissionResult?.success(granted())
            permissionResult = null
        }
    }

    // Filter at the provider boundary. Never fall back to an unrestricted query.
    private fun selectedAlerts(sender: String, since: Long, until: Long, result: MethodChannel.Result) {
        if (!granted() || !sender.matches(Regex("[A-Za-z][A-Za-z0-9 -]{1,19}|[0-9]{4,6}")) || since <= 0) {
            result.error("unavailable", "SMS integration is unavailable", null)
            return
        }
        val verbs = listOf("credited","received","deposited","sent","transferred","withdrawn","withdrawal","debited","paid","purchased")
        val excluded = listOf("OTP","password","PIN","code","verify","verification","one time","one-time","auth","failed","declined","pending","reversal","reversed","cancelled")
        val selection = "address = ? AND date > ? AND date <= ? AND (body LIKE ? OR body LIKE ?) AND (" +
            verbs.joinToString(" OR ") { "body LIKE ?" } + ") AND " +
            excluded.joinToString(" AND ") { "body NOT LIKE ?" }
        val args = listOf(sender, since.toString(), until.toString(), "%PKR%", "%Rs%") +
            (verbs + excluded).map { "%$it%" }
        Thread {
            try {
                val results = mutableListOf<Map<String, Any>>()
                val cursor = contentResolver.query(Telephony.Sms.Inbox.CONTENT_URI,
                    arrayOf("date","body"), selection, args.toTypedArray(), "date ASC")
                    ?: error("SMS query unavailable")
                cursor.use {
                    while (it.moveToNext()) {
                        val body = it.getString(1) ?: continue
                        if (body.length <= 2500) results.add(mapOf("date" to it.getLong(0), "body" to body))
                    }
                }
                runOnUiThread { result.success(results) }
            } catch (_: Exception) {
                runOnUiThread { result.error("unavailable","Cannot check financial alerts",null) }
            }
        }.start()
    }

    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "lifesync/finance")
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "available" -> result.success(approved)
                "granted" -> result.success(granted())
                "request" -> {
                    if (!approved || granted() || permissionResult != null) result.success(granted())
                    else {
                        permissionResult = result
                        requestPermissions(arrayOf(Manifest.permission.READ_SMS), 4921)
                    }
                }
                "scan" -> selectedAlerts(call.argument<String>("sender") ?: "",
                    call.argument<Number>("since")?.toLong() ?: 0L,
                    call.argument<Number>("until")?.toLong() ?: 0L, result)
                "hasShare" -> result.success(isShare(intent))
                "consume" -> {
                    val value = if (isShare(intent)) intent.getStringExtra(Intent.EXTRA_TEXT) else null
                    intent.removeExtra(Intent.EXTRA_TEXT)
                    result.success(value?.takeIf { it.length <= 2500 })
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isShare(value: Intent) = value.action == Intent.ACTION_SEND &&
        value.type == "text/plain" && value.hasExtra(Intent.EXTRA_TEXT)

    override fun onNewIntent(value: Intent) {
        super.onNewIntent(value)
        setIntent(value)
        if (isShare(value)) channel?.invokeMethod("shared", null)
    }
}
