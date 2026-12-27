import Foundation
import CoreLocation
import Dispatch

/// CoreLocation-backed recorder that persists points to the native active store
/// before notifying Flutter.
///
/// Mirrors the Android `ActivityRecorderService` collection loop. The manager is
/// configured for background fitness tracking: background updates enabled,
/// automatic pausing disabled, the system background indicator shown, and the
/// `.fitness` activity type. Segment policy matches the Dart recorder: a new
/// segment starts after a pause/resume boundary or a large time gap between
/// fixes. Coordinates are never written to diagnostics.
///
/// **External sensors are owned by Dart on this platform.** Unlike Android —
/// where the foreground service takes over the BLE connection because a
/// backgrounded Dart isolate cannot hold one reliably — iOS keeps the
/// `universal_ble` connection alive through the `bluetooth-central` background
/// mode. `ActivityRecordingService` persists readings in the native sensor log
/// and stamps them onto points when draining, and `hrDeviceId`/`powerDeviceId`/`cadenceDeviceId`
/// are never sent to this recorder. Points written here leave the sensor fields
/// nil by design; do not add a second CoreBluetooth connection here without
/// first removing the Dart-side one, or the two will fight over the same
/// peripheral's notifications.
@MainActor
final class CoreLocationActivityRecorder:
    NSObject,
    @preconcurrency CLLocationManagerDelegate {
    private struct BufferedResumeFix {
        let timestampMillis: Int64
        let point: RecordedActivityPointData
    }

    /// Always receive unfiltered updates while actively recording; stationary
    /// jitter is gated in software so GPS heartbeats stay alive.
    private static let distanceFilterMeters: CLLocationDistance = kCLDistanceFilterNone

    /// Time gap (ms) without any valid fix beyond which a new track segment is started.
    private static let maxTimeGapMillis: Int64 = 30_000
    private static let maxAccuracyMeters: CLLocationAccuracy = 30
    private static let maxHeartbeatAccuracyMeters: CLLocationAccuracy = 80
    private static let maxFixAgeSeconds: TimeInterval = 15.0
    private static let maxJumpSpeedMetersPerSecond: Double = 50.0
    private static let minSpeedIntervalSeconds: Double = 1.0
    private static let maxConsecutiveJumpDrops = 3
    private static let stationaryMinRadiusMeters: Double = 2.5
    private static let stationaryMaxRadiusMeters: Double = 5.0
    private static let stationaryAccuracyFactor: Double = 0.25
    private static let stationaryMaxSpeedMps: CLLocationSpeed = 0.45
    private static let autoResumeBufferCapacity = 2
    private static let minTimeAnnouncementIntervalSeconds = 60
    private static let maxTimeAnnouncementIntervalSeconds = 3600

    private let store: ActiveActivityStore
    private let manager: CLLocationManager
    private let announcementStateCache = AnnouncementStateCache()

    private var lastPointEpochMillis: Int64?
    private var lastPointLatitude: Double?
    private var lastPointLongitude: Double?
    private var lastValidGpsReceivedAtMillis: Int64?
    private var consecutiveJumpDrops = 0
    private var lastRejectedJumpLat: Double?
    private var lastRejectedJumpLon: Double?
    private var lastRejectedJumpMillis: Int64?
    private var autoResumeCandidateBuffer: [BufferedResumeFix] = []
    private var resumedFromPause = false
    private var isCollecting = false
    private var autoPauseDetector: MovementAutoPauseDetector?
    private var nextPointOffset = 0
    private var timeAnnouncementTimer: DispatchSourceTimer?

    init(store: ActiveActivityStore, manager: CLLocationManager = CLLocationManager()) {
        self.store = store
        self.manager = manager
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = CoreLocationActivityRecorder.distanceFilterMeters
        manager.activityType = .fitness
        manager.pausesLocationUpdatesAutomatically = false
    }

    /// Starts (or resumes) location collection. Restores the last persisted
    /// point timestamp so gap-based segmentation survives an app restart.
    /// Returns false and emits a typed failure when location use is denied.
    @discardableResult
    func startCollection() -> Bool {
        if isCollecting {
            return true
        }
        let status = currentAuthorizationStatus()
        switch status {
        case .denied, .restricted:
            ActivityRecorderCoordinator.shared.emitFailed(
                ActivityRecorderCoordinator.reasonPermissionLost
            )
            return false
        case .notDetermined:
            // Background recording needs Always; request it and let the user
            // retry once the permission upgrade is complete.
            manager.requestAlwaysAuthorization()
            ActivityRecorderCoordinator.shared.emitFailed(
                ActivityRecorderCoordinator.reasonPermissionLost
            )
            return false
        case .authorizedWhenInUse:
            // "When In Use" cannot record while backgrounded; surface the
            // missing Always grant and request an upgrade for the next attempt.
            manager.requestAlwaysAuthorization()
            ActivityRecorderCoordinator.shared.emitFailed(
                ActivityRecorderCoordinator.reasonPermissionLost
            )
            return false
        default:
            break
        }

        if status == .authorizedAlways {
            manager.allowsBackgroundLocationUpdates = true
            manager.showsBackgroundLocationIndicator = true
        }

        restoreAnnouncementState()
        let lastStored = store.lastPoint()
        let lastStoredMillis = IsoTime.toEpochMillis(lastStored?.timestamp)
        lastPointEpochMillis = lastStoredMillis
        lastPointLatitude = lastStored?.latitude
        lastPointLongitude = lastStored?.longitude
        lastValidGpsReceivedAtMillis = lastStoredMillis
        consecutiveJumpDrops = 0
        lastRejectedJumpLat = nil
        lastRejectedJumpLon = nil
        lastRejectedJumpMillis = nil
        autoResumeCandidateBuffer.removeAll()
        let session = store.loadSession()
        manager.distanceFilter = kCLDistanceFilterNone
        let nowMillis = Int64(Date().timeIntervalSince1970 * 1000)
        autoPauseDetector = MovementAutoPauseDetector(config: MovementAutoPauseConfig(
            enabled: session?.autoPauseEnabled ?? false,
            pauseDelayMillis: Int64((session?.autoPauseDelaySeconds ?? 5)) * 1000
        ))
        // Anchor stillness to this collection (re)start, not the last stored
        // point: that point can predate a manual pause, which would let the
        // first slow fix auto-pause immediately.
        autoPauseDetector?.reset(movementAtMillis: nowMillis)
        nextPointOffset = store.pointCount()
        manager.startUpdatingLocation()
        startTerminationRecovery()
        isCollecting = true
        scheduleNextTimeAnnouncement()
        return true
    }

    /// Arms significant-location-change monitoring for the duration of a
    /// recording.
    ///
    /// `startUpdatingLocation` alone does not survive the app being terminated
    /// under memory pressure: the process dies, updates stop, and the rest of
    /// the ride is lost silently. Significant-location-change is the only
    /// CoreLocation API that relaunches a terminated app in the background, so
    /// it is armed alongside the high-accuracy stream purely as a wake-up
    /// trigger. Its own coarse fixes are ignored for the track — see
    /// `AppDelegate` and `resumeAfterRelaunch()`, which re-arm the accurate
    /// stream once the process is back.
    ///
    /// Requires Always authorization, which `startCollection` has verified.
    private func startTerminationRecovery() {
        guard CLLocationManager.significantLocationChangeMonitoringAvailable() else {
            return
        }
        manager.startMonitoringSignificantLocationChanges()
    }

    /// Re-arms collection after iOS relaunched the app for a significant
    /// location change, when a recording session is still active on disk.
    ///
    /// Returns `true` when a recording was resumed. Called from `AppDelegate`
    /// on a location-triggered launch; a no-op for a normal user launch, where
    /// the Dart layer drives recovery through `recover`/`drain` instead.
    @discardableResult
    func resumeAfterRelaunch() -> Bool {
        guard !isCollecting else {
            return false
        }
        guard
            let session = store.loadSession(),
            session.requiresLocationMonitoring
        else {
            return false
        }
        return recoverActiveSession()?.requiresLocationMonitoring == true
            && isCollecting
    }

    func recoverActiveSession() -> ActiveActivitySessionData? {
        guard let session = store.loadSession() else {
            return nil
        }
        if session.status == ActiveActivitySessionData.statusFailed {
            let paused = session.copyWith(
                status: ActiveActivitySessionData.statusPaused,
                pausedAt: .some(IsoTime.nowUtc()),
                endedAt: .some(nil)
            )
            guard store.saveSession(paused) else {
                return session
            }
            stopCollection()
            return paused
        }
        guard session.requiresLocationMonitoring, !isCollecting else {
            return session
        }
        let recovered = SessionTiming.afterInterruption(
            session,
            lastPointMillis: IsoTime.toEpochMillis(store.lastPoint()?.timestamp),
            nowMillis: Int64(Date().timeIntervalSince1970 * 1000)
        )
        guard store.saveSession(recovered) else {
            return session.copyWith(status: ActiveActivitySessionData.statusFailed)
        }
        resumedFromPause = recovered.status == ActiveActivitySessionData.statusRecording
            && store.lastPoint() != nil
        if !startCollection() {
            let paused = recovered.copyWith(
                status: ActiveActivitySessionData.statusPaused,
                pausedAt: .some(IsoTime.nowUtc())
            )
            store.saveSession(paused)
            return paused
        }
        return recovered
    }

    func stopCollection() {
        flushAnnouncementState()
        stopTimeAnnouncementTimer()
        manager.stopUpdatingLocation()
        manager.stopMonitoringSignificantLocationChanges()
        manager.allowsBackgroundLocationUpdates = false
        AudioAnnouncer.shared.stop()
        isCollecting = false
        autoResumeCandidateBuffer.removeAll()
        consecutiveJumpDrops = 0
        lastRejectedJumpLat = nil
        lastRejectedJumpLon = nil
        lastRejectedJumpMillis = nil
        lastValidGpsReceivedAtMillis = nil
        // A manual pause reaches here and must stop monitoring movement
        // entirely, so a manually paused recording can never auto-resume;
        // `startCollection` always rebuilds a fresh detector for the next
        // active period.
        autoPauseDetector = nil
    }

    func stopAfterPersistenceFailure() {
        stopCollection()
        persistFailure()
        ActivityRecorderCoordinator.shared.emitFailed(
            ActivityRecorderCoordinator.reasonPersistenceFailed
        )
    }

    /// Schedules one main-queue callback at the next elapsed-time threshold.
    /// One-shot scheduling avoids polling and serializes state with GPS fixes.
    private func scheduleNextTimeAnnouncement() {
        stopTimeAnnouncementTimer()
        guard isCollecting,
              let announcementState = currentAnnouncementState(),
              announcementState.enabled,
              announcementState.isTimeBased,
              announcementState.timeIntervalSeconds >= Self.minTimeAnnouncementIntervalSeconds,
              announcementState.timeIntervalSeconds <= Self.maxTimeAnnouncementIntervalSeconds,
              announcementState.lastAnnouncedTimeIndex >= 0,
              announcementState.lastAnnouncedTimeIndex < Int.max,
              let session = store.loadSession(),
              session.status == ActiveActivitySessionData.statusRecording else {
            return
        }
        let nowMillis = Int64(Date().timeIntervalSince1970 * 1000)
        let elapsedSeconds = SessionTiming.elapsedSeconds(
            session,
            referenceMillis: nowMillis
        )
        let nextIndex = max(1, Int64(announcementState.lastAnnouncedTimeIndex) + 1)
        let thresholdResult = nextIndex.multipliedReportingOverflow(
            by: Int64(announcementState.timeIntervalSeconds)
        )
        guard !thresholdResult.overflow else {
            return
        }
        let remainingResult = thresholdResult.partialValue.subtractingReportingOverflow(
            Int64(elapsedSeconds)
        )
        guard !remainingResult.overflow else {
            return
        }
        let remainingSeconds = remainingResult.partialValue
        let delaySeconds = max(1, remainingSeconds)

        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + .seconds(Int(delaySeconds)))
        timer.setEventHandler { [weak self] in
            guard let self else {
                return
            }
            self.stopTimeAnnouncementTimer()
            self.announceTimeIfDue()
            self.scheduleNextTimeAnnouncement()
        }
        timeAnnouncementTimer = timer
        timer.resume()
    }

    private func stopTimeAnnouncementTimer() {
        timeAnnouncementTimer?.setEventHandler {}
        timeAnnouncementTimer?.cancel()
        timeAnnouncementTimer = nil
    }

    /// Advances a time-based schedule without waiting for another GPS fix.
    private func announceTimeIfDue() {
        guard isCollecting,
              let announcementState = currentAnnouncementState(),
              announcementState.enabled,
              announcementState.isTimeBased,
              let session = store.loadSession(),
              session.status == ActiveActivitySessionData.statusRecording else {
            return
        }
        let nowMillis = Int64(Date().timeIntervalSince1970 * 1000)
        let result = AnnouncementScheduler.onElapsedTime(
            state: announcementState,
            elapsedSeconds: SessionTiming.elapsedSeconds(
                session,
                referenceMillis: nowMillis
            )
        )
        guard result.state != announcementState else {
            return
        }
        guard cacheAnnouncementState(
            result.state,
            persistBeforeSpeech: !result.announcements.isEmpty
        ) else {
            return
        }
        for text in result.announcements {
            AudioAnnouncer.shared.speak(
                text,
                duck: announcementState.duckOtherAudio,
                languageTag: announcementState.languageTag
            )
        }
    }

    /// Marks that collection is resuming from a pause so the next fix opens a
    /// new segment, matching the Dart segment policy.
    func markResumed() {
        resumedFromPause = true
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        guard isCollecting, !locations.isEmpty else {
            return
        }
        for location in locations {
            guard isCollecting else {
                // A failure earlier in this batch already stopped collection.
                return
            }
            handleLocationFix(location)
        }
    }

    private func isStaleFix(_ location: CLLocation) -> Bool {
        return Date().timeIntervalSince(location.timestamp) > Self.maxFixAgeSeconds
    }

    private func isTrackpointAccurate(_ location: CLLocation) -> Bool {
        return location.horizontalAccuracy >= 0 &&
            location.horizontalAccuracy <= Self.maxAccuracyMeters
    }

    private func isHeartbeatEligible(_ location: CLLocation) -> Bool {
        return location.horizontalAccuracy >= 0 &&
            location.horizontalAccuracy <= Self.maxHeartbeatAccuracyMeters
    }

    private func handleLocationFix(_ location: CLLocation) {
        if isStaleFix(location) {
            return
        }
        guard let session = store.loadSession() else {
            return
        }
        if session.status == ActiveActivitySessionData.statusRecording {
            handleActiveLocationFix(session, location)
        } else if session.status == ActiveActivitySessionData.statusPaused,
            session.pausedAutomatically {
            // A manual pause stops Core Location entirely (see
            // `stopCollection`), so only an auto-paused session can still be
            // receiving fixes here.
            handleAutoPausedLocationFix(session, location)
        }
    }

    private func handleActiveLocationFix(
        _ session: ActiveActivitySessionData,
        _ location: CLLocation
    ) {
        let rawMillis = Int64(location.timestamp.timeIntervalSince1970 * 1000)
        let effectiveMillis = rawMillis > 0
            ? rawMillis
            : Int64(Date().timeIntervalSince1970 * 1000)

        if let previous = lastPointEpochMillis, effectiveMillis <= previous {
            return
        }
        if let lastValid = lastValidGpsReceivedAtMillis, effectiveMillis <= lastValid {
            return
        }

        let accurate = isTrackpointAccurate(location)
        let heartbeatEligible = isHeartbeatEligible(location)

        // Feed the auto-pause detector before the accuracy/speed gates below,
        // so stillness timing advances from wall-clock progress on every fix
        // (including noisy ones the detector itself discounts as movement
        // evidence), matching the Android/Dart recorders.
        let sample = movementSample(location, millis: effectiveMillis)
        let transition: MovementAutoPauseTransition
        if let detector = autoPauseDetector {
            transition = detector.onActivePoint(sample)
        } else {
            transition = .none
        }
        if case .autoPause = transition {
            if heartbeatEligible {
                lastValidGpsReceivedAtMillis = effectiveMillis
                ActivityRecorderCoordinator.shared.emitLocationFix(
                    timestampIso: IsoTime.format(
                        Date(timeIntervalSince1970: Double(effectiveMillis) / 1000)
                    )
                )
            }
            transitionToAutoPaused(session, nowMillis: effectiveMillis)
            return
        }

        guard accurate else {
            if heartbeatEligible {
                lastValidGpsReceivedAtMillis = effectiveMillis
                ActivityRecorderCoordinator.shared.emitLocationFix(
                    timestampIso: IsoTime.format(
                        Date(timeIntervalSince1970: Double(effectiveMillis) / 1000)
                    )
                )
            }
            return
        }

        let isNewSegmentFromPause = resumedFromPause && lastPointEpochMillis != nil
        let isNewSegmentFromOutage: Bool
        if !resumedFromPause,
            let lastValid = lastValidGpsReceivedAtMillis,
            effectiveMillis - lastValid > CoreLocationActivityRecorder.maxTimeGapMillis {
            isNewSegmentFromOutage = true
        } else {
            isNewSegmentFromOutage = false
        }
        var isNewSegment = isNewSegmentFromPause || isNewSegmentFromOutage

        let hasPreviousPoint = !isNewSegment &&
            lastPointEpochMillis != nil &&
            lastPointLatitude != nil &&
            lastPointLongitude != nil
        if !hasPreviousPoint {
            if location.speed >= 0,
                location.speed > CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond {
                return
            }
        } else if let previousMillis = lastPointEpochMillis,
            let previousLat = lastPointLatitude,
            let previousLon = lastPointLongitude {
            let distanceMeters = MovementAutoPauseDetector.haversineMeters(
                previousLat,
                previousLon,
                location.coordinate.latitude,
                location.coordinate.longitude
            )
            let dtSeconds = max(
                Double(effectiveMillis - previousMillis) / 1000.0,
                CoreLocationActivityRecorder.minSpeedIntervalSeconds
            )
            if distanceMeters / dtSeconds > CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond {
                let consistentWithLastRejected: Bool
                if let rejLat = lastRejectedJumpLat,
                    let rejLon = lastRejectedJumpLon,
                    let rejMillis = lastRejectedJumpMillis {
                    let consistencyDistance = MovementAutoPauseDetector.haversineMeters(
                        rejLat,
                        rejLon,
                        location.coordinate.latitude,
                        location.coordinate.longitude
                    )
                    let consistencyDt = max(
                        Double(effectiveMillis - rejMillis) / 1000.0,
                        CoreLocationActivityRecorder.minSpeedIntervalSeconds
                    )
                    consistentWithLastRejected =
                        consistencyDistance / consistencyDt <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond
                } else {
                    consistentWithLastRejected = false
                }
                if consistentWithLastRejected {
                    if consecutiveJumpDrops >= CoreLocationActivityRecorder.maxConsecutiveJumpDrops {
                        isNewSegment = true
                        consecutiveJumpDrops = 0
                        lastRejectedJumpLat = nil
                        lastRejectedJumpLon = nil
                        lastRejectedJumpMillis = nil
                    } else {
                        consecutiveJumpDrops += 1
                        lastRejectedJumpLat = location.coordinate.latitude
                        lastRejectedJumpLon = location.coordinate.longitude
                        lastRejectedJumpMillis = effectiveMillis
                        return
                    }
                } else {
                    consecutiveJumpDrops = 1
                    lastRejectedJumpLat = location.coordinate.latitude
                    lastRejectedJumpLon = location.coordinate.longitude
                    lastRejectedJumpMillis = effectiveMillis
                    return
                }
            }
        }
        consecutiveJumpDrops = 0
        lastRejectedJumpLat = nil
        lastRejectedJumpLon = nil
        lastRejectedJumpMillis = nil

        lastValidGpsReceivedAtMillis = effectiveMillis
        let timestampIso = IsoTime.format(
            Date(timeIntervalSince1970: Double(effectiveMillis) / 1000)
        )
        ActivityRecorderCoordinator.shared.emitLocationFix(timestampIso: timestampIso)

        if !isNewSegment,
            let previousLat = lastPointLatitude,
            let previousLon = lastPointLongitude {
            let jitterRadius: Double
            if location.horizontalAccuracy >= 0 {
                jitterRadius = min(
                    CoreLocationActivityRecorder.stationaryMaxRadiusMeters,
                    max(
                        CoreLocationActivityRecorder.stationaryMinRadiusMeters,
                        CoreLocationActivityRecorder.stationaryAccuracyFactor * location.horizontalAccuracy
                    )
                )
            } else {
                jitterRadius = CoreLocationActivityRecorder.stationaryMinRadiusMeters
            }
            let distanceFromLast = MovementAutoPauseDetector.haversineMeters(
                previousLat,
                previousLon,
                location.coordinate.latitude,
                location.coordinate.longitude
            )
            let isLowSpeed = location.speed < 0 ||
                location.speed < CoreLocationActivityRecorder.stationaryMaxSpeedMps
            if distanceFromLast < jitterRadius && isLowSpeed {
                resumedFromPause = false
                return
            }
        }

        let segmentIndex = isNewSegment
            ? session.currentSegmentIndex + 1
            : session.currentSegmentIndex
        resumedFromPause = false

        let point = makePoint(location, millis: effectiveMillis, segmentIndex: segmentIndex)

        // Persist the advanced segment index before the point so session
        // metadata is never behind the stored points across a crash/restart
        // boundary.
        if isNewSegment {
            guard store.saveSession(session.copyWith(currentSegmentIndex: segmentIndex)) else {
                stopCollection()
                return
            }
        }

        do {
            try store.appendPoints([point])
        } catch {
            stopAfterPersistenceFailure()
            return
        }

        lastPointEpochMillis = effectiveMillis
        lastPointLatitude = point.latitude
        lastPointLongitude = point.longitude

        ActivityRecorderCoordinator.shared.emitPointBatch(
            [point],
            localSessionId: session.localSessionId,
            pointOffset: nextPointOffset
        )
        nextPointOffset += 1
        announceForBatch([point], isNewSegmentFlags: [isNewSegment], session: session)
    }

    /// Feeds a fix received while auto-paused. Core Location keeps running
    /// (never stopped for an automatic pause) so movement can resume the
    /// recording without user interaction. Moving candidate fixes are buffered
    /// (up to 2) so resuming does not lose the start of movement.
    private func handleAutoPausedLocationFix(
        _ session: ActiveActivitySessionData,
        _ location: CLLocation
    ) {
        guard let detector = autoPauseDetector else {
            return
        }
        let rawMillis = Int64(location.timestamp.timeIntervalSince1970 * 1000)
        let effectiveMillis = rawMillis > 0
            ? rawMillis
            : Int64(Date().timeIntervalSince1970 * 1000)
        if let previous = lastPointEpochMillis, effectiveMillis <= previous {
            return
        }
        if let lastValid = lastValidGpsReceivedAtMillis, effectiveMillis <= lastValid {
            return
        }
        let transition = detector.onAutoPausedPoint(movementSample(location, millis: effectiveMillis))
        let accurate = isTrackpointAccurate(location)
        let heartbeatEligible = isHeartbeatEligible(location)
        if heartbeatEligible {
            lastValidGpsReceivedAtMillis = effectiveMillis
            ActivityRecorderCoordinator.shared.emitLocationFix(
                timestampIso: IsoTime.format(
                    Date(timeIntervalSince1970: Double(effectiveMillis) / 1000)
                )
            )
        }
        guard case .autoResume = transition else {
            if detector.consecutiveMovingSamples == 0 {
                autoResumeCandidateBuffer.removeAll()
            } else if accurate {
                let speedOk = location.speed < 0 ||
                    location.speed <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond
                let prevBuffered = autoResumeCandidateBuffer.last
                let refLat = prevBuffered?.point.latitude ?? lastPointLatitude
                let refLon = prevBuffered?.point.longitude ?? lastPointLongitude
                let refMillis = prevBuffered?.timestampMillis ?? lastPointEpochMillis
                let jumpOk: Bool
                if let refLat = refLat, let refLon = refLon, let refMillis = refMillis {
                    let dist = MovementAutoPauseDetector.haversineMeters(
                        refLat,
                        refLon,
                        location.coordinate.latitude,
                        location.coordinate.longitude
                    )
                    let dt = max(
                        Double(effectiveMillis - refMillis) / 1000.0,
                        CoreLocationActivityRecorder.minSpeedIntervalSeconds
                    )
                    jumpOk = effectiveMillis > refMillis &&
                        (dist / dt) <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond
                } else {
                    jumpOk = true
                }
                if speedOk && jumpOk {
                    let candidate = makePoint(location, millis: effectiveMillis, segmentIndex: 0)
                    while autoResumeCandidateBuffer.count >= CoreLocationActivityRecorder.autoResumeBufferCapacity {
                        autoResumeCandidateBuffer.removeFirst()
                    }
                    autoResumeCandidateBuffer.append(
                        BufferedResumeFix(timestampMillis: effectiveMillis, point: candidate)
                    )
                }
            }
            return
        }
        let buffered = autoResumeCandidateBuffer
        autoResumeCandidateBuffer.removeAll()
        let isNewSegment = lastPointEpochMillis != nil
        let targetSegmentIndex = isNewSegment
            ? session.currentSegmentIndex + 1
            : session.currentSegmentIndex

        var pointsToWrite: [RecordedActivityPointData] = []
        var lastBufferedMillis: Int64?
        for item in buffered {
            let p = item.point
            pointsToWrite.append(RecordedActivityPointData(
                timestamp: p.timestamp,
                latitude: p.latitude,
                longitude: p.longitude,
                segmentIndex: targetSegmentIndex,
                elevationMeters: p.elevationMeters,
                horizontalAccuracyMeters: p.horizontalAccuracyMeters,
                verticalAccuracyMeters: p.verticalAccuracyMeters,
                headingDegrees: p.headingDegrees,
                headingAccuracyDegrees: p.headingAccuracyDegrees,
                speedMetersPerSecond: p.speedMetersPerSecond,
                speedAccuracyMetersPerSecond: p.speedAccuracyMetersPerSecond,
                heartRateBpm: p.heartRateBpm,
                powerWatts: p.powerWatts,
                cadenceRpm: p.cadenceRpm
            ))
            lastBufferedMillis = item.timestampMillis
        }
        var lastWrittenMillis = lastBufferedMillis ?? effectiveMillis
        if accurate {
            let triggerOk: Bool
            if let prevPoint = pointsToWrite.last, let prevMillis = lastBufferedMillis {
                let dist = MovementAutoPauseDetector.haversineMeters(
                    prevPoint.latitude,
                    prevPoint.longitude,
                    location.coordinate.latitude,
                    location.coordinate.longitude
                )
                let dt = max(
                    Double(effectiveMillis - prevMillis) / 1000.0,
                    CoreLocationActivityRecorder.minSpeedIntervalSeconds
                )
                triggerOk = effectiveMillis > prevMillis &&
                    (dist / dt) <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond
            } else {
                let speedOk = location.speed < 0 ||
                    location.speed <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond
                let jumpOk: Bool
                if let prevLat = lastPointLatitude,
                    let prevLon = lastPointLongitude,
                    let prevMillis = lastPointEpochMillis {
                    let dist = MovementAutoPauseDetector.haversineMeters(
                        prevLat,
                        prevLon,
                        location.coordinate.latitude,
                        location.coordinate.longitude
                    )
                    let dt = max(
                        Double(effectiveMillis - prevMillis) / 1000.0,
                        CoreLocationActivityRecorder.minSpeedIntervalSeconds
                    )
                    jumpOk = effectiveMillis > prevMillis &&
                        (dist / dt) <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond
                } else {
                    jumpOk = true
                }
                triggerOk = speedOk && jumpOk
            }
            if triggerOk {
                pointsToWrite.append(
                    makePoint(location, millis: effectiveMillis, segmentIndex: targetSegmentIndex)
                )
                lastWrittenMillis = effectiveMillis
            }
        }
        let hasPointsToWrite = !pointsToWrite.isEmpty
        let newSegmentIndex = (hasPointsToWrite && isNewSegment)
            ? session.currentSegmentIndex + 1
            : session.currentSegmentIndex
        let resumeAnchorMillis: Int64
        if hasPointsToWrite, let firstMillis = IsoTime.toEpochMillis(pointsToWrite.first!.timestamp) {
            resumeAnchorMillis = firstMillis
        } else {
            resumeAnchorMillis = effectiveMillis
        }
        let resumed = session.copyWith(
            status: ActiveActivitySessionData.statusRecording,
            resumedAt: .some(IsoTime.format(Date(timeIntervalSince1970: Double(resumeAnchorMillis) / 1000))),
            pausedAt: .some(nil),
            currentSegmentIndex: newSegmentIndex,
            pausedAutomatically: false
        )
        guard store.saveSession(resumed) else {
            stopAfterPersistenceFailure()
            return
        }
        ActivityRecorderCoordinator.shared.emitSession(
            type: ActivityRecorderCoordinator.eventAutoResumed,
            session: resumed
        )
        // Queue the state cue before this fix can enqueue a progress update.
        speakTransitionCue(autoPaused: false)

        if hasPointsToWrite {
            do {
                try store.appendPoints(pointsToWrite)
            } catch {
                stopAfterPersistenceFailure()
                return
            }
            let lastWritten = pointsToWrite.last!
            lastPointEpochMillis = lastWrittenMillis
            lastPointLatitude = lastWritten.latitude
            lastPointLongitude = lastWritten.longitude
            resumedFromPause = false
            ActivityRecorderCoordinator.shared.emitPointBatch(
                pointsToWrite,
                localSessionId: resumed.localSessionId,
                pointOffset: nextPointOffset
            )
            nextPointOffset += pointsToWrite.count
            var flags = Array(repeating: false, count: pointsToWrite.count)
            if isNewSegment {
                flags[0] = true
            }
            announceForBatch(pointsToWrite, isNewSegmentFlags: flags, session: resumed)
        } else {
            resumedFromPause = isNewSegment
        }
        scheduleNextTimeAnnouncement()
    }

    private func transitionToAutoPaused(_ session: ActiveActivitySessionData, nowMillis: Int64) {
        autoResumeCandidateBuffer.removeAll()
        // Back-date the pause to when movement last stopped so the stillness
        // delay is not counted as recorded time.
        let anchorMillis = IsoTime.toEpochMillis(session.resumedAt ?? session.startedAt)
        var pausedAtMillis = min(autoPauseDetector?.lastMovementAtMillis ?? nowMillis, nowMillis)
        if let anchorMillis = anchorMillis {
            pausedAtMillis = max(pausedAtMillis, min(anchorMillis, nowMillis))
        }
        let paused = session.copyWith(
            status: ActiveActivitySessionData.statusPaused,
            pausedAt: .some(IsoTime.format(Date(timeIntervalSince1970: Double(pausedAtMillis) / 1000))),
            elapsedDurationSeconds: session.elapsedSecondsAt(pausedAtMillis),
            pausedAutomatically: true
        )
        guard store.saveSession(paused) else {
            stopAfterPersistenceFailure()
            return
        }
        ActivityRecorderCoordinator.shared.emitSession(
            type: ActivityRecorderCoordinator.eventAutoPaused,
            session: paused
        )
        // Cancel queued progress speech before announcing the state change.
        AudioAnnouncer.shared.stop()
        speakTransitionCue(autoPaused: true)
        flushAnnouncementState()
        stopTimeAnnouncementTimer()
        // Deliberately does not call `stopCollection()`: an automatic pause
        // must keep monitoring location so movement can resume the recording
        // without user interaction, unlike a manual pause which stops
        // collection entirely (see `stopCollection`).
    }

    private func speakTransitionCue(autoPaused: Bool) {
        guard
            let announcementState = currentAnnouncementState(),
            let message = announcementState.transitionMessage(autoPaused: autoPaused)
        else {
            return
        }
        AudioAnnouncer.shared.speak(
            message,
            duck: announcementState.duckOtherAudio,
            languageTag: announcementState.languageTag
        )
    }

    private func movementSample(_ location: CLLocation, millis: Int64) -> MovementSample {
        return MovementSample(
            timestampMillis: millis,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            speedMetersPerSecond: (location.speed >= 0 &&
                location.speed <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond)
                ? location.speed
                : nil,
            horizontalAccuracyMeters: location.horizontalAccuracy >= 0
                ? location.horizontalAccuracy
                : Double.infinity
        )
    }

    /// Advances announcement progress for the batch and speaks crossings.
    private func announceForBatch(
        _ points: [RecordedActivityPointData],
        isNewSegmentFlags: [Bool],
        session: ActiveActivitySessionData
    ) {
        guard
            var announcementState = currentAnnouncementState(),
            announcementState.enabled
        else {
            return
        }
        var announcements: [String] = []
        for (index, point) in points.enumerated() {
            guard let millis = IsoTime.toEpochMillis(point.timestamp) else {
                continue
            }
            let elapsedSeconds = SessionTiming.elapsedSeconds(session, referenceMillis: millis)
            let result = AnnouncementScheduler.onFix(
                state: announcementState,
                latitude: point.latitude,
                longitude: point.longitude,
                elapsedSeconds: elapsedSeconds,
                isNewSegment: isNewSegmentFlags[index]
            )
            announcementState = result.state
            announcements.append(contentsOf: result.announcements)
        }
        guard cacheAnnouncementState(
            announcementState,
            persistBeforeSpeech: !announcements.isEmpty
        ) else {
            return
        }
        for text in announcements {
            AudioAnnouncer.shared.speak(
                text,
                duck: announcementState.duckOtherAudio,
                languageTag: announcementState.languageTag
            )
        }
    }

    private func restoreAnnouncementState() {
        announcementStateCache.reset()
        guard let state = store.loadAnnouncementState() else {
            return
        }
        announcementStateCache.restore(
            state,
            uptime: ProcessInfo.processInfo.systemUptime
        )
    }

    private func currentAnnouncementState() -> AnnouncementStateData? {
        if let state = announcementStateCache.state {
            return state
        }
        guard let state = store.loadAnnouncementState() else {
            return nil
        }
        announcementStateCache.restore(
            state,
            uptime: ProcessInfo.processInfo.systemUptime
        )
        return state
    }

    /// Keeps normal GPS progress in memory, checkpoints it periodically, and
    /// makes threshold progress durable before the corresponding speech.
    private func cacheAnnouncementState(
        _ state: AnnouncementStateData,
        persistBeforeSpeech: Bool
    ) -> Bool {
        let previousState = announcementStateCache.state
        announcementStateCache.update(state)
        let uptime = ProcessInfo.processInfo.systemUptime
        guard let stateToPersist = announcementStateCache.stateToPersist(
            uptime: uptime,
            force: persistBeforeSpeech
        ) else {
            return true
        }
        guard store.saveAnnouncementState(stateToPersist) else {
            if persistBeforeSpeech, let previousState {
                announcementStateCache.update(previousState)
            }
            return !persistBeforeSpeech
        }
        announcementStateCache.markPersisted(uptime: uptime)
        return true
    }

    private func flushAnnouncementState() {
        let uptime = ProcessInfo.processInfo.systemUptime
        guard let state = announcementStateCache.stateToPersist(
            uptime: uptime,
            force: true
        ), store.saveAnnouncementState(state) else {
            return
        }
        announcementStateCache.markPersisted(uptime: uptime)
    }

    func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        // CoreLocation transient failures (e.g. no fix yet) should not abort the
        // recording. Only a hard denial is surfaced; report stream trouble
        // without leaking error specifics.
        if let clError = error as? CLError, clError.code == .denied {
            persistFailure()
            ActivityRecorderCoordinator.shared.emitFailed(
                ActivityRecorderCoordinator.reasonPermissionLost
            )
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard isCollecting else {
            return
        }
        switch currentAuthorizationStatus() {
        case .denied, .restricted:
            stopCollection()
            persistFailure()
            ActivityRecorderCoordinator.shared.emitFailed(
                ActivityRecorderCoordinator.reasonPermissionLost
            )
        case .authorizedWhenInUse:
            stopCollection()
            persistFailure()
            ActivityRecorderCoordinator.shared.emitFailed(
                ActivityRecorderCoordinator.reasonPermissionLost
            )
        case .authorizedAlways:
            manager.allowsBackgroundLocationUpdates = true
            manager.showsBackgroundLocationIndicator = true
        default:
            break
        }
    }

    // MARK: - Helpers

    /// Persists `statusFailed` so recovery requires explicit user action even
    /// if the failure event was dropped while Flutter was suspended.
    private func persistFailure() {
        guard let session = store.loadSession(), session.isActive else {
            return
        }
        let nowMillis = Int64(Date().timeIntervalSince1970 * 1000)
        store.saveSession(session.copyWith(
            status: ActiveActivitySessionData.statusFailed,
            pausedAt: .some(IsoTime.nowUtc()),
            elapsedDurationSeconds: SessionTiming.elapsedSeconds(session, referenceMillis: nowMillis)
        ))
    }

    private func currentAuthorizationStatus() -> CLAuthorizationStatus {
        if #available(iOS 14.0, *) {
            return manager.authorizationStatus
        }
        return CLLocationManager.authorizationStatus()
    }

    private func makePoint(
        _ location: CLLocation,
        millis: Int64,
        segmentIndex: Int
    ) -> RecordedActivityPointData {
        let timestamp = IsoTime.format(Date(timeIntervalSince1970: Double(millis) / 1000))

        var headingAccuracy: Double?
        if #available(iOS 13.4, *), location.courseAccuracy >= 0 {
            headingAccuracy = location.courseAccuracy
        }

        return RecordedActivityPointData(
            timestamp: timestamp,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            segmentIndex: segmentIndex,
            elevationMeters: location.verticalAccuracy >= 0 ? location.altitude : nil,
            horizontalAccuracyMeters: (location.horizontalAccuracy.isFinite &&
                location.horizontalAccuracy >= 0)
                ? location.horizontalAccuracy
                : nil,
            verticalAccuracyMeters: location.verticalAccuracy >= 0
                ? location.verticalAccuracy
                : nil,
            headingDegrees: location.course >= 0 ? location.course : nil,
            headingAccuracyDegrees: headingAccuracy,
            speedMetersPerSecond: (location.speed >= 0 &&
                location.speed <= CoreLocationActivityRecorder.maxJumpSpeedMetersPerSecond)
                ? location.speed
                : nil,
            speedAccuracyMetersPerSecond: location.speedAccuracy >= 0
                ? location.speedAccuracy
                : nil,
            // Sensor values are stamped by the Dart layer on this platform
            // (see the type doc), so they are intentionally nil here.
            heartRateBpm: nil,
            powerWatts: nil,
            cadenceRpm: nil
        )
    }
}
