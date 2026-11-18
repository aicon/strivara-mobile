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
import java.util.UUID

/**
 * Minimal BLE client that connects to a cycling power meter and exposes the most
 * recent power in watts.
 *
 * Owned by [ActivityRecorderService]. Uses the same explicit-connect → retry →
 * autoConnect fallback policy as [HeartRateGattClient] so handoff after Dart
 * disconnect is reliable.
 */
class CyclingPowerGattClient(
    private val context: Context,
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
) {
    /** The latest decoded instantaneous power in watts, or `null` when not connected. */
    @Volatile
    var latestWatts: Int? = null
        private set

    @Volatile
    var onWattsChanged: ((Int?) -> Unit)? = null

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
                    setWatts(null)
                    if (!running) {
                        return
                    }
                    val wasAutoConnect = HeartRateGattClient.ConnectPolicy.usesAutoConnect(attemptIndex)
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
            val service = discoveredGatt.getService(CYCLING_POWER_SERVICE) ?: run {
                scheduleRetryOrReconnect(immediate = true)
                return
            }
            val characteristic =
                service.getCharacteristic(CYCLING_POWER_MEASUREMENT) ?: run {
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

        override fun onCharacteristicChanged(
            changedGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            if (characteristic.uuid == CYCLING_POWER_MEASUREMENT) {
                parsePowerWatts(value)?.let { setWatts(it) }
            }
        }

        @Deprecated("Deprecated in API 33")
        override fun onCharacteristicChanged(
            changedGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            if (characteristic.uuid == CYCLING_POWER_MEASUREMENT) {
                @Suppress("DEPRECATION")
                val value = characteristic.value ?: return
                parsePowerWatts(value)?.let { setWatts(it) }
            }
        }
    }

    /** Connects to [deviceId] (a BLE MAC address) and begins streaming power. */
    @SuppressLint("MissingPermission")
    fun start(deviceId: String) {
        stop()
        this.deviceId = deviceId
        running = true
        attemptIndex = 0
        openGatt(autoConnect = HeartRateGattClient.ConnectPolicy.usesAutoConnect(attemptIndex))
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
        setWatts(null)
        gatt?.let { closeGattQuietly(it) }
        gatt = null
    }

    private fun setWatts(value: Int?) {
        latestWatts = value
        val listener = onWattsChanged ?: return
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
            gatt = null
            scheduleReconnectWhileRunning()
        }
    }

    private fun scheduleConnectTimeout() {
        cancelConnectTimeout()
        val token = Runnable {
            if (!running || notificationsEnabled || latestWatts != null) {
                return@Runnable
            }
            scheduleRetryOrReconnect(immediate = true)
        }
        connectTimeoutToken = token
        mainHandler.postDelayed(token, HeartRateGattClient.ConnectPolicy.CONNECT_TIMEOUT_MS)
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
        if (next < HeartRateGattClient.ConnectPolicy.MAX_ATTEMPTS) {
            attemptIndex = next
            val delay =
                if (immediate) 0L else HeartRateGattClient.ConnectPolicy.retryDelayMs(attemptIndex)
            cancelReconnect()
            val token = Runnable {
                if (!running) {
                    return@Runnable
                }
                openGatt(
                    autoConnect = HeartRateGattClient.ConnectPolicy.usesAutoConnect(attemptIndex),
                )
            }
            reconnectToken = token
            mainHandler.postDelayed(token, delay)
        } else {
            attemptIndex = HeartRateGattClient.ConnectPolicy.MAX_ATTEMPTS - 1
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
            if (!HeartRateGattClient.ConnectPolicy.usesAutoConnect(attemptIndex)) {
                attemptIndex = 0
            }
            openGatt(autoConnect = HeartRateGattClient.ConnectPolicy.usesAutoConnect(attemptIndex))
        }
        reconnectToken = token
        mainHandler.postDelayed(token, HeartRateGattClient.ConnectPolicy.RECONNECT_DELAY_MS)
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

    companion object {
        private val CYCLING_POWER_SERVICE =
            UUID.fromString("00001818-0000-1000-8000-00805f9b34fb")
        private val CYCLING_POWER_MEASUREMENT =
            UUID.fromString("00002a63-0000-1000-8000-00805f9b34fb")
        private val CLIENT_CHARACTERISTIC_CONFIG =
            UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

        /**
         * Decodes the GATT Cycling Power Measurement value: a UINT16 flags field
         * then the instantaneous power as a SINT16 (little-endian) in watts.
         * Negative power (some trainers report it while coasting) is clamped to
         * zero. Returns `null` for malformed data.
         */
        fun parsePowerWatts(data: ByteArray): Int? {
            if (data.size < 4) {
                return null
            }
            val raw = (data[2].toInt() and 0xFF) or ((data[3].toInt() and 0xFF) shl 8)
            val signed = if (raw and 0x8000 != 0) raw - 0x10000 else raw
            return if (signed < 0) 0 else signed
        }
    }
}
