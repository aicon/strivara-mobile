package com.aicon.strivara.sensors

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test

class SensorMeasurementStoreTest {

    @Before
    fun setUp() {
        SensorMeasurementStore.clearAll()
    }

    @Test
    fun returnsFreshSampleWithinWindow() {
        val now = 1_000_000L
        SensorMeasurementStore.put(
            SensorMeasurementStore.Sample(
                kind = SensorMeasurementStore.KIND_HEART_RATE,
                value = 140,
                timestampEpochMs = now - 1_000L,
                deviceId = "AA:BB",
            ),
        )
        val fresh = SensorMeasurementStore.getFresh(
            SensorMeasurementStore.KIND_HEART_RATE,
            nowEpochMs = now,
            maxAgeMs = 10_000L,
        )
        assertEquals(140, fresh?.value)
        assertEquals("AA:BB", fresh?.deviceId)
    }

    @Test
    fun rejectsStaleSample() {
        val now = 1_000_000L
        SensorMeasurementStore.put(
            SensorMeasurementStore.Sample(
                kind = SensorMeasurementStore.KIND_HEART_RATE,
                value = 140,
                timestampEpochMs = now - 15_000L,
                deviceId = "AA:BB",
            ),
        )
        assertNull(
            SensorMeasurementStore.getFresh(
                SensorMeasurementStore.KIND_HEART_RATE,
                nowEpochMs = now,
                maxAgeMs = 10_000L,
            ),
        )
    }

    @Test
    fun clearDeviceRemovesOnlyThatDevice() {
        SensorMeasurementStore.put(
            SensorMeasurementStore.Sample(
                kind = SensorMeasurementStore.KIND_HEART_RATE,
                value = 120,
                timestampEpochMs = 1L,
                deviceId = "A",
            ),
        )
        SensorMeasurementStore.put(
            SensorMeasurementStore.Sample(
                kind = SensorMeasurementStore.KIND_POWER,
                value = 200,
                timestampEpochMs = 1L,
                deviceId = "B",
            ),
        )
        SensorMeasurementStore.clearDevice("A")
        assertNull(SensorMeasurementStore.get(SensorMeasurementStore.KIND_HEART_RATE))
        assertEquals(200, SensorMeasurementStore.get(SensorMeasurementStore.KIND_POWER)?.value)
    }
}
