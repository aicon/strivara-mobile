package com.aicon.strivara.widget

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import com.aicon.strivara.MainActivity

/**
 * Handles home-screen widget buttons.
 *
 * Not exported. Only an explicit [android.app.PendingIntent] created by this
 * app can deliver [ACTION_WIDGET_COMMAND]. The launcher widget provider stays
 * exported for `APPWIDGET_UPDATE` and does not accept this action.
 *
 * When the process is dead, [HomeWidgetChannel.emitAction] has no listener.
 * The same explicit view intent then starts [MainActivity], which is what a
 * widget tap already did before this receiver was split out. The system
 * delivers the PendingIntent and starts the process from a stopped app.
 */
class StrivaraWidgetCommandReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_WIDGET_COMMAND) return
        val action = intent.getStringExtra(EXTRA_WIDGET_ACTION) ?: return
        if (action !in ALLOWED_ACTIONS) return

        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        val typeId = intent.getStringExtra(EXTRA_ACTIVITY_TYPE_ID)
            ?: StrivaraWidgetStore.getConfiguredType(context, appWidgetId)

        if (HomeWidgetChannel.emitAction(action, typeId, appWidgetId) && action != "open") {
            return
        }

        val uriBuilder = Uri.parse("strivara-mobile://widget").buildUpon()
            .appendQueryParameter("action", action)
        if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
            uriBuilder.appendQueryParameter("widgetId", appWidgetId.toString())
        }
        if (!typeId.isNullOrBlank()) {
            uriBuilder.appendQueryParameter("typeId", typeId)
        }

        val launch = Intent(context, MainActivity::class.java).apply {
            this.action = Intent.ACTION_VIEW
            data = uriBuilder.build()
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_WIDGET_ACTION, action)
            if (!typeId.isNullOrBlank()) {
                putExtra(EXTRA_ACTIVITY_TYPE_ID, typeId)
            }
            if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            }
        }
        context.startActivity(launch)
    }

    companion object {
        const val ACTION_WIDGET_COMMAND = "com.aicon.strivara.widget.ACTION_WIDGET_COMMAND"
        const val EXTRA_WIDGET_ACTION = "widget_action"
        const val EXTRA_ACTIVITY_TYPE_ID = "activity_type_id"
        val ALLOWED_ACTIONS = setOf("start", "pause", "resume", "finish", "open")
    }
}
