package com.aicon.strivara.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import com.aicon.strivara.MainActivity

class StrivaraRecordingWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        StrivaraWidgetUpdater.update(context, appWidgetManager, appWidgetIds)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            StrivaraWidgetStore.removeConfiguredType(context, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action != ACTION_WIDGET_COMMAND) return

        val action = intent.getStringExtra(EXTRA_WIDGET_ACTION) ?: return
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        val typeId = intent.getStringExtra(EXTRA_ACTIVITY_TYPE_ID)
            ?: StrivaraWidgetStore.getConfiguredType(context, appWidgetId)

        if (HomeWidgetChannel.emitAction(action, typeId, appWidgetId)) {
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
    }
}
