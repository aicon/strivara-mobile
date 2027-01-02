package com.aicon.strivara

import android.content.Context
import android.os.Build
import android.util.Log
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
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Length
import androidx.health.connect.client.units.Velocity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.coroutines.EmptyCoroutineContext
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Writes complete workout batches into Health Connect with correct Metadata.
 *
 * Bypasses the Flutter `health` 13.3.2 plugin's Android recordingMethod switch,
 * which treats Dart `active` (1) as [Metadata.manualEntry] and Dart `manual`
 * (3) as [Metadata.activelyRecorded]. Official HC constants are the opposite
 * (ACTIVE=1, MANUAL=3). Live phone GPS sessions use
 * [Metadata.activelyRecorded] + [Device.TYPE_PHONE]; readers show the HC heart
 * on map thumbnails (Fitbit / Google Health style).
 */
class HealthConnectWriteChannel(
    private val context: Context,
    private val sdkIntProvider: () -> Int = { Build.VERSION.SDK_INT },
    private val sdkStatusProvider: (Context) -> Int = { HealthConnectClient.getSdkStatus(it) },
    private val grantedPermissionsProvider: suspend (Context) -> Set<String> = { appContext ->
        HealthConnectClient.getOrCreate(appContext)
            .permissionController
            .getGrantedPermissions()
    },
    private val insertRecordsProvider: suspend (Context, List<Record>) -> List<String> =
        { appContext, records ->
            HealthConnectClient.getOrCreate(appContext)
                .insertRecords(records)
                .recordIdsList
        },
    private val readExerciseSessionsProvider:
        suspend (Context, Instant, Instant) -> List<ExerciseSessionRecord> =
        { appContext, start, end ->
            HealthConnectClient.getOrCreate(appContext)
                .readRecords(
                    ReadRecordsRequest(
                        recordType = ExerciseSessionRecord::class,
                        timeRangeFilter = TimeRangeFilter.between(start, end),
                    ),
                )
                .records
        },
    private val mainDispatcher: CoroutineDispatcher = Dispatchers.Main.immediate,
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
) : MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var scope: CoroutineScope? = null

    fun register(messenger: BinaryMessenger) {
        scope?.cancel()
        scope = CoroutineScope(SupervisorJob() + mainDispatcher)
        channel?.setMethodCallHandler(null)
        channel = MethodChannel(messenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    fun unregister() {
        scope?.cancel()
        scope = null
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_WRITE_EXERCISE_SESSION -> writeExerciseSession(call, result)
            METHOD_READ_OWN_SESSION_PROVENANCE -> readOwnSessionProvenance(call, result)
            else -> result.notImplemented()
        }
    }

    private fun writeExerciseSession(call: MethodCall, result: MethodChannel.Result) {
        val reply = SingleReplyResult(result, mainDispatcher)
        val activeScope = scope?.takeIf { it.isActive }
        if (activeScope == null) {
            reply.error(ERROR_UNREGISTERED, "HealthConnectWriteChannel is not registered")
            return
        }
        if (sdkIntProvider() < Build.VERSION_CODES.O) {
            reply.error(ERROR_UNSUPPORTED_API, "Health Connect requires Android 8.0 (API 26+)")
            return
        }

        val startMs = call.argument<Number>("startTimeMs")?.toLong()
        val endMs = call.argument<Number>("endTimeMs")?.toLong()
        val exerciseTypeKey = call.argument<String>("exerciseType")
        val title = call.argument<String>("title")
        val totalDistanceMeters = call.argument<Number>("totalDistanceMeters")?.toDouble()
        val totalEnergyKcal = call.argument<Number>("totalEnergyKilocalories")?.toDouble()
        val activeEnergyKcal = call.argument<Number>("activeEnergyKilocalories")?.toDouble()
        val stepsCount = call.argument<Number>("stepsCount")?.toLong()
        val startZoneOffsetSeconds = call.argument<Number>("startZoneOffsetSeconds")?.toInt()
        val endZoneOffsetSeconds = call.argument<Number>("endZoneOffsetSeconds")?.toInt()
        val activelyRecorded = call.argument<Boolean>("activelyRecorded") ?: true
        val clientRecordId =
            call.argument<String>("clientRecordId")?.trim()?.takeIf { it.isNotEmpty() }
        val clientRecordVersion =
            call.argument<Number>("clientRecordVersion")?.toLong() ?: 0L
        val rawRoutePoints = call.argument<List<*>>("routePoints")
        val rawHeartRateSamples = call.argument<List<*>>("heartRateSamples")
        val rawSpeedSamples = call.argument<List<*>>("speedSamples")

        if (startMs == null || endMs == null || exerciseTypeKey.isNullOrBlank()) {
            reply.error(ERROR_ARGUMENT_ERROR, "Missing start/end/exerciseType")
            return
        }
        if (endMs <= startMs) {
            reply.error(ERROR_ARGUMENT_ERROR, "endTime must be after startTime")
            return
        }

        val normalizedTypeKey = exerciseTypeKey.trim().uppercase(Locale.ROOT)
        val exerciseType = exerciseTypeMap[normalizedTypeKey]
        if (exerciseType == null) {
            Log.w(TAG, "Unsupported exercise type: $exerciseTypeKey")
            reply.error(ERROR_UNSUPPORTED_EXERCISE_TYPE, "Unsupported exercise type: $exerciseTypeKey")
            return
        }

        val appContext = context.applicationContext
        val availability = try {
            sdkStatusProvider(appContext)
        } catch (error: Exception) {
            Log.w(TAG, "Failed to check Health Connect SDK status", error)
            reply.error(ERROR_HC_UNAVAILABLE, "Health Connect SDK status check failed")
            return
        }
        if (availability != HealthConnectClient.SDK_AVAILABLE) {
            Log.w(TAG, "Health Connect unavailable: $availability")
            reply.error(ERROR_HC_UNAVAILABLE, "Health Connect unavailable: $availability")
            return
        }

        val job = activeScope.launch {
            try {
                val uuid = withContext(ioDispatcher) {
                    val granted = grantedPermissionsProvider(appContext)
                    if (!hasPermission(granted, PERMISSION_WRITE_EXERCISE)) {
                        throw PermissionDeniedException("Missing $PERMISSION_WRITE_EXERCISE")
                    }

                    val phone = Device(type = Device.TYPE_PHONE)
                    fun buildMetadata(recordIdSuffix: String?): Metadata {
                        val recordId = when {
                            clientRecordId == null -> null
                            recordIdSuffix == null -> clientRecordId
                            else -> "${clientRecordId}_$recordIdSuffix"
                        }
                        return if (activelyRecorded) {
                            if (recordId != null) {
                                Metadata.activelyRecorded(
                                    device = phone,
                                    clientRecordId = recordId,
                                    clientRecordVersion = clientRecordVersion,
                                )
                            } else {
                                Metadata.activelyRecorded(device = phone)
                            }
                        } else if (recordId != null) {
                            Metadata.manualEntry(
                                device = phone,
                                clientRecordId = recordId,
                                clientRecordVersion = clientRecordVersion,
                            )
                        } else {
                            Metadata.manualEntry()
                        }
                    }

                    val start = Instant.ofEpochMilli(startMs)
                    val end = Instant.ofEpochMilli(endMs)
                    val startOffset = resolveZoneOffset(startZoneOffsetSeconds, start)
                    val endOffset = resolveZoneOffset(endZoneOffsetSeconds, end)

                    val exerciseRoute = if (hasPermission(granted, PERMISSION_WRITE_EXERCISE_ROUTE)) {
                        parseExerciseRoute(rawRoutePoints, start, end)
                    } else {
                        null
                    }

                    val records = mutableListOf<Record>(
                        ExerciseSessionRecord(
                            startTime = start,
                            startZoneOffset = startOffset,
                            endTime = end,
                            endZoneOffset = endOffset,
                            metadata = buildMetadata(null),
                            exerciseType = exerciseType,
                            title = title?.takeIf { it.isNotBlank() } ?: exerciseTypeKey,
                            exerciseRoute = exerciseRoute,
                        ),
                    )

                    if (
                        hasPermission(granted, PERMISSION_WRITE_DISTANCE) &&
                        totalDistanceMeters != null &&
                        totalDistanceMeters.isFinite() &&
                        totalDistanceMeters > 0.0
                    ) {
                        records.add(
                            DistanceRecord(
                                startTime = start,
                                startZoneOffset = startOffset,
                                endTime = end,
                                endZoneOffset = endOffset,
                                distance = Length.meters(
                                    totalDistanceMeters.coerceAtMost(MAX_DISTANCE_METERS),
                                ),
                                metadata = buildMetadata("distance"),
                            ),
                        )
                    }

                    if (
                        hasPermission(granted, PERMISSION_WRITE_TOTAL_CALORIES_BURNED) &&
                        totalEnergyKcal != null &&
                        totalEnergyKcal.isFinite() &&
                        totalEnergyKcal > 0.0
                    ) {
                        records.add(
                            TotalCaloriesBurnedRecord(
                                startTime = start,
                                startZoneOffset = startOffset,
                                endTime = end,
                                endZoneOffset = endOffset,
                                energy = Energy.kilocalories(
                                    totalEnergyKcal.coerceAtMost(MAX_ENERGY_KILOCALORIES),
                                ),
                                metadata = buildMetadata("calories"),
                            ),
                        )
                    }

                    if (
                        hasPermission(granted, PERMISSION_WRITE_ACTIVE_CALORIES_BURNED) &&
                        activeEnergyKcal != null &&
                        activeEnergyKcal.isFinite() &&
                        activeEnergyKcal > 0.0
                    ) {
                        records.add(
                            ActiveCaloriesBurnedRecord(
                                startTime = start,
                                startZoneOffset = startOffset,
                                endTime = end,
                                endZoneOffset = endOffset,
                                energy = Energy.kilocalories(
                                    activeEnergyKcal.coerceAtMost(MAX_ENERGY_KILOCALORIES),
                                ),
                                metadata = buildMetadata("active_energy"),
                            ),
                        )
                    }

                    if (
                        hasPermission(granted, PERMISSION_WRITE_STEPS) &&
                        stepsCount != null &&
                        stepsCount > 0L
                    ) {
                        records.add(
                            StepsRecord(
                                startTime = start,
                                startZoneOffset = startOffset,
                                endTime = end,
                                endZoneOffset = endOffset,
                                count = stepsCount.coerceAtMost(MAX_STEPS_COUNT),
                                metadata = buildMetadata("steps"),
                            ),
                        )
                    }

                    if (hasPermission(granted, PERMISSION_WRITE_HEART_RATE)) {
                        val hrSamples = parseHeartRateSamples(rawHeartRateSamples, start, end)
                        hrSamples.chunked(SERIES_CHUNK_SIZE).forEachIndexed { index, chunk ->
                            val chunkStart = chunk.first().time
                            val chunkEnd = chunk.last().time
                            records.add(
                                HeartRateRecord(
                                    startTime = chunkStart,
                                    startZoneOffset = resolveZoneOffset(startZoneOffsetSeconds, chunkStart),
                                    endTime = chunkEnd,
                                    endZoneOffset = resolveZoneOffset(endZoneOffsetSeconds, chunkEnd),
                                    samples = chunk,
                                    metadata = buildMetadata("hr_$index"),
                                ),
                            )
                        }
                    }

                    if (hasPermission(granted, PERMISSION_WRITE_SPEED)) {
                        val speedSamples = parseSpeedSamples(rawSpeedSamples, start, end)
                        speedSamples.chunked(SERIES_CHUNK_SIZE).forEachIndexed { index, chunk ->
                            val chunkStart = chunk.first().time
                            val chunkEnd = chunk.last().time
                            records.add(
                                SpeedRecord(
                                    startTime = chunkStart,
                                    startZoneOffset = resolveZoneOffset(startZoneOffsetSeconds, chunkStart),
                                    endTime = chunkEnd,
                                    endZoneOffset = resolveZoneOffset(endZoneOffsetSeconds, chunkEnd),
                                    samples = chunk,
                                    metadata = buildMetadata("speed_$index"),
                                ),
                            )
                        }
                    }

                    var sessionUuid = ""
                    val batches = records.chunked(MAX_INSERT_BATCH_SIZE)
                    for ((batchIndex, batch) in batches.withIndex()) {
                        if (batchIndex == 0) {
                            val ids = insertRecordsProvider(appContext, batch)
                            sessionUuid = ids.firstOrNull().orEmpty()
                        } else {
                            try {
                                insertRecordsProvider(appContext, batch)
                            } catch (error: CancellationException) {
                                throw error
                            } catch (error: Exception) {
                                if (sessionUuid.isNotEmpty()) {
                                    Log.w(
                                        TAG,
                                        "Partial write: session uuid=$sessionUuid succeeded in batch 0, " +
                                            "but sample batch $batchIndex/${batches.size} failed",
                                        error,
                                    )
                                    break
                                } else {
                                    throw error
                                }
                            }
                        }
                    }
                    Log.i(
                        TAG,
                        "Wrote exercise session uuid=$sessionUuid type=$normalizedTypeKey " +
                            "records=${records.size} routePoints=${exerciseRoute?.route?.size ?: 0} " +
                            "activelyRecorded=$activelyRecorded",
                    )
                    sessionUuid
                }
                reply.success(uuid)
            } catch (error: CancellationException) {
                reply.error(ERROR_UNREGISTERED, "HealthConnectWriteChannel cancelled")
                throw error
            } catch (error: PermissionDeniedException) {
                Log.w(TAG, "Missing HC write permission: ${error.message}")
                reply.error(ERROR_PERMISSION_DENIED, error.message)
            } catch (error: SecurityException) {
                Log.w(TAG, "Missing HC write permission", error)
                reply.error(ERROR_PERMISSION_DENIED, error.message ?: "Missing Health Connect write permission")
            } catch (error: Exception) {
                Log.w(TAG, "Failed to write exercise session", error)
                reply.error(ERROR_WRITE_FAILED, error.message ?: "Failed to write exercise session")
            }
        }
        job.invokeOnCompletion { cause ->
            if (cause != null && !reply.isReplied) {
                reply.error(ERROR_UNREGISTERED, "HealthConnectWriteChannel cancelled")
            }
        }
    }

    /**
     * Reads back the newest Strivara-written exercise session so we can verify
     * [Metadata.dataOrigin] + [Metadata.recordingMethod] without guessing from
     * Google Fit Journal UI (which may omit HC package attribution).
     */
    private fun readOwnSessionProvenance(call: MethodCall, result: MethodChannel.Result) {
        val reply = SingleReplyResult(result, mainDispatcher)
        val activeScope = scope?.takeIf { it.isActive }
        if (activeScope == null) {
            reply.error(ERROR_UNREGISTERED, "HealthConnectWriteChannel is not registered")
            return
        }
        if (sdkIntProvider() < Build.VERSION_CODES.O) {
            reply.error(ERROR_UNSUPPORTED_API, "Health Connect requires Android 8.0 (API 26+)")
            return
        }

        val lookbackHours = call.argument<Number>("lookbackHours")?.toLong() ?: 24L
        if (lookbackHours <= 0L) {
            reply.error(ERROR_ARGUMENT_ERROR, "lookbackHours must be positive")
            return
        }

        val appContext = context.applicationContext
        val availability = try {
            sdkStatusProvider(appContext)
        } catch (error: Exception) {
            Log.w(TAG, "Failed to check Health Connect SDK status", error)
            reply.error(ERROR_HC_UNAVAILABLE, "Health Connect SDK status check failed")
            return
        }
        if (availability != HealthConnectClient.SDK_AVAILABLE) {
            reply.error(ERROR_HC_UNAVAILABLE, "Health Connect unavailable: $availability")
            return
        }

        val job = activeScope.launch {
            try {
                val payload = withContext(ioDispatcher) {
                    val end = Instant.now()
                    val start = end.minusSeconds(lookbackHours * 3600L)
                    val records = readExerciseSessionsProvider(appContext, start, end)
                    val ownPackage = appContext.packageName
                    val own = records
                        .filter { it.metadata.dataOrigin.packageName == ownPackage }
                        .maxByOrNull { it.startTime }
                    if (own == null) {
                        null
                    } else {
                        mapOf(
                            "packageName" to own.metadata.dataOrigin.packageName,
                            "recordingMethod" to own.metadata.recordingMethod,
                            "deviceType" to own.metadata.device?.type,
                            "clientRecordId" to own.metadata.clientRecordId,
                            "title" to (own.title ?: ""),
                            "startTimeMs" to own.startTime.toEpochMilli(),
                            "endTimeMs" to own.endTime.toEpochMilli(),
                            "hasRoute" to (own.exerciseRouteResult is ExerciseRouteResult.Data),
                        )
                    }
                }
                Log.i(TAG, "Own session provenance: $payload")
                reply.success(payload)
            } catch (error: CancellationException) {
                reply.error(ERROR_UNREGISTERED, "HealthConnectWriteChannel cancelled")
                throw error
            } catch (error: SecurityException) {
                Log.w(TAG, "Missing HC read permission", error)
                reply.error(ERROR_PERMISSION_DENIED, error.message ?: "Missing Health Connect read permission")
            } catch (error: Exception) {
                Log.w(TAG, "Failed to read own session provenance", error)
                reply.error(ERROR_READ_FAILED, error.message ?: "Failed to read own session provenance")
            }
        }
        job.invokeOnCompletion { cause ->
            if (cause != null && !reply.isReplied) {
                reply.error(ERROR_UNREGISTERED, "HealthConnectWriteChannel cancelled")
            }
        }
    }

    private fun hasPermission(granted: Set<String>, permission: String): Boolean {
        return granted.contains(permission) ||
            granted.contains("$HEALTH_PERMISSION_PREFIX$permission")
    }

    private fun resolveZoneOffset(offsetSeconds: Int?, instant: Instant): ZoneOffset {
        if (offsetSeconds != null && offsetSeconds in MIN_ZONE_OFFSET_SECONDS..MAX_ZONE_OFFSET_SECONDS) {
            return ZoneOffset.ofTotalSeconds(offsetSeconds)
        }
        return ZoneId.systemDefault().rules.getOffset(instant)
    }

    private fun clampInstant(value: Instant, start: Instant, end: Instant): Instant {
        return when {
            value.isBefore(start) -> start
            value.isAfter(end) -> end
            else -> value
        }
    }

    private fun Double.normalizeZero(): Double = if (this == 0.0) 0.0 else this

    private fun parseExerciseRoute(
        rawPoints: List<*>?,
        start: Instant,
        end: Instant,
    ): ExerciseRoute? {
        if (rawPoints.isNullOrEmpty()) return null
        // Health Connect ExerciseSessionRecord requires route timestamps to be
        // strictly before endTime (startTime <= location.time < endTime), and
        // ExerciseRoute requires strictly increasing timestamps across points.
        val maxRouteTime = end.minusMillis(1)
        if (!maxRouteTime.isAfter(start)) return null
        val parsed = ArrayList<ExerciseRoute.Location>(rawPoints.size)
        for (item in rawPoints) {
            val map = item as? Map<*, *> ?: continue
            val timeMs = (map["timeMs"] as? Number)?.toLong() ?: continue
            val lat = (map["latitude"] as? Number)?.toDouble()?.normalizeZero() ?: continue
            val lon = (map["longitude"] as? Number)?.toDouble()?.normalizeZero() ?: continue
            if (!lat.isFinite() || !lon.isFinite()) continue
            if (lat !in -90.0..90.0 || lon !in -180.0..180.0) continue
            if (lat == 0.0 && lon == 0.0) continue

            val hAcc = (map["horizontalAccuracyMeters"] as? Number)
                ?.toDouble()
                ?.takeIf { it.isFinite() && it >= 0.0 }
                ?.let { Length.meters(it.normalizeZero()) }
            val vAcc = (map["verticalAccuracyMeters"] as? Number)
                ?.toDouble()
                ?.takeIf { it.isFinite() && it >= 0.0 }
                ?.let { Length.meters(it.normalizeZero()) }
            val alt = (map["altitudeMeters"] as? Number)
                ?.toDouble()
                ?.takeIf { it.isFinite() }
                ?.let { Length.meters(it.normalizeZero()) }

            val clampedTime = clampInstant(Instant.ofEpochMilli(timeMs), start, maxRouteTime)
            parsed.add(
                ExerciseRoute.Location(
                    time = clampedTime,
                    latitude = lat,
                    longitude = lon,
                    horizontalAccuracy = hAcc,
                    verticalAccuracy = vAcc,
                    altitude = alt,
                ),
            )
        }
        if (parsed.size < 2) return null
        parsed.sortBy { it.time }
        val deduped = ArrayList<ExerciseRoute.Location>(parsed.size)
        for (location in parsed) {
            if (deduped.isEmpty() || location.time.isAfter(deduped.last().time)) {
                deduped.add(location)
            }
        }
        if (deduped.size < 2) return null
        val decimated = decimateRouteLocations(deduped, MAX_ROUTE_POINTS)
        return ExerciseRoute(decimated)
    }

    private fun decimateRouteLocations(
        locations: List<ExerciseRoute.Location>,
        maxPoints: Int,
    ): List<ExerciseRoute.Location> {
        if (locations.size <= maxPoints) return locations
        val result = ArrayList<ExerciseRoute.Location>(maxPoints)
        val lastIndex = locations.size - 1
        val lastSlot = maxPoints - 1
        for (i in 0 until maxPoints) {
            val sourceIndex = ((i.toLong() * lastIndex) / lastSlot).toInt()
            result.add(locations[sourceIndex])
        }
        return result
    }

    private fun parseHeartRateSamples(
        rawSamples: List<*>?,
        start: Instant,
        end: Instant,
    ): List<HeartRateRecord.Sample> {
        if (rawSamples.isNullOrEmpty()) return emptyList()
        val parsed = ArrayList<HeartRateRecord.Sample>(rawSamples.size)
        for (item in rawSamples) {
            val map = item as? Map<*, *> ?: continue
            val timeMs = (map["timeMs"] as? Number)?.toLong() ?: continue
            val bpm = (map["beatsPerMinute"] as? Number)?.toLong() ?: continue
            if (bpm !in MIN_HEART_RATE_BPM..MAX_HEART_RATE_BPM) continue
            val clampedTime = clampInstant(Instant.ofEpochMilli(timeMs), start, end)
            parsed.add(HeartRateRecord.Sample(time = clampedTime, beatsPerMinute = bpm))
        }
        parsed.sortBy { it.time }
        return parsed
    }

    private fun parseSpeedSamples(
        rawSamples: List<*>?,
        start: Instant,
        end: Instant,
    ): List<SpeedRecord.Sample> {
        if (rawSamples.isNullOrEmpty()) return emptyList()
        val parsed = ArrayList<SpeedRecord.Sample>(rawSamples.size)
        for (item in rawSamples) {
            val map = item as? Map<*, *> ?: continue
            val timeMs = (map["timeMs"] as? Number)?.toLong() ?: continue
            val mps = (map["metersPerSecond"] as? Number)?.toDouble() ?: continue
            if (!mps.isFinite() || mps < 0.0 || mps > MAX_SPEED_MPS) continue
            val clampedTime = clampInstant(Instant.ofEpochMilli(timeMs), start, end)
            parsed.add(
                SpeedRecord.Sample(
                    time = clampedTime,
                    speed = Velocity.metersPerSecond(mps.normalizeZero()),
                ),
            )
        }
        parsed.sortBy { it.time }
        return parsed
    }

    private class PermissionDeniedException(message: String) : Exception(message)

    private class SingleReplyResult(
        private val delegate: MethodChannel.Result,
        private val mainDispatcher: CoroutineDispatcher,
    ) {
        private val replied = AtomicBoolean(false)

        val isReplied: Boolean
            get() = replied.get()

        fun success(value: Any?) {
            if (replied.compareAndSet(false, true)) {
                runOnMain { delegate.success(value) }
            }
        }

        fun error(code: String, message: String?, details: Any? = null) {
            if (replied.compareAndSet(false, true)) {
                runOnMain { delegate.error(code, message, details) }
            }
        }

        private fun runOnMain(block: () -> Unit) {
            if (mainDispatcher.isDispatchNeeded(EmptyCoroutineContext)) {
                mainDispatcher.dispatch(EmptyCoroutineContext, Runnable { block() })
            } else {
                block()
            }
        }
    }

    companion object {
        private const val TAG = "HealthConnectWrite"
        const val CHANNEL_NAME = "strivara/health_connect_write"
        const val METHOD_WRITE_EXERCISE_SESSION = "writeExerciseSession"
        const val METHOD_READ_OWN_SESSION_PROVENANCE = "readOwnSessionProvenance"

        const val ERROR_UNREGISTERED = "UNREGISTERED"
        const val ERROR_ARGUMENT_ERROR = "ARGUMENT_ERROR"
        const val ERROR_UNSUPPORTED_EXERCISE_TYPE = "UNSUPPORTED_EXERCISE_TYPE"
        const val ERROR_UNSUPPORTED_API = "UNSUPPORTED_API"
        const val ERROR_HC_UNAVAILABLE = "HC_UNAVAILABLE"
        const val ERROR_PERMISSION_DENIED = "PERMISSION_DENIED"
        const val ERROR_WRITE_FAILED = "WRITE_FAILED"
        const val ERROR_READ_FAILED = "READ_FAILED"

        private const val HEALTH_PERMISSION_PREFIX = "android.permission.health."
        const val PERMISSION_WRITE_EXERCISE = "android.permission.health.WRITE_EXERCISE"
        const val PERMISSION_WRITE_EXERCISE_ROUTE = "android.permission.health.WRITE_EXERCISE_ROUTE"
        const val PERMISSION_WRITE_DISTANCE = "android.permission.health.WRITE_DISTANCE"
        const val PERMISSION_WRITE_TOTAL_CALORIES_BURNED =
            "android.permission.health.WRITE_TOTAL_CALORIES_BURNED"
        const val PERMISSION_WRITE_ACTIVE_CALORIES_BURNED =
            "android.permission.health.WRITE_ACTIVE_CALORIES_BURNED"
        const val PERMISSION_WRITE_STEPS = "android.permission.health.WRITE_STEPS"
        const val PERMISSION_WRITE_HEART_RATE = "android.permission.health.WRITE_HEART_RATE"
        const val PERMISSION_WRITE_SPEED = "android.permission.health.WRITE_SPEED"

        const val MAX_ROUTE_POINTS = 3600
        const val SERIES_CHUNK_SIZE = 500
        const val MAX_INSERT_BATCH_SIZE = 1000

        private const val MIN_ZONE_OFFSET_SECONDS = -64800
        private const val MAX_ZONE_OFFSET_SECONDS = 64800
        private const val MIN_HEART_RATE_BPM = 1L
        private const val MAX_HEART_RATE_BPM = 300L
        private const val MAX_STEPS_COUNT = 1_000_000L
        private const val MAX_SPEED_MPS = 1_000_000.0
        private const val MAX_DISTANCE_METERS = 1_000_000.0
        private const val MAX_ENERGY_KILOCALORIES = 1_000_000.0

        // Complete mapping covering health plugin HealthWorkoutActivityType names,
        // Strivara ActivityType / HealthWorkoutType keys, and connect-client 1.2.0-alpha02 types.
        internal val exerciseTypeMap = mapOf(
            // Walking & hiking
            "WALKING" to ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            "WALK" to ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            "INDOOR_WALK" to ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            "WALKING_TREADMILL" to ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            "HIKING" to ExerciseSessionRecord.EXERCISE_TYPE_HIKING,
            "HIKE" to ExerciseSessionRecord.EXERCISE_TYPE_HIKING,
            // Running
            "RUNNING" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            "RUN" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            "TRAIL_RUN" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            "VIRTUAL_RUN" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            "TRACK_RUN" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            "RUNNING_TREADMILL" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL,
            "TREADMILL" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL,
            // Cycling
            "BIKING" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "CYCLING" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "GRAVEL_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "MTB_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "VIRTUAL_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "COMMUTING_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "MIXED_SURFACE_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "EBIKE_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "EBIKE_MOUNTAIN_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "BIKING_STATIONARY" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY,
            "INDOOR_RIDE" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY,
            // Water sports
            "SWIMMING_POOL" to ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
            "LAP_SWIMMING" to ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
            "SWIMMING" to ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
            "SWIMMING_OPEN_WATER" to ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER,
            "OPEN_WATER_SWIMMING" to ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER,
            "ROWING" to ExerciseSessionRecord.EXERCISE_TYPE_ROWING,
            "ROWING_MACHINE" to ExerciseSessionRecord.EXERCISE_TYPE_ROWING_MACHINE,
            "PADDLING" to ExerciseSessionRecord.EXERCISE_TYPE_PADDLING,
            "PADDLE_SPORTS" to ExerciseSessionRecord.EXERCISE_TYPE_PADDLING,
            "KAYAKING" to ExerciseSessionRecord.EXERCISE_TYPE_PADDLING,
            "STAND_UP_PADDLING" to ExerciseSessionRecord.EXERCISE_TYPE_PADDLING,
            "SURFING" to ExerciseSessionRecord.EXERCISE_TYPE_SURFING,
            "SURF" to ExerciseSessionRecord.EXERCISE_TYPE_SURFING,
            "WINDSURF" to ExerciseSessionRecord.EXERCISE_TYPE_SURFING,
            "SAILING" to ExerciseSessionRecord.EXERCISE_TYPE_SAILING,
            "SCUBA_DIVING" to ExerciseSessionRecord.EXERCISE_TYPE_SCUBA_DIVING,
            "WATER_POLO" to ExerciseSessionRecord.EXERCISE_TYPE_WATER_POLO,
            // Fitness & strength
            "YOGA" to ExerciseSessionRecord.EXERCISE_TYPE_YOGA,
            "PILATES" to ExerciseSessionRecord.EXERCISE_TYPE_PILATES,
            "STRETCHING" to ExerciseSessionRecord.EXERCISE_TYPE_STRETCHING,
            "GUIDED_BREATHING" to ExerciseSessionRecord.EXERCISE_TYPE_GUIDED_BREATHING,
            "STRENGTH_TRAINING" to ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
            "TRADITIONAL_STRENGTH_TRAINING" to ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
            "CROSSFIT" to ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
            "WEIGHTLIFTING" to ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING,
            "CALISTHENICS" to ExerciseSessionRecord.EXERCISE_TYPE_CALISTHENICS,
            "BOOT_CAMP" to ExerciseSessionRecord.EXERCISE_TYPE_BOOT_CAMP,
            "HIGH_INTENSITY_INTERVAL_TRAINING" to
                ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING,
            "HIIT" to ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING,
            "CARDIO_TRAINING" to
                ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING,
            "ELLIPTICAL" to ExerciseSessionRecord.EXERCISE_TYPE_ELLIPTICAL,
            "EXERCISE_CLASS" to ExerciseSessionRecord.EXERCISE_TYPE_EXERCISE_CLASS,
            "STAIR_CLIMBING" to ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING,
            "STAIR_CLIMBING_MACHINE" to ExerciseSessionRecord.EXERCISE_TYPE_STAIR_CLIMBING_MACHINE,
            "DANCING" to ExerciseSessionRecord.EXERCISE_TYPE_DANCING,
            "CARDIO_DANCE" to ExerciseSessionRecord.EXERCISE_TYPE_DANCING,
            "GYMNASTICS" to ExerciseSessionRecord.EXERCISE_TYPE_GYMNASTICS,
            "BOXING" to ExerciseSessionRecord.EXERCISE_TYPE_BOXING,
            "KICKBOXING" to ExerciseSessionRecord.EXERCISE_TYPE_BOXING,
            "MARTIAL_ARTS" to ExerciseSessionRecord.EXERCISE_TYPE_MARTIAL_ARTS,
            "FENCING" to ExerciseSessionRecord.EXERCISE_TYPE_FENCING,
            "ROCK_CLIMBING" to ExerciseSessionRecord.EXERCISE_TYPE_ROCK_CLIMBING,
            // Racquet & ball sports
            "TENNIS" to ExerciseSessionRecord.EXERCISE_TYPE_TENNIS,
            "PADEL" to ExerciseSessionRecord.EXERCISE_TYPE_TENNIS,
            "PICKLEBALL" to ExerciseSessionRecord.EXERCISE_TYPE_TENNIS,
            "TABLE_TENNIS" to ExerciseSessionRecord.EXERCISE_TYPE_TABLE_TENNIS,
            "BADMINTON" to ExerciseSessionRecord.EXERCISE_TYPE_BADMINTON,
            "SQUASH" to ExerciseSessionRecord.EXERCISE_TYPE_SQUASH,
            "RACQUETBALL" to ExerciseSessionRecord.EXERCISE_TYPE_RACQUETBALL,
            "SOCCER" to ExerciseSessionRecord.EXERCISE_TYPE_SOCCER,
            "BASKETBALL" to ExerciseSessionRecord.EXERCISE_TYPE_BASKETBALL,
            "VOLLEYBALL" to ExerciseSessionRecord.EXERCISE_TYPE_VOLLEYBALL,
            "HANDBALL" to ExerciseSessionRecord.EXERCISE_TYPE_HANDBALL,
            "BASEBALL" to ExerciseSessionRecord.EXERCISE_TYPE_BASEBALL,
            "SOFTBALL" to ExerciseSessionRecord.EXERCISE_TYPE_SOFTBALL,
            "CRICKET" to ExerciseSessionRecord.EXERCISE_TYPE_CRICKET,
            "RUGBY" to ExerciseSessionRecord.EXERCISE_TYPE_RUGBY,
            "FOOTBALL_AMERICAN" to ExerciseSessionRecord.EXERCISE_TYPE_FOOTBALL_AMERICAN,
            "AMERICAN_FOOTBALL" to ExerciseSessionRecord.EXERCISE_TYPE_FOOTBALL_AMERICAN,
            "FOOTBALL_AUSTRALIAN" to ExerciseSessionRecord.EXERCISE_TYPE_FOOTBALL_AUSTRALIAN,
            "AUSTRALIAN_FOOTBALL" to ExerciseSessionRecord.EXERCISE_TYPE_FOOTBALL_AUSTRALIAN,
            "GOLF" to ExerciseSessionRecord.EXERCISE_TYPE_GOLF,
            "FRISBEE_DISC" to ExerciseSessionRecord.EXERCISE_TYPE_FRISBEE_DISC,
            // Winter & skating
            "SKIING" to ExerciseSessionRecord.EXERCISE_TYPE_SKIING,
            "DOWNHILL_SKIING" to ExerciseSessionRecord.EXERCISE_TYPE_SKIING,
            "ALPINE_SKI" to ExerciseSessionRecord.EXERCISE_TYPE_SKIING,
            "CROSS_COUNTRY_SKIING" to ExerciseSessionRecord.EXERCISE_TYPE_SKIING,
            "NORDIC_SKI" to ExerciseSessionRecord.EXERCISE_TYPE_SKIING,
            "SNOWBOARDING" to ExerciseSessionRecord.EXERCISE_TYPE_SNOWBOARDING,
            "SNOWBOARD" to ExerciseSessionRecord.EXERCISE_TYPE_SNOWBOARDING,
            "SNOWSHOEING" to ExerciseSessionRecord.EXERCISE_TYPE_SNOWSHOEING,
            "SNOW_SHOEING" to ExerciseSessionRecord.EXERCISE_TYPE_SNOWSHOEING,
            "SKATING" to ExerciseSessionRecord.EXERCISE_TYPE_SKATING,
            "INLINE_SKATING" to ExerciseSessionRecord.EXERCISE_TYPE_SKATING,
            "ICE_SKATING" to ExerciseSessionRecord.EXERCISE_TYPE_ICE_SKATING,
            "ICE_SKATE" to ExerciseSessionRecord.EXERCISE_TYPE_ICE_SKATING,
            "ICE_HOCKEY" to ExerciseSessionRecord.EXERCISE_TYPE_ICE_HOCKEY,
            "HOCKEY" to ExerciseSessionRecord.EXERCISE_TYPE_ICE_HOCKEY,
            "ROLLER_HOCKEY" to ExerciseSessionRecord.EXERCISE_TYPE_ROLLER_HOCKEY,
            // Other / fallback
            "PARAGLIDING" to ExerciseSessionRecord.EXERCISE_TYPE_PARAGLIDING,
            "WHEELCHAIR" to ExerciseSessionRecord.EXERCISE_TYPE_WHEELCHAIR,
            // connect-client 1.2.0-alpha02 has no ARCHERY/CURLING/JUMP_ROPE; map to OTHER.
            "ARCHERY" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "CURLING" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "JUMP_ROPE" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "TRANSITION" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "WORKOUT" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "OTHER_WORKOUT" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "OTHER" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
        )
    }
}
