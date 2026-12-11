package com.tripbuddy.trip_buddy

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * Lets the app list the UPI apps on this phone (GPay, PhonePe, Paytm, …) and
 * open one of them with a filled-in `upi://pay` link, then hand back the
 * app's answer ("Status=SUCCESS" etc.) when it closes.
 */
class MainActivity : FlutterActivity() {
    private var pendingPayment: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "apps" -> {
                    try {
                        result.success(upiApps())
                    } catch (e: Exception) {
                        result.success(emptyList<Map<String, Any>>())
                    }
                }
                "pay" -> {
                    val uri = call.argument<String>("uri")
                    if (uri == null) {
                        result.error("bad_args", "uri is required", null)
                    } else {
                        pay(uri, call.argument<String>("package"), result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun upiApps(): List<Map<String, Any>> {
        val probe = Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay"))
        val found: List<ResolveInfo> = if (Build.VERSION.SDK_INT >= 33) {
            packageManager.queryIntentActivities(probe, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(probe, 0)
        }
        val seen = HashSet<String>()
        val apps = ArrayList<Map<String, Any>>()
        for (info in found) {
            val pkg = info.activityInfo?.packageName ?: continue
            if (pkg == packageName || !seen.add(pkg)) continue
            val app = HashMap<String, Any>()
            app["package"] = pkg
            app["name"] = info.loadLabel(packageManager).toString()
            try {
                app["icon"] = toPng(info.loadIcon(packageManager))
            } catch (e: Exception) {
                // No icon: the app shows a plain tile instead.
            }
            apps.add(app)
        }
        return apps
    }

    private fun toPng(drawable: Drawable): ByteArray {
        val size = 96
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, size, size)
        drawable.draw(canvas)
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
        return out.toByteArray()
    }

    private fun pay(uri: String, pkg: String?, result: MethodChannel.Result) {
        // Only one payment at a time: close any earlier, unanswered one.
        pendingPayment?.success(mapOf("response" to "", "resultCode" to 0))
        pendingPayment = null

        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri))
        if (pkg != null) intent.setPackage(pkg)
        try {
            pendingPayment = result
            startActivityForResult(if (pkg == null) Intent.createChooser(intent, "Pay with") else intent, PAY_REQUEST)
        } catch (e: ActivityNotFoundException) {
            pendingPayment = null
            result.success(mapOf("noApp" to true))
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PAY_REQUEST) return
        val pending = pendingPayment ?: return
        pendingPayment = null
        val response = data?.getStringExtra("response") ?: data?.getStringExtra("Status") ?: ""
        pending.success(mapOf("response" to response, "resultCode" to resultCode))
    }

    companion object {
        private const val CHANNEL = "tripbuddy/upi"
        private const val PAY_REQUEST = 4521
    }
}
