package com.aicon.strivara.activity

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.VisibleForTesting
import java.util.UUID

/**
 * Minimal BLE client that connects to a heart-rate strap and exposes the most
 * recent BPM.
 *
 * Owned by [ActivityRecorderService] so the heart-rate connection has the same
 * lifetime as GPS collection. Uses an explicit `autoConnect = false` first
 * attempt (with bounded retries) because Polar-class peripherals often fail
 * silently after a Dart→native handoff when only `autoConnect = true` is used.
 * Falls back to `autoConnect = true` on the last attempt and schedules reconnect
 * while [start] remains active.
 */
class HeartRateGattClient(
    private val context: Context,
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
) {
    /** The latest decoded heart rate in BPM, or `null` when not connected. */
    @Volatile
    var latestBpm: Int? = null
        private set

    /** Optional listener invoked on the main thread when [latestBpm] changes. */
    @Volatile
    var onBpmChanged: ((Int?) -> Unit)? = null

    private var gatt: BluetoothGatt? = null
    private var deviceId: String? = null
    private var running = false
    private var attemptIndex = 0
    private var connectTimeoutToken: Runnable? = null
    private var reconnectToken: Runnable? = null
    private var notificationsEnabled = false

    private val callback = object : BluetoothGattCallback() {
        @SuppressLint("MissingPermission")
        override fun onConnectionStateChange(
            connectedGatt: BluetoothGatt,
            status: Int,
            newState: Int,
        ) {
            when (newState) {
                BluetoothProfile.STATE_CONNECTED -> {
                    cancelConnectTimeout()
                    notificationsEnabled = false
                    try {
                        connectedGatt.discoverServices()
                    } catch (_: Exception) {
                        scheduleRetryOrReconnect(immediate = true)
                    }
                }
                BluetoothProfile.STATE_DISCONNECTED -> {
                    cancelConnectTimeout()
                    notificationsEnabled = false
                    setBpm(null)
                    if (!running) {
                        return
                    }
                    // Explicit attempts: close and retry. autoConnect fallback:
                    // leave the GATT open so the stack can restore, but still
                    // schedule a bounded explicit reconnect if nothing arrives.
                    val wasAutoConnect = ConnectPolicy.usesAutoConnect(attemptIndex)
                    if (!wasAutoConnect) {
                        closeGattQuietly(connectedGatt)
                        if (gatt === connectedGatt) {
                            gatt = null
                        }
                        scheduleRetryOrReconnect(immediate = false)
                    } else {
                        scheduleReconnectWhileRunning()
                    }
                }
            }
        }

        @SuppressLint("MissingPermission")
        override fun onServicesDiscovered(discoveredGatt: BluetoothGatt, status: Int) {
            if (status != BluetoothGatt.GATT_SUCCESS) {
                scheduleRetryOrReconnect(immediate = true)
                return
            }
            val service = discoveredGatt.getService(HEART_RATE_SERVICE) ?: run {
                scheduleRetryOrReconnect(immediate = true)
                return
            }
            val characteristic =
                service.getCharacteristic(HEART_RATE_MEASUREMENT) ?: run {
                    scheduleRetryOrReconnect(immediate = true)
                    return
                }
            try {
                discoveredGatt.setCharacteristicNotification(characteristic, true)
                val cccd = characteristic.getDescriptor(CLIENT_CHARACTERISTIC_CONFIG)
                    ?: run {
                        scheduleRetryOrReconnect(immediate = true)
                        return
                    }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    discoveredGatt.writeDescriptor(
                        cccd,
                        BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE,
                    )
                } else {
                    @Suppress("DEPRECATION")
                    cccd.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                    @Suppress("DEPRECATION")
                    discoveredGatt.writeDescriptor(cccd)
                }
            } catch (_: Exception) {
                scheduleRetryOrReconnect(immediate = true)
            }
        }

        override fun onDescriptorWrite(
            gatt: BluetoothGatt,
            descriptor: BluetoothGattDescriptor,
            status: Int,
        ) {
            if (descriptor.uuid != CLIENT_CHARACTERISTIC_CONFIG) {
                return
            }
            if (status == BluetoothGatt.GATT_SUCCESS) {
                notificationsEnabled = true
                cancelConnectTimeout()
            } else {
                notificationsEnabled = false
                scheduleRetryOrReconnect(immediate = true)
            }
        }

        // Android 13+ delivers the value directly.
        override fun onCharacteristicChanged(
            changedGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            if (characteristic.uuid == HEART_RATE_MEASUREMENT) {
                parseHeartRate(value)?.let { setBpm(it) }
            }
        }

        // Pre-Android 13 reads the value off the characteristic.
        @Deprecated("Deprecated in API 33")
        override fun onCharacteristicChanged(
            changedGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            if (characteristic.uuid == HEART_RATE_MEASUREMENT) {
                @Suppress("DEPRECATION")
                val value = characteristic.value ?: return
                parseHeartRate(value)?.let { setBpm(it) }
            }
        }
    }

    /** Connects to [deviceId] (a BLE MAC address) and begins streaming HR. */
    @SuppressLint("MissingPermission")
    fun start(deviceId: String) {
        stop()
        this.deviceId = deviceId
        running = true
        attemptIndex = 0
        openGatt(autoConnect = ConnectPolicy.usesAutoConnect(attemptIndex))
    }

    /** Disconnects and releases the GATT connection. */
    @SuppressLint("MissingPermission")
    fun stop() {
        running = false
        deviceId = null
        attemptIndex = 0
        notificationsEnabled = false
        cancelConnectTimeout()
        cancelReconnect()
        setBpm(null)
        gatt?.let { active ->
            closeGattQuietly(active)
        }
        gatt = null
    }

    private fun setBpm(value: Int?) {
        latestBpm = value
        val listener = onBpmChanged ?: return
        mainHandler.post { listener(value) }
    }

    @SuppressLint("MissingPermission")
    private fun openGatt(autoConnect: Boolean) {
        val id = deviceId ?: return
        if (!running) {
            return
        }
        try {
            val manager =
                context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                    ?: return
            val adapter: BluetoothAdapter = manager.adapter ?: return
            if (!adapter.isEnabled) {
                scheduleReconnectWhileRunning()
                return
            }
            gatt?.let { closeGattQuietly(it) }
            gatt = null
            notificationsEnabled = false
            val device = adapter.getRemoteDevice(id)
            gatt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                device.connectGatt(context, autoConnect, callback, BluetoothDevice.TRANSPORT_LE)
            } else {
                device.connectGatt(context, autoConnect, callback)
            }
            if (!autoConnect) {
                scheduleConnectTimeout()
            }
        } catch (_: Exception) {
            // Bluetooth unavailable, permission missing, or malformed address:
            // degrade gracefully; keep trying while the service is alive.
            gatt = null
            scheduleReconnectWhileRunning()
        }
    }

    private fun scheduleConnectTimeout() {
        cancelConnectTimeout()
        val token = Runnable {
            if (!running || notificationsEnabled || latestBpm != null) {
                return@Runnable
            }
            scheduleRetryOrReconnect(immediate = true)
        }
        connectTimeoutToken = token
        mainHandler.postDelayed(token, ConnectPolicy.CONNECT_TIMEOUT_MS)
    }

    private fun cancelConnectTimeout() {
        connectTimeoutToken?.let(mainHandler::removeCallbacks)
        connectTimeoutToken = null
    }

    private fun scheduleRetryOrReconnect(immediate: Boolean) {
        if (!running) {
            return
        }
        val next = attemptIndex + 1
        if (next < ConnectPolicy.MAX_ATTEMPTS) {
            attemptIndex = next
            val delay = if (immediate) 0L else ConnectPolicy.retryDelayMs(attemptIndex)
            cancelReconnect()
            val token = Runnable {
                if (!running) {
                    return@Runnable
                }
                openGatt(autoConnect = ConnectPolicy.usesAutoConnect(attemptIndex))
            }
            reconnectToken = token
            mainHandler.postDelayed(token, delay)
        } else {
            // Stay on the last attempt mode (autoConnect) and keep reconnecting.
            attemptIndex = ConnectPolicy.MAX_ATTEMPTS - 1
            scheduleReconnectWhileRunning()
        }
    }

    private fun scheduleReconnectWhileRunning() {
        if (!running) {
            return
        }
        cancelReconnect()
        val token = Runnable {
            if (!running) {
                return@Runnable
            }
            // Prefer explicit reconnect after a drop; fall back to autoConnect
            // on the final slot of the policy window.
            if (!ConnectPolicy.usesAutoConnect(attemptIndex)) {
                attemptIndex = 0
            }
            openGatt(autoConnect = ConnectPolicy.usesAutoConnect(attemptIndex))
        }
        reconnectToken = token
        mainHandler.postDelayed(token, ConnectPolicy.RECONNECT_DELAY_MS)
    }

    private fun cancelReconnect() {
        reconnectToken?.let(mainHandler::removeCallbacks)
        reconnectToken = null
    }

    @SuppressLint("MissingPermission")
    private fun closeGattQuietly(active: BluetoothGatt) {
        try {
            active.disconnect()
        } catch (_: Exception) {
            // Best effort.
        }
        try {
            active.close()
        } catch (_: Exception) {
            // Best effort.
        }
    }

    /**
     * Pure connect/retry policy shared with unit tests. Attempt indices are
     * zero-based: 0..MAX_ATTEMPTS-2 are explicit, last is autoConnect.
     */
    object ConnectPolicy {
        const val MAX_ATTEMPTS = 3
        const val CONNECT_TIMEOUT_MS = 12_000L
        const val RECONNECT_DELAY_MS = 2_500L

        fun usesAutoConnect(attemptIndex: Int): Boolean =
            attemptIndex >= MAX_ATTEMPTS - 1

        fun retryDelayMs(attemptIndex: Int): Long = when (attemptIndex) {
            0 -> 0L
            1 -> 800L
            2 -> 1_600L
            else -> 2_500L
        }

        @VisibleForTesting
        fun nextAttemptIndex(current: Int): Int =
            (current + 1).coerceAtMost(MAX_ATTEMPTS - 1)
    }

    companion object {
        private val HEART_RATE_SERVICE =
            UUID.fromString("0000180d-0000-1000-8000-00805f9b34fb")
        private val HEART_RATE_MEASUREMENT =
            UUID.fromString("00002a37-0000-1000-8000-00805f9b34fb")
        private val CLIENT_CHARACTERISTIC_CONFIG =
            UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

        /**
         * Decodes the GATT Heart Rate Measurement value: flags byte then an
         * 8- or 16-bit little-endian BPM. Returns `null` for malformed data.
         */
        fun parseHeartRate(data: ByteArray): Int? {
            if (data.isEmpty()) {
                return null
            }
            val flags = data[0].toInt() and 0xFF
            val is16Bit = (flags and 0x01) != 0
            return if (is16Bit) {
                if (data.size < 3) {
                    return null
                }
                (data[1].toInt() and 0xFF) or ((data[2].toInt() and 0xFF) shl 8)
            } else {
                if (data.size < 2) {
                    return null
                }
                data[1].toInt() and 0xFF
            }
        }
    }
}
