package com.aicon.strivara.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

object HomeWidgetChannel : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private const val METHOD_CHANNEL = "com.aicon.strivara/home_widget"
    private const val EVENT_CHANNEL = "com.aicon.strivara/home_widget_actions"

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var appContext: Context? = null

    fun register(context: Context, messenger: BinaryMessenger) {
        appContext = context.applicationContext
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL).also {
            it.setMethodCallHandler(this)
        }
        eventChannel = EventChannel(messenger, EVENT_CHANNEL).also {
            it.setStreamHandler(this)
        }
    }

    fun unregister() {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        eventSink = null
        appContext = null
    }

    fun emitAction(action: String, typeId: String?, widgetId: Int): Boolean {
        val sink = eventSink ?: return false
        val builder = Uri.parse("strivara-mobile://widget").buildUpon()
            .appendQueryParameter("action", action)
        if (widgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
            builder.appendQueryParameter("widgetId", widgetId.toString())
        }
        if (!typeId.isNullOrBlank()) {
            builder.appendQueryParameter("typeId", typeId)
        }
        sink.success(builder.build().toString())
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val context = appContext
        if (context == null) {
            result.error("unavailable", "Widget channel is not ready", null)
            return
        }

        when (call.method) {
            "updateSnapshot" -> {
                val json = extractJsonPayload(call)
                if (json.isNullOrBlank()) {
                    result.error("bad_args", "Missing snapshot json", null)
                    return
                }
                StrivaraWidgetStore.saveSnapshot(context, json)
                StrivaraWidgetUpdater.updateAll(context)
                result.success(null)
            }

            "syncEnabledTypesCatalog" -> {
                val json = extractCatalogJson(call)
                if (json.isNullOrBlank()) {
                    result.error("bad_args", "Missing catalog json", null)
                    return
                }
                StrivaraWidgetStore.saveEnabledTypesCatalog(context, json)
                result.success(null)
            }

            "readConfiguredTypes" -> {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, StrivaraRecordingWidgetProvider::class.java),
                )
                result.success(StrivaraWidgetStore.readConfiguredTypes(context, ids))
            }

            "writeConfiguredType" -> {
                val widgetId = call.argument<Int>("widgetId")
                val activityTypeId = call.argument<Any>("activityTypeId")?.toString()
                if (widgetId == null || activityTypeId.isNullOrBlank()) {
                    result.error("bad_args", "Missing widgetId/activityTypeId", null)
                    return
                }
                StrivaraWidgetStore.setConfiguredType(context, widgetId, activityTypeId)
                StrivaraWidgetUpdater.update(context, AppWidgetManager.getInstance(context), intArrayOf(widgetId))
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun extractJsonPayload(call: MethodCall): String? {
        call.argument<String>("json")?.takeIf { it.isNotBlank() }?.let { return it }
        val args = call.arguments
        return when (args) {
            is String -> args.takeIf { it.isNotBlank() }
            is Map<*, *> -> jsonObjectFromMap(args).toString()
            else -> null
        }
    }

    private fun extractCatalogJson(call: MethodCall): String? {
        call.argument<String>("json")?.takeIf { it.isNotBlank() }?.let { return it }
        val types = call.argument<List<Map<String, Any?>>>("types")
        if (types != null) {
            val array = JSONArray()
            for (item in types) {
                val id = item["id"]?.toString()?.trim().orEmpty()
                if (id.isEmpty()) continue
                val name = item["name"]?.toString()?.ifBlank { null }
                    ?: item["label"]?.toString()?.ifBlank { null }
                    ?: id
                array.put(
                    JSONObject()
                        .put("id", id)
                        .put("name", name),
                )
            }
            return array.toString()
        }
        return extractJsonPayload(call)
    }

    private fun jsonObjectFromMap(map: Map<*, *>): JSONObject {
        val obj = JSONObject()
        for ((rawKey, rawValue) in map) {
            val key = rawKey?.toString() ?: continue
            obj.put(key, toJsonValue(rawValue))
        }
        return obj
    }

    private fun toJsonValue(value: Any?): Any? {
        return when (value) {
            null -> JSONObject.NULL
            is Number, is Boolean, is String -> value
            is Map<*, *> -> jsonObjectFromMap(value)
            is List<*> -> {
                val array = JSONArray()
                for (item in value) {
                    array.put(toJsonValue(item))
                }
                array
            }
            else -> value.toString()
        }
    }
}
