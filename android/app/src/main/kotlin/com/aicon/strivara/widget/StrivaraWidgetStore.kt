package com.aicon.strivara.widget

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

data class WidgetActivityOption(
    val id: String,
    val name: String,
)

object StrivaraWidgetStore {
    private const val PREFS = "strivara_home_widget"
    private const val KEY_SNAPSHOT = "snapshot_json"
    private const val KEY_CATALOG = "enabled_types_catalog_json"
    private const val KEY_TYPE_PREFIX = "configured_type_"

    fun saveSnapshot(context: Context, json: String) {
        prefs(context).edit().putString(KEY_SNAPSHOT, json).apply()
    }

    fun readSnapshot(context: Context): JSONObject? {
        val raw = prefs(context).getString(KEY_SNAPSHOT, null) ?: return null
        return runCatching { JSONObject(raw) }.getOrNull()
    }

    fun saveEnabledTypesCatalog(context: Context, json: String) {
        prefs(context).edit().putString(KEY_CATALOG, json).apply()
    }

    fun readEnabledTypesCatalog(context: Context): List<WidgetActivityOption> {
        val raw = prefs(context).getString(KEY_CATALOG, null) ?: return emptyList()
        val array = runCatching { JSONArray(raw) }.getOrNull() ?: return emptyList()
        val out = mutableListOf<WidgetActivityOption>()
        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            val id = obj.optString("id").trim()
            val name = obj.optString("name").ifBlank { id }
            if (id.isNotEmpty()) {
                out += WidgetActivityOption(id = id, name = name)
            }
        }
        return out
    }

    fun setConfiguredType(context: Context, appWidgetId: Int, typeId: String) {
        prefs(context).edit().putString(KEY_TYPE_PREFIX + appWidgetId, typeId).apply()
    }

    fun getConfiguredType(context: Context, appWidgetId: Int): String? {
        return prefs(context).getString(KEY_TYPE_PREFIX + appWidgetId, null)
    }

    fun removeConfiguredType(context: Context, appWidgetId: Int) {
        prefs(context).edit().remove(KEY_TYPE_PREFIX + appWidgetId).apply()
    }

    fun readConfiguredTypes(context: Context, appWidgetIds: IntArray): Map<String, String> {
        val out = linkedMapOf<String, String>()
        for (id in appWidgetIds) {
            val typeId = getConfiguredType(context, id) ?: continue
            out[id.toString()] = typeId
        }
        return out
    }

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
