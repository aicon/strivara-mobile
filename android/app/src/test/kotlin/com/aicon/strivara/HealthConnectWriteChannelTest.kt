package com.aicon.strivara

import android.app.Activity
import android.app.Application
import android.content.Context
import android.os.Build
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseRoute
import androidx.health.connect.client.records.ExerciseRouteResult
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.SpeedRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.records.metadata.DataOrigin
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], application = Application::class)
class HealthConnectWriteChannelTest {
    private val baseStartMs = 1_750_000_000_000L
    private val baseEndMs = baseStartMs + 3_600_000L

    private val allWritePermissions = setOf(
        HealthConnectWriteChannel.PERMISSION_WRITE_EXERCISE,
        HealthConnectWriteChannel.PERMISSION_WRITE_EXERCISE_ROUTE,
        HealthConnectWriteChannel.PERMISSION_WRITE_DISTANCE,
        HealthConnectWriteChannel.PERMISSION_WRITE_TOTAL_CALORIES_BURNED,
        HealthConnectWriteChannel.PERMISSION_WRITE_ACTIVE_CALORIES_BURNED,
        HealthConnectWriteChannel.PERMISSION_WRITE_STEPS,
        HealthConnectWriteChannel.PERMISSION_WRITE_HEART_RATE,
        HealthConnectWriteChannel.PERMISSION_WRITE_SPEED,
    )

    private fun createActivity(): Activity =
        Robolectric.buildActivity(Activity::class.java).create().get()

    private fun baseArgs(overrides: Map<String, Any?> = emptyMap()): Map<String, Any?> {
        val map = mutableMapOf<String, Any?>(
            "exerciseType" to "RUNNING",
            "startTimeMs" to baseStartMs,
            "endTimeMs" to baseEndMs,
            "title" to "Morning Run",
            "clientRecordId" to "activity-1",
            "clientRecordVersion" to 2L,
            "activelyRecorded" to true,
        )
        map.putAll(overrides)
        return map
    }

    @Test
    fun returnsUnregisteredWhenCalledBeforeRegisterOrAfterUnregister() {
        val activity = createActivity()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, _ -> listOf("uuid-1") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )

