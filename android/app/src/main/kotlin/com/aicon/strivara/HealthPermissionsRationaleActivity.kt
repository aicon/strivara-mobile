package com.aicon.strivara

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.widget.TextView

/**
 * Health Connect privacy entry point for Android 13
 * (`ACTION_SHOW_PERMISSIONS_RATIONALE`) and Android 14+
 * (`VIEW_PERMISSION_USAGE` via the activity alias).
 *
 * Opens the Strivara privacy policy. A plain-text fallback stays on screen
 * when the device has no browser.
 */
class HealthPermissionsRationaleActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val opened = try {
            startActivity(Intent(Intent.ACTION_VIEW, PRIVACY_URI))
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
        if (opened) {
            finish()
            return
        }
        setContentView(
            TextView(this).apply {
                text = """
                    Strivara health data

                    Strivara reads workouts, routes, heart rate, distance,
                    calories, and steps to import selected activities.

                    When you record an activity in Strivara, it can also write
                    that session (and available metrics) to Health Connect.

                    Data is stored on this device and sent only to the Strivara
                    server you connect. There is no third-party sharing and no
                    advertising.

                    Privacy policy:
                    ${PRIVACY_URI}
                """.trimIndent()
                setPadding(48, 48, 48, 48)
            },
        )
    }

    companion object {
        val PRIVACY_URI: Uri =
            Uri.parse("https://fitbridge.776515.xyz/strivara_privacy.html")
    }
}
