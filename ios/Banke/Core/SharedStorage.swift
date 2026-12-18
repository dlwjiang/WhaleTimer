import Foundation
#if os(iOS) || os(macOS)
import Darwin
#endif

/// Shared state bridge between the main app, Live Activities, Widgets, and App Intents.
/// Falls back cleanly to `.standard` when running in unsigned unit test environments.
enum SharedStorage {
    static let appGroupID = "group.app.banke.timer"
    static let studyStateKey = "banke.native.study.v1"
    static let stateRevisionKey = "banke.native.study.revision.v1"
    static let widgetSnapshotKey = "banke.widget.snapshot.v1"
    static let ownedProductsKey = "banke.owned.products.snapshot.v1"
    static let legacyMigrationCompletedKey = "banke.migration.v1.completed"
    static let focusFilterBackupKey = "banke.focus.filter.backup.v1"
    static let focusFilterGenerationKey = "banke.focus.filter.generation.v1"
    static let companionSelectionGenerationKey = "banke.companion.selection.generation.v1"
    static let companionCommitRevisionKey = "banke.companion.commit.revision.v1"
    static let timerCommandGenerationKey = "banke.timer.command.generation.v1"
    static let dismissedLiveActivitySessionIDKey = "banke.live.activity.dismissed.session.v1"
    static let darwinStateNotificationName = "app.banke.timer.stateDidChange"

    static var isExtensionProcess: Bool {
        Bundle.main.bundlePath.hasSuffix(".appex")
    }

    nonisolated(unsafe) private static let cachedDefaults: UserDefaults = {
        if let group = UserDefaults(suiteName: appGroupID) {
            if !isExtensionProcess {
                migrateLegacyDataIfNeeded(from: .standard, into: group, useAppGroupLock: true)
            }
            return group
        }
        return .standard
    }()

    static var defaults: UserDefaults { cachedDefaults }

    /// Migrates pre-App-Group state from the host app's private defaults into the shared
    /// App Group suite exactly once. Tracked explicitly by `legacyMigrationCompletedKey`
    /// and serialized inside `withTransaction` so an extension launching concurrently
    /// cannot overlap the migration and overwrite restored settings or cycle credit.
    static func migrateLegacyDataIfNeeded(
        from legacy: UserDefaults,
        into group: UserDefaults,
        useAppGroupLock: Bool = false
    ) {
        withTransaction(in: group, useAppGroupLock: useAppGroupLock) {
            guard !group.bool(forKey: legacyMigrationCompletedKey) else { return }

            if legacy !== group, let legacyData = legacy.data(forKey: studyStateKey) {
                let legacyState = StudyState.restore(legacyData)
                if let existingData = group.data(forKey: studyStateKey) {
                    // An extension ran and wrote a fresh state before the upgraded host app opened.
                    // Preserve an active external timer if one was explicitly started, while
                    // restoring the user's pre-upgrade settings, companion, and cycle credit.
                    var merged = StudyState.restore(existingData)
                    merged.settings = legacyState.settings
                    merged.companion = legacyState.companion
                    merged.completedInCycle = max(merged.completedInCycle, legacyState.completedInCycle)
                    if merged.session.status == .ready {
                        merged.session = legacyState.session
                    }
                    if let encoded = try? JSONEncoder().encode(merged) {
                        group.set(encoded, forKey: studyStateKey)
                        let rev = group.integer(forKey: stateRevisionKey) + 1
                        group.set(rev, forKey: stateRevisionKey)
                        writeSnapshot(from: merged, effectiveCompanion: merged.companion, to: group)
                    }
                } else {
                    group.set(legacyData, forKey: studyStateKey)
                    let rev = max(1, group.integer(forKey: stateRevisionKey) + 1)
                    group.set(rev, forKey: stateRevisionKey)
                    writeSnapshot(from: legacyState, effectiveCompanion: legacyState.companion, to: group)
                }
            }

            if legacy !== group,
               group.string(forKey: L10n.preferenceKey) == nil,
               let lang = legacy.string(forKey: L10n.preferenceKey) {
                group.set(lang, forKey: L10n.preferenceKey)
            }

            group.set(true, forKey: legacyMigrationCompletedKey)
        }
    }

    private static let processLock = NSRecursiveLock()

