package com.aicon.strivara.activity

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ElevationFuserTest {
    @Test
    fun demOnlyReturnsDem() {
        val fuser = ElevationFuser()
        assertEquals(120.0, fuser.fuse(120.0, null, 999.0)!!, 0.001)
    }

    @Test
    fun demPlusBaroAnchorsThenTracksRelative() {
        val fuser = ElevationFuser()
        assertEquals(100.0, fuser.fuse(100.0, 50.0, null)!!, 0.001)
        // Baro rose 10 m; DEM still ~100 → fused 110
        assertEquals(110.0, fuser.fuse(101.0, 60.0, null)!!, 0.001)
    }

    @Test
    fun reanchorsWhenDemDivergesHard() {
        val fuser = ElevationFuser(reanchorThresholdMeters = 25.0)
        fuser.fuse(100.0, 50.0, null)
        // DEM jumps +40 while baro unchanged → re-anchor to DEM
        assertEquals(140.0, fuser.fuse(140.0, 50.0, null)!!, 0.001)
        assertEquals(145.0, fuser.fuse(141.0, 55.0, null)!!, 0.001)
    }

    @Test
    fun gpsPlusBaroWithoutDem() {
        val fuser = ElevationFuser()
        assertEquals(200.0, fuser.fuse(null, 10.0, 200.0)!!, 0.001)
        assertEquals(205.0, fuser.fuse(null, 15.0, 210.0)!!, 0.001)
    }

    @Test
    fun emptySourcesReturnNull() {
        assertNull(ElevationFuser().fuse(null, null, null))
    }

    @Test
    fun resetClearsAnchors() {
        val fuser = ElevationFuser()
        fuser.fuse(100.0, 50.0, null)
        fuser.reset()
        assertEquals(80.0, fuser.fuse(80.0, 10.0, null)!!, 0.001)
    }
}
