package com.aicon.strivara.sensors

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * In-process bridge from [SensorBleService] to the Flutter event sink.
 */
object SensorBleCoordinator {
    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    fun attach(sink: EventChannel.EventSink) {
        eventSink = sink
    }

    fun detach() {
        eventSink = null
    }

    fun emitConnection(
        kind: String,
        deviceId: String,
        status: String,
    ) {
        emit(
            mapOf(
                KEY_TYPE to TYPE_CONNECTION,
                KEY_KIND to kind,
                KEY_DEVICE_ID to deviceId,
                KEY_STATUS to status,
            ),
        )
    }

    fun emitMeasurement(sample: SensorMeasurementStore.Sample) {
        emit(
            mapOf(
                KEY_TYPE to TYPE_MEASUREMENT,
                KEY_KIND to sample.kind,
                KEY_DEVICE_ID to sample.deviceId,
                KEY_VALUE to sample.value,
                KEY_TIMESTAMP_MS to sample.timestampEpochMs,
            ),
        )
    }

    fun emitError(kind: String?, deviceId: String?, message: String) {
        emit(
            mapOf(
                KEY_TYPE to TYPE_ERROR,
                KEY_KIND to kind,
                KEY_DEVICE_ID to deviceId,
                KEY_MESSAGE to message,
            ),
        )
    }

    private fun emit(payload: Map<String, Any?>) {
        val sink = eventSink ?: return
        mainHandler.post {
            if (eventSink === sink) {
                sink.success(payload)
            }
        }
    }

    const val KEY_TYPE = "type"
    const val KEY_KIND = "kind"
    const val KEY_DEVICE_ID = "deviceId"
    const val KEY_STATUS = "status"
    const val KEY_VALUE = "value"
    const val KEY_TIMESTAMP_MS = "timestampMs"
    const val KEY_MESSAGE = "message"

    const val TYPE_CONNECTION = "connection"
    const val TYPE_MEASUREMENT = "measurement"
    const val TYPE_ERROR = "error"

    const val STATUS_CONNECTING = "connecting"
    const val STATUS_CONNECTED = "connected"
    const val STATUS_DISCONNECTED = "disconnected"
    const val STATUS_FAILED = "failed"
}
