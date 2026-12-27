package com.aicon.strivara.activity

import android.Manifest
import android.app.Application
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationManager
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.android.controller.ServiceController
import org.robolectric.annotation.Config
import java.util.Date

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], application = Application::class)
class ActivityRecorderServiceTest {
    private lateinit var application: Application
    private lateinit var store: ActiveActivityStore
    private lateinit var locations: LocationManager
    private val controllers = mutableListOf<ServiceController<ActivityRecorderService>>()

    @Before
    fun setUp() {
        application = RuntimeEnvironment.getApplication()
        shadowOf(application).grantPermissions(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        )
        locations = application.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        shadowOf(locations).setProviderEnabled(LocationManager.GPS_PROVIDER, true)
        store = ActiveActivityStore.of(application)
        store.clear()
    }

    @After
    fun tearDown() {
        controllers.forEach { it.destroy() }
        controllers.clear()
        ActivityRecorderCoordinator.detach()
        store.clear()
    }

    private fun session(status: String = ActiveActivitySessionData.STATUS_RECORDING) =
        ActiveActivitySessionData(
            localSessionId = "existing_session",
            activityType = "ride",
            status = status,
            startedAt = IsoTime.format(Date(System.currentTimeMillis() - 60_000)),
            connectionOrigin = "https://example.test",
            connectionProfileId = "profile_1",
        )

    private fun service(): ServiceController<ActivityRecorderService> =
        Robolectric.buildService(ActivityRecorderService::class.java).create().also {
            controllers.add(it)
        }

    private fun fix(
        latitude: Double,
        timeMillis: Long = System.currentTimeMillis(),
        longitude: Double = -8.0,
        accuracy: Float = 5f,
        speed: Float? = null,
        provider: String = LocationManager.GPS_PROVIDER,
        elapsedRealtimeNanos: Long? = null,
    ) {
        shadowOf(Looper.getMainLooper()).idleFor(java.time.Duration.ofSeconds(1))
        shadowOf(locations).simulateLocation(Location(provider).apply {
            this.latitude = latitude
            this.longitude = longitude
            time = timeMillis
            this.accuracy = accuracy
            if (speed != null) {
                this.speed = speed
            }
            this.elapsedRealtimeNanos =
                elapsedRealtimeNanos ?: android.os.SystemClock.elapsedRealtimeNanos()
        })
        shadowOf(Looper.getMainLooper()).idle()
    }

    @Test
    fun liveRecoveryAndTaskRemovalKeepTheSameRecordingRunning() {
        val original = session()
        store.saveSession(original)
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)
        val t0 = System.currentTimeMillis()
        fix(41.1, t0)
        assertEquals(1, store.pointCount())

        controller.get().onTaskRemoved(Intent())
        assertEquals(original, ActivityRecorderService.recover(application))
        assertEquals(original, ActivityRecorderService.recover(application))
        assertNull(shadowOf(application).nextStartedService)
        assertFalse(shadowOf(controller.get()).isStoppedBySelf)
        fix(41.10005, t0 + 1_000)

