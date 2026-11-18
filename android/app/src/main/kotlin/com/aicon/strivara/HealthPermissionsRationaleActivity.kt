package com.aicon.strivara

import android.app.Activity
import android.os.Bundle
import android.widget.TextView

/** Displays the Health Connect privacy rationale entry point. */
class HealthPermissionsRationaleActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(TextView(this).apply {
            text = """
                Strivara health data

                Strivara reads workouts, routes, heart rate, distance,
                calories, and steps to import selected activities.

                When you record an activity in Strivara, it can also write that
                session (and available metrics) to Health Connect so other apps
                can see it.

                Selected route data is stored on this device and uploaded only
                to the Strivara server you connect.
            """.trimIndent()
            setPadding(48, 48, 48, 48)
        })
    }
}