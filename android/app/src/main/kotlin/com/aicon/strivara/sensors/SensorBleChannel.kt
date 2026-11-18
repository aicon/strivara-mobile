package com.aicon.strivara.sensors

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Dart bridge for sensor **presence** notification (GATT stays in Dart BLE).
 */
class SensorBleChannel(context: Context) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    private val appContext = context.applicationContext
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL).also {
            it.setMethodCallHandler(this)
        }
        eventChannel = EventChannel(messenger, EVENT_CHANNEL).also {
            it.setStreamHandler(this)
        }
    }

    fun unregister() {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        SensorBleCoordinator.detach()
        methodChannel = null
        eventChannel = null
    }

    override fun onMethodCall(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            METHOD_SHOW -> {
                val deviceId = call.argument<String>("deviceId")
                val kind = call.argument<String>("kind")
                val label = call.argument<String>("label") ?: kind
                if (deviceId.isNullOrEmpty() || kind.isNullOrEmpty()) {
                    result.error(ERROR_ARGS, "deviceId and kind required", null)
                    return
                }
                SensorBleService.show(appContext, deviceId, kind, label ?: kind)
                result.success(null)
            }
            METHOD_UPDATE_VALUE -> {
                val kind = call.argument<String>("kind")
                val value = call.argument<Int>("value")
                if (kind.isNullOrEmpty() || value == null || value < 0) {
                    result.error(ERROR_ARGS, "kind and value required", null)
                    return
                }
                SensorBleService.updateValue(appContext, kind, value)
                result.success(null)
            }
            METHOD_HIDE_KIND -> {
                val kind = call.argument<String>("kind")
                if (kind.isNullOrEmpty()) {
                    result.error(ERROR_ARGS, "kind required", null)
                    return
                }
                SensorBleService.hideKind(appContext, kind)
                result.success(null)
            }
            METHOD_HIDE_ALL -> {
                SensorBleService.hideAll(appContext)
                result.success(null)
            }
            METHOD_GET_FRESH -> {
                val kind = call.argument<String>("kind")
                if (kind.isNullOrEmpty()) {
                    result.error(ERROR_ARGS, "kind required", null)
                    return
                }
                val sample = SensorMeasurementStore.getFresh(kind)
                if (sample == null) {
                    result.success(null)
                } else {
                    result.success(
                        mapOf(
                            "kind" to sample.kind,
                            "value" to sample.value,
                            "timestampMs" to sample.timestampEpochMs,
                            "deviceId" to sample.deviceId,
                        ),
                    )
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        SensorBleCoordinator.attach(events)
    }

    override fun onCancel(arguments: Any?) {
        SensorBleCoordinator.detach()
    }

    companion object {
        const val METHOD_CHANNEL = "strivara/sensor_ble/methods"
        const val EVENT_CHANNEL = "strivara/sensor_ble/events"
        const val METHOD_SHOW = "showPresence"
        const val METHOD_UPDATE_VALUE = "updateValue"
        const val METHOD_HIDE_KIND = "hidePresence"
        const val METHOD_HIDE_ALL = "hideAll"
        const val METHOD_GET_FRESH = "getFresh"
        const val ERROR_ARGS = "invalid_arguments"
    }
}