        val beforeRegister = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            beforeRegister,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_UNREGISTERED, beforeRegister.errorCode)
        assertEquals(1, beforeRegister.replyCount)

        val messenger = NoopBinaryMessenger()
        channel.register(messenger)
        channel.unregister()

        val afterUnregister = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            afterUnregister,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_UNREGISTERED, afterUnregister.errorCode)
        assertEquals(1, afterUnregister.replyCount)

        // Re-registering creates a fresh active scope.
        channel.register(messenger)
        val afterReregister = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            afterReregister,
        )
        assertTrue(afterReregister.succeeded)
        assertEquals("uuid-1", afterReregister.value)
        channel.unregister()
    }

    @Test
    fun unregisterCancelsInFlightCoroutineAndRepliesOnce() {
        val activity = createActivity()
        val gate = CompletableDeferred<Set<String>>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { gate.await() },
            insertRecordsProvider = { _, _ -> listOf("uuid-never") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            result,
        )
        assertEquals(0, result.replyCount)

        channel.unregister()

        assertEquals(HealthConnectWriteChannel.ERROR_UNREGISTERED, result.errorCode)
        assertEquals(1, result.replyCount)
    }

    @Test
    fun returnsStructuredErrorCodesForInvalidApiArgsTypeAndAvailability() {
        val activity = createActivity()
        val messenger = NoopBinaryMessenger()

        // Below API 26
        val lowApi = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.N_MR1 },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        lowApi.register(messenger)
        val lowApiRes = CapturingResult()
        lowApi.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            lowApiRes,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_UNSUPPORTED_API, lowApiRes.errorCode)
        lowApi.unregister()

        // Invalid arguments & unsupported type & HC unavailable
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_UNAVAILABLE },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(messenger)

        val missingArgs = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, mapOf("exerciseType" to "RUNNING")),
            missingArgs,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_ARGUMENT_ERROR, missingArgs.errorCode)

        val reversedTime = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(mapOf("endTimeMs" to baseStartMs)),
            ),
            reversedTime,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_ARGUMENT_ERROR, reversedTime.errorCode)

        val unknownType = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(mapOf("exerciseType" to "QUIDDITCH")),
            ),
            unknownType,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_UNSUPPORTED_EXERCISE_TYPE, unknownType.errorCode)

        val unavailable = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            unavailable,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_HC_UNAVAILABLE, unavailable.errorCode)
        channel.unregister()
    }

    @Test
    fun returnsPermissionDeniedWhenWriteExerciseMissingOrSecurityExceptionThrown() {
        val activity = createActivity()
        val messenger = NoopBinaryMessenger()

        val noExercisePerm = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { setOf(HealthConnectWriteChannel.PERMISSION_WRITE_DISTANCE) },
            insertRecordsProvider = { _, _ -> throw AssertionError("Must not insert") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        noExercisePerm.register(messenger)
        val deniedRes = CapturingResult()
        noExercisePerm.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            deniedRes,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_PERMISSION_DENIED, deniedRes.errorCode)
        noExercisePerm.unregister()

        val securityExChannel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, _ -> throw SecurityException("revoked mid-flight") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        securityExChannel.register(messenger)
        val secRes = CapturingResult()
        securityExChannel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            secRes,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_PERMISSION_DENIED, secRes.errorCode)
        securityExChannel.unregister()

        val writeFailedChannel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, _ -> throw IllegalStateException("binder boom") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        writeFailedChannel.register(messenger)
        val failRes = CapturingResult()
        writeFailedChannel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            failRes,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_WRITE_FAILED, failRes.errorCode)
        writeFailedChannel.unregister()
    }

    @Test
    fun writesFullAtomicBatchWithRouteMetricsZoneOffsetsAndClientRecordIds() {
        val activity = createActivity()
        var capturedContext: Context? = null
        val insertedBatches = mutableListOf<List<Record>>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { ctx ->
                capturedContext = ctx
                allWritePermissions
            },
            insertRecordsProvider = { _, records ->
                insertedBatches.add(records)
                listOf("session-uuid-42")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        val args = baseArgs(
            mapOf(
                "totalDistanceMeters" to 5234.75,
                "totalEnergyKilocalories" to 420.5,
                "activeEnergyKilocalories" to 350.25,
                "stepsCount" to 6420,
                "startZoneOffsetSeconds" to 7200,
                "endZoneOffsetSeconds" to 3600,
                "routePoints" to listOf(
                    mapOf(
                        "timeMs" to baseStartMs + 10_000L,
                        "latitude" to 47.4979,
                        "longitude" to 19.0402,
                        "horizontalAccuracyMeters" to 4.5,
                        "verticalAccuracyMeters" to 6.0,
                        "altitudeMeters" to 102.3,
                    ),
                    mapOf(
                        "timeMs" to baseStartMs + 20_000L,
                        "latitude" to 47.4985,
                        "longitude" to 19.0410,
                        "horizontalAccuracyMeters" to -1.0, // invalid -> null
                        "altitudeMeters" to -12.5, // below sea level is valid
                    ),
                ),
                "heartRateSamples" to listOf(
                    mapOf("timeMs" to baseStartMs + 5_000L, "beatsPerMinute" to 145),
                    mapOf("timeMs" to baseStartMs + 15_000L, "beatsPerMinute" to 158),
                ),
                "speedSamples" to listOf(
                    mapOf("timeMs" to baseStartMs + 5_000L, "metersPerSecond" to 3.2),
                    mapOf("timeMs" to baseStartMs + 15_000L, "metersPerSecond" to 3.8),
                ),
            ),
        )

        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, args),
            result,
        )

        assertTrue(result.succeeded)
        assertEquals("session-uuid-42", result.value)
        assertSame(activity.applicationContext, capturedContext)
        assertNotSame(activity, capturedContext)
        assertEquals(1, insertedBatches.size)

        val records = insertedBatches.single()
        assertEquals(7, records.size)

        val session = records[0] as ExerciseSessionRecord
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_RUNNING, session.exerciseType)
        assertEquals("Morning Run", session.title)
        assertEquals(ZoneOffset.ofTotalSeconds(7200), session.startZoneOffset)
        assertEquals(ZoneOffset.ofTotalSeconds(3600), session.endZoneOffset)
        assertEquals("activity-1", session.metadata.clientRecordId)
        assertEquals(2L, session.metadata.clientRecordVersion)
        assertEquals(Metadata.RECORDING_METHOD_ACTIVELY_RECORDED, session.metadata.recordingMethod)
        assertEquals(Device.TYPE_PHONE, session.metadata.device?.type)
        val routeData = session.exerciseRouteResult as ExerciseRouteResult.Data
        assertEquals(2, routeData.exerciseRoute.route.size)
        assertEquals(4.5, routeData.exerciseRoute.route[0].horizontalAccuracy!!.inMeters, 0.001)
        assertNull(routeData.exerciseRoute.route[1].horizontalAccuracy)
        assertEquals(-12.5, routeData.exerciseRoute.route[1].altitude!!.inMeters, 0.001)

        val distance = records[1] as DistanceRecord
        assertEquals(5234.75, distance.distance.inMeters, 0.0001)
        assertEquals("activity-1_distance", distance.metadata.clientRecordId)

        val totalCal = records[2] as TotalCaloriesBurnedRecord
        assertEquals(420.5, totalCal.energy.inKilocalories, 0.0001)
        assertEquals("activity-1_calories", totalCal.metadata.clientRecordId)

        val activeCal = records[3] as ActiveCaloriesBurnedRecord
        assertEquals(350.25, activeCal.energy.inKilocalories, 0.0001)
        assertEquals("activity-1_active_energy", activeCal.metadata.clientRecordId)

        val steps = records[4] as StepsRecord
        assertEquals(6420L, steps.count)
        assertEquals("activity-1_steps", steps.metadata.clientRecordId)

        val hr = records[5] as HeartRateRecord
        assertEquals(2, hr.samples.size)
        assertEquals("activity-1_hr_0", hr.metadata.clientRecordId)

        val speed = records[6] as SpeedRecord
        assertEquals(2, speed.samples.size)
        assertEquals("activity-1_speed_0", speed.metadata.clientRecordId)

        channel.unregister()
    }

    @Test
    fun filtersOptionalRecordsBasedOnGrantedPermissions() {
        val activity = createActivity()
        val inserted = mutableListOf<Record>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = {
                setOf(
                    HealthConnectWriteChannel.PERMISSION_WRITE_EXERCISE,
                    HealthConnectWriteChannel.PERMISSION_WRITE_DISTANCE,
                )
            },
            insertRecordsProvider = { _, records ->
                inserted.addAll(records)
                listOf("partial-uuid")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(
                    mapOf(
                        "totalDistanceMeters" to 1200.5,
                        "totalEnergyKilocalories" to 150.0,
                        "activeEnergyKilocalories" to 100.0,
                        "stepsCount" to 1500,
                        "routePoints" to listOf(
                            mapOf("timeMs" to baseStartMs + 1000L, "latitude" to 47.1, "longitude" to 19.1),
                            mapOf("timeMs" to baseStartMs + 2000L, "latitude" to 47.2, "longitude" to 19.2),
                        ),
                        "heartRateSamples" to listOf(
                            mapOf("timeMs" to baseStartMs + 1000L, "beatsPerMinute" to 130),
                        ),
                        "speedSamples" to listOf(
                            mapOf("timeMs" to baseStartMs + 1000L, "metersPerSecond" to 2.5),
                        ),
                    ),
                ),
            ),
            result,
        )

        assertTrue(result.succeeded)
        assertEquals("partial-uuid", result.value)
        assertEquals(2, inserted.size)
        val session = inserted[0] as ExerciseSessionRecord
        assertTrue(session.exerciseRouteResult is ExerciseRouteResult.NoData)
        assertTrue(inserted[1] is DistanceRecord)
        channel.unregister()
    }

    @Test
    fun chunksHeartRateAndSpeedSamplesInto500SampleRecordsIncludingSingleSampleRemainder() {
        val activity = createActivity()
        val inserted = mutableListOf<Record>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, records ->
                inserted.addAll(records)
                listOf("chunk-uuid")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())

        val hrSamples = (0 until 1001).map { i ->
            mapOf("timeMs" to (baseStartMs + i * 1000L), "beatsPerMinute" to 120 + (i % 40))
        }
        val speedSamples = (0 until 501).map { i ->
            mapOf("timeMs" to (baseStartMs + i * 1000L), "metersPerSecond" to 3.0)
        }

        val result = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(
                    mapOf(
                        "heartRateSamples" to hrSamples,
                        "speedSamples" to speedSamples,
                    ),
                ),
            ),
            result,
        )

        assertTrue(result.succeeded)
        val hrRecords = inserted.filterIsInstance<HeartRateRecord>()
        assertEquals(3, hrRecords.size)
        assertEquals(listOf(500, 500, 1), hrRecords.map { it.samples.size })
        assertEquals(
            listOf("activity-1_hr_0", "activity-1_hr_1", "activity-1_hr_2"),
            hrRecords.map { it.metadata.clientRecordId },
        )
        // Single-sample chunk has startTime == endTime and is valid.
        assertEquals(hrRecords[2].startTime, hrRecords[2].endTime)

        val speedRecords = inserted.filterIsInstance<SpeedRecord>()
        assertEquals(2, speedRecords.size)
        assertEquals(listOf(500, 1), speedRecords.map { it.samples.size })
        assertEquals(
            listOf("activity-1_speed_0", "activity-1_speed_1"),
            speedRecords.map { it.metadata.clientRecordId },
        )
        channel.unregister()
    }

    @Test
    fun filtersClampsSortsAndDecimatesRoutePointsTo3600PreservingEndpoints() {
        val activity = createActivity()
        val inserted = mutableListOf<Record>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, records ->
                inserted.addAll(records)
                listOf("route-uuid")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())

        // 5000 valid points + invalid points (0,0), out-of-range lat, NaN, out-of-window times
        val points = mutableListOf<Map<String, Any?>>(
            mapOf("timeMs" to baseStartMs + 500L, "latitude" to 0.0, "longitude" to 0.0),
            mapOf("timeMs" to baseStartMs + 600L, "latitude" to 95.0, "longitude" to 19.0),
            mapOf("timeMs" to baseStartMs + 700L, "latitude" to Double.NaN, "longitude" to 19.0),
        )
        // Add 5000 valid points in reverse order with out-of-window first/last timestamps.
        for (i in 4999 downTo 0) {
            val t = when (i) {
                0 -> baseStartMs - 5_000L // clamped to start
                4999 -> baseEndMs + 5_000L // clamped to end
                else -> baseStartMs + (i * 500L)
            }
            points.add(
                mapOf(
                    "timeMs" to t,
                    "latitude" to (47.0 + i * 0.0001),
                    "longitude" to (19.0 + i * 0.0001),
                ),
            )
        }

        val result = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(mapOf("routePoints" to points)),
            ),
            result,
        )

        assertTrue("Unexpected error: ${result.errorCode} ${result.errorMessage}", result.succeeded)
        val session = inserted.single() as ExerciseSessionRecord
        val route = (session.exerciseRouteResult as ExerciseRouteResult.Data).exerciseRoute.route
        assertEquals(HealthConnectWriteChannel.MAX_ROUTE_POINTS, route.size)
        // First & last preserved and clamped to [start, end - 1ms]
        assertEquals(Instant.ofEpochMilli(baseStartMs), route.first().time)
        assertEquals(47.0, route.first().latitude, 0.000001)
        assertEquals(Instant.ofEpochMilli(baseEndMs - 1L), route.last().time)
        assertEquals(47.0 + 4999 * 0.0001, route.last().latitude, 0.000001)
        channel.unregister()
    }

    @Test
    fun omitsZeroOrInvalidMetricsAndHandlesBlankClientRecordIdAndFallbackZoneOffset() {
        val activity = createActivity()
        val inserted = mutableListOf<Record>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, records ->
                inserted.addAll(records)
                listOf("clean-uuid")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())

        val result = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(
                    mapOf(
                        "exerciseType" to "  kayaking ",
                        "clientRecordId" to "   ",
                        "activelyRecorded" to false,
                        "totalDistanceMeters" to 0.0,
                        "totalEnergyKilocalories" to -5.0,
                        "activeEnergyKilocalories" to Double.NaN,
                        "stepsCount" to 0,
                        "startZoneOffsetSeconds" to 99999, // out of range -> system default
                        "routePoints" to listOf(
                            mapOf("timeMs" to baseStartMs + 1000L, "latitude" to 47.1, "longitude" to 19.1),
                        ), // only 1 point -> no route
                        "heartRateSamples" to listOf(
                            mapOf("timeMs" to baseStartMs + 1000L, "beatsPerMinute" to 0),
                            mapOf("timeMs" to baseStartMs + 2000L, "beatsPerMinute" to 301),
                        ),
                        "speedSamples" to listOf(
                            mapOf("timeMs" to baseStartMs + 1000L, "metersPerSecond" to -1.0),
                            mapOf("timeMs" to baseStartMs + 2000L, "metersPerSecond" to Double.POSITIVE_INFINITY),
                        ),
                    ),
                ),
            ),
            result,
        )

        assertTrue(result.succeeded)
        assertEquals(1, inserted.size)
        val session = inserted.single() as ExerciseSessionRecord
        assertEquals(ExerciseSessionRecord.EXERCISE_TYPE_PADDLING, session.exerciseType)
        assertEquals(Metadata.RECORDING_METHOD_MANUAL_ENTRY, session.metadata.recordingMethod)
        assertNull(session.metadata.clientRecordId)
        assertTrue(session.exerciseRouteResult is ExerciseRouteResult.NoData)
        val expectedOffset = ZoneId.systemDefault().rules.getOffset(Instant.ofEpochMilli(baseStartMs))
        assertEquals(expectedOffset, session.startZoneOffset)
        channel.unregister()
    }

    private fun testMetadata(
        recordingMethod: Int,
        packageName: String,
        clientRecordId: String? = null,
        device: Device? = null,
    ): Metadata {
        val ctor = Metadata::class.java.getDeclaredConstructor(
            Int::class.javaPrimitiveType,
            String::class.java,
            DataOrigin::class.java,
            Instant::class.java,
            String::class.java,
            Long::class.javaPrimitiveType,
            Device::class.java,
        )
        ctor.isAccessible = true
        return ctor.newInstance(
            recordingMethod,
            "",
            DataOrigin(packageName),
            Instant.EPOCH,
            clientRecordId,
            0L,
            device,
        )
    }

    @Test
    fun readOwnSessionProvenanceFiltersToOwnPackageAndReturnsNewestSession() {
        val activity = createActivity()
        val ownPackage = activity.applicationContext.packageName
        val older = ExerciseSessionRecord(
            startTime = Instant.ofEpochMilli(baseStartMs),
            startZoneOffset = ZoneOffset.UTC,
            endTime = Instant.ofEpochMilli(baseEndMs),
            endZoneOffset = ZoneOffset.UTC,
            metadata = testMetadata(
                recordingMethod = Metadata.RECORDING_METHOD_ACTIVELY_RECORDED,
                packageName = ownPackage,
                clientRecordId = "old-id",
                device = Device(type = Device.TYPE_PHONE),
            ),
            exerciseType = ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            title = "Older Walk",
        )
        val newer = ExerciseSessionRecord(
            startTime = Instant.ofEpochMilli(baseStartMs + 7_200_000L),
            startZoneOffset = ZoneOffset.UTC,
            endTime = Instant.ofEpochMilli(baseEndMs + 7_200_000L),
            endZoneOffset = ZoneOffset.UTC,
            metadata = testMetadata(
                recordingMethod = Metadata.RECORDING_METHOD_ACTIVELY_RECORDED,
                packageName = ownPackage,
                clientRecordId = "new-id",
                device = Device(type = Device.TYPE_PHONE),
            ),
            exerciseType = ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            title = "Newer Run",
            exerciseRoute = ExerciseRoute(
                listOf(
                    ExerciseRoute.Location(Instant.ofEpochMilli(baseStartMs + 7_200_000L), 47.1, 19.1),
                    ExerciseRoute.Location(Instant.ofEpochMilli(baseStartMs + 7_210_000L), 47.2, 19.2),
                ),
            ),
        )
        val foreign = ExerciseSessionRecord(
            startTime = Instant.ofEpochMilli(baseStartMs + 14_400_000L),
            startZoneOffset = ZoneOffset.UTC,
            endTime = Instant.ofEpochMilli(baseEndMs + 14_400_000L),
            endZoneOffset = ZoneOffset.UTC,
            metadata = testMetadata(
                recordingMethod = Metadata.RECORDING_METHOD_AUTOMATICALLY_RECORDED,
                packageName = "com.other.app",
                clientRecordId = "foreign-id",
            ),
            exerciseType = ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            title = "Foreign",
        )

        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            readExerciseSessionsProvider = { _, _, _ -> listOf(older, foreign, newer) },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())
        val result = CapturingResult()

        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_READ_OWN_SESSION_PROVENANCE,
                mapOf("lookbackHours" to 24),
            ),
            result,
        )

        assertTrue(result.succeeded)
        @Suppress("UNCHECKED_CAST")
        val payload = result.value as Map<String, Any?>
        assertEquals(ownPackage, payload["packageName"])
        assertEquals("new-id", payload["clientRecordId"])
        assertEquals("Newer Run", payload["title"])
        assertEquals(true, payload["hasRoute"])
        assertEquals(Metadata.RECORDING_METHOD_ACTIVELY_RECORDED, payload["recordingMethod"])
        assertEquals(Device.TYPE_PHONE, payload["deviceType"])

        val badLookback = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_READ_OWN_SESSION_PROVENANCE,
                mapOf("lookbackHours" to 0),
            ),
            badLookback,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_ARGUMENT_ERROR, badLookback.errorCode)
        channel.unregister()
    }

    @Test
    fun deduplicatesEqualAndClampedRouteTimestampsAndOmitsRouteForOneMsSession() {
        val activity = createActivity()
        val inserted = mutableListOf<Record>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, records ->
                inserted.addAll(records)
                listOf("dedup-uuid")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())

        // Duplicate timestamps at start (clamped), middle (equal), and end (clamped).
        val duplicateRoutePoints = listOf(
            mapOf("timeMs" to baseStartMs - 2000L, "latitude" to 47.10, "longitude" to 19.10),
            mapOf("timeMs" to baseStartMs - 1000L, "latitude" to 47.11, "longitude" to 19.11),
            mapOf("timeMs" to baseStartMs + 5000L, "latitude" to 47.12, "longitude" to 19.12),
            mapOf("timeMs" to baseStartMs + 5000L, "latitude" to 47.13, "longitude" to 19.13),
            mapOf("timeMs" to baseEndMs + 1000L, "latitude" to 47.14, "longitude" to 19.14),
            mapOf("timeMs" to baseEndMs + 2000L, "latitude" to 47.15, "longitude" to 19.15),
        )
        val dedupResult = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(mapOf("routePoints" to duplicateRoutePoints)),
            ),
            dedupResult,
        )

        assertTrue(
            "Unexpected error: ${dedupResult.errorCode} ${dedupResult.errorMessage}",
            dedupResult.succeeded,
        )
        val dedupSession = inserted.single() as ExerciseSessionRecord
        val route = (dedupSession.exerciseRouteResult as ExerciseRouteResult.Data).exerciseRoute.route
        assertEquals(3, route.size)
        assertTrue(route[0].time.isBefore(route[1].time))
        assertTrue(route[1].time.isBefore(route[2].time))

        // Session with endMs - startMs == 1L cannot hold 2 distinct route timestamps -> route omitted.
        inserted.clear()
        val oneMsResult = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(
                    mapOf(
                        "startTimeMs" to baseStartMs,
                        "endTimeMs" to baseStartMs + 1L,
                        "routePoints" to listOf(
                            mapOf("timeMs" to baseStartMs, "latitude" to 47.10, "longitude" to 19.10),
                            mapOf("timeMs" to baseStartMs + 1L, "latitude" to 47.11, "longitude" to 19.11),
                        ),
                    ),
                ),
            ),
            oneMsResult,
        )
        assertTrue(
            "Unexpected error: ${oneMsResult.errorCode} ${oneMsResult.errorMessage}",
            oneMsResult.succeeded,
        )
        val oneMsSession = inserted.single() as ExerciseSessionRecord
        assertTrue(oneMsSession.exerciseRouteResult is ExerciseRouteResult.NoData)
        channel.unregister()
    }

    @Test
    fun clampsAboveMaxDistanceCaloriesAndStepsToSdkUpperBounds() {
        val activity = createActivity()
        val inserted = mutableListOf<Record>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, records ->
                inserted.addAll(records)
                listOf("clamped-uuid")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())

        val result = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(
                    mapOf(
                        "totalDistanceMeters" to 5_000_000.0,
                        "totalEnergyKilocalories" to 2_500_000.0,
                        "activeEnergyKilocalories" to 1_500_000.0,
                        "stepsCount" to 3_000_000L,
                    ),
                ),
            ),
            result,
        )

        assertTrue("Unexpected error: ${result.errorCode} ${result.errorMessage}", result.succeeded)
        val distance = inserted.filterIsInstance<DistanceRecord>().single()
        val totalCal = inserted.filterIsInstance<TotalCaloriesBurnedRecord>().single()
        val activeCal = inserted.filterIsInstance<ActiveCaloriesBurnedRecord>().single()
        val steps = inserted.filterIsInstance<StepsRecord>().single()
        assertEquals(1_000_000.0, distance.distance.inMeters, 0.001)
        assertEquals(1_000_000.0, totalCal.energy.inKilocalories, 0.001)
        assertEquals(1_000_000.0, activeCal.energy.inKilocalories, 0.001)
        assertEquals(1_000_000L, steps.count)
        channel.unregister()
    }

    @Test
    fun chunksInsertRecordsOver1000AndPreservesSessionUuidOnSecondBatchFailure() {
        val activity = createActivity()
        val batchSizes = mutableListOf<Int>()
        var failSecondBatch = false
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, records ->
                batchSizes.add(records.size)
                if (batchSizes.size == 1) {
                    assertTrue(records.first() is ExerciseSessionRecord)
                    listOf("multi-batch-session-uuid")
                } else if (failSecondBatch) {
                    throw IllegalStateException("second batch failed")
                } else {
                    listOf("batch-${batchSizes.size}-uuid")
                }
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())

        // 1000 HR chunks * 500 samples = 500_000 samples -> 1 session + 1000 HR records = 1001 records (2 batches).
        val hrSamples = ArrayList<Map<String, Any?>>(500_000)
        for (i in 0 until 500_000) {
            hrSamples.add(mapOf("timeMs" to (baseStartMs + i * 5L), "beatsPerMinute" to 140))
        }

        val okResult = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(mapOf("heartRateSamples" to hrSamples)),
            ),
            okResult,
        )
        assertTrue(okResult.succeeded)
        assertEquals("multi-batch-session-uuid", okResult.value)
        assertEquals(listOf(1000, 1), batchSizes)

        // Now fail the second batch: batch 0 session UUID must still be returned.
        batchSizes.clear()
        failSecondBatch = true
        val partialResult = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(mapOf("heartRateSamples" to hrSamples)),
            ),
            partialResult,
        )
        assertTrue(partialResult.succeeded)
        assertEquals("multi-batch-session-uuid", partialResult.value)
        assertEquals(listOf(1000, 1), batchSizes)
        channel.unregister()
    }

    @Test
    fun readOwnSessionProvenanceHandlesNullSecurityErrorReadFailedAndCancellation() {
        val activity = createActivity()
        val messenger = NoopBinaryMessenger()

        // No own session -> null
        val emptyChannel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            readExerciseSessionsProvider = { _, _, _ -> emptyList() },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        emptyChannel.register(messenger)
        val emptyRes = CapturingResult()
        emptyChannel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_READ_OWN_SESSION_PROVENANCE, mapOf("lookbackHours" to 24)),
            emptyRes,
        )
        assertTrue(emptyRes.succeeded)
        assertNull(emptyRes.value)
        emptyChannel.unregister()

        // SecurityException -> PERMISSION_DENIED
        val secChannel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            readExerciseSessionsProvider = { _, _, _ -> throw SecurityException("no read perm") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        secChannel.register(messenger)
        val secRes = CapturingResult()
        secChannel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_READ_OWN_SESSION_PROVENANCE, mapOf("lookbackHours" to 24)),
            secRes,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_PERMISSION_DENIED, secRes.errorCode)
        secChannel.unregister()

        // General exception -> READ_FAILED
        val failChannel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            readExerciseSessionsProvider = { _, _, _ -> throw IllegalStateException("read boom") },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        failChannel.register(messenger)
        val failRes = CapturingResult()
        failChannel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_READ_OWN_SESSION_PROVENANCE, mapOf("lookbackHours" to 24)),
            failRes,
        )
        assertEquals(HealthConnectWriteChannel.ERROR_READ_FAILED, failRes.errorCode)
        failChannel.unregister()

        // Cancellation during unregister -> UNREGISTERED once
        val gate = CompletableDeferred<List<ExerciseSessionRecord>>()
        val cancelChannel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            readExerciseSessionsProvider = { _, _, _ -> gate.await() },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        cancelChannel.register(messenger)
        val cancelRes = CapturingResult()
        cancelChannel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_READ_OWN_SESSION_PROVENANCE, mapOf("lookbackHours" to 24)),
            cancelRes,
        )
        assertEquals(0, cancelRes.replyCount)
        cancelChannel.unregister()
        assertEquals(HealthConnectWriteChannel.ERROR_UNREGISTERED, cancelRes.errorCode)
        assertEquals(1, cancelRes.replyCount)
    }

    @Test
    fun unregisterBeforeCoroutineStartsOnNonImmediateDispatcherStillRepliesOnMainDispatcher() {
        val activity = createActivity()
        val queuingMain = QueuingTestDispatcher()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, _ -> listOf("never-called") },
            mainDispatcher = queuingMain,
            ioDispatcher = queuingMain,
        )
        channel.register(NoopBinaryMessenger())

        val writeRes = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION, baseArgs()),
            writeRes,
        )
        val readRes = CapturingResult()
        channel.onMethodCall(
            MethodCall(HealthConnectWriteChannel.METHOD_READ_OWN_SESSION_PROVENANCE, mapOf("lookbackHours" to 24)),
            readRes,
        )
        // Neither coroutine has entered its try block yet; cancel immediately.
        assertEquals(0, writeRes.replyCount)
        assertEquals(0, readRes.replyCount)
        channel.unregister()

        // Replies must be dispatched onto mainDispatcher, not invoked synchronously off-dispatcher.
        assertEquals(0, writeRes.replyCount)
        assertEquals(0, readRes.replyCount)

        queuingMain.runAll()
        assertEquals(HealthConnectWriteChannel.ERROR_UNREGISTERED, writeRes.errorCode)
        assertEquals(1, writeRes.replyCount)
        assertEquals(HealthConnectWriteChannel.ERROR_UNREGISTERED, readRes.errorCode)
        assertEquals(1, readRes.replyCount)
    }

    @Test
    fun exerciseTypeMapCoversAdditionalHealthWorkoutActivityTypeKeys() {
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            HealthConnectWriteChannel.exerciseTypeMap["WALKING_TREADMILL"],
        )
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_FOOTBALL_AMERICAN,
            HealthConnectWriteChannel.exerciseTypeMap["AMERICAN_FOOTBALL"],
        )
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_FOOTBALL_AUSTRALIAN,
            HealthConnectWriteChannel.exerciseTypeMap["AUSTRALIAN_FOOTBALL"],
        )
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            HealthConnectWriteChannel.exerciseTypeMap["ARCHERY"],
        )
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_DANCING,
            HealthConnectWriteChannel.exerciseTypeMap["CARDIO_DANCE"],
        )
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            HealthConnectWriteChannel.exerciseTypeMap["CURLING"],
        )
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_ICE_HOCKEY,
            HealthConnectWriteChannel.exerciseTypeMap["HOCKEY"],
        )
        assertEquals(
            ExerciseSessionRecord.EXERCISE_TYPE_BOXING,
            HealthConnectWriteChannel.exerciseTypeMap["KICKBOXING"],
        )
    }

    @Test
    fun normalizesNegativeZeroAccuracyAltitudeAndSpeedWithoutThrowing() {
        val activity = createActivity()
        val inserted = mutableListOf<Record>()
        val channel = HealthConnectWriteChannel(
            context = activity,
            sdkIntProvider = { Build.VERSION_CODES.UPSIDE_DOWN_CAKE },
            sdkStatusProvider = { HealthConnectClient.SDK_AVAILABLE },
            grantedPermissionsProvider = { allWritePermissions },
            insertRecordsProvider = { _, records ->
                inserted.addAll(records)
                listOf("neg-zero-uuid")
            },
            mainDispatcher = Dispatchers.Unconfined,
            ioDispatcher = Dispatchers.Unconfined,
        )
        channel.register(NoopBinaryMessenger())

        val result = CapturingResult()
        channel.onMethodCall(
            MethodCall(
                HealthConnectWriteChannel.METHOD_WRITE_EXERCISE_SESSION,
                baseArgs(
                    mapOf(
                        "routePoints" to listOf(
                            mapOf(
                                "timeMs" to baseStartMs + 1000L,
                                "latitude" to -0.0,
                                "longitude" to 19.0402,
                                "horizontalAccuracyMeters" to -0.0,
                                "verticalAccuracyMeters" to -0.0,
                                "altitudeMeters" to -0.0,
                            ),
                            mapOf(
                                "timeMs" to baseStartMs + 2000L,
                                "latitude" to 47.4985,
                                "longitude" to -0.0,
                                "horizontalAccuracyMeters" to -0.0,
                                "verticalAccuracyMeters" to -0.0,
                                "altitudeMeters" to -0.0,
                            ),
                        ),
                        "speedSamples" to listOf(
                            mapOf("timeMs" to baseStartMs + 1000L, "metersPerSecond" to -0.0),
                            mapOf("timeMs" to baseStartMs + 2000L, "metersPerSecond" to 3.2),
                        ),
                    ),
                ),
            ),
            result,
        )

        assertTrue("Unexpected error: ${result.errorCode} ${result.errorMessage}", result.succeeded)
        assertEquals("neg-zero-uuid", result.value)

        val session = inserted.filterIsInstance<ExerciseSessionRecord>().single()
        val route = (session.exerciseRouteResult as ExerciseRouteResult.Data).exerciseRoute.route
        assertEquals(2, route.size)
        assertEquals(0, java.lang.Double.compare(0.0, route[0].latitude))
        assertEquals(0, java.lang.Double.compare(0.0, route[0].horizontalAccuracy!!.inMeters))
        assertEquals(0, java.lang.Double.compare(0.0, route[0].verticalAccuracy!!.inMeters))
        assertEquals(0, java.lang.Double.compare(0.0, route[0].altitude!!.inMeters))
        assertEquals(0, java.lang.Double.compare(0.0, route[1].longitude))

        val speedRecord = inserted.filterIsInstance<SpeedRecord>().single()
        assertEquals(2, speedRecord.samples.size)
        assertEquals(0, java.lang.Double.compare(0.0, speedRecord.samples[0].speed.inMetersPerSecond))
        channel.unregister()
    }

    private class QueuingTestDispatcher : CoroutineDispatcher() {
        private val queue = ArrayDeque<Runnable>()

        override fun isDispatchNeeded(context: CoroutineContext): Boolean = true

        override fun dispatch(context: CoroutineContext, block: Runnable) {
            queue.addLast(block)
        }

        fun runAll() {
            while (queue.isNotEmpty()) {
                queue.removeFirst().run()
            }
        }
    }

    private class CapturingResult : MethodChannel.Result {
        var value: Any? = null
        var succeeded = false
        var errorCode: String? = null
        var errorMessage: String? = null
        var replyCount = 0

        override fun success(result: Any?) {
            replyCount++
            value = result
            succeeded = true
        }

        override fun error(code: String, message: String?, details: Any?) {
            replyCount++
            errorCode = code
            errorMessage = message
        }

        override fun notImplemented() {
            replyCount++
            errorCode = "NOT_IMPLEMENTED"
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
