package com.aicon.strivara

import android.app.Activity
import android.app.Application
import android.content.Context
import android.os.Build
import androidx.health.connect.client.HealthConnectClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.Dispatchers
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.nio.ByteBuffer

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], application = Application::class)
class HealthSettingsChannelTest {
    private fun createActivity(): Activity =
        Robolectric.buildActivity(Activity::class.java).create().get()

    @Test
    fun returnsNullBelowApi26() {
        val activity = createActivity()
        val channel = HealthSettingsChannel(
            activity = activity,
            sdkIntProvider = { Build.VERSION_CODES.N_MR1 },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        channel.onMethodCall(
            MethodCall(HealthSettingsChannel.METHOD_GET_GRANTED_PERMISSIONS, null),
            result,
        )

        assertTrue(result.succeeded)
        assertNull(result.value)
        channel.unregister()
    }

    @Test
    fun returnsNullWhenSdkNotAvailable() {
        val activity = createActivity()
        val channel = HealthSettingsChannel(
            activity = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_UNAVAILABLE },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        channel.onMethodCall(
            MethodCall(HealthSettingsChannel.METHOD_GET_GRANTED_PERMISSIONS, null),
            result,
        )

        assertTrue(result.succeeded)
        assertNull(result.value)
        channel.unregister()
    }

    @Test
    fun returnsEmptyListWhenAvailableWithZeroPermissionsAndUsesAppContext() {
        val activity = createActivity()
        var capturedContext: Context? = null
        val channel = HealthSettingsChannel(
            activity = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { ctx ->
                capturedContext = ctx
                emptySet()
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        channel.onMethodCall(
            MethodCall(HealthSettingsChannel.METHOD_GET_GRANTED_PERMISSIONS, null),
            result,
        )

        assertTrue(result.succeeded)
        assertEquals(emptyList<String>(), result.value)
        assertSame(activity.applicationContext, capturedContext)
        assertNotSame(activity, capturedContext)
        channel.unregister()
    }

    @Test
    fun returnsNullWhenProviderThrows() {
        val activity = createActivity()
        val channel = HealthSettingsChannel(
            activity = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { throw SecurityException("IPC failure") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        channel.onMethodCall(
            MethodCall(HealthSettingsChannel.METHOD_GET_GRANTED_PERMISSIONS, null),
            result,
        )

        assertTrue(result.succeeded)
        assertNull(result.value)
        channel.unregister()
    }

    @Test
    fun unregisterThenRegisterCreatesFreshScopeAndAnswersCalls() {
        val activity = createActivity()
        val messenger = NoopBinaryMessenger()
        val expected = setOf(
            "android.permission.health.READ_EXERCISE",
            "android.permission.health.WRITE_EXERCISE",
        )
        val channel = HealthSettingsChannel(
            activity = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { expected },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )

        channel.register(messenger)
        channel.unregister()

        // Calling while unregistered must still complete result with null.
        val whileUnregistered = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthSettingsChannel.METHOD_GET_GRANTED_PERMISSIONS, null),
            whileUnregistered,
        )
        assertTrue(whileUnregistered.succeeded)
        assertNull(whileUnregistered.value)

        // Re-registering creates a fresh active scope.
        channel.register(messenger)
        val afterReregister = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthSettingsChannel.METHOD_GET_GRANTED_PERMISSIONS, null),
            afterReregister,
        )
        assertTrue(afterReregister.succeeded)
        assertEquals(expected.toList(), afterReregister.value)
        channel.unregister()
    }

    private class CapturingResult : MethodChannel.Result {
        var value: Any? = null
        var succeeded = false

        override fun success(result: Any?) {
            value = result
            succeeded = true
        }

        override fun error(code: String, message: String?, details: Any?) {
            throw AssertionError("Unexpected error: $code $message $details")
        }

        override fun notImplemented() {
            throw AssertionError("Unexpected notImplemented")
        }
    }

    private class NoopBinaryMessenger : BinaryMessenger {
        override fun send(channel: String, message: ByteBuffer?) = Unit

        override fun send(
            channel: String,
            message: ByteBuffer?,
            callback: BinaryMessenger.BinaryReply?,
        ) = Unit

        override fun setMessageHandler(
            channel: String,
            handler: BinaryMessenger.BinaryMessageHandler?,
        ) = Unit
    }
}
