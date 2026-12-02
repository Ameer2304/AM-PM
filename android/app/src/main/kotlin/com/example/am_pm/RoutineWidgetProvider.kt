package com.example.am_pm

import android.app.ActivityOptions
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import com.example.am_pm_widget_bridge.AmPmWidgetBridgePlugin
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.FlutterCallbackInformation
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

class RoutineWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            renderWidget(context, appWidgetManager, appWidgetId)
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_SNAPSHOT, null)
        val storedDate = raw?.let { runCatching { JSONObject(it).optString("dateKey", "") }.getOrNull() }
        if (!storedDate.isNullOrEmpty() && storedDate != todayDateKey()) {
            triggerDartAction(context, method = "refreshWidget", slot = null)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        renderWidget(context, appWidgetManager, appWidgetId)
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_MARK_DONE) {
            val slot = intent.getStringExtra(EXTRA_SLOT)
            triggerDartAction(context, method = "markSlotDone", slot = slot)
            return
        }
        super.onReceive(context, intent)
    }

    private fun triggerDartAction(context: Context, method: String, slot: String?) {
        val args = if (slot != null) mapOf("slot" to slot) else null
        val liveChannel = AmPmWidgetBridgePlugin.activeChannel
        if (liveChannel != null) {
            mainHandler.post {
                AmPmWidgetBridgePlugin.activeChannel?.invokeMethod(method, args)
            }
            return
        }

        val appContext = context.applicationContext
        val handle = appContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getLong(KEY_CALLBACK_HANDLE, 0L)
        if (handle == 0L) {
            Log.w(TAG, "No background callback handle stored; opening app is required first")
            return
        }

        val pendingResult = goAsync()
        val finished = AtomicBoolean(false)

        mainHandler.post {
            var engine: FlutterEngine? = null
            lateinit var timeoutRunnable: Runnable

            fun finishOnce() {
                if (!finished.compareAndSet(false, true)) return
                mainHandler.removeCallbacks(timeoutRunnable)
                runCatching { engine?.destroy() }
                engine = null
                runCatching { pendingResult.finish() }
            }

            timeoutRunnable = Runnable {
                Log.w(TAG, "Background widget action timed out: $method")
                finishOnce()
            }
            mainHandler.postDelayed(timeoutRunnable, BACKGROUND_TIMEOUT_MS)

            try {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(appContext)
                loader.ensureInitializationComplete(appContext, null)

                val callbackInfo = FlutterCallbackInformation.lookupCallbackInformation(handle)
                if (callbackInfo == null) {
                    Log.w(TAG, "Failed to resolve Flutter callback handle $handle")
                    finishOnce()
                    return@post
                }

                val bgEngine = FlutterEngine(appContext)
                engine = bgEngine
                val bgChannel = MethodChannel(
                    bgEngine.dartExecutor.binaryMessenger,
                    BACKGROUND_CHANNEL_NAME,
                )

                bgChannel.setMethodCallHandler { call, result ->
                    if (call.method == "backgroundReady") {
                        result.success(null)
                        bgChannel.invokeMethod(
                            method,
                            args,
                            object : MethodChannel.Result {
                                override fun success(value: Any?) {
                                    if (value is String && value.isNotEmpty()) {
                                        saveSnapshot(appContext, value)
                                    }
                                    finishOnce()
                                }

                                override fun error(code: String, msg: String?, details: Any?) {
                                    Log.w(TAG, "Background widget error ($code): $msg")
                                    finishOnce()
                                }

                                override fun notImplemented() {
                                    finishOnce()
                                }
                            },
                        )
                    } else {
                        result.notImplemented()
                    }
                }

                bgEngine.dartExecutor.executeDartCallback(
                    DartExecutor.DartCallback(
                        appContext.assets,
                        loader.findAppBundlePath(),
                        callbackInfo,
                    ),
                )
            } catch (e: Exception) {
                Log.e(TAG, "Failed executing background widget action $method", e)
                finishOnce()
            }
        }
    }

    companion object {
        private const val TAG = "RoutineWidgetProvider"
        const val PREFS_NAME = AmPmWidgetBridgePlugin.PREFS_NAME
        const val KEY_SNAPSHOT = AmPmWidgetBridgePlugin.KEY_SNAPSHOT
        const val KEY_CALLBACK_HANDLE = AmPmWidgetBridgePlugin.KEY_CALLBACK_HANDLE
        const val CHANNEL_NAME = AmPmWidgetBridgePlugin.CHANNEL_NAME
        const val BACKGROUND_CHANNEL_NAME = AmPmWidgetBridgePlugin.BACKGROUND_CHANNEL_NAME
        const val ACTION_OPEN_TODAY = AmPmWidgetBridgePlugin.ACTION_OPEN_TODAY
        const val ACTION_MARK_DONE = "com.example.am_pm.WIDGET_MARK_DONE"
        const val EXTRA_SLOT = "widget_slot"
        const val EXTRA_LAUNCH_PAYLOAD = AmPmWidgetBridgePlugin.EXTRA_LAUNCH_PAYLOAD
        private const val NIGHT_CUTOFF_HOUR = 15
        private const val COMPACT_HEIGHT_DP = 80
        private const val BACKGROUND_TIMEOUT_MS = 8000L

        private val mainHandler = Handler(Looper.getMainLooper())

        fun saveSnapshot(context: Context, snapshotJson: String) {
            AmPmWidgetBridgePlugin.saveSnapshot(context, snapshotJson)
        }

        private fun todayDateKey(): String {
            val cal = Calendar.getInstance()
            return String.format(
                Locale.US,
                "%04d-%02d-%02d",
                cal.get(Calendar.YEAR),
                cal.get(Calendar.MONTH) + 1,
                cal.get(Calendar.DAY_OF_MONTH),
            )
        }

        private fun isDarkMode(context: Context, themeMode: String): Boolean {
            return when (themeMode) {
                "dark" -> true
                "light" -> false
                else -> (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                    Configuration.UI_MODE_NIGHT_YES
            }
        }

        private fun openTodayPendingIntent(context: Context, slotKey: String): PendingIntent {
            val payload = if (slotKey == "night") "routine:night" else "routine:morning"
            val intent = Intent(context, MainActivity::class.java).apply {
                action = ACTION_OPEN_TODAY
                putExtra(EXTRA_LAUNCH_PAYLOAD, payload)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            if (Build.VERSION.SDK_INT >= 34) {
                val options = ActivityOptions.makeBasic()
                if (Build.VERSION.SDK_INT >= 35) {
                    options.setPendingIntentCreatorBackgroundActivityStartMode(
                        ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
                    )
                } else {
                    @Suppress("DEPRECATION")
                    options.pendingIntentBackgroundActivityStartMode =
                        ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
                }
                return PendingIntent.getActivity(context, 1001, intent, flags, options.toBundle())
            }
            return PendingIntent.getActivity(context, 1001, intent, flags)
        }

        private fun markDonePendingIntent(context: Context, slotKey: String): PendingIntent {
            val intent = Intent(context, RoutineWidgetProvider::class.java).apply {
                action = ACTION_MARK_DONE
                putExtra(EXTRA_SLOT, slotKey)
            }
            val requestCode = if (slotKey == "night") 2002 else 2001
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }

        private fun renderWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val rawJson = prefs.getString(KEY_SNAPSHOT, null)
            val snapshot = rawJson?.let { runCatching { JSONObject(it) }.getOrNull() }

            val themeMode = snapshot?.optString("themeMode", "system") ?: "system"
            val dark = isDarkMode(context, themeMode)
            val views = RemoteViews(context.packageName, R.layout.routine_widget)

            views.setInt(
                R.id.widget_root,
                "setBackgroundResource",
                if (dark) R.drawable.widget_bg_dark else R.drawable.widget_bg_light,
            )

            val titleColor = if (dark) Color.WHITE else Color.parseColor("#1E1E1E")
            val doneAccentColor = if (dark) Color.parseColor("#EEDDE0") else Color.parseColor("#B36370")
            val subtitleColor = if (dark) Color.parseColor("#B8B8B8") else Color.parseColor("#666666")
            val stepsColor = if (dark) Color.parseColor("#E0E0E0") else Color.parseColor("#3A3A3A")

            val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
            val isMorning = hour < NIGHT_CUTOFF_HOUR
            val slotKey = if (isMorning) "morning" else "night"
            val slotObj = snapshot?.optJSONObject(if (isMorning) "am" else "pm")
            val isStaleDay = snapshot != null && snapshot.optString("dateKey", "") != todayDateKey()

            val minHeightDp = appWidgetManager.getAppWidgetOptions(appWidgetId)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110)
            val isCompact = minHeightDp < COMPACT_HEIGHT_DP

            views.setOnClickPendingIntent(
                R.id.widget_root,
                openTodayPendingIntent(context, slotKey),
            )

            val slotName = slotObj?.optString("slotName", if (isMorning) "Morning" else "Night")
                ?: if (isMorning) "Morning" else "Night"
            val isSkipped = !isStaleDay && slotObj != null && slotObj.optBoolean("isSkipped", false)
            if (isSkipped) {
                views.setTextViewText(R.id.widget_title, slotName)
                views.setTextColor(R.id.widget_title, titleColor)
                views.setTextViewText(R.id.widget_subtitle, "Skipped today")
                views.setTextColor(R.id.widget_subtitle, subtitleColor)
                views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)
                views.setViewVisibility(R.id.widget_done_button, View.GONE)
                views.setViewVisibility(R.id.widget_steps, View.GONE)
                appWidgetManager.updateAppWidget(appWidgetId, views)
                return
            }

            val isBlocked = slotObj == null || slotObj.optBoolean("isBlocked", true)
            if (isBlocked) {
                val message = slotObj?.optString("emptyMessage")
                    ?.takeIf { it.isNotEmpty() }
                    ?: "Add products in the app"
                views.setTextViewText(R.id.widget_title, "AM/PM")
                views.setTextColor(R.id.widget_title, titleColor)
                views.setViewVisibility(R.id.widget_done_button, View.GONE)
                if (isCompact) {
                    views.setTextViewText(R.id.widget_subtitle, message)
                    views.setTextColor(R.id.widget_subtitle, subtitleColor)
                    views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)
                    views.setViewVisibility(R.id.widget_steps, View.GONE)
                } else {
                    views.setViewVisibility(R.id.widget_subtitle, View.GONE)
                    views.setTextViewText(R.id.widget_steps, message)
                    views.setTextColor(R.id.widget_steps, subtitleColor)
                    views.setViewVisibility(R.id.widget_steps, View.VISIBLE)
                }
                appWidgetManager.updateAppWidget(appWidgetId, views)
                return
            }

            val isDone = !isStaleDay && slotObj.optBoolean("isDone", false)
            val streakText = slotObj.optString(
                "streakText",
                snapshot?.optString("streakText", "Streak: 0 days") ?: "Streak: 0 days",
            )

            if (isDone) {
                views.setTextViewText(R.id.widget_title, "$slotName · Done")
                views.setTextColor(R.id.widget_title, doneAccentColor)
                views.setTextViewText(R.id.widget_subtitle, streakText)
                views.setTextColor(R.id.widget_subtitle, subtitleColor)
                views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)
                views.setViewVisibility(R.id.widget_done_button, View.GONE)
                views.setViewVisibility(R.id.widget_steps, View.GONE)
            } else {
                val stepCountText = slotObj.optString("stepCountText", "")
                val nightLabel = slotObj.optString("nightLabel", "")
                val subtitleText = if (!isMorning && nightLabel.isNotEmpty()) {
                    "$nightLabel · $stepCountText"
                } else {
                    stepCountText
                }
                views.setTextViewText(R.id.widget_title, slotName)
                views.setTextColor(R.id.widget_title, titleColor)
                views.setTextViewText(R.id.widget_subtitle, subtitleText)
                views.setTextColor(R.id.widget_subtitle, subtitleColor)
                views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)

                views.setViewVisibility(R.id.widget_done_button, View.VISIBLE)
                views.setOnClickPendingIntent(
                    R.id.widget_done_button,
                    markDonePendingIntent(context, slotKey),
                )

                val stepsArray = slotObj.optJSONArray("stepNames")
                val lines = mutableListOf<String>()
                if (stepsArray != null) {
                    val count = minOf(stepsArray.length(), 3)
                    for (i in 0 until count) {
                        val name = stepsArray.optString(i, "")
                        if (name.isNotEmpty()) {
                            lines.add("${i + 1}. $name")
                        }
                    }
                }
                if (!isCompact && lines.isNotEmpty()) {
                    views.setTextViewText(R.id.widget_steps, lines.joinToString("\n"))
                    views.setTextColor(R.id.widget_steps, stepsColor)
                    views.setViewVisibility(R.id.widget_steps, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_steps, View.GONE)
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
