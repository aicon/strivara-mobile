package com.aicon.strivara.activity

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import com.aicon.strivara.R
import com.aicon.strivara.sensors.SensorMeasurementStore
import androidx.annotation.VisibleForTesting
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.util.Date

/**
 * Foreground service that owns background location collection for an active
 * recording.
 *
 * Each fix is persisted to the durable [ActiveActivityStore] before being
 * broadcast to Flutter, so points survive process death and are replayed via
 * `drain` on reattach.
 */
class ActivityRecorderService : Service() {
    private data class BufferedResumeFix(
        val timestampMillis: Long,
        val point: RecordedActivityPointData,
    )

    private lateinit var store: ActiveActivityStore
    private var locationManager: LocationManager? = null
    private var locationListener: LocationListener? = null
    private var collectingSessionId: String? = null
    private var currentProviders: List<String> = emptyList()
    private var nextPointOffset = 0
    @Volatile
    private var cachedSession: ActiveActivitySessionData? = null

    private var usingGpsProvider = false
    private var lastPointEpochMillis: Long? = null
    private var lastPointLatitude: Double? = null
    private var lastPointLongitude: Double? = null
    private var lastValidGpsReceivedAtMillis: Long? = null
    private var consecutiveJumpDrops = 0
    private var lastRejectedJumpLat: Double? = null
    private var lastRejectedJumpLon: Double? = null
    private var lastRejectedJumpMillis: Long? = null
    private val autoResumeCandidateBuffer = ArrayDeque<BufferedResumeFix>()
    private var activeNotificationTitle: String? = null
    private var activeNotificationText: String? = null
    private var resumedFromPause = false
    private var wakeLock: PowerManager.WakeLock? = null
    private var autoPauseDetector: MovementAutoPauseDetector? = null
    private val announcementStateCache = AnnouncementStateCache()
    private val announcementHandler = Handler(Looper.getMainLooper())
    private val timeAnnouncementRunnable = Runnable {
        announceTimeIfDue(System.currentTimeMillis())
        scheduleNextTimeAnnouncement()
    }
    private var demReader: HgtDemReader? = null
    private val elevationFuser = ElevationFuser()
    private var barometerTracker: BarometerTracker? = null

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
        store = ActiveActivityStore.of(applicationContext)
        locationManager =
            getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        DemAssetInstaller.ensureInstalled(applicationContext)
        demReader = HgtDemReader(HgtDemReader.defaultRoots(applicationContext))
        barometerTracker = BarometerTracker(applicationContext)
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> handleStart(intent)
            ACTION_RESUME -> handleResume()
            ACTION_PAUSE -> handlePause()
            ACTION_STOP -> handleStop()
            ACTION_RECONNECT -> handleRestart(rebaseTime = false)
            else -> handleRestart()
        }
        return START_STICKY
    }

    private fun loadCachedSession(): ActiveActivitySessionData? {
        return cachedSession ?: store.loadSession()?.also { cachedSession = it }
    }

    private fun saveSession(session: ActiveActivitySessionData) {
        store.saveSession(session)
        cachedSession = session
    }

    private fun handleStart(intent: Intent) {
        announcementStateCache.reset()
        cachedSession = store.loadSession()
        val title = intent.getStringExtra(EXTRA_TITLE) ?: defaultTitle()
        val text = intent.getStringExtra(EXTRA_TEXT) ?: defaultText()
        activeNotificationTitle = title
        activeNotificationText = text
        resumedFromPause = false
        elevationFuser.reset()
        if (!hasAnyLocationPermission()) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_PERMISSION_LOST,
            )
            stopSelf()
            return
        }
        if (!startForegroundOrFail(title, text)) {
            return
        }
        beginCollection()
        startSensorCapture()
        startBarometer()
    }

    private fun handleResume() {
        val session = store.loadSession()
        cachedSession = session
        resumedFromPause = session != null
        if (!hasAnyLocationPermission()) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_PERMISSION_LOST,
            )
            stopSelf()
            return
        }
        if (!startForegroundOrFail(
            activeNotificationTitle ?: defaultTitle(),
            activeNotificationText ?: defaultText(),
        )) {
            return
        }
        if (session != null && session.status == ActiveActivitySessionData.STATUS_RECORDING) {
            beginCollection()
            startSensorCapture()
            startBarometer()
        }
    }

    private fun handlePause() {
        AudioAnnouncer.stop()
        flushAnnouncementState()
        stopCollection()
        store.syncPoints()
        // Keep the foreground notification so recording can resume cheaply.
        // Barometer stays registered so pause/resume does not re-anchor.
    }

    private fun handleStop() {
        AudioAnnouncer.stop()
        stopCollection()
        store.syncPoints()
        stopSensorCapture()
        stopBarometer()
        resumedFromPause = false
        cachedSession = null
        stopForegroundCompat()
        stopSelf()
    }

    /** Restores collection after process death when movement is still needed. */
    private fun handleRestart(rebaseTime: Boolean = true) {
        val session = store.loadSession()
        cachedSession = session
        if (session == null || !session.isActive) {
            stopSelf()
            return
        }
        if (collectingSessionId == session.localSessionId &&
            session.status == ActiveActivitySessionData.STATUS_RECORDING
        ) {
            return
        }
        if (!hasAnyLocationPermission()) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_PERMISSION_LOST,
            )
            stopSelf()
            return
        }
        if (!startForegroundOrFail(
            activeNotificationTitle ?: defaultTitle(),
            activeNotificationText ?: defaultText(),
        )) {
            return
        }
        if (session.requiresLocationMonitoring) {
            if (rebaseTime && session.status == ActiveActivitySessionData.STATUS_RECORDING) {
                saveSession(
                    SessionTiming.afterInterruption(
                        session,
                        store.lastPoint()?.timestamp?.let(IsoTime::toEpochMillis),
                        System.currentTimeMillis(),
                    ),
                )
            }
            resumedFromPause = session.status == ActiveActivitySessionData.STATUS_RECORDING &&
                store.lastPoint() != null
            beginCollection()
            startSensorCapture()
            startBarometer()
        }
    }

    private fun beginCollection() {
        stopCollection()
        val manager = locationManager
        if (manager == null) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_LOCATION_UNAVAILABLE,
            )
            return
        }
        val hasFine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val hasCoarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        if (!hasFine && !hasCoarse) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_PERMISSION_LOST,
            )
            return
        }
        val providers = selectProviders(manager, hasFine, hasCoarse)
        if (providers.isEmpty()) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_LOCATION_UNAVAILABLE,
            )
            return
        }
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                onLocationFix(location)
            }

            // Required no-op overrides for older API levels.
            override fun onProviderEnabled(provider: String) {
                handleProviderAvailabilityChanged()
            }

            override fun onProviderDisabled(provider: String) {
                handleProviderAvailabilityChanged()
            }

            @Deprecated("Deprecated in Android API 29")
            override fun onStatusChanged(
                provider: String?,
                status: Int,
                extras: Bundle?,
            ) {
            }
        }
        locationListener = listener
        val session = store.loadSession()
        cachedSession = session
        usingGpsProvider = providers.contains(LocationManager.GPS_PROVIDER)
        val lastStored = store.lastPoint()
        val lastStoredMillis = lastStored?.timestamp?.let(IsoTime::toEpochMillis)
        lastPointEpochMillis = lastStoredMillis
        lastPointLatitude = lastStored?.latitude
        lastPointLongitude = lastStored?.longitude
        lastValidGpsReceivedAtMillis = lastStoredMillis
        consecutiveJumpDrops = 0
        lastRejectedJumpLat = null
        lastRejectedJumpLon = null
        lastRejectedJumpMillis = null
        autoResumeCandidateBuffer.clear()
        // Anchor stillness to this collection (re)start, not the last stored
        // point: that point can predate a manual pause or provider restart,
        // which would let the first slow fix auto-pause immediately.
        autoPauseDetector = MovementAutoPauseDetector(
            MovementAutoPauseConfig(
                enabled = session?.autoPauseEnabled ?: false,
                pauseDelayMillis = (session?.autoPauseDelaySeconds ?: 5) * 1000L,
            ),
        ).also { it.reset(System.currentTimeMillis()) }
        // Always request distance-unfiltered updates during active collection
        // so stationary heartbeats stay alive even when auto-pause is off;
        // software jitter gating suppresses noisy track points.
        val minUpdateDistanceMeters = MIN_UPDATE_DISTANCE_METERS
        nextPointOffset = store.pointCount()
        var registeredProvider = false
        var permissionFailure = false
        for (provider in providers) {
            try {
                manager.requestLocationUpdates(
                    provider,
                    MIN_UPDATE_INTERVAL_MS,
                    minUpdateDistanceMeters,
                    listener,
                    Looper.getMainLooper(),
                )
                registeredProvider = true
            } catch (_: SecurityException) {
                permissionFailure = true
            } catch (_: IllegalArgumentException) {
                // Provider disappeared between discovery and subscription.
            }
        }
        if (!registeredProvider) {
            locationListener = null
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                if (permissionFailure) {
                    ActivityRecorderCoordinator.REASON_PERMISSION_LOST
                } else {
                    ActivityRecorderCoordinator.REASON_LOCATION_UNAVAILABLE
                },
            )
            return
        }
        collectingSessionId = session?.localSessionId
        currentProviders = providers
        acquireWakeLock()
        scheduleNextTimeAnnouncement()
    }

    /**
     * Holds a partial wake lock for the duration of active collection.
     *
     * A foreground service is not kept awake by itself: between distance-
     * filtered GPS fixes the AP can suspend, which drops BLE
     * `onCharacteristicChanged` callbacks and delays the `points.jsonl` append
     * that must happen on the same wake window. This is what the declared
     * `WAKE_LOCK` permission is for.
     *
     * Deliberately acquired without a timeout: the lock's lifetime is bounded by
     * [stopCollection]/[onDestroy] instead, because any fixed timeout long
     * enough for an ultra-distance activity would be useless as a leak guard,
     * and a shorter one would silently degrade a long recording.
     */
    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) {
            return
        }
        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        val lock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            WAKE_LOCK_TAG,
        )
        lock.setReferenceCounted(false)
        try {
            lock.acquire()
        } catch (_: RuntimeException) {
            // Losing the wake lock degrades sampling but must never abort the
            // recording; GPS delivery still holds its own wakelock per fix.
            return
        }
        wakeLock = lock
    }

    private fun releaseWakeLock() {
        val lock = wakeLock ?: return
        wakeLock = null
        try {
            if (lock.isHeld) {
                lock.release()
            }
        } catch (_: RuntimeException) {
            // Already released or never held.
        }
    }

    /**
     * Persists [ActiveActivitySessionData.STATUS_FAILED] for any active session
    * so recovery requires explicit user action even if the failure event was
    * dropped while Flutter was detached. Points and session ownership remain.
     */
    private fun persistFailure() {
        val session = loadCachedSession() ?: return
        if (session.isActive) {
            val nowMillis = System.currentTimeMillis()
            saveSession(
                session.copy(
                    status = ActiveActivitySessionData.STATUS_FAILED,
                    pausedAt = IsoTime.format(Date(nowMillis)),
                    elapsedDurationSeconds = SessionTiming.elapsedSeconds(session, nowMillis),
                ),
            )
        }
    }

    private fun stopCollection() {
        collectingSessionId = null
        currentProviders = emptyList()
        usingGpsProvider = false
        autoResumeCandidateBuffer.clear()
        consecutiveJumpDrops = 0
        lastRejectedJumpLat = null
        lastRejectedJumpLon = null
        lastRejectedJumpMillis = null
        lastValidGpsReceivedAtMillis = null
        // Released first and unconditionally: the listener may already be null
        // (e.g. a start that never registered a provider), and the wake lock
        // must never outlive collection.
        announcementHandler.removeCallbacks(timeAnnouncementRunnable)
        releaseWakeLock()
        // A manual pause reaches here and must stop monitoring movement
        // entirely, so a manually paused recording can never auto-resume;
        // `beginCollection` always rebuilds a fresh detector for the next
        // active period.
        autoPauseDetector = null
        val listener = locationListener ?: return
        try {
            locationManager?.removeUpdates(listener)
        } catch (_: Exception) {
            // Best effort; nothing to recover here.
        }
        locationListener = null
    }

    /**
     * Called when a location provider is enabled or disabled mid-recording.
     *
     * Re-checks permissions and the available providers. Because collection now
     * subscribes to a single preferred provider (GPS, with network as
     * fallback), a provider toggle may require switching providers, so the
     * listener is re-registered via [beginCollection]. If no usable provider
     * remains, the session is persisted as failed and the service is stopped.
     */
    private fun handleProviderAvailabilityChanged() {
        val manager = locationManager ?: return
        val hasFine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val hasCoarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        if (!hasFine && !hasCoarse) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_PERMISSION_LOST,
            )
            stopCollection()
            stopSelf()
            return
        }
        val remaining = selectProviders(manager, hasFine, hasCoarse)
        if (remaining.isEmpty()) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_LOCATION_UNAVAILABLE,
            )
            stopCollection()
            stopSelf()
            return
        }
        if (remaining == currentProviders) {
            return
        }
        // Re-subscribe so a GPS<->network provider switch takes effect.
        beginCollection()
    }

    /**
     * Sensor BLE is owned exclusively by [SensorBleService]. Activity start/stop
     * must never open or tear down GATT links. Fresh values are read from
     * [SensorMeasurementStore] when stamping GPS points.
     */
    private fun startSensorCapture() {
        // No-op: SensorBleService is the sole GATT owner.
    }

    private fun stopSensorCapture() {
        // No-op: activity stop must not disconnect SensorBleService.
    }

    private fun isStaleFix(location: Location): Boolean {
        val elapsedNanos = location.elapsedRealtimeNanos
        if (elapsedNanos > 0L) {
            val ageNanos = SystemClock.elapsedRealtimeNanos() - elapsedNanos
            if (ageNanos > MAX_FIX_AGE_NANOS) {
                return true
            }
        }
        return false
    }

    private fun onLocationFix(location: Location) {
        if (usingGpsProvider && location.provider == LocationManager.NETWORK_PROVIDER) {
            return
        }
        if (isStaleFix(location)) {
            return
        }
        val session = loadCachedSession() ?: return
        when (session.status) {
            ActiveActivitySessionData.STATUS_RECORDING -> onActiveLocationFix(session, location)
            ActiveActivitySessionData.STATUS_PAUSED -> {
                // A manual pause stops collection entirely (see `handlePause`/
                // `stopCollection`), so only an auto-paused session can still
                // be receiving fixes here. This also guards a stray in-flight
                // fix delivered just as a manual pause took effect.
                if (session.pausedAutomatically) {
                    onAutoPausedLocationFix(session, location)
                }
            }
            else -> Unit
        }
    }

    private fun isTrackpointAccurate(location: Location): Boolean {
        return !location.hasAccuracy() ||
            (location.accuracy >= 0f && location.accuracy <= MAX_ACCURACY_METERS)
    }

    private fun isHeartbeatEligible(location: Location, accurate: Boolean): Boolean {
        if (accurate) {
            return true
        }
        return location.provider == LocationManager.GPS_PROVIDER &&
            location.hasAccuracy() &&
            location.accuracy >= 0f &&
            location.accuracy <= MAX_HEARTBEAT_ACCURACY_METERS
    }

    private fun onActiveLocationFix(session: ActiveActivitySessionData, location: Location) {
        val nowMillis = if (location.time > 0) location.time else System.currentTimeMillis()
        if (lastPointEpochMillis != null && nowMillis <= lastPointEpochMillis!!) {
            return
        }
        if (lastValidGpsReceivedAtMillis != null && nowMillis <= lastValidGpsReceivedAtMillis!!) {
            return
        }

        val accurate = isTrackpointAccurate(location)
        val heartbeatEligible = isHeartbeatEligible(location, accurate)

        // Feed the auto-pause detector before the accuracy/speed gates below,
        // so stillness timing advances from wall-clock progress on every fix
        // (including noisy ones the detector itself discounts as movement
        // evidence), matching the Dart geolocator recorder.
        val transition = autoPauseDetector?.onActivePoint(movementSample(location, nowMillis))
            ?: MovementAutoPauseTransition.NONE
        if (transition == MovementAutoPauseTransition.AUTO_PAUSE) {
            if (heartbeatEligible) {
                lastValidGpsReceivedAtMillis = nowMillis
                ActivityRecorderCoordinator.emitLocationFix(IsoTime.format(Date(nowMillis)))
            }
            transitionToAutoPaused(session, nowMillis)
            return
        }

        // Drop low-accuracy fixes (e.g. network-provider triangulation) before
        // they enter the track. Without this, ghost points far from the real
        // route are persisted and bridged into the recorded line.
        // Moderate GPS fixes (31–80 m) still refresh the heartbeat so forests
        // and cold starts do not cause false "GPS lost" cues or outage splits.
        if (!accurate) {
            if (heartbeatEligible) {
                lastValidGpsReceivedAtMillis = nowMillis
                ActivityRecorderCoordinator.emitLocationFix(IsoTime.format(Date(nowMillis)))
            }
            return
        }

        val isNewSegmentFromPause = resumedFromPause && lastPointEpochMillis != null
        val isNewSegmentFromOutage = !resumedFromPause &&
            lastValidGpsReceivedAtMillis != null &&
            (nowMillis - lastValidGpsReceivedAtMillis!! > MAX_TIME_GAP_MILLIS)
        var isNewSegment = isNewSegmentFromPause || isNewSegmentFromOutage

        val hasPreviousPoint = !isNewSegment &&
            lastPointEpochMillis != null &&
            lastPointLatitude != null &&
            lastPointLongitude != null
        if (!hasPreviousPoint) {
            if (location.hasSpeed() && location.speed > MAX_JUMP_SPEED_METERS_PER_SECOND) {
                return
            }
        } else {
            val distanceMeters = GeoDistance.haversineMeters(
                lastPointLatitude!!,
                lastPointLongitude!!,
                location.latitude,
                location.longitude,
            )
            val dtSeconds = maxOf(
                (nowMillis - lastPointEpochMillis!!) / 1000.0,
                MIN_SPEED_INTERVAL_SECONDS,
            )
            if (distanceMeters / dtSeconds > MAX_JUMP_SPEED_METERS_PER_SECOND) {
                val consistentWithLastRejected =
                    lastRejectedJumpLat != null &&
                    lastRejectedJumpLon != null &&
                    lastRejectedJumpMillis != null &&
                    run {
                        val consistencyDistance = GeoDistance.haversineMeters(
                            lastRejectedJumpLat!!,
                            lastRejectedJumpLon!!,
                            location.latitude,
                            location.longitude,
                        )
                        val consistencyDt = maxOf(
                            (nowMillis - lastRejectedJumpMillis!!) / 1000.0,
                            MIN_SPEED_INTERVAL_SECONDS,
                        )
                        consistencyDistance / consistencyDt <= MAX_JUMP_SPEED_METERS_PER_SECOND
                    }
                if (consistentWithLastRejected) {
                    if (consecutiveJumpDrops >= MAX_CONSECUTIVE_JUMP_DROPS) {
                        isNewSegment = true
                        consecutiveJumpDrops = 0
                        lastRejectedJumpLat = null
                        lastRejectedJumpLon = null
                        lastRejectedJumpMillis = null
                    } else {
                        consecutiveJumpDrops += 1
                        lastRejectedJumpLat = location.latitude
                        lastRejectedJumpLon = location.longitude
                        lastRejectedJumpMillis = nowMillis
                        return
                    }
                } else {
                    consecutiveJumpDrops = 1
                    lastRejectedJumpLat = location.latitude
                    lastRejectedJumpLon = location.longitude
                    lastRejectedJumpMillis = nowMillis
                    return
                }
            }
        }
        consecutiveJumpDrops = 0
        lastRejectedJumpLat = null
        lastRejectedJumpLon = null
        lastRejectedJumpMillis = null

        lastValidGpsReceivedAtMillis = nowMillis
        val timestampIso = IsoTime.format(Date(nowMillis))
        ActivityRecorderCoordinator.emitLocationFix(timestampIso)

        if (!isNewSegment && lastPointLatitude != null && lastPointLongitude != null) {
            val jitterRadiusMeters = if (location.hasAccuracy()) {
                minOf(
                    STATIONARY_MAX_RADIUS_METERS,
                    maxOf(
                        STATIONARY_MIN_RADIUS_METERS,
                        STATIONARY_ACCURACY_FACTOR * location.accuracy.toDouble(),
                    ),
                )
            } else {
                STATIONARY_MIN_RADIUS_METERS
            }
            val distanceFromLast = GeoDistance.haversineMeters(
                lastPointLatitude!!,
                lastPointLongitude!!,
                location.latitude,
                location.longitude,
            )
            val isLowSpeed = !location.hasSpeed() || location.speed < STATIONARY_MAX_SPEED_MPS
            if (distanceFromLast < jitterRadiusMeters && isLowSpeed) {
                resumedFromPause = false
                return
            }
        }

        val segmentIndex = if (isNewSegment) {
            session.currentSegmentIndex + 1
        } else {
            session.currentSegmentIndex
        }
        resumedFromPause = false
        if (isNewSegment) {
            saveSession(session.copy(currentSegmentIndex = segmentIndex))
        }

        val point = buildRecordedPoint(location, nowMillis, segmentIndex)
        try {
            store.appendPoints(listOf(point), sync = isNewSegment)
        } catch (_: Exception) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_PERSISTENCE_FAILED,
            )
            stopCollection()
            stopForegroundCompat()
            stopSelf()
            return
        }
        lastPointEpochMillis = nowMillis
        lastPointLatitude = point.latitude
        lastPointLongitude = point.longitude
        ActivityRecorderCoordinator.emitPointBatch(
            listOf(point),
            session.localSessionId,
            nextPointOffset,
        )
        nextPointOffset += 1
        announceIfDue(nowMillis, point.latitude, point.longitude, isNewSegment)
    }

    private fun buildRecordedPoint(
        location: Location,
        nowMillis: Long,
        segmentIndex: Int,
    ): RecordedActivityPointData {
        return RecordedActivityPointData(
            timestamp = IsoTime.format(Date(nowMillis)),
            latitude = location.latitude,
            longitude = location.longitude,
            segmentIndex = segmentIndex,
            elevationMeters = fusedElevationMeters(location),
            horizontalAccuracyMeters =
                if (location.hasAccuracy()) location.accuracy.toDouble() else null,
            verticalAccuracyMeters = verticalAccuracy(location),
            headingDegrees = if (location.hasBearing()) location.bearing.toDouble() else null,
            headingAccuracyDegrees = bearingAccuracy(location),
            speedMetersPerSecond = if (location.hasSpeed() &&
                location.speed >= 0f &&
                location.speed <= MAX_JUMP_SPEED_METERS_PER_SECOND
            ) {
                location.speed.toDouble()
            } else {
                null
            },
            speedAccuracyMetersPerSecond = speedAccuracy(location),
            heartRateBpm = SensorMeasurementStore.getFresh(
                SensorMeasurementStore.KIND_HEART_RATE,
                nowEpochMs = nowMillis,
            )?.value,
            powerWatts = SensorMeasurementStore.getFresh(
                SensorMeasurementStore.KIND_POWER,
                nowEpochMs = nowMillis,
            )?.value,
            cadenceRpm = SensorMeasurementStore.getFresh(
                SensorMeasurementStore.KIND_CADENCE,
                nowEpochMs = nowMillis,
            )?.value,
        )
    }

    /** Advances announcement progress and speaks threshold crossings. */
    private fun announceIfDue(
        nowMillis: Long,
        latitude: Double,
        longitude: Double,
        isNewSegment: Boolean,
    ) {
        val announcementState = currentAnnouncementState() ?: return
        if (!announcementState.enabled) {
            return
        }
        val session = loadCachedSession() ?: return
        val elapsedSeconds = SessionTiming.elapsedSeconds(session, nowMillis)
        val result = AnnouncementScheduler.onFix(
            state = announcementState,
            latitude = latitude,
            longitude = longitude,
            elapsedSeconds = elapsedSeconds,
            isNewSegment = isNewSegment,
        )
        if (!cacheAnnouncementState(
                result.state,
                persistBeforeSpeech = result.announcements.isNotEmpty(),
            )
        ) {
            return
        }
        for (text in result.announcements) {
            AudioAnnouncer.speak(
                applicationContext,
                text,
                announcementState.duckOtherAudio,
                announcementState.languageTag,
            )
        }
    }

    /**
     * Schedules one main-looper callback at the next elapsed-time threshold.
     * One-shot scheduling avoids polling and serializes state with GPS fixes.
     */
    private fun scheduleNextTimeAnnouncement() {
        announcementHandler.removeCallbacks(timeAnnouncementRunnable)
        val announcementState = currentAnnouncementState() ?: return
        if (!announcementState.enabled || !announcementState.isTimeBased ||
            announcementState.timeIntervalSeconds !in
            MIN_TIME_ANNOUNCEMENT_INTERVAL_SECONDS..MAX_TIME_ANNOUNCEMENT_INTERVAL_SECONDS
        ) {
            return
        }
        val session = loadCachedSession() ?: return
        if (session.status != ActiveActivitySessionData.STATUS_RECORDING) {
            return
        }
        val elapsedSeconds = SessionTiming.elapsedSeconds(
            session,
            System.currentTimeMillis(),
        )
        val nextIndex = maxOf(1L, announcementState.lastAnnouncedTimeIndex.toLong() + 1L)
        val nextThresholdSeconds =
            nextIndex * announcementState.timeIntervalSeconds.toLong()
        val remainingSeconds = nextThresholdSeconds - elapsedSeconds.toLong()
        val delayMillis = maxOf(
            TIME_ANNOUNCEMENT_RETRY_MILLIS,
            remainingSeconds * 1000L,
        )
        announcementHandler.postDelayed(timeAnnouncementRunnable, delayMillis)
    }

    /** Advances a time-based schedule without waiting for another GPS fix. */
    private fun announceTimeIfDue(referenceMillis: Long) {
        val announcementState = currentAnnouncementState() ?: return
        if (!announcementState.enabled || !announcementState.isTimeBased) {
            return
        }
        val session = loadCachedSession() ?: return
        if (session.status != ActiveActivitySessionData.STATUS_RECORDING) {
            return
        }
        val result = AnnouncementScheduler.onElapsedTime(
            state = announcementState,
            elapsedSeconds = SessionTiming.elapsedSeconds(session, referenceMillis),
        )
        if (result.state == announcementState) {
            return
        }
        if (!cacheAnnouncementState(
                result.state,
                persistBeforeSpeech = result.announcements.isNotEmpty(),
            )
        ) {
            return
        }
        for (text in result.announcements) {
            AudioAnnouncer.speak(
                applicationContext,
                text,
                announcementState.duckOtherAudio,
                announcementState.languageTag,
            )
        }
    }

    private fun currentAnnouncementState(): AnnouncementStateData? {
        announcementStateCache.state?.let { return it }
        val state = store.loadAnnouncementState() ?: return null
        announcementStateCache.restore(state, SystemClock.elapsedRealtime())
        return state
    }

    /**
     * Keeps normal GPS progress in memory, checkpoints it periodically, and
     * makes threshold progress durable before the corresponding speech.
     */
    private fun cacheAnnouncementState(
        state: AnnouncementStateData,
        persistBeforeSpeech: Boolean,
    ): Boolean {
        val previousState = announcementStateCache.state
        announcementStateCache.update(state)
        val uptimeMillis = SystemClock.elapsedRealtime()
        val stateToPersist = announcementStateCache.stateToPersist(
            uptimeMillis,
            force = persistBeforeSpeech,
        ) ?: return true
        return try {
            store.saveAnnouncementState(stateToPersist)
            announcementStateCache.markPersisted(uptimeMillis)
            true
        } catch (_: Exception) {
            if (persistBeforeSpeech && previousState != null) {
                announcementStateCache.update(previousState)
            }
            !persistBeforeSpeech
        }
    }

    private fun flushAnnouncementState() {
        val uptimeMillis = SystemClock.elapsedRealtime()
        val state = announcementStateCache.stateToPersist(
            uptimeMillis,
            force = true,
        ) ?: return
        try {
            store.saveAnnouncementState(state)
            announcementStateCache.markPersisted(uptimeMillis)
        } catch (_: Exception) {
            // Announcement progress must never make recording teardown fail.
        }
    }

    /**
     * Feeds a fix received while auto-paused. Collection keeps running (the
     * location listener is never unregistered for an automatic pause) so
     * movement can resume the recording without user interaction. Up to 2
     * moving candidates are buffered so resuming does not drop the start of
     * movement.
     */
    private fun onAutoPausedLocationFix(session: ActiveActivitySessionData, location: Location) {
        val detector = autoPauseDetector ?: return
        val nowMillis = if (location.time > 0) location.time else System.currentTimeMillis()
        if (lastPointEpochMillis != null && nowMillis <= lastPointEpochMillis!!) {
            return
        }
        if (lastValidGpsReceivedAtMillis != null && nowMillis <= lastValidGpsReceivedAtMillis!!) {
            return
        }
        val transition = detector.onAutoPausedPoint(movementSample(location, nowMillis))
        val accurate = isTrackpointAccurate(location)
        val heartbeatEligible = isHeartbeatEligible(location, accurate)
        if (heartbeatEligible) {
            lastValidGpsReceivedAtMillis = nowMillis
            ActivityRecorderCoordinator.emitLocationFix(IsoTime.format(Date(nowMillis)))
        }
        if (transition != MovementAutoPauseTransition.AUTO_RESUME) {
            if (detector.consecutiveMovingSamples == 0) {
                autoResumeCandidateBuffer.clear()
            } else if (accurate) {
                val speedOk = !location.hasSpeed() ||
                    location.speed <= MAX_JUMP_SPEED_METERS_PER_SECOND
                val prevBuffered = autoResumeCandidateBuffer.lastOrNull()
                val refLat = prevBuffered?.point?.latitude ?: lastPointLatitude
                val refLon = prevBuffered?.point?.longitude ?: lastPointLongitude
                val refMillis = prevBuffered?.timestampMillis ?: lastPointEpochMillis
                val jumpOk = if (refLat != null && refLon != null && refMillis != null) {
                    val dist = GeoDistance.haversineMeters(
                        refLat,
                        refLon,
                        location.latitude,
                        location.longitude,
                    )
                    val dt = maxOf(
                        (nowMillis - refMillis) / 1000.0,
                        MIN_SPEED_INTERVAL_SECONDS,
                    )
                    nowMillis > refMillis && (dist / dt) <= MAX_JUMP_SPEED_METERS_PER_SECOND
                } else {
                    true
                }
                if (speedOk && jumpOk) {
                    val candidate = buildRecordedPoint(location, nowMillis, segmentIndex = 0)
                    while (autoResumeCandidateBuffer.size >= AUTO_RESUME_BUFFER_CAPACITY) {
                        autoResumeCandidateBuffer.removeFirst()
                    }
                    autoResumeCandidateBuffer.addLast(BufferedResumeFix(nowMillis, candidate))
                }
            }
            return
        }
        val buffered = autoResumeCandidateBuffer.toList()
        autoResumeCandidateBuffer.clear()
        val isNewSegment = lastPointEpochMillis != null
        val targetSegmentIndex = if (isNewSegment) {
            session.currentSegmentIndex + 1
        } else {
            session.currentSegmentIndex
        }

        val pointsToWrite = ArrayList<RecordedActivityPointData>(buffered.size + 1)
        var lastBufferedMillis: Long? = null
        for (item in buffered) {
            pointsToWrite.add(item.point.copy(segmentIndex = targetSegmentIndex))
            lastBufferedMillis = item.timestampMillis
        }
        var lastWrittenMillis = lastBufferedMillis ?: nowMillis
        if (accurate) {
            val triggerOk = when {
                pointsToWrite.isNotEmpty() && lastBufferedMillis != null -> {
                    val prev = pointsToWrite.last()
                    val dist = GeoDistance.haversineMeters(
                        prev.latitude,
                        prev.longitude,
                        location.latitude,
                        location.longitude,
                    )
                    val dt = maxOf(
                        (nowMillis - lastBufferedMillis) / 1000.0,
                        MIN_SPEED_INTERVAL_SECONDS,
                    )
                    nowMillis > lastBufferedMillis &&
                        (dist / dt) <= MAX_JUMP_SPEED_METERS_PER_SECOND
                }
                else -> {
                    val speedOk = !location.hasSpeed() ||
                        location.speed <= MAX_JUMP_SPEED_METERS_PER_SECOND
                    val prevLat = lastPointLatitude
                    val prevLon = lastPointLongitude
                    val prevMillis = lastPointEpochMillis
                    val jumpOk = if (prevLat != null && prevLon != null && prevMillis != null) {
                        val dist = GeoDistance.haversineMeters(
                            prevLat,
                            prevLon,
                            location.latitude,
                            location.longitude,
                        )
                        val dt = maxOf(
                            (nowMillis - prevMillis) / 1000.0,
                            MIN_SPEED_INTERVAL_SECONDS,
                        )
                        nowMillis > prevMillis &&
                            (dist / dt) <= MAX_JUMP_SPEED_METERS_PER_SECOND
                    } else {
                        true
                    }
                    speedOk && jumpOk
                }
            }
            if (triggerOk) {
                pointsToWrite.add(buildRecordedPoint(location, nowMillis, targetSegmentIndex))
                lastWrittenMillis = nowMillis
            }
        }
        val hasPointsToWrite = pointsToWrite.isNotEmpty()
        val newSegmentIndex = if (hasPointsToWrite && isNewSegment) {
            session.currentSegmentIndex + 1
        } else {
            session.currentSegmentIndex
        }
        val resumeAnchorMillis = if (hasPointsToWrite) {
            IsoTime.toEpochMillis(pointsToWrite.first().timestamp) ?: nowMillis
        } else {
            nowMillis
        }
        val resumed = session.copy(
            status = ActiveActivitySessionData.STATUS_RECORDING,
            resumedAt = IsoTime.format(Date(resumeAnchorMillis)),
            pausedAt = null,
            currentSegmentIndex = newSegmentIndex,
            pausedAutomatically = false,
        )
        saveSession(resumed)
        ActivityRecorderCoordinator.emitSession(
            ActivityRecorderCoordinator.TYPE_AUTO_RESUMED,
            resumed,
        )
        // Queue the state cue before this fix can enqueue a progress update.
        speakTransitionCue(autoPaused = false)

        if (hasPointsToWrite) {
            try {
                store.appendPoints(pointsToWrite, sync = true)
            } catch (_: Exception) {
                persistFailure()
                ActivityRecorderCoordinator.emitFailed(
                    ActivityRecorderCoordinator.REASON_PERSISTENCE_FAILED,
                )
                stopCollection()
                stopForegroundCompat()
                stopSelf()
                return
            }
            val lastWritten = pointsToWrite.last()
            lastPointEpochMillis = lastWrittenMillis
            lastPointLatitude = lastWritten.latitude
            lastPointLongitude = lastWritten.longitude
            resumedFromPause = false
            ActivityRecorderCoordinator.emitPointBatch(
                pointsToWrite,
                resumed.localSessionId,
                nextPointOffset,
            )
            nextPointOffset += pointsToWrite.size
            for ((index, point) in pointsToWrite.withIndex()) {
                val pointMillis = IsoTime.toEpochMillis(point.timestamp) ?: lastWrittenMillis
                announceIfDue(
                    pointMillis,
                    point.latitude,
                    point.longitude,
                    isNewSegment = isNewSegment && index == 0,
                )
            }
        } else {
            resumedFromPause = isNewSegment
        }
        scheduleNextTimeAnnouncement()
    }

    private fun transitionToAutoPaused(session: ActiveActivitySessionData, nowMillis: Long) {
        autoResumeCandidateBuffer.clear()
        // Back-date the pause to when movement last stopped so the stillness
        // delay is not counted as recorded time.
        val anchorMillis = IsoTime.toEpochMillis(session.resumedAt ?: session.startedAt)
        val pausedAtMillis = (autoPauseDetector?.lastMovementAtMillis ?: nowMillis)
            .coerceAtLeast(anchorMillis ?: Long.MIN_VALUE)
            .coerceAtMost(nowMillis)
        val paused = session.copy(
            status = ActiveActivitySessionData.STATUS_PAUSED,
            pausedAt = IsoTime.format(Date(pausedAtMillis)),
            elapsedDurationSeconds = session.elapsedSecondsAt(pausedAtMillis),
            pausedAutomatically = true,
        )
        saveSession(paused)
        store.syncPoints()
        ActivityRecorderCoordinator.emitSession(
            ActivityRecorderCoordinator.TYPE_AUTO_PAUSED,
            paused,
        )
        // Cancel queued progress speech before announcing the state change.
        AudioAnnouncer.stop()
        speakTransitionCue(autoPaused = true)
        flushAnnouncementState()
        announcementHandler.removeCallbacks(timeAnnouncementRunnable)
        // Deliberately does not call `stopCollection()`: an automatic pause
        // must keep monitoring location so movement can resume the recording
        // without user interaction, unlike a manual pause which stops
        // collection entirely (see `stopCollection`).
    }

    private fun speakTransitionCue(autoPaused: Boolean) {
        val announcementState = currentAnnouncementState() ?: return
        val message = announcementState.transitionMessage(autoPaused) ?: return
        AudioAnnouncer.speak(
            applicationContext,
            message,
            announcementState.duckOtherAudio,
            announcementState.languageTag,
        )
    }

    private fun movementSample(location: Location, nowMillis: Long): MovementSample {
        val speed = if (location.hasSpeed() &&
            location.speed.isFinite() &&
            location.speed >= 0f &&
            location.speed <= MAX_JUMP_SPEED_METERS_PER_SECOND
        ) {
            location.speed.toDouble()
        } else {
            null
        }
        return MovementSample(
            timestampMillis = nowMillis,
            latitude = location.latitude,
            longitude = location.longitude,
            speedMetersPerSecond = speed,
            horizontalAccuracyMeters =
                if (location.hasAccuracy()) location.accuracy.toDouble() else null,
        )
    }

    /**
     * Selects a single location provider, preferring GPS for its precision.
     *
     * The network provider is used only as a fallback when GPS is unavailable.
     * Subscribing to both simultaneously interleaves a precise GPS stream with
     * low-accuracy WiFi/cell triangulation, which surfaces as "ghost" points
     * hundreds of meters to kilometers off the real track (the network fixes
     * also lack altitude). Picking one provider avoids that artifact; the
     * accuracy gate in [onLocationFix] guards the remaining fallback case.
     */
    private fun selectProviders(
        manager: LocationManager,
        hasFine: Boolean,
        hasCoarse: Boolean,
    ): List<String> {
        val gpsEnabled = isProviderEnabled(manager, LocationManager.GPS_PROVIDER)
        if (hasFine && gpsEnabled) {
            return listOf(LocationManager.GPS_PROVIDER)
        }
        val networkEnabled = isProviderEnabled(manager, LocationManager.NETWORK_PROVIDER)
        if ((hasFine || hasCoarse) && networkEnabled) {
            return listOf(LocationManager.NETWORK_PROVIDER)
        }
        return emptyList()
    }

    private fun isProviderEnabled(manager: LocationManager, provider: String): Boolean {
        return try {
            manager.isProviderEnabled(provider)
        } catch (_: Exception) {
            false
        }
    }

    /**
     * DEM + barometer + GPS altitude fusion for the track `<ele>` / gain path.
     * Falls back to raw GPS altitude when no local HGT tile and no barometer.
     */
    private fun fusedElevationMeters(location: Location): Double? {
        val dem = demReader?.sampleMeters(location.latitude, location.longitude)
        val baro = barometerTracker?.altitudeMeters()
        val gps = if (location.hasAltitude()) location.altitude else null
        return elevationFuser.fuse(dem, baro, gps)
    }

    private fun startBarometer() {
        val tracker = barometerTracker ?: BarometerTracker(applicationContext).also {
            barometerTracker = it
        }
        tracker.start()
    }

    private fun stopBarometer() {
        barometerTracker?.stop()
    }

    private fun verticalAccuracy(location: Location): Double? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            location.hasVerticalAccuracy()
        ) {
            location.verticalAccuracyMeters.toDouble()
        } else {
            null
        }
    }

    private fun bearingAccuracy(location: Location): Double? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            location.hasBearingAccuracy()
        ) {
            location.bearingAccuracyDegrees.toDouble()
        } else {
            null
        }
    }

    private fun speedAccuracy(location: Location): Double? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            location.hasSpeedAccuracy()
        ) {
            location.speedAccuracyMetersPerSecond.toDouble()
        } else {
            null
        }
    }

    private fun hasPermission(permission: String): Boolean {
        return ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun hasAnyLocationPermission(): Boolean {
        return hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
            hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
    }

    /**
     * Whether this service may declare [ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE].
     *
     * Android 14 (API 34) validates every declared foreground-service type at
     * `startForeground` time. The `connectedDevice` type requires the app to
     * *hold at runtime* one of the nearby-device permissions; the only ones this
     * app declares (`BLUETOOTH_CONNECT`/`BLUETOOTH_SCAN`) are runtime
     * permissions that a user who never paired a sensor has never granted.
     *
     * Requesting the type unconditionally therefore threw `SecurityException`
     * for plain GPS-only recordings, which `startForegroundOrFail` reported as
     * a lost location permission and the recording never started. Only claim
     * the type when the session actually binds a sensor AND the permission is
     * granted.
     */
    @VisibleForTesting
    internal fun canDeclareConnectedDeviceType(session: ActiveActivitySessionData?): Boolean {
        if (session == null || !session.hasAnySensorBinding()) {
            return false
        }
        return hasPermission(Manifest.permission.BLUETOOTH_CONNECT) ||
            hasPermission(Manifest.permission.BLUETOOTH_SCAN)
    }

    private fun startForegroundCompat(title: String, text: String) {
        val notification = buildNotification(title, text)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            // `location` is always required; `connectedDevice` is added only
            // when it is both needed and permitted (see the doc above).
            var types = ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            if (canDeclareConnectedDeviceType(loadCachedSession())) {
                types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
            }
            startForeground(NOTIFICATION_ID, notification, types)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun startForegroundOrFail(title: String, text: String): Boolean {
        return try {
            startForegroundCompat(title, text)
            true
        } catch (_: SecurityException) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_PERMISSION_LOST,
            )
            stopSelf()
            false
        } catch (_: RuntimeException) {
            persistFailure()
            ActivityRecorderCoordinator.emitFailed(
                ActivityRecorderCoordinator.REASON_LOCATION_STREAM_FAILED,
            )
            stopSelf()
            false
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun buildNotification(title: String, text: String): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val contentIntent = launchIntent?.let {
            PendingIntent.getActivity(
                this,
                0,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(text)
            // White-on-transparent mark — launcher mipmaps render as a blank
            // square in the status bar (Android keeps alpha only).
            .setSmallIcon(R.drawable.ic_notification)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .apply { contentIntent?.let { setContentIntent(it) } }
            .build()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(CHANNEL_ID) != null) {
            return
        }
        val channel = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.activity_recording_channel_name),
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = getString(R.string.activity_recording_channel_description)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun defaultTitle(): String {
        return getString(R.string.activity_recording_notification_title)
    }

    private fun defaultText(): String {
        return getString(R.string.activity_recording_notification_text)
    }

    override fun onDestroy() {
        AudioAnnouncer.stop()
        if (loadCachedSession()?.isActive == true) {
            flushAnnouncementState()
        }
        store.syncPoints()
        stopCollection()
        stopSensorCapture()
        stopBarometer()
        demReader?.close()
        demReader = null
        releaseWakeLock()
        cachedSession = null
        if (activeInstance === this) {
            activeInstance = null
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        @Volatile
        private var activeInstance: ActivityRecorderService? = null

        const val ACTION_START = "com.aicon.strivara.activity.action.START"
        const val ACTION_PAUSE = "com.aicon.strivara.activity.action.PAUSE"
        const val ACTION_RESUME = "com.aicon.strivara.activity.action.RESUME"
        const val ACTION_STOP = "com.aicon.strivara.activity.action.STOP"
        private const val ACTION_RECONNECT = "com.aicon.strivara.activity.action.RECONNECT"

        const val EXTRA_TITLE = "title"
        const val EXTRA_TEXT = "text"

        private const val CHANNEL_ID = "activity_recording"
        private const val NOTIFICATION_ID = 4711

        /** Namespaced so this lock is attributable in `dumpsys power`. */
        private const val WAKE_LOCK_TAG = "strivara:activity-recording"

        // Mirror the Dart location/segment policy constants.
        private const val MIN_UPDATE_INTERVAL_MS = 1000L
        private const val MIN_UPDATE_DISTANCE_METERS = 0f
        private const val MAX_TIME_GAP_MILLIS = 30_000L
        private const val MAX_ACCURACY_METERS = 30f
        private const val MAX_HEARTBEAT_ACCURACY_METERS = 80f
        private const val MAX_FIX_AGE_NANOS = 15_000_000_000L
        private const val MAX_JUMP_SPEED_METERS_PER_SECOND = 50.0
        private const val MIN_SPEED_INTERVAL_SECONDS = 1.0
        private const val MAX_CONSECUTIVE_JUMP_DROPS = 3
        private const val STATIONARY_MIN_RADIUS_METERS = 2.5
        private const val STATIONARY_MAX_RADIUS_METERS = 5.0
        private const val STATIONARY_ACCURACY_FACTOR = 0.25
        private const val STATIONARY_MAX_SPEED_MPS = 0.45f
        private const val AUTO_RESUME_BUFFER_CAPACITY = 2
        private const val MIN_TIME_ANNOUNCEMENT_INTERVAL_SECONDS = 60
        private const val MAX_TIME_ANNOUNCEMENT_INTERVAL_SECONDS = 3600
        private const val TIME_ANNOUNCEMENT_RETRY_MILLIS = 1000L

        internal fun onSessionUpdated(session: ActiveActivitySessionData?) {
            activeInstance?.cachedSession = session
        }

        private fun baseIntent(context: Context, action: String): Intent {
            return Intent(context, ActivityRecorderService::class.java).setAction(action)
        }

        fun recover(context: Context): ActiveActivitySessionData? {
            val store = ActiveActivityStore.of(context)
            val session = store.loadSession() ?: return null
            if (session.status == ActiveActivitySessionData.STATUS_FAILED) {
                val paused = session.copy(
                    status = ActiveActivitySessionData.STATUS_PAUSED,
                    pausedAt = IsoTime.nowUtc(),
                    endedAt = null,
                )
                store.saveSession(paused)
                onSessionUpdated(paused)
                activeInstance?.handlePause()
                return paused
            }
            if (!session.requiresLocationMonitoring ||
                activeInstance?.collectingSessionId == session.localSessionId
            ) {
                return session
            }
            val recovered = SessionTiming.afterInterruption(
                session,
                store.lastPoint()?.timestamp?.let(IsoTime::toEpochMillis),
                System.currentTimeMillis(),
            )
            store.saveSession(recovered)
            onSessionUpdated(recovered)
            try {
                ContextCompat.startForegroundService(
                    context,
                    baseIntent(context, ACTION_RECONNECT),
                )
            } catch (_: RuntimeException) {
                val paused = recovered.copy(
                    status = ActiveActivitySessionData.STATUS_PAUSED,
                    pausedAt = IsoTime.nowUtc(),
                )
                store.saveSession(paused)
                onSessionUpdated(paused)
                ActivityRecorderCoordinator.emitFailed(
                    ActivityRecorderCoordinator.REASON_LOCATION_STREAM_FAILED,
                )
                return paused
            }
            return recovered
        }

        fun start(context: Context, title: String?, text: String?) {
            val intent = baseIntent(context, ACTION_START)
            title?.let { intent.putExtra(EXTRA_TITLE, it) }
            text?.let { intent.putExtra(EXTRA_TEXT, it) }
            ContextCompat.startForegroundService(context, intent)
        }

        fun pause(context: Context) {
            context.startService(baseIntent(context, ACTION_PAUSE))
        }

        fun resume(context: Context) {
            ContextCompat.startForegroundService(
                context,
                baseIntent(context, ACTION_RESUME),
            )
        }

        fun stop(context: Context) {
            context.startService(baseIntent(context, ACTION_STOP))
        }
    }
}
