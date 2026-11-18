package com.aicon.strivara.activity

import androidx.annotation.VisibleForTesting
import java.io.File
import java.io.RandomAccessFile
import kotlin.math.floor

/**
 * Offline SRTM3 `.hgt` sampler (1° tiles, 1201×1201 int16 BE).
 *
 * Looks for tiles under one or more root directories (e.g. app files
 * `dem/hgt`). Never hits the network. Returns `null` for missing tiles,
 * void cells (−32768), or coordinates outside a readable sample.
 */
class HgtDemReader(
    private val tileRoots: List<File>,
    private val samplesPerSide: Int = SRTM3_SAMPLES,
) {
    constructor(tileRoot: File, samplesPerSide: Int = SRTM3_SAMPLES) : this(
        listOf(tileRoot),
        samplesPerSide,
    )

    /**
     * Bilinear elevation in metres above the DEM vertical datum (SRTM ≈ MSL),
     * or `null` when no local tile / void covers [latitude]/[longitude].
     */
    fun sampleMeters(latitude: Double, longitude: Double): Double? {
        if (!latitude.isFinite() || !longitude.isFinite()) return null
        if (latitude < -90.0 || latitude > 90.0) return null
        if (longitude < -180.0 || longitude > 180.0) return null

        // Integer parallels/meridians are shared by two 1° tiles. Prefer the
        // northern/eastern tile when present; if that file is missing (common
        // at pack edges), fall back to the southern/western neighbour's edge.
        var lat0 = floor(latitude).toInt()
        var lon0 = floor(longitude).toInt()
        var tile = openTile(lat0, lon0)
        if (tile == null && latitude == lat0.toDouble() && lat0 > -90) {
            lat0 -= 1
            tile = openTile(lat0, lon0)
        }
        if (tile == null && longitude == lon0.toDouble() && lon0 > -180) {
            lon0 -= 1
            tile = openTile(lat0, lon0)
        }
        if (tile == null) return null

        val side = tile.samplesPerSide
        val rowF = (lat0 + 1 - latitude) * (side - 1)
        val colF = (longitude - lon0) * (side - 1)
        val row0 = floor(rowF).toInt().coerceIn(0, side - 2)
        val col0 = floor(colF).toInt().coerceIn(0, side - 2)
        val row1 = row0 + 1
        val col1 = col0 + 1
        val fy = rowF - row0
        val fx = colF - col0

        val z00 = tile.read(row0, col0) ?: return null
        val z10 = tile.read(row0, col1) ?: return null
        val z01 = tile.read(row1, col0) ?: return null
        val z11 = tile.read(row1, col1) ?: return null

        val z0 = z00 * (1 - fx) + z10 * fx
        val z1 = z01 * (1 - fx) + z11 * fx
        return z0 * (1 - fy) + z1 * fy
    }

    fun close() {
        openTiles.values.forEach { it.closeQuietly() }
        openTiles.clear()
    }

    private val openTiles = LinkedHashMap<String, TileHandle>(8, 0.75f, true)

    private fun openTile(latFloor: Int, lonFloor: Int): TileHandle? {
        val name = tileFileName(latFloor, lonFloor)
        openTiles[name]?.let { return it }
        val file = tileRoots.asSequence()
            .map { File(it, name) }
            .firstOrNull { it.isFile }
            ?: return null
        val detected = samplesPerSideForFile(file)
        val grid = when {
            detected != null && samplesPerSide == SRTM3_SAMPLES -> detected
            detected != null && detected == samplesPerSide -> detected
            // Synthetic unit-test grids (e.g. 3×3) with an explicit side.
            samplesPerSide != SRTM3_SAMPLES &&
                file.length() >= samplesPerSide.toLong() * samplesPerSide * 2 ->
                samplesPerSide
            else -> return null
        }
        val handle = TileHandle(RandomAccessFile(file, "r"), grid)
        if (openTiles.size >= MAX_OPEN_TILES) {
            val eldest = openTiles.entries.iterator().next()
            openTiles.remove(eldest.key)
            eldest.value.closeQuietly()
        }
        openTiles[name] = handle
        return handle
    }

    private fun samplesPerSideForFile(file: File): Int? {
        val len = file.length()
        val srtm3 = SRTM3_SAMPLES.toLong() * SRTM3_SAMPLES * 2
        val srtm1 = SRTM1_SAMPLES.toLong() * SRTM1_SAMPLES * 2
        return when (len) {
            srtm3 -> SRTM3_SAMPLES
            srtm1 -> SRTM1_SAMPLES
            else -> null
        }
    }

    private class TileHandle(
        private val raf: RandomAccessFile,
        val samplesPerSide: Int,
    ) {
        fun read(row: Int, col: Int): Double? {
            val offset = ((row.toLong() * samplesPerSide) + col) * 2
            raf.seek(offset)
            val hi = raf.read()
            val lo = raf.read()
            if (hi < 0 || lo < 0) return null
            val raw = ((hi shl 8) or lo).toShort().toInt()
            if (raw == VOID) return null
            return raw.toDouble()
        }

        fun closeQuietly() {
            try {
                raf.close()
            } catch (_: Exception) {
            }
        }
    }

    companion object {
        const val SRTM3_SAMPLES = 1201
        const val SRTM1_SAMPLES = 3601
        const val VOID = -32768
        private const val MAX_OPEN_TILES = 4

        /** SRTM tile file name for the 1° cell whose SW corner is ([latFloor], [lonFloor]). */
        @VisibleForTesting
        fun tileFileName(latFloor: Int, lonFloor: Int): String {
            val latPrefix = if (latFloor >= 0) "N" else "S"
            val lonPrefix = if (lonFloor >= 0) "E" else "W"
            val latAbs = kotlin.math.abs(latFloor)
            val lonAbs = kotlin.math.abs(lonFloor)
            return "%s%02d%s%03d.hgt".format(latPrefix, latAbs, lonPrefix, lonAbs)
        }

        /** Default on-device search roots (internal + app-specific external). */
        fun defaultRoots(context: android.content.Context): List<File> {
            val roots = ArrayList<File>(2)
            roots.add(File(context.filesDir, "dem/hgt"))
            context.getExternalFilesDir(null)?.let { roots.add(File(it, "dem/hgt")) }
            return roots
        }
    }
}
