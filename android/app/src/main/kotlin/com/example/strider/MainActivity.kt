package com.example.strider

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.Manifest
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.FileProvider
import java.io.File
import java.util.Locale
import android.content.ClipData
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.provider.Settings
import android.content.pm.PackageManager

class MainActivity : FlutterActivity() {
    private var coachAudio: CoachAudio? = null
    private var watchBridge: com.example.strider.watch.WatchPhoneBridge? = null
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) { watchBridge?.close(); watchBridge=null;coachAudio?.close();coachAudio=null;super.cleanUpFlutterEngine(flutterEngine) }
    private var runChannel: MethodChannel? = null
    private var displayedRun: String? = null
    private val striderLogoBitmap by lazy {
        android.graphics.BitmapFactory.decodeResource(resources, R.drawable.ic_launcher_foreground)
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if(intent.getBooleanExtra("strider_run",false)) runChannel?.invokeMethod("openRun",null)
    }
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

    private fun shareDuelInvite(text: String) {
        val invite = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            putExtra(Intent.EXTRA_TITLE, "Convite de duelo · Strider")
        }
        if (Build.VERSION.SDK_INT >= 29) {
            val logo = striderLogoBitmap
            if (logo != null) {
                val thumbnail = File(cacheDir, "strider-duel-preview.png")
                thumbnail.outputStream().use { output ->
                    check(logo.compress(Bitmap.CompressFormat.PNG, 100, output))
                }
                val uri = FileProvider.getUriForFile(this, "$packageName.provider", thumbnail)
                invite.clipData = ClipData.newUri(contentResolver, "Strider", uri)
                invite.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        }
        startActivity(Intent.createChooser(invite, null))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strider/invites")
            .setMethodCallHandler { call, result ->
                if (call.method != "shareDuel") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val text = call.argument<String>("text")
                if (text.isNullOrBlank()) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                try {
                    shareDuelInvite(text)
                    result.success(true)
                } catch (_: Exception) {
                    // Flutter uses the standard text share if the branded preview fails.
                    result.success(false)
                }
            }
        coachAudio = CoachAudio(this, flutterEngine.dartExecutor.binaryMessenger)
        watchBridge = com.example.strider.watch.WatchPhoneBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        val socialManager = getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        if (Build.VERSION.SDK_INT >= 26) socialManager.createNotificationChannel(android.app.NotificationChannel("strider_social_v1", "Notificações Strider", android.app.NotificationManager.IMPORTANCE_DEFAULT))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strider/social_push").setMethodCallHandler { call, result ->
            if (call.method == "enabled") {
                val notificationChannel = if (Build.VERSION.SDK_INT >= 26) socialManager.getNotificationChannel("strider_social_v1") else null
                result.success(androidx.core.app.NotificationManagerCompat.from(this).areNotificationsEnabled() && notificationChannel?.importance != android.app.NotificationManager.IMPORTANCE_NONE)
                return@setMethodCallHandler
            }
            if (call.method == "workoutSaved") {
                val id = call.argument<String>("id")
                val title = call.argument<String>("title")
                val body = call.argument<String>("body")
                if (id.isNullOrEmpty() || title.isNullOrEmpty() || body.isNullOrEmpty()) {
                    result.error("invalid", "Invalid workout notification", null)
                    return@setMethodCallHandler
                }
                if (!androidx.core.app.NotificationManagerCompat.from(this).areNotificationsEnabled() ||
                    (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)
                ) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                val intent = packageManager.getLaunchIntentForPackage(packageName)
                val pending = intent?.let {
                    android.app.PendingIntent.getActivity(
                        this, id.hashCode(), it,
                        android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
                    )
                }
                val notification = androidx.core.app.NotificationCompat.Builder(this, "strider_social_v1")
                    .setSmallIcon(R.drawable.strider_emblem)
                    .setContentTitle(title)
                    .setContentText(body)
                    .setVisibility(androidx.core.app.NotificationCompat.VISIBILITY_PRIVATE)
                    .setOnlyAlertOnce(true)
                    .setAutoCancel(true)
                    .setContentIntent(pending)
                    .build()
                socialManager.notify("workout-$id", 1, notification)
                result.success(null)
                return@setMethodCallHandler
            }
            if (call.method != "show") { result.notImplemented(); return@setMethodCallHandler }
            val training = call.argument<String>("training")
            val post = call.argument<String>("post")
            val kind = when {
                training != null -> "training"
                post != null -> "post"
                else -> "duel"
            }
            val target = training ?: post ?: call.argument<String>("duel") ?: ""
            if (!target.matches(Regex("^[a-fA-F0-9-]{36}$"))) { result.error("invalid", "Invalid notification target", null); return@setMethodCallHandler }
            if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) { result.success(null); return@setMethodCallHandler }
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse("strider://$kind/$target"), this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val pending = android.app.PendingIntent.getActivity(this, target.hashCode(), intent, android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE)
            val notification = androidx.core.app.NotificationCompat.Builder(this,"strider_social_v1")
                .setSmallIcon(com.example.strider.R.drawable.strider_emblem)
                .setContentTitle(call.argument<String>("title") ?: "Novo Desafio no Strider!")
                .setContentText(call.argument<String>("body") ?: "")
                .setAutoCancel(true).setContentIntent(pending).setColor(android.graphics.Color.LTGRAY).build()
            socialManager.notify("$kind-$target", 1, notification)
            result.success(null)
        }
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strider/location_permissions")
        runChannel = channel
        channel.setMethodCallHandler { call, result ->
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
                    displayedRun = call.argument<String>("runId")
                    val seconds = (call.argument<Number>("seconds")?.toLong() ?: 0L).coerceAtLeast(0L)
                    val km = call.argument<Number>("distanceKm")?.toDouble() ?: 0.0
                    val paused = call.argument<Boolean>("paused") ?: false
                    val locale = Locale.getDefault()
                    val hours = seconds / 3600
                    val minutes = (seconds % 3600) / 60
                    val remainingSeconds = seconds % 60
                    val time = if (hours == 0L) {
                        String.format(locale, "%02d:%02d", minutes, remainingSeconds)
                    } else {
                        String.format(locale, "%d:%02d:%02d", hours, minutes, remainingSeconds)
                    }
                    val pace = call.argument<String>("pace")?.let { "$it /km" } ?: "—"
                    val distance = String.format(locale, "%.2f km", km)
                    val metrics = RemoteViews(packageName, R.layout.strider_run_notification).apply {
                        setTextViewText(R.id.strider_run_pace, pace)
                        setTextViewText(R.id.strider_run_distance, distance)
                        setTextViewText(R.id.strider_run_paused_time, time)
                        setViewVisibility(R.id.strider_run_clock, if (paused) View.GONE else View.VISIBLE)
                        setViewVisibility(R.id.strider_run_paused_time, if (paused) View.VISIBLE else View.GONE)
                        setChronometer(
                            R.id.strider_run_clock,
                            (SystemClock.elapsedRealtime() - seconds * 1000L).coerceAtLeast(0L),
                            null,
                            !paused,
                        )
                    }
                    val open = Intent(this, MainActivity::class.java).putExtra("strider_run",true).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    val pending = android.app.PendingIntent.getActivity(this, 0, open, android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE)
                    val notification = androidx.core.app.NotificationCompat.Builder(this,"strider_run_v1")
                        .setSmallIcon(R.drawable.strider_emblem)
                        .setLargeIcon(striderLogoBitmap)
                        .setColor(android.graphics.Color.LTGRAY)
                        .setContentTitle(if (paused) "Corrida pausada" else "Corrida em andamento")
                        .setSubText(if (paused) "Corrida pausada" else "Corrida")
                        .setContentText("$time · $pace · $distance")
                        .setCustomContentView(metrics)
                        .setCustomBigContentView(metrics)
                        .setStyle(androidx.core.app.NotificationCompat.DecoratedCustomViewStyle())
                        .setShowWhen(false)
                        .setVisibility(androidx.core.app.NotificationCompat.VISIBILITY_PUBLIC)
                        .setContentIntent(pending).setOngoing(true).setOnlyAlertOnce(true).setSilent(true).build()
                    // Same notification owned by Geolocator 4.6.2; no second GPS service.
                    manager.notify(75415, notification)
                    result.success(null); return@setMethodCallHandler
                }
                if (call.method == "endRun") {
                    if(displayedRun == null || displayedRun == call.argument<String>("runId")) {
                        (getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager).cancel(75415)
                        displayedRun = null
                    }
                    result.success(null); return@setMethodCallHandler
                }
                // Legacy callers cannot request an unnecessary background permission.
                result.notImplemented()
            }
    }
}
