package com.aicon.strivara.activity

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager

/**
 * Listens to [Sensor.TYPE_PRESSURE] and exposes ISA altitude metres.
 *
 * Optional hardware — [start] is a no-op when the device has no barometer.
 */
class BarometerTracker(
    context: Context,
) : SensorEventListener {
    private val sensorManager =
        context.applicationContext.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val pressureSensor: Sensor? =
        sensorManager?.getDefaultSensor(Sensor.TYPE_PRESSURE)

    @Volatile
    private var lastPressureHpa: Float? = null

    val isAvailable: Boolean
        get() = pressureSensor != null

    /** Latest pressure-derived altitude, or null before the first sample. */
    fun altitudeMeters(): Double? {
        val pressure = lastPressureHpa ?: return null
        val manager = sensorManager ?: return null
        return SensorManager.getAltitude(
            SensorManager.PRESSURE_STANDARD_ATMOSPHERE,
            pressure,
        ).toDouble()
    }

    fun start() {
        val manager = sensorManager ?: return
        val sensor = pressureSensor ?: return
        manager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL)
    }

    fun stop() {
        sensorManager?.unregisterListener(this)
        lastPressureHpa = null
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null || event.sensor.type != Sensor.TYPE_PRESSURE) return
        if (event.values.isEmpty()) return
        val hpa = event.values[0]
        if (!hpa.isFinite()) return
        lastPressureHpa = hpa
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // Unused — fusion tolerates noisy pressure.
    }
}
