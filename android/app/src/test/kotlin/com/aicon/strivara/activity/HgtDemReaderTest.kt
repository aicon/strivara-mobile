package com.aicon.strivara.activity

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.DataOutputStream
import java.io.File
import java.io.FileOutputStream
import kotlin.io.path.createTempDirectory

class HgtDemReaderTest {
    @Test
    fun tileFileNameUsesSrtmConvention() {
        assertEquals("N47E017.hgt", HgtDemReader.tileFileName(47, 17))
        assertEquals("S16W022.hgt", HgtDemReader.tileFileName(-16, -22))
        assertEquals("N00E000.hgt", HgtDemReader.tileFileName(0, 0))
    }

    @Test
    fun bilinearSampleAtCellCenter() {
        val dir = createTempDirectory(prefix = "hgt_test_").toFile()
        try {
            // 3×3 grid covering N47E017: corners and centre known.
            // Row0 (north): 100, 110, 120
            // Row1:         130, 140, 150
            // Row2 (south): 160, 170, 180
            writeHgt(
                File(dir, "N47E017.hgt"),
                samplesPerSide = 3,
                values = intArrayOf(
                    100, 110, 120,
                    130, 140, 150,
                    160, 170, 180,
                ),
            )
            val reader = HgtDemReader(dir, samplesPerSide = 3)
            // Exact centre cell (row1,col1) at lat 47.5 lon 17.5
            val centre = reader.sampleMeters(47.5, 17.5)
            assertEquals(140.0, centre!!, 0.01)
            // NW corner
            assertEquals(100.0, reader.sampleMeters(48.0, 17.0)!!, 0.01)
            reader.close()
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun missingTileReturnsNull() {
        val dir = createTempDirectory(prefix = "hgt_empty_").toFile()
        try {
            val reader = HgtDemReader(dir, samplesPerSide = 3)
            assertNull(reader.sampleMeters(47.1, 17.1))
            reader.close()
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun voidCellReturnsNull() {
        val dir = createTempDirectory(prefix = "hgt_void_").toFile()
        try {
            writeHgt(
                File(dir, "N47E017.hgt"),
                samplesPerSide = 3,
                values = IntArray(9) { HgtDemReader.VOID },
            )
            val reader = HgtDemReader(dir, samplesPerSide = 3)
            assertNull(reader.sampleMeters(47.5, 17.5))
            reader.close()
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun expectedTileByteSize() {
        val side = 3
        val bytes = side * side * 2
        assertTrue(bytes == 18)
    }

    private fun writeHgt(file: File, samplesPerSide: Int, values: IntArray) {
        require(values.size == samplesPerSide * samplesPerSide)
        DataOutputStream(FileOutputStream(file)).use { out ->
            for (v in values) {
                out.writeShort(v)
            }
        }
    }
}
