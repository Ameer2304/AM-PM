package com.example.am_pm_widget_bridge

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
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
            else -> result.notImplemented()
        }
    }

    private fun captureWidgetPayload(intent: Intent?, deliverImmediately: Boolean): Boolean {
        if (intent?.action != ACTION_OPEN_TODAY) return false
        val payload = intent.getStringExtra(EXTRA_LAUNCH_PAYLOAD) ?: return false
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
        private const val WIDGET_PROVIDER_CLASS_SUFFIX = ".RoutineWidgetProvider"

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
            val provider = ComponentName(
                appContext.packageName,
                "${appContext.packageName}$WIDGET_PROVIDER_CLASS_SUFFIX",
            )
            val ids = manager.getAppWidgetIds(provider)
            if (ids.isEmpty()) return
            val updateIntent = Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                component = provider
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            appContext.sendBroadcast(updateIntent)
        }
    }
}
