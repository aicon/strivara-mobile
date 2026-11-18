package com.aicon.strivara.sensors

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.aicon.strivara.MainActivity
import com.aicon.strivara.R
import java.util.concurrent.ConcurrentHashMap

/**
 * Polar Flow / Wahoo–style **presence** foreground service.
 *
 * Shows an ongoing shade notification while sensors are connected. It does
 * **not** open GATT — on Android the proven-stable owner is Dart
 * `universal_ble` (same process). Wahoo keeps live sensors in the main app
 * service without a separate GATT-stealing FGS; Polar Beat keeps one owner and
 * never handoffs mid-session. This service only provides the status-bar icon
 * and helps keep the process eligible while connected.
 */
class SensorBleService : Service() {
    private data class Presence(
        val kind: String,
        val deviceId: String,
        var label: String,
        var value: Int?,
    )

    private val byKind = ConcurrentHashMap<String, Presence>()
    private var lastNotifyElapsedMs = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_SHOW -> {
                val kind = intent.getStringExtra(EXTRA_KIND)
                val deviceId = intent.getStringExtra(EXTRA_DEVICE_ID)
                val label = intent.getStringExtra(EXTRA_LABEL) ?: kind ?: "Szenzor"
                if (!kind.isNullOrEmpty() && !deviceId.isNullOrEmpty()) {
                    show(kind, deviceId, label)
                }
            }
            ACTION_UPDATE_VALUE -> {
                val kind = intent.getStringExtra(EXTRA_KIND)
                val value = intent.getIntExtra(EXTRA_VALUE, -1)
                if (!kind.isNullOrEmpty() && value >= 0) {
                    updateValue(kind, value)
                }
            }
            ACTION_HIDE_KIND -> {
                val kind = intent.getStringExtra(EXTRA_KIND)
                if (!kind.isNullOrEmpty()) {
                    hideKind(kind)
                }
            }
            ACTION_HIDE_ALL -> hideAll()
            else -> {
                if (byKind.isEmpty()) {
                    stopSelf()
                }
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        byKind.clear()
        activeInstance = null
        super.onDestroy()
    }

    private fun show(kind: String, deviceId: String, label: String) {
        byKind[kind] = Presence(kind, deviceId, label, byKind[kind]?.value)
        if (!ensureForeground()) {
            SensorBleCoordinator.emitError(kind, deviceId, "foreground_start_failed")
            byKind.remove(kind)
            stopSelfIfIdle()
            return
        }
        SensorBleCoordinator.emitConnection(
            kind,
            deviceId,
            SensorBleCoordinator.STATUS_CONNECTED,
        )
        updateNotification()
    }

    private fun updateValue(kind: String, value: Int) {
        val presence = byKind[kind] ?: return
        presence.value = value
        val sample = SensorMeasurementStore.Sample(
            kind = kind,
            value = value,
            timestampEpochMs = System.currentTimeMillis(),
            deviceId = presence.deviceId,
        )
        SensorMeasurementStore.put(sample)
        SensorBleCoordinator.emitMeasurement(sample)
        maybeUpdateNotificationThrottled()
    }

    private fun hideKind(kind: String) {
        val removed = byKind.remove(kind) ?: return
        SensorMeasurementStore.clearKind(kind)
        SensorBleCoordinator.emitConnection(
            kind,
            removed.deviceId,
            SensorBleCoordinator.STATUS_DISCONNECTED,
        )
        updateNotification()
        stopSelfIfIdle()
    }

    private fun hideAll() {
        val kinds = byKind.keys.toList()
        for (kind in kinds) {
            hideKind(kind)
        }
    }

    private fun stopSelfIfIdle() {
        if (byKind.isEmpty()) {
            stopForegroundCompat()
            stopSelf()
        }
    }

    private fun ensureForeground(): Boolean {
        return try {
            createNotificationChannel()
            val notification = buildNotification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                if (!hasConnectedDevicePermission()) {
                    return false
                }
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE,
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            activeInstance = this
            true
        } catch (_: SecurityException) {
            false
        } catch (_: RuntimeException) {
            false
        }
    }

    private fun hasConnectedDevicePermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            return true
        }
        return ContextCompat.checkSelfPermission(
            this,
            android.Manifest.permission.BLUETOOTH_CONNECT,
        ) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(
                this,
                android.Manifest.permission.BLUETOOTH_SCAN,
            ) == PackageManager.PERMISSION_GRANTED
    }

    private fun maybeUpdateNotificationThrottled() {
        val now = SystemClock.elapsedRealtime()
        if (lastNotifyElapsedMs != 0L && now - lastNotifyElapsedMs < 1_000L) {
            return
        }
        lastNotifyElapsedMs = now
        updateNotification()
    }

    private fun updateNotification() {
        if (byKind.isEmpty()) {
            return
        }
        val manager = getSystemService(NotificationManager::class.java) ?: return
        manager.notify(NOTIFICATION_ID, buildNotification())
    }

    private fun buildNotification(): Notification {
        val launch = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val lines = byKind.values.map { presence ->
            val value = presence.value
            if (value != null) {
                "${presence.label} · $value"
            } else {
                "${presence.label} · csatlakoztatva"
            }
        }
        val text = if (lines.isEmpty()) {
            "Szenzor kapcsolat"
        } else {
            lines.joinToString(" · ")
        }
        // Use launcher mipmap so the shade icon always resolves (vector-only
        // small icons have been flaky across OEM skins).
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Strivara szenzor")
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_notification)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(launch)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Szenzor kapcsolat",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Bluetooth szenzor kapcsolat jelzése"
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    companion object {
        private const val ACTION_SHOW = "com.aicon.strivara.sensors.SHOW"
        private const val ACTION_UPDATE_VALUE = "com.aicon.strivara.sensors.UPDATE_VALUE"
        private const val ACTION_HIDE_KIND = "com.aicon.strivara.sensors.HIDE_KIND"
        private const val ACTION_HIDE_ALL = "com.aicon.strivara.sensors.HIDE_ALL"
        private const val EXTRA_DEVICE_ID = "deviceId"
        private const val EXTRA_KIND = "kind"
        private const val EXTRA_LABEL = "label"
        private const val EXTRA_VALUE = "value"
        private const val CHANNEL_ID = "sensor_connection"
        private const val NOTIFICATION_ID = 4721

        @Volatile
        private var activeInstance: SensorBleService? = null

        fun show(context: Context, deviceId: String, kind: String, label: String) {
            val intent = Intent(context, SensorBleService::class.java)
                .setAction(ACTION_SHOW)
                .putExtra(EXTRA_DEVICE_ID, deviceId)
                .putExtra(EXTRA_KIND, kind)
                .putExtra(EXTRA_LABEL, label)
            ContextCompat.startForegroundService(context, intent)
        }

        fun updateValue(context: Context, kind: String, value: Int) {
            val intent = Intent(context, SensorBleService::class.java)
                .setAction(ACTION_UPDATE_VALUE)
                .putExtra(EXTRA_KIND, kind)
                .putExtra(EXTRA_VALUE, value)
            context.startService(intent)
        }

        fun hideKind(context: Context, kind: String) {
            val intent = Intent(context, SensorBleService::class.java)
                .setAction(ACTION_HIDE_KIND)
                .putExtra(EXTRA_KIND, kind)
            context.startService(intent)
        }

        fun hideAll(context: Context) {
            val intent = Intent(context, SensorBleService::class.java)
                .setAction(ACTION_HIDE_ALL)
            context.startService(intent)
        }
    }
}
