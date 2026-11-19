package com.aicon.strivara

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Tells Flutter whether the startup location dialog granted while-in-use access.
 *
 * The result is kept until Dart consumes it, because the dialog can finish
 * before the map has attached its handler.
 */
class LocationPermissionChannel : MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var pendingGranted: Boolean? = null
    private var epoch = 0
    private var pendingEpoch = 0

    fun register(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
        pendingGranted?.let { notify(it) }
    }

    fun unregister() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    fun notify(granted: Boolean) {
        pendingGranted = granted
        val active = channel ?: return
        val sentEpoch = ++epoch
        pendingEpoch = sentEpoch
        active.invokeMethod(
            "onLocationPermissionResult",
            granted,
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    if (pendingEpoch == sentEpoch) {
                        pendingGranted = null
                    }
                }

                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    // Dart was not ready. [pendingGranted] stays for consume.
                }

                override fun notImplemented() {
                    // Dart was not ready. [pendingGranted] stays for consume.
                }
            },
        )
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "consume" -> {
                val pending = pendingGranted
                pendingGranted = null
                result.success(pending)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val CHANNEL_NAME = "com.aicon.strivara/location_permission"
    }
}
