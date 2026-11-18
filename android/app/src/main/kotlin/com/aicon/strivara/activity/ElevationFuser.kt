package com.aicon.strivara.activity

import kotlin.math.abs

/**
 * Picks a track elevation from local DEM, barometer, and GPS altitude.
 *
 * Preference: DEM-anchored barometer delta → DEM alone → GPS-anchored
 * barometer delta → GPS altitude. Resets via [reset] at session start.
 */
class ElevationFuser(
    private val reanchorThresholdMeters: Double = DEFAULT_REANCHOR_METERS,
) {
    private var demAnchorMeters: Double? = null
    private var demBaroAnchorMeters: Double? = null
    private var gpsAnchorMeters: Double? = null
    private var gpsBaroAnchorMeters: Double? = null

    fun reset() {
        demAnchorMeters = null
        demBaroAnchorMeters = null
        gpsAnchorMeters = null
        gpsBaroAnchorMeters = null
    }

    /**
     * Fused elevation in metres, or `null` when every source is missing.
     *
     * @param demMeters local HGT sample (MSL), or null when tile/void missing
     * @param baroMeters pressure-derived height (arbitrary offset OK)
     * @param gpsMeters WGS84 GPS altitude when [Location.hasAltitude]
     */
    fun fuse(
        demMeters: Double?,
        baroMeters: Double?,
        gpsMeters: Double?,
    ): Double? {
        if (demMeters != null && baroMeters != null) {
            val dem0 = demAnchorMeters
            val baro0 = demBaroAnchorMeters
            if (dem0 == null || baro0 == null) {
                demAnchorMeters = demMeters
                demBaroAnchorMeters = baroMeters
                return demMeters
            }
            val fused = dem0 + (baroMeters - baro0)
            if (abs(fused - demMeters) > reanchorThresholdMeters) {
                demAnchorMeters = demMeters
                demBaroAnchorMeters = baroMeters
                return demMeters
            }
            return fused
        }

        if (demMeters != null) {
            return demMeters
        }

        if (baroMeters != null && gpsMeters != null) {
            val gps0 = gpsAnchorMeters
            val baro0 = gpsBaroAnchorMeters
            if (gps0 == null || baro0 == null) {
                gpsAnchorMeters = gpsMeters
                gpsBaroAnchorMeters = baroMeters
                return gpsMeters
            }
            return gps0 + (baroMeters - baro0)
        }

        return gpsMeters
    }

    companion object {
        const val DEFAULT_REANCHOR_METERS = 25.0
    }
}
