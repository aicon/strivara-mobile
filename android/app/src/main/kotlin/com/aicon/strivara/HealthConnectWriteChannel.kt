package com.aicon.strivara

import android.content.Context
import android.os.Build
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseRouteResult
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.TotalCaloriesBurnedRecord
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Length
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Writes ExerciseSessionRecord into Health Connect with correct Metadata.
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
) : MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    fun register(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    fun unregister() {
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
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success("")
            return
        }
        val startMs = call.argument<Number>("startTimeMs")?.toLong()
        val endMs = call.argument<Number>("endTimeMs")?.toLong()
        val exerciseTypeKey = call.argument<String>("exerciseType")
        val title = call.argument<String>("title")
        val totalDistance = call.argument<Number>("totalDistanceMeters")?.toInt()
        val totalEnergy = call.argument<Number>("totalEnergyKilocalories")?.toInt()
        val activelyRecorded = call.argument<Boolean>("activelyRecorded") ?: true
        val clientRecordId = call.argument<String>("clientRecordId")?.trim()?.takeIf { it.isNotEmpty() }
        val clientRecordVersion =
            call.argument<Number>("clientRecordVersion")?.toLong() ?: 0L

        if (startMs == null || endMs == null || exerciseTypeKey.isNullOrBlank()) {
            result.error("ARGUMENT_ERROR", "Missing start/end/exerciseType", null)
            return
        }
        if (endMs <= startMs) {
            result.error("ARGUMENT_ERROR", "endTime must be after startTime", null)
            return
        }

        val exerciseType = exerciseTypeMap[exerciseTypeKey]
        if (exerciseType == null) {
            Log.w(TAG, "Unsupported exercise type: $exerciseTypeKey")
            result.success("")
            return
        }

        val availability = HealthConnectClient.getSdkStatus(context)
        if (availability != HealthConnectClient.SDK_AVAILABLE) {
            Log.w(TAG, "Health Connect unavailable: $availability")
            result.success("")
            return
        }

        scope.launch(Dispatchers.IO) {
            try {
                val client = HealthConnectClient.getOrCreate(context)
                val phone = Device(type = Device.TYPE_PHONE)
                fun buildMetadata(recordIdSuffix: String?): Metadata {
                    val recordId =
                        when {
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
                val records = mutableListOf<Record>(
                    ExerciseSessionRecord(
                        startTime = start,
                        startZoneOffset = null,
                        endTime = end,
                        endZoneOffset = null,
                        exerciseType = exerciseType,
                        title = title?.takeIf { it.isNotBlank() } ?: exerciseTypeKey,
                        metadata = buildMetadata(null),
                    ),
                )

                if (totalDistance != null && totalDistance > 0) {
                    records.add(
                        DistanceRecord(
                            startTime = start,
                            startZoneOffset = null,
                            endTime = end,
                            endZoneOffset = null,
                            distance = Length.meters(totalDistance.toDouble()),
                            metadata = buildMetadata("distance"),
                        ),
                    )
                }
                if (totalEnergy != null && totalEnergy > 0) {
                    records.add(
                        TotalCaloriesBurnedRecord(
                            startTime = start,
                            startZoneOffset = null,
                            endTime = end,
                            endZoneOffset = null,
                            energy = Energy.kilocalories(totalEnergy.toDouble()),
                            metadata = buildMetadata("calories"),
                        ),
                    )
                }

                val response = client.insertRecords(records)
                val uuid = response.recordIdsList.firstOrNull().orEmpty()
                Log.i(
                    TAG,
                    "Wrote exercise session uuid=$uuid type=$exerciseTypeKey " +
                        "activelyRecorded=$activelyRecorded title=$title",
                )
                withContext(Dispatchers.Main) { result.success(uuid) }
            } catch (error: SecurityException) {
                Log.w(TAG, "Missing HC write permission", error)
                withContext(Dispatchers.Main) { result.success("") }
            } catch (error: Exception) {
                Log.w(TAG, "Failed to write exercise session", error)
                withContext(Dispatchers.Main) { result.success("") }
            }
        }
    }

    /**
     * Reads back the newest Strivara-written exercise session so we can verify
     * [Metadata.dataOrigin] + [Metadata.recordingMethod] without guessing from
     * Google Fit Journal UI (which may omit HC package attribution).
     */
    private fun readOwnSessionProvenance(call: MethodCall, result: MethodChannel.Result) {
        val lookbackHours = call.argument<Number>("lookbackHours")?.toLong() ?: 24L
        val availability = HealthConnectClient.getSdkStatus(context)
        if (availability != HealthConnectClient.SDK_AVAILABLE) {
            result.success(null)
            return
        }
        scope.launch(Dispatchers.IO) {
            try {
                val client = HealthConnectClient.getOrCreate(context)
                val end = Instant.now()
                val start = end.minusSeconds(lookbackHours * 3600)
                val response =
                    client.readRecords(
                        ReadRecordsRequest(
                            recordType = ExerciseSessionRecord::class,
                            timeRangeFilter = TimeRangeFilter.between(start, end),
                        ),
                    )
                val ownPackage = context.packageName
                val own =
                    response.records
                        .filter { it.metadata.dataOrigin.packageName == ownPackage }
                        .maxByOrNull { it.startTime }
                val payload =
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
                Log.i(TAG, "Own session provenance: $payload")
                withContext(Dispatchers.Main) { result.success(payload) }
            } catch (error: Exception) {
                Log.w(TAG, "Failed to read own session provenance", error)
                withContext(Dispatchers.Main) { result.success(null) }
            }
        }
    }

    companion object {
        private const val TAG = "HealthConnectWrite"
        const val CHANNEL_NAME = "strivara/health_connect_write"
        const val METHOD_WRITE_EXERCISE_SESSION = "writeExerciseSession"
        const val METHOD_READ_OWN_SESSION_PROVENANCE = "readOwnSessionProvenance"

        // Mirrors health 13.3.2 HealthConstants.workoutTypeMap keys we send from Dart.
        private val exerciseTypeMap = mapOf(
            "WALKING" to ExerciseSessionRecord.EXERCISE_TYPE_WALKING,
            "RUNNING" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING,
            "RUNNING_TREADMILL" to ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL,
            "BIKING" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING,
            "BIKING_STATIONARY" to ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY,
            "HIKING" to ExerciseSessionRecord.EXERCISE_TYPE_HIKING,
            "SWIMMING_POOL" to ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL,
            "SWIMMING_OPEN_WATER" to ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER,
            "YOGA" to ExerciseSessionRecord.EXERCISE_TYPE_YOGA,
            "ROWING" to ExerciseSessionRecord.EXERCISE_TYPE_ROWING,
            "STRENGTH_TRAINING" to ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
            "HIGH_INTENSITY_INTERVAL_TRAINING" to
                ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING,
            "TENNIS" to ExerciseSessionRecord.EXERCISE_TYPE_TENNIS,
            "TABLE_TENNIS" to ExerciseSessionRecord.EXERCISE_TYPE_TABLE_TENNIS,
            "BADMINTON" to ExerciseSessionRecord.EXERCISE_TYPE_BADMINTON,
            "SQUASH" to ExerciseSessionRecord.EXERCISE_TYPE_SQUASH,
            "RACQUETBALL" to ExerciseSessionRecord.EXERCISE_TYPE_RACQUETBALL,
            "SKIING" to ExerciseSessionRecord.EXERCISE_TYPE_SKIING,
            "SNOWBOARDING" to ExerciseSessionRecord.EXERCISE_TYPE_SNOWBOARDING,
            "SKATING" to ExerciseSessionRecord.EXERCISE_TYPE_SKATING,
            "SOCCER" to ExerciseSessionRecord.EXERCISE_TYPE_SOCCER,
            // connect-client 1.2.0-alpha02 has no JUMP_ROPE; map to OTHER.
            "JUMP_ROPE" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "SNOWSHOEING" to ExerciseSessionRecord.EXERCISE_TYPE_SNOWSHOEING,
            "OTHER_WORKOUT" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
            "OTHER" to ExerciseSessionRecord.EXERCISE_TYPE_OTHER_WORKOUT,
        )
    }
}
