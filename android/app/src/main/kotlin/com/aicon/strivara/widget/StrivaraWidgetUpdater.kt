package com.aicon.strivara.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import com.aicon.strivara.MainActivity
import com.aicon.strivara.R
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import kotlin.math.max
import kotlin.math.roundToInt

object StrivaraWidgetUpdater {
    private val fallbackDayLabels = arrayOf("M", "T", "W", "T", "F", "S", "S")

    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(
            ComponentName(context, StrivaraRecordingWidgetProvider::class.java),
        )
        if (ids.isEmpty()) return
        update(context, manager, ids)
    }

    fun update(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        val snapshot = StrivaraWidgetStore.readSnapshot(context)
        for (appWidgetId in appWidgetIds) {
            val views = buildViews(context, appWidgetId, snapshot)
            manager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun buildViews(
        context: Context,
        appWidgetId: Int,
        snapshot: JSONObject?,
    ): RemoteViews {
        val mode = snapshot?.optString("mode").orEmpty()
        val recording = mode == "recording" || mode == "paused"
        return if (recording) {
            buildActiveViews(context, appWidgetId, snapshot!!)
        } else {
            buildIdleViews(context, appWidgetId, snapshot)
        }
    }

    private fun buildIdleViews(
        context: Context,
        appWidgetId: Int,
        snapshot: JSONObject?,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.strivara_widget_idle)
        val typeId = StrivaraWidgetStore.getConfiguredType(context, appWidgetId)
        val typeName = snapshot?.optString("activityTypeLabel")
            ?.takeIf { it.isNotBlank() }
            ?: typeId
            ?: "Activity"
        val totalLabel = snapshot?.optString("weeklyDistanceLabel")
            ?.takeIf { it.isNotBlank() }
            ?: "0.0 km"
        val weeklyLabel = snapshot?.optString("weeklyProgressLabel")
            ?.takeIf { it.isNotBlank() }
            ?: context.getString(R.string.strivara_widget_weekly_progress)
        val startLabel = snapshot?.optString("startRecordingLabel")
            ?.takeIf { it.isNotBlank() }
            ?: context.getString(R.string.strivara_widget_start_recording)
        val todayIndex = snapshot?.optInt("todayIndex", -1) ?: -1
        val (distanceValue, distanceUnit) = splitMeasure(totalLabel)

        views.setTextViewText(R.id.widget_brand, context.getString(R.string.strivara_widget_brand))
        views.setTextViewText(
            R.id.widget_activity_type,
            typeName.uppercase(Locale.getDefault()),
        )
        views.setTextViewText(R.id.widget_weekly_distance_value, distanceValue)
        views.setTextViewText(R.id.widget_weekly_distance_unit, distanceUnit)
        views.setTextViewText(
            R.id.widget_weekly_caption,
            weeklyLabel.uppercase(Locale.getDefault()),
        )
        views.setTextViewText(R.id.widget_start_label, startLabel)
        bindWeekBars(context, views, snapshot?.optJSONArray("dayHeights"))
        bindDayLabels(views, snapshot?.optJSONArray("dayLabels"), todayIndex)

        views.setOnClickPendingIntent(
            R.id.widget_root,
            openAppIntent(context, appWidgetId, "open"),
        )
        views.setOnClickPendingIntent(
            R.id.widget_start_button,
            actionIntent(context, appWidgetId, "start", typeId),
        )
        return views
    }

    private fun buildActiveViews(
        context: Context,
        appWidgetId: Int,
        snapshot: JSONObject,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.strivara_widget_active)
        val mode = snapshot.optString("mode")
        val paused = mode == "paused"
        val elapsed = snapshot.optString("elapsedLabel").ifBlank { "0:00:00" }
        val distance = snapshot.optString("distanceLabel").ifBlank { "0.0 km" }
        val speed = snapshot.optString("speedLabel").ifBlank { "0.0 km/h" }
        val bluetooth = snapshot.optBoolean("bluetoothActive", false)
        val heartRateStale = snapshot.optBoolean("heartRateStale", false)
        val heartRateLabel = snapshot.optString("heartRateLabel")
        val gps = snapshot.optBoolean("gpsActive", false)
        val stopLabel = snapshot.optString("stopLabel")
            .ifBlank { context.getString(R.string.strivara_widget_stop) }
        val resumeLabel = snapshot.optString("resumeLabel")
            .ifBlank { context.getString(R.string.strivara_widget_resume) }
        val finishLabel = snapshot.optString("finishLabel")
            .ifBlank { context.getString(R.string.strivara_widget_finish) }
        val statusLabel = snapshot.optString("elapsedStatusLabel").ifBlank {
            if (paused) {
                context.getString(R.string.strivara_widget_paused)
            } else {
                context.getString(R.string.strivara_widget_time)
            }
        }
        val (distanceValue, distanceUnit) = splitMeasure(distance)
        val (speedValue, speedUnit) = splitMeasure(speed)

        views.setTextViewText(R.id.widget_brand, context.getString(R.string.strivara_widget_brand))
        views.setTextViewText(R.id.widget_elapsed, elapsed)
        views.setTextViewText(
            R.id.widget_elapsed_status,
            statusLabel.uppercase(Locale.getDefault()),
        )
        views.setTextViewText(R.id.widget_distance_value, distanceValue)
        views.setTextViewText(R.id.widget_distance_unit, distanceUnit)
        views.setTextViewText(R.id.widget_speed_value, speedValue)
        views.setTextViewText(R.id.widget_speed_unit, speedUnit)
        views.setTextViewText(
            R.id.widget_heart_rate,
            heartRateLabel.ifBlank { "--" },
        )
        views.setTextViewText(R.id.widget_heart_rate_unit, "bpm")
        views.setViewVisibility(
            R.id.widget_bluetooth_icon,
            if (bluetooth) View.VISIBLE else View.GONE,
        )
        views.setViewVisibility(
            R.id.widget_heart_stale_icon,
            if (bluetooth && heartRateStale) View.VISIBLE else View.GONE,
        )
        views.setViewVisibility(
            R.id.widget_gps_icon,
            if (gps) View.VISIBLE else View.GONE,
        )

        if (paused) {
            views.setInt(
                R.id.widget_primary_button,
                "setBackgroundResource",
                R.drawable.strivara_widget_start_bg,
            )
            views.setImageViewResource(R.id.widget_primary_icon, R.drawable.ic_widget_record)
            views.setTextViewText(R.id.widget_primary_label, resumeLabel)
            views.setViewVisibility(R.id.widget_primary_label, View.VISIBLE)
            views.setOnClickPendingIntent(
                R.id.widget_primary_button,
                actionIntent(context, appWidgetId, "resume"),
            )
        } else {
            views.setInt(
                R.id.widget_primary_button,
                "setBackgroundResource",
                R.drawable.strivara_widget_stop_bg,
            )
            views.setImageViewResource(R.id.widget_primary_icon, R.drawable.ic_widget_stop)
            views.setTextViewText(R.id.widget_primary_label, stopLabel)
            views.setViewVisibility(R.id.widget_primary_label, View.GONE)
            views.setOnClickPendingIntent(
                R.id.widget_primary_button,
                actionIntent(context, appWidgetId, "pause"),
            )
        }

        views.setTextViewText(R.id.widget_finish_label, finishLabel)
        views.setOnClickPendingIntent(
            R.id.widget_finish_button,
            actionIntent(context, appWidgetId, "finish"),
        )
        views.setOnClickPendingIntent(
            R.id.widget_root,
            openAppIntent(context, appWidgetId, "open"),
        )
        return views
    }

    private fun bindWeekBars(
        context: Context,
        views: RemoteViews,
        dayHeights: JSONArray?,
    ) {
        val density = context.resources.displayMetrics.density
        val widthPx = max(1, (7 * density).roundToInt())
        val maxHeightPx = max(1, (22 * density).roundToInt())
        val color = ContextCompat.getColor(context, R.color.strivara_widget_day_active)

        for (i in 0 until 7) {
            val height = dayHeights?.optDouble(i, 0.0) ?: 0.0
            val barId = dayBarId(i)
            if (height <= 0.0) {
                views.setImageViewBitmap(barId, emptyBarBitmap(widthPx, maxHeightPx))
                continue
            }
            val barHeight = max(
                (4 * density).roundToInt(),
                (height.coerceIn(0.0, 1.0) * maxHeightPx).roundToInt(),
            )
            views.setImageViewBitmap(
                barId,
                barBitmap(widthPx, maxHeightPx, barHeight, color),
            )
        }
    }

    private fun bindDayLabels(
        views: RemoteViews,
        dayLabels: JSONArray?,
        todayIndex: Int,
    ) {
        for (i in 0 until 7) {
            val label = dayLabels?.optString(i)?.takeIf { it.isNotBlank() }
                ?: fallbackDayLabels[i]
            val labelId = dayLabelId(i)
            views.setTextViewText(labelId, label.take(1).uppercase(Locale.getDefault()))
            val color = if (i == todayIndex) {
                0xFF1A1A1A.toInt()
            } else {
                0xFF9AA0A6.toInt()
            }
            views.setTextColor(labelId, color)
        }
    }

    /** Splits `"12.3 km"` / `"2.8 km/h"` into value + unit for Strava-style typography. */
    private fun splitMeasure(label: String): Pair<String, String> {
        val trimmed = label.trim()
        if (trimmed.isEmpty()) return "0" to ""
        val parts = trimmed.split(Regex("\\s+"), limit = 2)
        return if (parts.size == 2) {
            parts[0] to parts[1]
        } else {
            trimmed to ""
        }
    }

    private fun emptyBarBitmap(width: Int, height: Int): Bitmap {
        return Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    }

    private fun barBitmap(
        width: Int,
        canvasHeight: Int,
        barHeight: Int,
        color: Int,
    ): Bitmap {
        val bitmap = Bitmap.createBitmap(width, canvasHeight, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
        val top = (canvasHeight - barHeight).toFloat()
        val radius = width / 2f
        canvas.drawRoundRect(
            RectF(0f, top, width.toFloat(), canvasHeight.toFloat()),
            radius,
            radius,
            paint,
        )
        return bitmap
    }

    private fun actionIntent(
        context: Context,
        appWidgetId: Int,
        action: String,
        typeId: String? = null,
    ): PendingIntent {
        val intent = Intent(context, StrivaraRecordingWidgetProvider::class.java).apply {
            this.action = StrivaraRecordingWidgetProvider.ACTION_WIDGET_COMMAND
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            putExtra(StrivaraRecordingWidgetProvider.EXTRA_WIDGET_ACTION, action)
            if (!typeId.isNullOrBlank()) {
                putExtra(StrivaraRecordingWidgetProvider.EXTRA_ACTIVITY_TYPE_ID, typeId)
            }
        }
        val requestCode = (appWidgetId * 31) + action.hashCode()
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun openAppIntent(
        context: Context,
        appWidgetId: Int,
        action: String,
    ): PendingIntent {
        val uri = Uri.parse("strivara-mobile://widget?action=$action&widgetId=$appWidgetId")
        val intent = Intent(context, MainActivity::class.java).apply {
            this.action = Intent.ACTION_VIEW
            data = uri
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            appWidgetId + 1000,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun dayBarId(index: Int): Int = when (index) {
        0 -> R.id.widget_day_bar_0
        1 -> R.id.widget_day_bar_1
        2 -> R.id.widget_day_bar_2
        3 -> R.id.widget_day_bar_3
        4 -> R.id.widget_day_bar_4
        5 -> R.id.widget_day_bar_5
        else -> R.id.widget_day_bar_6
    }

    private fun dayLabelId(index: Int): Int = when (index) {
        0 -> R.id.widget_day_label_0
        1 -> R.id.widget_day_label_1
        2 -> R.id.widget_day_label_2
        3 -> R.id.widget_day_label_3
        4 -> R.id.widget_day_label_4
        5 -> R.id.widget_day_label_5
        else -> R.id.widget_day_label_6
    }
}
