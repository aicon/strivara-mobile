package com.aicon.strivara

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import com.aicon.strivara.auth.SessionBackupCipherChannel
import com.aicon.strivara.activity.ActivityRecorderChannel
import com.aicon.strivara.webview.WebViewDownloadChannel
import com.aicon.strivara.widget.HomeWidgetChannel
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Hosts Flutter and asks only for while-in-use location, notifications, and
 * activity recognition at startup.
 *
 * Recording keeps GPS in the background through the location foreground
 * service. ACCESS_BACKGROUND_LOCATION ("Always") is not requested.
 * Health Connect permissions stay on the Settings → Health access screen.
 */
class MainActivity : FlutterFragmentActivity() {
    private var recorderChannel: ActivityRecorderChannel? = null
    private var deviceMeasurementSystemChannel: DeviceMeasurementSystemChannel? = null
    private var webViewDownloadChannel: WebViewDownloadChannel? = null
    private var healthSettingsChannel: HealthSettingsChannel? = null
    private var healthConnectWriteChannel: HealthConnectWriteChannel? = null
    private var sessionBackupCipherChannel: SessionBackupCipherChannel? = null
    private val locationPermissionChannel = LocationPermissionChannel()

    private val basePermissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
            // While-in-use is the last location step. No "Always" prompt.
            // The map is already mounted and must hear this result.
            val granted = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
                hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
            locationPermissionChannel.notify(granted)
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        disableNavigationBarContrastScrim()
        requestStartupPermissions()
    }

    override fun onPostResume() {
        super.onPostResume()
        // Flutter may re-apply the window after onCreate. Keep the scrim off.
        disableNavigationBarContrastScrim()
    }

    private fun disableNavigationBarContrastScrim() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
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
        sessionBackupCipherChannel = SessionBackupCipherChannel().also {
            it.register(flutterEngine.dartExecutor.binaryMessenger)
        }
        locationPermissionChannel.register(flutterEngine.dartExecutor.binaryMessenger)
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
        sessionBackupCipherChannel?.unregister()
        sessionBackupCipherChannel = null
        locationPermissionChannel.unregister()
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

    private fun hasPermission(permission: String): Boolean {
        return ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED
    }
}
