package com.example.am_pm

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null
    private var pendingLaunchPayload: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureWidgetPayload(intent, deliverImmediately = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            RoutineWidgetProvider.CHANNEL_NAME,
        )
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "registerBackgroundCallback" -> {
                    val handle = (call.argument<Number>("handle"))?.toLong()
                    if (handle != null) {
                        RoutineWidgetProvider.saveCallbackHandle(applicationContext, handle)
                    }
                    result.success(true)
                }
                "saveSnapshot" -> {
                    val snapshotJson = call.argument<String>("snapshotJson")
                    if (snapshotJson != null) {
                        RoutineWidgetProvider.saveSnapshot(applicationContext, snapshotJson)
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
        widgetChannel = channel
        RoutineWidgetProvider.activeChannel = channel
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureWidgetPayload(intent, deliverImmediately = true)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (RoutineWidgetProvider.activeChannel === widgetChannel) {
            RoutineWidgetProvider.activeChannel = null
        }
        widgetChannel?.setMethodCallHandler(null)
        widgetChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun captureWidgetPayload(intent: Intent?, deliverImmediately: Boolean) {
        if (intent?.action != RoutineWidgetProvider.ACTION_OPEN_TODAY) return
        val payload = intent.getStringExtra(RoutineWidgetProvider.EXTRA_LAUNCH_PAYLOAD)
            ?: return
        intent.removeExtra(RoutineWidgetProvider.EXTRA_LAUNCH_PAYLOAD)
        if (deliverImmediately && widgetChannel != null) {
            widgetChannel?.invokeMethod("openPayload", payload)
        } else {
            pendingLaunchPayload = payload
        }
    }
}
