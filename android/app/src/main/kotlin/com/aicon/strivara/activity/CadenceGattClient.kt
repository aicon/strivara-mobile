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
 * Minimal BLE client that connects to a cadence sensor and exposes the most
 * recent cadence in revolutions/steps per minute.
 *
 * Owned by [ActivityRecorderService]. A cadence sensor advertises either the
 * Cycling Speed and Cadence service (CSC, `0x1816` / `0x2A5B`) or the Running
 * Speed and Cadence service (RSC, `0x1814` / `0x2A53`). Uses the same
 * explicit-connect → retry → autoConnect fallback policy as
 * [HeartRateGattClient].
 */
class CadenceGattClient(
    private val context: Context,
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
) {
    /** The latest decoded cadence in RPM (cycling) or SPM (running), or `null`. */
    @Volatile
    var latestRpm: Int? = null
        private set

    @Volatile
    var onRpmChanged: ((Int?) -> Unit)? = null

    private var gatt: BluetoothGatt? = null
    private var deviceId: String? = null
    private var running = false
    private var attemptIndex = 0
    private var connectTimeoutToken: Runnable? = null
    private var reconnectToken: Runnable? = null
    private var notificationsEnabled = false

    // Stateful CSC crank-revolution baseline for cadence derivation.
    private var previousCrankRevolutions: Int? = null
    private var previousCrankEventTime: Int? = null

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
                    setRpm(null)
                    previousCrankRevolutions = null
                    previousCrankEventTime = null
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
            val characteristic =
                discoveredGatt.getService(CSC_SERVICE)?.getCharacteristic(CSC_MEASUREMENT)
                    ?: discoveredGatt.getService(RSC_SERVICE)?.getCharacteristic(RSC_MEASUREMENT)
                    ?: run {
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
            handleValue(characteristic.uuid, value)
        }

        @Deprecated("Deprecated in API 33")
        override fun onCharacteristicChanged(
            changedGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            @Suppress("DEPRECATION")
            val value = characteristic.value ?: return
            handleValue(characteristic.uuid, value)
        }
    }

    private fun handleValue(uuid: UUID, value: ByteArray) {
        when (uuid) {
            CSC_MEASUREMENT -> parseCscCadenceRpm(value)?.let { setRpm(it) }
            RSC_MEASUREMENT -> parseRscCadenceSpm(value)?.let { setRpm(it) }
        }
    }

    /**
     * Derives cycling cadence in RPM from a CSC Measurement, differencing the
     * crank counters against the previous sample. Returns `null` on the first
     * (baseline) sample, when no crank data is present, or when no time has
     * elapsed (a duplicate notification, or the rider is coasting).
     */
    private fun parseCscCadenceRpm(data: ByteArray): Int? {
        val crank = parseCscCrank(data) ?: return null
        val previousRevolutions = previousCrankRevolutions
        val previousEventTime = previousCrankEventTime
        previousCrankRevolutions = crank.first
        previousCrankEventTime = crank.second
        if (previousRevolutions == null || previousEventTime == null) {
            return null
        }
        val deltaRevolutions = (crank.first - previousRevolutions) and 0xFFFF
        val deltaTime = (crank.second - previousEventTime) and 0xFFFF
        if (deltaTime == 0) {
            return null
        }
        // One crank event time tick is 1/1024 s; 60 s/min * 1024 ticks/s.
        return (deltaRevolutions * 60 * 1024) / deltaTime
    }

    /** Connects to [deviceId] (a BLE MAC address) and begins streaming cadence. */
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
        setRpm(null)
        previousCrankRevolutions = null
        previousCrankEventTime = null
        gatt?.let { closeGattQuietly(it) }
        gatt = null
    }

    private fun setRpm(value: Int?) {
        latestRpm = value
        val listener = onRpmChanged ?: return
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
            if (!running || notificationsEnabled || latestRpm != null) {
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
        private val CSC_SERVICE =
            UUID.fromString("00001816-0000-1000-8000-00805f9b34fb")
        private val CSC_MEASUREMENT =
            UUID.fromString("00002a5b-0000-1000-8000-00805f9b34fb")
        private val RSC_SERVICE =
            UUID.fromString("00001814-0000-1000-8000-00805f9b34fb")
        private val RSC_MEASUREMENT =
            UUID.fromString("00002a53-0000-1000-8000-00805f9b34fb")
        private val CLIENT_CHARACTERISTIC_CONFIG =
            UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

        private const val FLAG_WHEEL_DATA_PRESENT = 0x01
        private const val FLAG_CRANK_DATA_PRESENT = 0x02

        /**
         * Extracts the cumulative crank revolutions (UINT16) and last crank
         * event time (UINT16, 1/1024 s) from a CSC Measurement, or `null` when
         * the payload is truncated or carries no crank data.
         */
        fun parseCscCrank(data: ByteArray): Pair<Int, Int>? {
            if (data.isEmpty()) {
                return null
            }
            val flags = data[0].toInt() and 0xFF
            if (flags and FLAG_CRANK_DATA_PRESENT == 0) {
                return null
            }
            var offset = 1
            if (flags and FLAG_WHEEL_DATA_PRESENT != 0) {
                // UINT32 cumulative wheel revolutions + UINT16 last wheel event time.
                offset += 6
            }
            if (data.size < offset + 4) {
                return null
            }
            val crankRevolutions =
                (data[offset].toInt() and 0xFF) or ((data[offset + 1].toInt() and 0xFF) shl 8)
            val crankEventTime =
                (data[offset + 2].toInt() and 0xFF) or ((data[offset + 3].toInt() and 0xFF) shl 8)
            return Pair(crankRevolutions, crankEventTime)
        }

        /**
         * Decodes the instantaneous cadence (UINT8, steps per minute) from an
         * RSC Measurement, or `null` when the payload is truncated.
         */
        fun parseRscCadenceSpm(data: ByteArray): Int? {
            if (data.size < 4) {
                return null
            }
            return data[3].toInt() and 0xFF
        }
    }
}
