package com.aicon.strivara.sensors

import androidx.annotation.VisibleForTesting

/**
 * Process-local latest sensor readings shared by [SensorBleService] (writer),
 * Flutter (via EventChannel), and [com.aicon.strivara.activity.ActivityRecorderService]
 * (reader on each GPS fix).
 *
 * Stale samples must not be stamped onto activities: callers use [getFresh].
 */
object SensorMeasurementStore {
    const val KIND_HEART_RATE = "heartRate"
    const val KIND_POWER = "power"
    const val KIND_CADENCE = "cadence"

    /** Default freshness window; aligns with Dart SensorReadingBuffer (10s). */
    const val DEFAULT_MAX_AGE_MS = 10_000L

    data class Sample(
        val kind: String,
        val value: Int,
        val timestampEpochMs: Long,
        val deviceId: String,
    )

    private val lock = Any()
    private val byKind = LinkedHashMap<String, Sample>()

    fun put(sample: Sample) {
        require(sample.value >= 0) { "sensor value must be non-negative" }
        require(sample.deviceId.isNotEmpty()) { "deviceId required" }
        require(sample.kind.isNotEmpty()) { "kind required" }
        synchronized(lock) {
            byKind[sample.kind] = sample
        }
    }

    /**
     * Returns the latest sample for [kind] when it is no older than [maxAgeMs]
     * relative to [nowEpochMs]; otherwise `null`.
     */
    fun getFresh(
        kind: String,
        nowEpochMs: Long = System.currentTimeMillis(),
        maxAgeMs: Long = DEFAULT_MAX_AGE_MS,
    ): Sample? {
        synchronized(lock) {
            val sample = byKind[kind] ?: return null
            if (nowEpochMs - sample.timestampEpochMs > maxAgeMs) {
                return null
            }
            return sample
        }
    }

    fun get(kind: String): Sample? = synchronized(lock) { byKind[kind] }

    fun clearDevice(deviceId: String) {
        synchronized(lock) {
            val keys = byKind.filterValues { it.deviceId == deviceId }.keys.toList()
            for (key in keys) {
                byKind.remove(key)
            }
        }
    }

    fun clearKind(kind: String) {
        synchronized(lock) {
            byKind.remove(kind)
        }
    }

    @VisibleForTesting
    fun clearAll() {
        synchronized(lock) {
            byKind.clear()
        }
    }

    fun snapshot(): List<Sample> = synchronized(lock) { byKind.values.toList() }

    fun isEmpty(): Boolean = synchronized(lock) { byKind.isEmpty() }
}
