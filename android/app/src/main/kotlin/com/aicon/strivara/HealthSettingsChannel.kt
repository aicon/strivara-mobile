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
 * Opens Health Connect focused on **this app's** permissions.
 *
 * Prefer [ACTION_MANAGE_HEALTH_PERMISSIONS] with [Intent.EXTRA_PACKAGE_NAME] so
 * the user lands on Strivara's grant screen instead of hunting the app list.
 * Never let a failed intent crash the process — some OEMs throw
 * SecurityException even when resolveActivity succeeds.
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
        val pkg = activity.packageName
        val candidates = buildList {
            // Per-app permission manager — keep Strivara in focus.
            add(
                Intent(ACTION_MANAGE_HEALTH_PERMISSIONS).apply {
                    putExtra(Intent.EXTRA_PACKAGE_NAME, pkg)
                    putExtra(EXTRA_PACKAGE_NAME_ALT, pkg)
                },
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                add(
                    Intent(ACTION_MANAGE_HEALTH_PERMISSIONS).apply {
                        data = Uri.parse("package:$pkg")
                        putExtra(Intent.EXTRA_PACKAGE_NAME, pkg)
                    },
                )
            }
            // Jetpack / pre-14 settings entry.
            add(Intent(ACTION_HEALTH_CONNECT_SETTINGS))
            add(Intent(ACTION_HEALTH_CONNECT_SETTINGS_LEGACY))
            add(Intent(ACTION_HEALTH_HOME_SETTINGS))
            activity.packageManager
                .getLaunchIntentForPackage(HEALTH_CONNECT_PACKAGE)
                ?.let { add(it) }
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
        private const val EXTRA_PACKAGE_NAME_ALT =
            "androidx.health.connect.client.extra.PACKAGE_NAME"
        private const val ACTION_HEALTH_CONNECT_SETTINGS =
            "androidx.health.connect.client.action.HEALTH_CONNECT_SETTINGS"
        private const val ACTION_HEALTH_CONNECT_SETTINGS_LEGACY =
            "androidx.health.ACTION_HEALTH_CONNECT_SETTINGS"
        private const val ACTION_HEALTH_HOME_SETTINGS =
            "android.health.connect.action.HEALTH_HOME_SETTINGS"
        private const val HEALTH_CONNECT_PACKAGE = "com.google.android.apps.healthdata"
    }
}
