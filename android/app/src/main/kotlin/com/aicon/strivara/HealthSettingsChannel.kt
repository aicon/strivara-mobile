package com.aicon.strivara

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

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
    private val sdkIntProvider: () -> Int = { Build.VERSION.SDK_INT },
    private val sdkStatusProvider: (Context) -> Int = { HealthConnectClient.getSdkStatus(it) },
    private val grantedPermissionsProvider: suspend (Context) -> Set<String> = { appContext ->
        HealthConnectClient.getOrCreate(appContext)
            .permissionController
            .getGrantedPermissions()
    },
    private val mainDispatcher: CoroutineDispatcher = Dispatchers.Main.immediate,
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
) : MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var scope: CoroutineScope? = null

    fun register(messenger: BinaryMessenger) {
        scope?.cancel()
        scope = CoroutineScope(SupervisorJob() + mainDispatcher)
        channel?.setMethodCallHandler(null)
        channel = MethodChannel(messenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    fun unregister() {
        scope?.cancel()
        scope = null
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_OPEN -> result.success(openHealthConnectSettings())
            METHOD_GET_GRANTED_PERMISSIONS -> handleGetGrantedPermissions(result)
            else -> result.notImplemented()
        }
    }

    private fun handleGetGrantedPermissions(result: MethodChannel.Result) {
        if (sdkIntProvider() < Build.VERSION_CODES.O) {
            result.success(null)
            return
        }
        val appContext = activity.applicationContext
        val sdkStatus = try {
            sdkStatusProvider(appContext)
        } catch (error: Exception) {
            Log.w(TAG, "Failed to check Health Connect SDK status", error)
            result.success(null)
            return
        }
        if (sdkStatus != HealthConnectClient.SDK_AVAILABLE) {
            result.success(null)
            return
        }
        val activeScope = scope?.takeIf { it.isActive }
        if (activeScope == null) {
            result.success(null)
            return
        }
        activeScope.launch {
            try {
                val granted = withContext(ioDispatcher) {
                    grantedPermissionsProvider(appContext).toList()
                }
                result.success(granted)
            } catch (error: CancellationException) {
                result.success(null)
                throw error
            } catch (error: Exception) {
                Log.w(TAG, "Failed to read Health Connect granted permissions", error)
                result.success(null)
            }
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
        const val METHOD_GET_GRANTED_PERMISSIONS = "getGrantedPermissions"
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