    /// Serializes short synchronous read-modify-write storage transactions within this
    /// process and across the App Group container so concurrent commands cannot interleave
    /// or leave `studyStateKey`, `stateRevisionKey`, and `widgetSnapshotKey` inconsistent.
    /// Never hold this lock across an `await`.
    static func withTransaction<T>(
        in defaults: UserDefaults = SharedStorage.defaults,
        useAppGroupLock: Bool? = nil,
        _ body: () throws -> T
    ) rethrows -> T {
        processLock.lock()
        defer { processLock.unlock() }

        #if os(iOS) || os(macOS)
        let shouldLockFile = useAppGroupLock ?? (defaults === SharedStorage.defaults)
        var lockFD: Int32 = -1
        if shouldLockFile,
           let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            let lockPath = container.appendingPathComponent(".banke-state.lock").path
            lockFD = open(lockPath, O_CREAT | O_RDWR, 0o600)
            if lockFD >= 0 {
                flock(lockFD, LOCK_EX)
            }
        }
        defer {
            if lockFD >= 0 {
                flock(lockFD, LOCK_UN)
                close(lockFD)
            }
        }
        #endif

        return try body()
    }

    struct CommittedTransaction: Sendable {
        let state: StudyState
        let effectiveCompanion: Companion
        let revision: Int
        let didCommit: Bool
    }

    static func currentRevision(in defaults: UserDefaults) -> Int {
        defaults.integer(forKey: stateRevisionKey)
    }

    @discardableResult
    static func commitState(
        _ state: StudyState,
        effectiveCompanion: Companion,
        to defaults: UserDefaults,
        postNotification: Bool = true
    ) throws -> Int {
        let nextRevision = try withTransaction(in: defaults) {
            let data = try JSONEncoder().encode(state)
            let next = defaults.integer(forKey: stateRevisionKey) + 1
            defaults.set(data, forKey: studyStateKey)
            defaults.set(next, forKey: stateRevisionKey)
            writeSnapshot(from: state, effectiveCompanion: effectiveCompanion, to: defaults)
            return next
        }
        if postNotification {
            postCrossProcessChangeNotification()
        }
        return nextRevision
    }

    static func transactState(
        in defaults: UserDefaults,
        recoverPreparing: Bool = true,
        postNotification: Bool = true,
        _ mutate: (inout StudyState, _ repaired: Bool) -> (effectiveCompanion: Companion, forceCommit: Bool)
    ) throws -> CommittedTransaction {
        let result: CommittedTransaction = try withTransaction(in: defaults) {
            let (initialState, repaired) = StudyState.restoreWithRepairFlag(
                defaults.data(forKey: studyStateKey),
                recoverPreparing: recoverPreparing
            )
            var state = initialState
            let (effectiveCompanion, forceCommit) = mutate(&state, repaired)
            let currentRevision = defaults.integer(forKey: stateRevisionKey)
            let hasSnapshot = currentRevision > 0 && defaults.data(forKey: widgetSnapshotKey) != nil
            guard repaired || forceCommit || state != initialState || !hasSnapshot else {
                return CommittedTransaction(
                    state: state,
                    effectiveCompanion: effectiveCompanion,
                    revision: currentRevision,
                    didCommit: false
                )
            }
            let data = try JSONEncoder().encode(state)
            let nextRevision = currentRevision + 1
            defaults.set(data, forKey: studyStateKey)
            defaults.set(nextRevision, forKey: stateRevisionKey)
            writeSnapshot(from: state, effectiveCompanion: effectiveCompanion, to: defaults)
            return CommittedTransaction(
                state: state,
                effectiveCompanion: effectiveCompanion,
                revision: nextRevision,
                didCommit: true
            )
        }
        if result.didCommit && postNotification {
            postCrossProcessChangeNotification()
        }
        return result
    }

    static func postCrossProcessChangeNotification() {
        #if os(iOS) || os(macOS)
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = CFNotificationName(darwinStateNotificationName as CFString)
        CFNotificationCenterPostNotification(center, name, nil, nil, true)
        #endif
    }

    static func writeSnapshot(from state: StudyState, effectiveCompanion: Companion, to defaults: UserDefaults) {
        let snapshot = TimerWidgetSnapshot(
            phase: state.session.phase,
            status: state.session.status,
            companion: effectiveCompanion,
            duration: state.session.duration,
            remaining: state.session.remaining,
            deadline: state.session.deadline,
            completedInCycle: state.completedInCycle,
            updatedAt: Date()
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: widgetSnapshotKey)
        }
    }

    static func readSnapshot(from defaults: UserDefaults = SharedStorage.defaults) -> TimerWidgetSnapshot {
        if let data = defaults.data(forKey: widgetSnapshotKey),
           let snapshot = try? JSONDecoder().decode(TimerWidgetSnapshot.self, from: data) {
            return snapshot
        }
        let state = StudyState.restore(defaults.data(forKey: studyStateKey))
        return TimerWidgetSnapshot(
            phase: state.session.phase,
            status: state.session.status,
            companion: state.companion,
            duration: state.session.duration,
            remaining: state.session.remaining,
            deadline: state.session.deadline,
            completedInCycle: state.completedInCycle,
            updatedAt: Date()
        )
    }

    /// Reads the current widget snapshot normalized at `now` and persists any
    /// rollback-rebased deadline or elapsed completion atomically so repeated
    /// widget refreshes never refill the countdown from a stale far-future deadline.
    static func readNormalizedSnapshot(
        at now: Date = Date(),
        from defaults: UserDefaults = SharedStorage.defaults
    ) -> TimerWidgetSnapshot {
        let initial = readSnapshot(from: defaults)
        let normalized = initial.normalized(at: now)
        guard initial.isRunning,
              normalized.deadline != initial.deadline || normalized.status != initial.status else {
            return normalized
        }
        let result: (snapshot: TimerWidgetSnapshot, didWrite: Bool) = withTransaction(in: defaults) {
            guard let stateData = defaults.data(forKey: studyStateKey) else {
                if let encoded = try? JSONEncoder().encode(normalized) {
                    defaults.set(encoded, forKey: widgetSnapshotKey)
                }
                return (normalized, false)
            }
            var state = StudyState.restore(stateData, recoverPreparing: false)
            let deadlineBefore = state.session.deadline
            let completed = state.reconcile(at: now)
            let rebased = state.session.deadline != deadlineBefore
            guard completed || rebased else {
                return (readSnapshot(from: defaults).normalized(at: now), false)
            }
            let currentSnapshot = readSnapshot(from: defaults)
            var wrote = false
            if let encoded = try? JSONEncoder().encode(state) {
                let nextRevision = defaults.integer(forKey: stateRevisionKey) + 1
                defaults.set(encoded, forKey: studyStateKey)
                defaults.set(nextRevision, forKey: stateRevisionKey)
                writeSnapshot(from: state, effectiveCompanion: currentSnapshot.companion, to: defaults)
                wrote = true
            }
            return (readSnapshot(from: defaults).normalized(at: now), wrote)
        }
        if result.didWrite {
            postCrossProcessChangeNotification()
        }
        return result.snapshot
    }

    @discardableResult
    static func nextFocusFilterGeneration(in defaults: UserDefaults) -> Int {
        withTransaction(in: defaults) {
            let next = defaults.integer(forKey: focusFilterGenerationKey) + 1
            defaults.set(next, forKey: focusFilterGenerationKey)
            return next
        }
    }

    static func currentFocusFilterGeneration(in defaults: UserDefaults) -> Int {
        withTransaction(in: defaults) {
            defaults.integer(forKey: focusFilterGenerationKey)
        }
    }

    @discardableResult
    static func nextCompanionSelectionGeneration(in defaults: UserDefaults) -> Int {
        withTransaction(in: defaults) {
            let next = defaults.integer(forKey: companionSelectionGenerationKey) + 1
            defaults.set(next, forKey: companionSelectionGenerationKey)
            return next
        }
    }

    static func currentCompanionSelectionGeneration(in defaults: UserDefaults) -> Int {
        withTransaction(in: defaults) {
            defaults.integer(forKey: companionSelectionGenerationKey)
        }
    }

    /// Atomically claims a Focus-filter generation token and snapshots the current
    /// committed companion revision in a single transaction. Using the committed
    /// companion revision (incremented only when a verified companion choice actually
    /// persists) ensures rejected selections never invalidate Focus restoration while
    /// genuine manual selections always survive delayed Focus updates.
    static func nextFocusFilterPreflight(in defaults: UserDefaults = SharedStorage.defaults) -> (focusToken: Int, companionCommitRevision: Int) {
        withTransaction(in: defaults) {
            let nextFocus = defaults.integer(forKey: focusFilterGenerationKey) + 1
            defaults.set(nextFocus, forKey: focusFilterGenerationKey)
            let commitRevision = defaults.integer(forKey: companionCommitRevisionKey)
            return (nextFocus, commitRevision)
        }
    }

    static func currentTimerCommandGeneration(in defaults: UserDefaults = SharedStorage.defaults) -> Int {
        withTransaction(in: defaults) {
            defaults.integer(forKey: timerCommandGenerationKey)
        }
    }

    static func dismissedLiveActivitySessionID(in defaults: UserDefaults = SharedStorage.defaults) -> UUID? {
        withTransaction(in: defaults) {
            guard let raw = defaults.string(forKey: dismissedLiveActivitySessionIDKey) else { return nil }
            return UUID(uuidString: raw)
        }
    }

    static func setDismissedLiveActivitySessionID(_ sessionID: UUID?, in defaults: UserDefaults = SharedStorage.defaults) {
        withTransaction(in: defaults) {
            if let sessionID {
                defaults.set(sessionID.uuidString, forKey: dismissedLiveActivitySessionIDKey)
            } else {
                defaults.removeObject(forKey: dismissedLiveActivitySessionIDKey)
            }
        }
    }

    static func readFocusFilterBackup(from defaults: UserDefaults) -> FocusFilterBackup? {
        guard let data = defaults.data(forKey: focusFilterBackupKey) else { return nil }
        return try? JSONDecoder().decode(FocusFilterBackup.self, from: data)
    }

    static func writeFocusFilterBackup(_ backup: FocusFilterBackup?, to defaults: UserDefaults) {
        if let backup, let data = try? JSONEncoder().encode(backup) {
            defaults.set(data, forKey: focusFilterBackupKey)
        } else {
            defaults.removeObject(forKey: focusFilterBackupKey)
        }
    }
}

