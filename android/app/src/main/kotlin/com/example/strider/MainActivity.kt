package com.example.strider

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.Manifest
import android.os.Build
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.content.pm.PackageManager

class MainActivity : FlutterActivity() {
    private var notificationResult: MethodChannel.Result? = null
    private fun openSettings(vararg intents: Intent): Int {
        intents.forEachIndexed { index, intent ->
            try { startActivity(intent); return index } catch (_: android.content.ActivityNotFoundException) {
            } catch (_: SecurityException) { }
        }
        return -1
    }
    private fun appSettings() = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7312) { notificationResult?.success(null); notificationResult = null }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strider/location_permissions")
            .setMethodCallHandler { call, result ->
                if (call.method == "requestNotifications") {
                    if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        if (notificationResult != null) { result.error("busy", "Permission request in progress", null); return@setMethodCallHandler }
                        notificationResult = result
                        try { requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7312) }
                        catch (_: Exception) { notificationResult = null; result.error("unavailable", "Permission request unavailable", null) }
                        return@setMethodCallHandler
                    }
                    result.success(null); return@setMethodCallHandler
                }
                if (call.method == "openBatterySettings") {
                    val destination = openSettings(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS), appSettings())
                    result.success(when(destination) { 0 -> "battery"; 1 -> "app"; else -> "unavailable" }); return@setMethodCallHandler
                }
                if (call.method == "openNotificationSettings") {
                    val notificationSettings = if (Build.VERSION.SDK_INT >= 26) Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName) else appSettings()
                    if(openSettings(notificationSettings, appSettings()) < 0) result.error("unavailable", "Settings unavailable", null) else result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method == "trackingStatus") {
                    val manager = getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                    val channel = if (Build.VERSION.SDK_INT >= 26) manager.getNotificationChannel("strider_run_v1") else null
                    val enabled = androidx.core.app.NotificationManagerCompat.from(this).areNotificationsEnabled() && (channel == null || channel.importance != android.app.NotificationManager.IMPORTANCE_NONE)
                    result.success(mapOf("notifications" to enabled, "sdk" to Build.VERSION.SDK_INT, "manufacturer" to Build.MANUFACTURER, "batteryExempt" to (getSystemService(android.content.Context.POWER_SERVICE) as android.os.PowerManager).isIgnoringBatteryOptimizations(packageName))); return@setMethodCallHandler
                }
                if (call.method == "updateRun") {
                    val manager = getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                    if (Build.VERSION.SDK_INT >= 26) {
                        manager.createNotificationChannel(android.app.NotificationChannel("strider_run_v1", "Corrida em andamento", android.app.NotificationManager.IMPORTANCE_LOW))
                    }
                    val open = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    val pending = android.app.PendingIntent.getActivity(this, 0, open, android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE)
                    val notification = androidx.core.app.NotificationCompat.Builder(this,"strider_run_v1")
                        .setSmallIcon(android.R.drawable.ic_menu_mylocation).setContentTitle("Strider — Corrida em andamento")
                        .setContentText(call.argument<String>("text") ?: "Registrando corrida")
                        .setStyle(androidx.core.app.NotificationCompat.BigTextStyle().bigText(call.argument<String>("text")))
                        .setContentIntent(pending).setOngoing(true).setOnlyAlertOnce(true).setSilent(true).build()
                    // Same notification owned by Geolocator 4.6.2; no second GPS service.
                    manager.notify(75415, notification)
                    result.success(null); return@setMethodCallHandler
                }
                if (call.method == "endRun") {
                    (getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager).cancel(75415)
                    result.success(null); return@setMethodCallHandler
                }
                // Legacy callers cannot request an unnecessary background permission.
                result.notImplemented()
            }
    }
}
