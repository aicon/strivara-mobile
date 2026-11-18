package com.aicon.strivara

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Opens the system Health Connect UI so the user can review app permissions.
 *
 * Prefer the Health Connect settings / manage-permissions screens. Never let a
 * failed intent crash the process — some OEMs throw SecurityException on
 * MANAGE_HEALTH_PERMISSIONS even when resolveActivity succeeds.
 */
class HealthSettingsChannel(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null

    fun register(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    fun unregister() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_OPEN -> result.success(openHealthConnectSettings())
            else -> result.notImplemented()
        }
    }

    private fun openHealthConnectSettings(): Boolean {
        val candidates = buildList {
            // Android 14+ per-app permission manager (best when it works).
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                add(
                    Intent(ACTION_MANAGE_HEALTH_PERMISSIONS).apply {
                        putExtra(Intent.EXTRA_PACKAGE_NAME, activity.packageName)
                    },
                )
            }
            // Jetpack / pre-14 settings entry (also resolves on many API 34 builds).
            add(Intent(ACTION_HEALTH_CONNECT_SETTINGS))
            add(Intent(ACTION_HEALTH_CONNECT_SETTINGS_LEGACY))
            add(Intent(ACTION_HEALTH_HOME_SETTINGS))
            // Launch the Health Connect app itself.
            activity.packageManager
                .getLaunchIntentForPackage(HEALTH_CONNECT_PACKAGE)
                ?.let { add(it) }
            // Play Store Health Connect listing as last resort.
            add(
                Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse(
                        "market://details?id=$HEALTH_CONNECT_PACKAGE" +
                            "&url=healthconnect%3A%2F%2Fonboarding",
                    ),
                ).apply { setPackage("com.android.vending") },
            )
        }

        for (intent in candidates) {
            if (tryStart(intent)) {
                return true
            }
        }
        return false
    }

    private fun tryStart(intent: Intent): Boolean {
        return try {
            if (intent.resolveActivity(activity.packageManager) == null) {
                return false
            }
            activity.startActivity(intent)
            true
        } catch (error: Exception) {
            Log.w(TAG, "Health Connect settings intent failed: ${intent.action}", error)
            false
        }
    }

    companion object {
        private const val TAG = "HealthSettingsChannel"
        const val CHANNEL_NAME = "strivara/health_settings"
        const val METHOD_OPEN = "openHealthConnectSettings"
        private const val ACTION_MANAGE_HEALTH_PERMISSIONS =
            "android.health.connect.action.MANAGE_HEALTH_PERMISSIONS"
        private const val ACTION_HEALTH_CONNECT_SETTINGS =
            "androidx.health.connect.client.action.HEALTH_CONNECT_SETTINGS"
        private const val ACTION_HEALTH_CONNECT_SETTINGS_LEGACY =
            "androidx.health.ACTION_HEALTH_CONNECT_SETTINGS"
        private const val ACTION_HEALTH_HOME_SETTINGS =
            "android.health.connect.action.HEALTH_HOME_SETTINGS"
        private const val HEALTH_CONNECT_PACKAGE = "com.google.android.apps.healthdata"
    }
}
