package com.aicon.strivara

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import com.aicon.strivara.activity.ActivityRecorderChannel
import com.aicon.strivara.webview.WebViewDownloadChannel
import com.aicon.strivara.widget.HomeWidgetChannel
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Hosts Flutter and runs the H02-style startup permission ladder:
 * 1) fine/coarse location + notifications (+ activity recognition on Q+)
 * 2) background location so the system can offer "Always"
 *
 * Health Connect permissions stay on the Settings → Health access screen
 * (user-initiated). Recording FGS still keeps GPS alive while tracking.
 */
class MainActivity : FlutterFragmentActivity() {
    private var recorderChannel: ActivityRecorderChannel? = null
    private var deviceMeasurementSystemChannel: DeviceMeasurementSystemChannel? = null
    private var webViewDownloadChannel: WebViewDownloadChannel? = null
    private var healthSettingsChannel: HealthSettingsChannel? = null
    private var healthConnectWriteChannel: HealthConnectWriteChannel? = null

    private val backgroundLocationLauncher =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) {
            // End of startup ladder — nothing else to chain.
        }

    private val basePermissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
            requestBackgroundLocationIfNeeded()
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestStartupPermissions()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        deviceMeasurementSystemChannel = DeviceMeasurementSystemChannel().also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        recorderChannel = ActivityRecorderChannel(applicationContext).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        webViewDownloadChannel = WebViewDownloadChannel(applicationContext).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        healthSettingsChannel = HealthSettingsChannel(this).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        healthConnectWriteChannel = HealthConnectWriteChannel(applicationContext).also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        HomeWidgetChannel.register(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        deviceMeasurementSystemChannel?.unregister()
        deviceMeasurementSystemChannel = null
        recorderChannel?.unregister()
        recorderChannel = null
        webViewDownloadChannel?.unregister()
        webViewDownloadChannel = null
        healthSettingsChannel?.unregister()
        healthSettingsChannel = null
        healthConnectWriteChannel?.unregister()
        healthConnectWriteChannel = null
        HomeWidgetChannel.unregister()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun requestStartupPermissions() {
        val needsFine = !hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val needsNotifications =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                !hasPermission(Manifest.permission.POST_NOTIFICATIONS)
        val needsActivityRecognition =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                !hasPermission(Manifest.permission.ACTIVITY_RECOGNITION)

        if (!needsFine && !needsNotifications && !needsActivityRecognition) {
            requestBackgroundLocationIfNeeded()
            return
        }

        val perms = mutableListOf(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        )
        if (needsNotifications) {
            perms.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (needsActivityRecognition) {
            perms.add(Manifest.permission.ACTIVITY_RECOGNITION)
        }
        basePermissionLauncher.launch(perms.toTypedArray())
    }

    private fun requestBackgroundLocationIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return
        }
        if (!hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)) {
            // Android refuses the background prompt until while-in-use is granted.
            return
        }
        if (hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)) {
            return
        }
        backgroundLocationLauncher.launch(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
    }

    private fun hasPermission(permission: String): Boolean {
        return ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED
    }
}