        assertEquals(listOf(0, 0), store.readPoints().map { it.segmentIndex })
        assertEquals(original.localSessionId, store.loadSession()?.localSessionId)
    }

    @Test
    fun recoveryRestartsCollectionAndBeginsANewSegment() {
        val original = session()
        store.saveSession(original)
        store.appendPoints(listOf(RecordedActivityPointData(
            timestamp = IsoTime.format(Date(System.currentTimeMillis() - 1_000)),
            latitude = 41.1,
            longitude = -8.0,
            segmentIndex = 0,
        )))

        val recovered = ActivityRecorderService.recover(application)!!
        assertEquals(original.localSessionId, recovered.localSessionId)
        assertEquals(original.connectionProfileId, recovered.connectionProfileId)
        assertEquals(ActiveActivitySessionData.STATUS_RECORDING, recovered.status)
        assertNotNull(recovered.resumedAt)
        val intent = shadowOf(application).nextStartedService!!
        val controller = service()
        controller.get().onStartCommand(intent, 0, 1)
        fix(41.2)

        assertEquals(listOf(0, 1), store.readPoints().map { it.segmentIndex })
    }

    @Test
    fun stickyRestartPreservesTheSessionAndRestartsCollection() {
        store.saveSession(session())
        val controller = service()
        assertEquals(android.app.Service.START_STICKY, controller.get().onStartCommand(null, 0, 1))
        fix(41.1)

        assertEquals("existing_session", store.loadSession()?.localSessionId)
        assertEquals(1, store.pointCount())
    }

    @Test
    fun pausedAndFailedSessionsAreNotAutomaticallyStarted() {
        for (status in listOf(
            ActiveActivitySessionData.STATUS_PAUSED,
            ActiveActivitySessionData.STATUS_FAILED,
        )) {
            store.saveSession(session(status))
            val recovered = ActivityRecorderService.recover(application)!!
            assertEquals(ActiveActivitySessionData.STATUS_PAUSED, recovered.status)
            assertEquals("existing_session", recovered.localSessionId)
            assertNull(shadowOf(application).nextStartedService)
        }
    }

    @Test
    fun recoveryBeforeFirstFixDoesNotDiscardTheSession() {
        store.saveSession(session())
        val recovered = ActivityRecorderService.recover(application)!!
        assertEquals(ActiveActivitySessionData.STATUS_RECORDING, recovered.status)
        assertEquals(0, store.pointCount())
        assertNotNull(store.loadSession())
        val controller = service()
        controller.get().onStartCommand(shadowOf(application).nextStartedService!!, 0, 1)
        fix(41.1)
        assertEquals(1, store.pointCount())
    }

    @Test
    fun deniedPermissionKeepsDurablePointsForExplicitRecovery() {
        store.saveSession(session())
        store.appendPoints(listOf(RecordedActivityPointData(
            timestamp = IsoTime.nowUtc(), latitude = 41.1, longitude = -8.0, segmentIndex = 0,
        )))
        shadowOf(application).denyPermissions(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        )
        ActivityRecorderService.recover(application)
        val controller = service()
        controller.get().onStartCommand(shadowOf(application).nextStartedService!!, 0, 1)
        shadowOf(Looper.getMainLooper()).idle()

        assertEquals(ActiveActivitySessionData.STATUS_FAILED, store.loadSession()?.status)
        assertEquals(1, store.pointCount())
        assertTrue(shadowOf(controller.get()).isStoppedBySelf)
        assertEquals(
            ActiveActivitySessionData.STATUS_PAUSED,
            ActivityRecorderService.recover(application)?.status,
        )
    }

    @Test
    fun pointEventsIncludeSessionIdentityAndDurableOffset() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session())
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)
        val t0 = System.currentTimeMillis()
        fix(41.1, t0)
        fix(41.10005, t0 + 1_000)
        val batches = events.filter { it["type"] == "pointBatchAvailable" }

        assertEquals(listOf(0, 1), batches.map { it["pointOffset"] })
        assertTrue(batches.all { it["localSessionId"] == "existing_session" })
        assertTrue(batches.all { it["version"] == ActivityRecorderChannel.PAYLOAD_VERSION })
    }

    @Test
    fun disabledAutoPauseSuppressesJitterUpToFiveMetersWithoutKeepalive() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session())
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.100000, t0, accuracy = 5f, speed = 0f)
        // Stationary jitter within min(5.0, max(2.5, 0.25 * 5)) = 2.5m across 40 seconds
        for (sec in listOf(5, 9, 15, 25, 40)) {
            fix(41.100005, t0 + sec * 1_000L, accuracy = 5f, speed = 0f)
        }
        // With accuracy 28m, cap is 5.0m (NOT 0.5 * 28 = 14m): ~4.5m jitter suppressed, ~7m kept.
        fix(41.100040, t0 + 45_000L, accuracy = 28f, speed = 0f)
        val afterJitter = store.readPoints()
        assertEquals(1, afterJitter.size)
        assertEquals(0, afterJitter.single().segmentIndex)
        assertEquals(7, events.count { it["type"] == "locationFix" })

        // Clean departure (~7m north) lands in segment 0 with no keepalive anchor.
        fix(41.100063, t0 + 46_000L, accuracy = 28f, speed = 1.5f)
        assertEquals(listOf(0, 0), store.readPoints().map { it.segmentIndex })

        // Real GPS outage (> 30s with NO valid fix) starts a new segment.
        fix(41.10020, t0 + 85_000L, accuracy = 5f, speed = 3f)
        assertEquals(1, store.readPoints().last().segmentIndex)
    }

    @Test
    fun moderateAccuracyGpsFixesEmitHeartbeatWithoutWritingTrackpointOrSplitting() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session())
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.10000, t0, accuracy = 5f, speed = 2f)
        // Forest GPS fixes at 45m accuracy keep heartbeat alive without persisting trackpoints.
        fix(41.10005, t0 + 20_000L, accuracy = 45f, speed = 2f)
        fix(41.10010, t0 + 40_000L, accuracy = 60f, speed = 2f)
        assertEquals(1, store.pointCount())
        assertEquals(3, events.count { it["type"] == "locationFix" })

        // Next accurate fix after 55s total elapsed (only 15s since last heartbeat) stays in seg 0.
        fix(41.10020, t0 + 55_000L, accuracy = 5f, speed = 2f)
        assertEquals(listOf(0, 0), store.readPoints().map { it.segmentIndex })
    }

    @Test
    fun autoResumeFiltersJumpCandidatesFromBufferAndAvoidsDoubleSegmentJump() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session().copy(autoPauseEnabled = true, autoPauseDelaySeconds = 5))
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.10000, t0, speed = 0f)
        fix(41.10000, t0 + 6_000L, speed = 0f)
        val pausedEvent = events.single { it["type"] == "autoPaused" }
        val pausedSession = pausedEvent["session"] as Map<*, *>
        assertEquals(ActiveActivitySessionData.STATUS_PAUSED, pausedSession["status"])

        // First moving fix is a wild 1km jump (> 50 m/s) -> must NOT be buffered.
        fix(41.11000, t0 + 7_000L, speed = 3f)
        // Second moving fix is realistic relative to pre-pause point -> buffered.
        fix(41.10003, t0 + 8_000L, speed = 3f)
        // Third triggers auto-resume -> only realistic fix + trigger written.
        fix(41.10006, t0 + 9_000L, speed = 3f)

        val points = store.readPoints()
        assertEquals(listOf(0, 1, 1), points.map { it.segmentIndex })
        assertEquals(41.10003, points[1].latitude, 1e-6)
        assertEquals(41.10006, points[2].latitude, 1e-6)
    }

    @Test
    fun autoResumeWithEmptyBufferDoesNotDoubleIncrementSegmentIndex() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session().copy(autoPauseEnabled = true, autoPauseDelaySeconds = 5))
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.10000, t0, speed = 0f)
        fix(41.10000, t0 + 6_000L, speed = 0f)
        events.single { it["type"] == "autoPaused" }
        // All 3 moving fixes have bogus chip speed > 50 m/s so none enter pointsToWrite.
        // Because movementSample() filters > 50 m/s speeds to null, the detector falls
        // back to coordinate displacement: 0.00015 deg lat/s (~16.7 m/s) exceeds the
        // 10m combined uncertainty radius while staying <= 50 m/s.
        fix(41.10015, t0 + 7_000L, speed = 80f)
        fix(41.10030, t0 + 8_000L, speed = 80f)
        fix(41.10045, t0 + 9_000L, speed = 80f)
        val resumedSession = events.single { it["type"] == "autoResumed" }["session"] as Map<*, *>
        assertEquals(ActiveActivitySessionData.STATUS_RECORDING, resumedSession["status"])
        assertEquals(0, resumedSession["currentSegmentIndex"])
        assertEquals(1, store.pointCount())

        // Next valid active fix increments segmentIndex once (0 -> 1, not 0 -> 2).
        fix(41.10048, t0 + 10_000L, speed = 3f)
        assertEquals(listOf(0, 1), store.readPoints().map { it.segmentIndex })
    }

    @Test
    fun autoResumeWithEmptyBufferRejectsThirdConsecutiveJumpFix() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session().copy(autoPauseEnabled = true, autoPauseDelaySeconds = 5))
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.10000, t0, speed = 0f)
        fix(41.10000, t0 + 6_000L, speed = 0f)
        events.single { it["type"] == "autoPaused" }

        // Three consecutive ~1 km glitches with realistic chip speed: the first
        // two are filtered from the buffer by jumpOk; the third triggers
        // AUTO_RESUME with an empty buffer and must also be rejected.
        fix(41.11000, t0 + 7_000L, speed = 3f)
        fix(41.12000, t0 + 8_000L, speed = 3f)
        fix(41.13000, t0 + 9_000L, speed = 3f)

        val resumedSession = events.single { it["type"] == "autoResumed" }["session"] as Map<*, *>
        assertEquals(ActiveActivitySessionData.STATUS_RECORDING, resumedSession["status"])
        assertEquals(0, resumedSession["currentSegmentIndex"])
        assertEquals(1, store.pointCount())

        // Next valid fix opens segment 1 cleanly.
        fix(41.10003, t0 + 10_000L, speed = 3f)
        val points = store.readPoints()
        assertEquals(listOf(0, 1), points.map { it.segmentIndex })
        assertEquals(41.10003, points[1].latitude, 1e-6)
    }

    @Test
    fun autoResumeWithEmptyBufferAllowsNormalRelocationAfterLongPause() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session().copy(autoPauseEnabled = true, autoPauseDelaySeconds = 5))
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.10000, t0, speed = 0f)
        fix(41.10000, t0 + 6_000L, speed = 0f)
        events.single { it["type"] == "autoPaused" }

        // ~500 m walk over 120 s (~4.4 m/s): first two fixes carry bogus chip
        // speed (80 m/s) so movementSample nulls speed and advances via
        // displacement <= 50 m/s while speedOk skips buffering.
        fix(41.10450, t0 + 120_000L, speed = 80f)
        fix(41.10465, t0 + 121_000L, speed = 80f)
        fix(41.10480, t0 + 122_000L, speed = 3f)

        val points = store.readPoints()
        assertEquals(listOf(0, 1), points.map { it.segmentIndex })
        assertEquals(41.10480, points[1].latitude, 1e-6)
    }

    @Test
    fun stationaryDopplerSpeedSpikesDoNotTriggerFalseAutoResume() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session().copy(autoPauseEnabled = true, autoPauseDelaySeconds = 5))
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.10000, t0, speed = 0f)
        fix(41.10000, t0 + 6_000L, speed = 0f)
        val pausedSession = events.single { it["type"] == "autoPaused" }["session"] as Map<*, *>
        assertEquals(ActiveActivitySessionData.STATUS_PAUSED, pausedSession["status"])
        assertEquals(true, pausedSession["pausedAutomatically"])

        // Three consecutive > 50 m/s Doppler glitches while stationary must not resume.
        fix(41.10000, t0 + 7_000L, speed = 65f)
        fix(41.10001, t0 + 8_000L, speed = 80f)
        fix(41.10000, t0 + 9_000L, speed = 120f)

        assertEquals(0, events.count { it["type"] == "autoResumed" })
        assertEquals(1, store.pointCount())

        // Service is still auto-paused with consecutiveMovingSamples == 0: a single
        // subsequent moving fix is buffered only (does not resume or append a point).
        fix(41.10003, t0 + 10_000L, speed = 3f)
        assertEquals(0, events.count { it["type"] == "autoResumed" })
        assertEquals(1, store.pointCount())
    }

    @Test
    fun autoPauseResumeBuffersFirstTwoMovingFixesAndClearsOnStill() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session().copy(autoPauseEnabled = true, autoPauseDelaySeconds = 5))
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        fix(41.10000, t0, speed = 0f)
        fix(41.10000, t0 + 6_000L, speed = 0f)
        val pausedEvent = events.single { it["type"] == "autoPaused" }
        val pausedSession = pausedEvent["session"] as Map<*, *>
        assertEquals(ActiveActivitySessionData.STATUS_PAUSED, pausedSession["status"])
        assertEquals(true, pausedSession["pausedAutomatically"])
        assertEquals(1, store.pointCount())

        // 2 moving fixes followed by a still fix -> buffer must clear.
        fix(41.10002, t0 + 7_000L, speed = 3f)
        fix(41.10004, t0 + 8_000L, speed = 3f)
        fix(41.10004, t0 + 9_000L, speed = 0f)
        assertEquals(0, events.count { it["type"] == "autoResumed" })
        assertEquals(1, store.pointCount())

        // 3 consecutive moving fixes -> resume and flush all 3 into segment 1.
        fix(41.10006, t0 + 10_000L, speed = 3f)
        fix(41.10009, t0 + 11_000L, speed = 3f)
        assertEquals(0, events.count { it["type"] == "autoResumed" })
        assertEquals(1, store.pointCount())
        fix(41.10012, t0 + 12_000L, speed = 3f)

        val resumedEvent = events.single { it["type"] == "autoResumed" }
        val resumedSession = resumedEvent["session"] as Map<*, *>
        assertEquals(ActiveActivitySessionData.STATUS_RECORDING, resumedSession["status"])
        assertEquals(1, resumedSession["currentSegmentIndex"])
        val points = store.readPoints()
        assertEquals(listOf(0, 1, 1, 1), points.map { it.segmentIndex })
        assertEquals(41.10006, points[1].latitude, 1e-6)
        assertEquals(41.10009, points[2].latitude, 1e-6)
        assertEquals(41.10012, points[3].latitude, 1e-6)
        assertTrue(events.any { it["type"] == "locationFix" })
    }

    @Test
    fun filtersAccuracyNetworkProviderStalenessNonMonotonicAndRealJumps() {
        val events = mutableListOf<Map<*, *>>()
        ActivityRecorderCoordinator.attach(object : EventChannel.EventSink {
            override fun success(event: Any?) { events.add(event as Map<*, *>) }
            override fun error(code: String, message: String?, details: Any?) = Unit
            override fun endOfStream() = Unit
        })
        store.saveSession(session())
        val controller = service()
        controller.get().onStartCommand(Intent(application, ActivityRecorderService::class.java).apply {
            action = ActivityRecorderService.ACTION_START
        }, 0, 1)

        val t0 = System.currentTimeMillis()
        // Initial valid fix with mocked elapsedRealtimeNanos == 0L must be accepted.
        fix(41.10000, t0, accuracy = 25f, elapsedRealtimeNanos = 0L)
        assertEquals(1, store.pointCount())

        // Very poor accuracy (> 80m) dropped with no heartbeat.
        val heartbeatsBefore = events.count { it["type"] == "locationFix" }
        fix(41.10005, t0 + 1_000L, accuracy = 120f)
        // NETWORK_PROVIDER dropped while GPS_PROVIDER is active.
        fix(41.10005, t0 + 2_000L, accuracy = 10f, provider = LocationManager.NETWORK_PROVIDER)
        // Stale fix (> 15s old elapsedRealtimeNanos) dropped.
        val staleNanos = android.os.SystemClock.elapsedRealtimeNanos() - 20_000_000_000L
        fix(41.10005, t0 + 3_000L, accuracy = 5f, elapsedRealtimeNanos = staleNanos)
        // Non-monotonic timestamp (<= t0) dropped.
        fix(41.10005, t0, accuracy = 5f)
        fix(41.10005, t0 - 1_000L, accuracy = 5f)
        assertEquals(1, store.pointCount())
        assertEquals(heartbeatsBefore, events.count { it["type"] == "locationFix" })

        // Real position jump (> 50 m/s) with no chip speed dropped without splitting.
        fix(41.10500, t0 + 4_000L, accuracy = 5f, speed = null)
        assertEquals(1, store.pointCount())
        // Back on track with realistic position delta and bogus chip speed (80 m/s) -> kept, speed cleared.
        fix(41.10010, t0 + 5_000L, accuracy = 5f, speed = 80f)
        assertEquals(listOf(0, 0), store.readPoints().map { it.segmentIndex })
        assertNull(store.readPoints().last().speedMetersPerSecond)

        // Alpine ski speed (40 m/s ~= 0.00036 deg lat/s) is accepted under 50 m/s hard cap.
        fix(41.10046, t0 + 6_000L, accuracy = 5f, speed = 40f)
        assertEquals(listOf(0, 0, 0), store.readPoints().map { it.segmentIndex })

        // Chaotic multipath jumps reset consistency counter to 1 and do not split.
        fix(41.20000, t0 + 7_000L, accuracy = 5f, speed = 3f)
        fix(41.40000, t0 + 8_000L, accuracy = 5f, speed = 3f)
        fix(41.60000, t0 + 9_000L, accuracy = 5f, speed = 3f)
        fix(41.60003, t0 + 10_000L, accuracy = 5f, speed = 3f)
        assertEquals(3, store.pointCount())

        // Consistent relocation (3 drops + 4th consistent fix) opens segment 1.
        fix(41.80000, t0 + 11_000L, accuracy = 5f, speed = 3f)
        fix(41.80003, t0 + 12_000L, accuracy = 5f, speed = 3f)
        fix(41.80006, t0 + 13_000L, accuracy = 5f, speed = 3f)
        assertEquals(3, store.pointCount())
        fix(41.80009, t0 + 14_000L, accuracy = 5f, speed = 3f)
        assertEquals(listOf(0, 0, 0, 1), store.readPoints().map { it.segmentIndex })
    }
}