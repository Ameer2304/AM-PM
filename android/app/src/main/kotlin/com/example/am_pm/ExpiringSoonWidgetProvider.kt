package com.example.am_pm

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.widget.RemoteViews
import com.example.am_pm_widget_bridge.AmPmWidgetBridgePlugin
import org.json.JSONObject

/**
 * Compact home screen widget showing products expiring in the next 30 days
 * (`AMPM-066`). Reads from `am_pm_widget_prefs` and opens Shelf on tap.
 */
class ExpiringSoonWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            render(context, appWidgetManager, appWidgetId)
        }
    }

    private fun render(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val prefs = context.getSharedPreferences(
            AmPmWidgetBridgePlugin.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val raw = prefs.getString(AmPmWidgetBridgePlugin.KEY_SNAPSHOT, null)
        val json = raw?.let { runCatching { JSONObject(it) }.getOrNull() }
        val themeMode = json?.optString("themeMode", "system") ?: "system"
        val isDark = when (themeMode) {
            "dark" -> true
            "light" -> false
            else -> (context.resources.configuration.uiMode and
                Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        }

        val summary = json?.optString("expiringSoonText", "No products expiring soon")
            ?.takeIf { it.isNotBlank() }
            ?: "No products expiring soon"

        val views = RemoteViews(context.packageName, R.layout.expiring_widget)
        views.setInt(
            R.id.expiring_widget_root,
            "setBackgroundResource",
            if (isDark) R.drawable.widget_bg_dark else R.drawable.widget_bg_light,
        )
        val titleColor = if (isDark) Color.WHITE else Color.parseColor("#1D1D1D")
        val subColor = if (isDark) Color.parseColor("#B3FFFFFF") else Color.parseColor("#666666")
        views.setTextColor(R.id.expiring_widget_title, titleColor)
        views.setTextColor(R.id.expiring_widget_body, subColor)
        views.setTextViewText(R.id.expiring_widget_body, summary)

        val openIntent = Intent(context, MainActivity::class.java).apply {
            action = AmPmWidgetBridgePlugin.ACTION_OPEN_TODAY
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra(AmPmWidgetBridgePlugin.EXTRA_LAUNCH_PAYLOAD, "product:expiry")
        }
        val pi = PendingIntent.getActivity(
            context,
            appWidgetId + 20000,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.expiring_widget_root, pi)
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