/// Captures the user's ordinary companion and settings before a Focus filter applies
/// temporary overrides, so deactivating the Focus restores ordinary settings cleanly.
struct FocusFilterBackup: Codable, Equatable, Sendable {
    let companion: Companion
    let focusMinutes: Int
    let shortBreakMinutes: Int
    let soundEnabled: Bool
}

struct TimerWidgetSnapshot: Codable, Equatable, Sendable {
    let phase: SessionPhase
    let status: SessionStatus
    let companion: Companion
    let duration: TimeInterval
    let remaining: TimeInterval
    let deadline: Date?
    let completedInCycle: Int
    let updatedAt: Date

    var isRunning: Bool { status == .running && deadline != nil }

    /// Command-facing active state: treats the spoken 3-2-1 lead-in as active
    /// while keeping deadline-driven countdown rendering restricted to `.running`.
    var isActive: Bool { isRunning || status == .preparing }

    /// Deadline capped by `remaining` so a backward system clock jump cannot
    /// inflate a live countdown beyond the capped remaining time.
    func effectiveDeadline(at now: Date) -> Date? {
        guard isRunning, let deadline else { return nil }
        return min(deadline, now.addingTimeInterval(remaining))
    }

    /// Normalizes a running snapshot whose deadline has already elapsed while the app
    /// was suspended, or rebases its deadline if the system clock jumped backward.
    func normalized(at now: Date) -> TimerWidgetSnapshot {
        guard isRunning, let effective = effectiveDeadline(at: now) else { return self }
        if effective <= now {
            return TimerWidgetSnapshot(
                phase: phase,
                status: .complete,
                companion: companion,
                duration: duration,
                remaining: 0,
                deadline: nil,
                completedInCycle: phase == .focus ? min(4, completedInCycle + 1) : completedInCycle,
                updatedAt: effective
            )
        }
        if let deadline, effective < deadline - 0.25 {
            return TimerWidgetSnapshot(
                phase: phase,
                status: status,
                companion: companion,
                duration: duration,
                remaining: max(0, effective.timeIntervalSince(now)),
                deadline: effective,
                completedInCycle: completedInCycle,
                updatedAt: now
            )
        }
        return self
    }

    func effectiveRemaining(at now: Date) -> TimeInterval {
        if let deadline = effectiveDeadline(at: now) {
            return max(0, deadline.timeIntervalSince(now))
        }
        return remaining
    }

    func effectiveProgress(at now: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, 1 - effectiveRemaining(at: now) / duration))
    }
}
