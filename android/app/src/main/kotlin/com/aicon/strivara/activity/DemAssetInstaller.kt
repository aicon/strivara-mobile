package com.aicon.strivara.activity

import android.content.Context
import java.io.File
import java.io.FileOutputStream

/**
 * Copies bundled SRTM3 `.hgt` tiles from APK assets into app files so
 * [HgtDemReader] can seek them. Idempotent: skips tiles that already exist
 * with the expected size. Never hits the network.
 */
object DemAssetInstaller {
    private const val ASSET_DIR = "dem/hgt"
    private const val MARKER = ".pack_v1"

    /**
     * Ensures bundled Hungary DEM tiles are present under filesDir/dem/hgt.
     * Safe to call from the recorder service onCreate / first fix.
     */
    fun ensureInstalled(context: Context) {
        val destDir = File(context.filesDir, ASSET_DIR)
        val marker = File(destDir, MARKER)
        if (marker.isFile) return

        val am = context.assets
        val names = try {
            am.list(ASSET_DIR)?.filter { it.endsWith(".hgt", ignoreCase = true) }.orEmpty()
        } catch (_: Exception) {
            emptyList()
        }
        if (names.isEmpty()) return

        if (!destDir.exists() && !destDir.mkdirs()) return

        val expected = HgtDemReader.SRTM3_SAMPLES.toLong() * HgtDemReader.SRTM3_SAMPLES * 2
        for (name in names) {
            val out = File(destDir, name)
            if (out.isFile && out.length() >= expected) continue
            try {
                am.open("$ASSET_DIR/$name").use { input ->
                    FileOutputStream(out).use { output -> input.copyTo(output) }
                }
            } catch (_: Exception) {
                // Best effort per tile; missing ones fall back to GPS.
            }
        }
        try {
            marker.writeText("ok")
        } catch (_: Exception) {
        }
    }
}
