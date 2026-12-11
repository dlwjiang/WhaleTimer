import Foundation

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
    static let darwinStateNotificationName = "app.banke.timer.stateDidChange"

    static var isExtensionProcess: Bool {
        Bundle.main.bundlePath.hasSuffix(".appex")
    }

    nonisolated(unsafe) private static let cachedDefaults: UserDefaults = {
        if let group = UserDefaults(suiteName: appGroupID) {
            if !isExtensionProcess {
                migrateLegacyDataIfNeeded(from: .standard, into: group)
            }
            return group
        }
        return .standard
    }()

    static var defaults: UserDefaults { cachedDefaults }

    /// Migrates pre-App-Group state from the host app's private defaults into the shared
    /// App Group suite exactly once. Tracked explicitly by `legacyMigrationCompletedKey`
    /// so an extension launching before the upgraded app cannot silently drop legacy state.
    static func migrateLegacyDataIfNeeded(from legacy: UserDefaults, into group: UserDefaults) {
        guard !group.bool(forKey: legacyMigrationCompletedKey) else { return }

        if let legacyData = legacy.data(forKey: studyStateKey) {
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

        if group.string(forKey: L10n.preferenceKey) == nil,
           let lang = legacy.string(forKey: L10n.preferenceKey) {
            group.set(lang, forKey: L10n.preferenceKey)
        }

        group.set(true, forKey: legacyMigrationCompletedKey)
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
        let data = try JSONEncoder().encode(state)
        let nextRevision = defaults.integer(forKey: stateRevisionKey) + 1
        defaults.set(data, forKey: studyStateKey)
        defaults.set(nextRevision, forKey: stateRevisionKey)
        writeSnapshot(from: state, effectiveCompanion: effectiveCompanion, to: defaults)
        if postNotification {
            postCrossProcessChangeNotification()
        }
        return nextRevision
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

    /// Normalizes a running snapshot whose deadline has already elapsed while the app
    /// was suspended, so widgets render completion instead of a stuck Pause button at 00:00.
    func normalized(at now: Date) -> TimerWidgetSnapshot {
        guard isRunning, let deadline, deadline <= now else { return self }
        return TimerWidgetSnapshot(
            phase: phase,
            status: .complete,
            companion: companion,
            duration: duration,
            remaining: 0,
            deadline: nil,
            completedInCycle: phase == .focus ? min(4, completedInCycle + 1) : completedInCycle,
            updatedAt: deadline
        )
    }

    func effectiveRemaining(at now: Date) -> TimeInterval {
        if isRunning, let deadline {
            return max(0, min(remaining, deadline.timeIntervalSince(now)))
        }
        return remaining
    }

    func effectiveProgress(at now: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, 1 - effectiveRemaining(at: now) / duration))
    }
}
