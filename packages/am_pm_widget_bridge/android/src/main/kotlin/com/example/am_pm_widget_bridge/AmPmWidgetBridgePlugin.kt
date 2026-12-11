package com.example.am_pm_widget_bridge

import android.annotation.SuppressLint
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.CalendarContract
import android.provider.Settings
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.max
import kotlin.math.roundToInt
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * Shared Android MethodChannel bridge registered via GeneratedPluginRegistrant
 * on every FlutterEngine (UI, widget headless, and notification headless).
 *
 * Headless isolates can call `saveSnapshot` directly to update the home screen
 * widget without needing MainActivity to be alive.
 */
class AmPmWidgetBridgePlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.NewIntentListener {

    private var appContext: Context? = null
    private var channel: MethodChannel? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var isUiEngine: Boolean = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        val methodChannel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        methodChannel.setMethodCallHandler(this)
        channel = methodChannel
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        if (isUiEngine && activeChannel === channel) {
            activeChannel = null
        }
        isUiEngine = false
        channel?.setMethodCallHandler(null)
        channel = null
        appContext = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        isUiEngine = true
        activityBinding = binding
        activeChannel = channel
        binding.addOnNewIntentListener(this)
        captureWidgetPayload(binding.activity.intent, deliverImmediately = false)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        // Keep activeChannel bound to the live UI engine during configuration
        // changes so widget taps never spawn a second headless Hive isolate.
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        isUiEngine = true
        activityBinding = binding
        activeChannel = channel
        binding.addOnNewIntentListener(this)
    }

    override fun onDetachedFromActivity() {
        if (activeChannel === channel) {
            activeChannel = null
        }
        isUiEngine = false
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding = null
    }

    override fun onNewIntent(intent: Intent): Boolean {
        return captureWidgetPayload(intent, deliverImmediately = true)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val context = appContext
        if (context == null) {
            result.error("NO_CONTEXT", "Plugin is not attached to a context", null)
            return
        }
        when (call.method) {
            "registerBackgroundCallback" -> {
                val handle = (call.argument<Number>("handle"))?.toLong()
                if (handle != null) {
                    saveCallbackHandle(context, handle)
                }
                result.success(true)
            }
            "saveSnapshot" -> {
                val snapshotJson = call.argument<String>("snapshotJson")
                if (snapshotJson != null) {
                    saveSnapshot(context, snapshotJson)
                }
                result.success(true)
            }
            "getInitialLaunchPayload" -> {
                val payload = pendingLaunchPayload
                pendingLaunchPayload = null
                result.success(payload)
            }
            "openNotificationChannelSettings" -> {
                val channelId = call.argument<String>("channelId")
                val channelName = call.argument<String>("channelName") ?: "Routine reminders"
                val channelDescription = call.argument<String>("channelDescription")
                    ?: "Daily morning and night routine reminders"
                if (channelId.isNullOrBlank()) {
                    result.success(false)
                    return
                }
                result.success(
                    openNotificationChannelSettings(
                        context = context,
                        activity = activityBinding?.activity,
                        channelId = channelId,
                        channelName = channelName,
                        channelDescription = channelDescription,
                    ),
                )
            }
            "vibrateOnce" -> {
                result.success(vibrateOnce(context))
            }
            "addExpiryToCalendar" -> {
                val title = call.argument<String>("title")
                val description = call.argument<String>("description") ?: ""
                val beginMillis = (call.argument<Number>("beginMillis"))?.toLong()
                val endMillis = (call.argument<Number>("endMillis"))?.toLong()
                if (title.isNullOrBlank() || beginMillis == null || endMillis == null) {
                    result.success(false)
                    return
                }
                result.success(
                    openCalendarInsertIntent(
                        context = context,
                        activity = activityBinding?.activity,
                        title = title,
                        description = description,
                        beginMillis = beginMillis,
                        endMillis = endMillis,
                    ),
                )
            }
            "getStorageDirs" -> {
                result.success(
                    mapOf(
                        "filesDir" to context.filesDir.absolutePath,
                        "cacheDir" to context.cacheDir.absolutePath,
                        "externalCacheDir" to (context.externalCacheDir?.absolutePath ?: ""),
                    ),
                )
            }
            "prepareLabelImage" -> {
                val path = call.argument<String>("path")
                val maxLongSide = (call.argument<Number>("maxLongSide"))?.toInt() ?: 1280
                val quality = (call.argument<Number>("quality"))?.toInt() ?: 85
                if (path.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "Missing image path", null)
                    return
                }
                // Decode/scale off the main thread to avoid UI jank on large camera photos.
                Thread {
                    val mainHandler = Handler(Looper.getMainLooper())
                    try {
                        val prepared = prepareLabelImage(path, maxLongSide, quality)
                        mainHandler.post {
                            if (prepared == null) {
                                result.error("DECODE_FAILED", "Could not decode image", null)
                            } else {
                                result.success(prepared)
                            }
                        }
                    } catch (e: Throwable) {
                        mainHandler.post {
                            result.error("DECODE_FAILED", e.message ?: "Image processing failed", null)
                        }
                    }
                }.start()
            }
            else -> result.notImplemented()
        }
    }

    /**
     * Downscales [path] so its longest side is <= [maxLongSide] px, applies
     * EXIF orientation, and re-encodes as a fresh JPEG (which strips all EXIF
     * metadata: GPS, camera model, timestamps, and thumbnails).
     */
    private fun prepareLabelImage(
        path: String,
        maxLongSide: Int,
        quality: Int,
    ): Map<String, Any>? {
        val file = File(path)
        if (!file.exists() || !file.isFile) return null
        val targetMax = maxLongSide.coerceIn(64, 2048)
        val clampedQuality = quality.coerceIn(50, 95)

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val rawW = bounds.outWidth
        val rawH = bounds.outHeight
        if (rawW <= 0 || rawH <= 0) return null

        var sampleSize = 1
        while (max(rawW / (sampleSize * 2), rawH / (sampleSize * 2)) >= targetMax) {
            sampleSize *= 2
        }

        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        var bitmap = BitmapFactory.decodeFile(path, decodeOpts) ?: return null

        val orientation = try {
            ExifInterface(path).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        } catch (_: Throwable) {
            ExifInterface.ORIENTATION_NORMAL
        }

        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.postScale(-1f, 1f)
            }
        }
        if (!matrix.isIdentity) {
            val rotated = Bitmap.createBitmap(
                bitmap,
                0,
                0,
                bitmap.width,
                bitmap.height,
                matrix,
                true,
            )
            if (rotated !== bitmap) {
                bitmap.recycle()
                bitmap = rotated
            }
        }

        val longSide = max(bitmap.width, bitmap.height)
        if (longSide > targetMax) {
            val scale = targetMax.toDouble() / longSide.toDouble()
            val outW = max(1, (bitmap.width * scale).roundToInt())
            val outH = max(1, (bitmap.height * scale).roundToInt())
            val scaled = Bitmap.createScaledBitmap(bitmap, outW, outH, true)
            if (scaled !== bitmap) {
                bitmap.recycle()
                bitmap = scaled
            }
        }

        val finalW = bitmap.width
        val finalH = bitmap.height
        val outStream = ByteArrayOutputStream()
        val ok = bitmap.compress(Bitmap.CompressFormat.JPEG, clampedQuality, outStream)
        bitmap.recycle()
        if (!ok) return null

        return mapOf(
            "bytes" to outStream.toByteArray(),
            "width" to finalW,
            "height" to finalH,
        )
    }

    private fun openCalendarInsertIntent(
        context: Context,
        activity: Activity?,
        title: String,
        description: String,
        beginMillis: Long,
        endMillis: Long,
    ): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_INSERT).apply {
                data = CalendarContract.Events.CONTENT_URI
                putExtra(CalendarContract.Events.TITLE, title)
                putExtra(CalendarContract.Events.DESCRIPTION, description)
                putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, true)
                putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, beginMillis)
                putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMillis)
                if (activity == null) {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            }
            val target = activity ?: context
            target.startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    private fun vibrateOnce(context: Context): Boolean {
        return try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager =
                    context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator == null || !vibrator.hasVibrator()) return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(
                    VibrationEffect.createOneShot(250L, VibrationEffect.DEFAULT_AMPLITUDE),
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(250L)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openNotificationChannelSettings(
        context: Context,
        activity: Activity?,
        channelId: String,
        channelName: String,
        channelDescription: String,
    ): Boolean {
        val launchContext = activity ?: context
        val extraFlags = if (activity == null) Intent.FLAG_ACTIVITY_NEW_TASK else 0

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Create the channel only when absent so existing user sound/vibration settings are untouched.
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            if (manager != null && manager.getNotificationChannel(channelId) == null) {
                val channel = NotificationChannel(
                    channelId,
                    channelName,
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = channelDescription
                }
                manager.createNotificationChannel(channel)
            }

            val channelIntent = Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
                addFlags(extraFlags)
            }
            if (tryStartActivity(launchContext, channelIntent)) return true

            val appNotificationIntent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                addFlags(extraFlags)
            }
            return tryStartActivity(launchContext, appNotificationIntent)
        }

        // Reachable on API 24-25 (minSdk is 24), where notification channels do not exist.
        val legacyIntent = Intent("android.settings.APP_NOTIFICATION_SETTINGS").apply {
            putExtra("app_package", context.packageName)
            putExtra("app_uid", context.applicationInfo.uid)
            addFlags(extraFlags)
        }
        return tryStartActivity(launchContext, legacyIntent)
    }

    private fun tryStartActivity(context: Context, intent: Intent): Boolean {
        return try {
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun captureWidgetPayload(intent: Intent?, deliverImmediately: Boolean): Boolean {
        val payload = intent?.getStringExtra(EXTRA_LAUNCH_PAYLOAD) ?: return false
        intent.removeExtra(EXTRA_LAUNCH_PAYLOAD)
        if (deliverImmediately && channel != null) {
            channel?.invokeMethod("openPayload", payload)
        } else {
            pendingLaunchPayload = payload
        }
        return true
    }

    companion object {
        const val PREFS_NAME = "am_pm_widget_prefs"
        const val KEY_SNAPSHOT = "widget_snapshot"
        const val KEY_CALLBACK_HANDLE = "widget_callback_handle"
        const val CHANNEL_NAME = "com.example.am_pm/widget"
        const val BACKGROUND_CHANNEL_NAME = "com.example.am_pm/widget_background"
        const val ACTION_OPEN_TODAY = "com.example.am_pm.WIDGET_OPEN_TODAY"
        const val EXTRA_LAUNCH_PAYLOAD = "widget_payload"
        private val WIDGET_PROVIDER_SUFFIXES = listOf(
            ".RoutineWidgetProvider",
            ".StreakWidgetProvider",
            ".ExpiringSoonWidgetProvider",
        )

        @Volatile
        var activeChannel: MethodChannel? = null

        @Volatile
        private var pendingLaunchPayload: String? = null

        fun saveCallbackHandle(context: Context, handle: Long) {
            context.applicationContext
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putLong(KEY_CALLBACK_HANDLE, handle)
                .apply()
        }

        fun saveSnapshot(context: Context, snapshotJson: String) {
            val appContext = context.applicationContext
            appContext
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_SNAPSHOT, snapshotJson)
                .commit()
            requestWidgetUpdate(appContext)
        }

        fun requestWidgetUpdate(context: Context) {
            val appContext = context.applicationContext
            val manager = AppWidgetManager.getInstance(appContext)
            for (suffix in WIDGET_PROVIDER_SUFFIXES) {
                val provider = ComponentName(
                    appContext.packageName,
                    "${appContext.packageName}$suffix",
                )
                val ids = manager.getAppWidgetIds(provider)
                if (ids.isEmpty()) continue
                val updateIntent = Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                    component = provider
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }
                appContext.sendBroadcast(updateIntent)
            }
        }
    }
}
