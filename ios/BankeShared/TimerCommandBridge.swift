import Foundation
import UserNotifications
#if canImport(ActivityKit)
import ActivityKit
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(StoreKit)
import StoreKit
#endif

enum TimerExternalCommand: Sendable {
    case togglePauseResume
    case setRunning(Bool)
    case pause
    case resume
    case startFocus
    case reset
    case selectCompanion(Companion)
    case applyFocusFilter(companion: Companion?, focusMinutes: Int?, shortBreakMinutes: Int?, muteSound: Bool?)
}

/// Shared reminder reconciliation used by both the main app and out-of-process extensions
/// so external Start/Pause/Reset commands keep completion alerts accurate.
enum TimerNotificationScheduler {
    static let completionIdentifier = "app.banke.timer.session-completion"

    static func makeContent(state: StudyState, companion: Companion) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = L10n.text(state.session.phase == .focus ? "A little progress, together." : "Ready for another little chapter?")
        if state.session.phase == .focus {
            let next = state.settings.phaseAfterFocus(completedInCycle: state.completedInCycle + 1)
            content.body = next == .focus
                ? L10n.text("Your focus session is complete. %@ is ready when you are.", companion.name)
                : L10n.text("%@ is ready for a break. Your focus session is complete.", companion.name)
        } else {
            content.body = L10n.text("Your break is over. %@ is waiting in your study corner.", companion.name)
        }
        if state.settings.soundEnabled {
            content.sound = UNNotificationSound(named: UNNotificationSoundName("completion.wav"))
        }
        return content
    }

    static func reconcile(state: StudyState, companion: Companion) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [completionIdentifier])
        guard state.settings.notificationsEnabled,
              state.session.status == .running,
              let deadline = state.session.deadline else {
            center.removeAllPendingNotificationRequests()
            return
        }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        let interval = deadline.timeIntervalSinceNow
        guard interval > 0 else { return }
        let request = UNNotificationRequest(
            identifier: completionIdentifier,
            content: makeContent(state: state, companion: companion),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
        )
        try? await center.add(request)
    }
}

/// Coordinates timer commands triggered by Live Activities, interactive Widgets,
/// Control Center, Siri, and Focus Filters whether the app is foregrounded or suspended.
@MainActor
enum TimerCommandBridge {
    static var liveStoreHandler: (@MainActor (TimerExternalCommand) -> StudyState?)?

    /// Verifies non-consumable ownership directly against StoreKit 2 `Transaction.currentEntitlements`
    /// so refunded packs can never be selected out-of-process using a stale defaults mirror.
    static func verifiedOwnedProductIDs(defaults: UserDefaults) async -> Set<String> {
        #if canImport(StoreKit)
        var owned = Set<String>()
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.productType == .nonConsumable,
                  CompanionPack.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            owned.insert(transaction.productID)
        }
        let sortedOwned = Array(owned).sorted()
        if defaults.stringArray(forKey: SharedStorage.ownedProductsKey) != sortedOwned {
            defaults.set(sortedOwned, forKey: SharedStorage.ownedProductsKey)
        }
        return owned
        #else
        return Set(defaults.stringArray(forKey: SharedStorage.ownedProductsKey) ?? [])
        #endif
    }

    /// Applies or clears a Focus filter as a reversible override backed up in `defaults`.
    static func applyFocusFilter(
        to state: inout StudyState,
        companion: Companion?,
        focusMinutes: Int?,
        shortBreakMinutes: Int?,
        muteSound: Bool?,
        owned: Set<String>,
        defaults: UserDefaults
    ) {
        let hasOverride = companion != nil || focusMinutes != nil || shortBreakMinutes != nil || muteSound != nil
        if !hasOverride {
            // Focus deactivated: restore the user's pre-Focus baseline if one was saved.
            guard let backup = SharedStorage.readFocusFilterBackup(from: defaults) else { return }
            if backup.companion.isAvailable(in: owned) {
                state.companion = backup.companion
            } else {
                state.companion = .mochi
            }
            var restored = state.settings
            restored.focusMinutes = backup.focusMinutes
            restored.shortBreakMinutes = backup.shortBreakMinutes
            restored.soundEnabled = backup.soundEnabled
            state.updateSettings(restored)
            SharedStorage.writeFocusFilterBackup(nil, to: defaults)
            return
        }

        // Preserve the user's ordinary settings before the first Focus override applies.
        let baseline: FocusFilterBackup
        if let existing = SharedStorage.readFocusFilterBackup(from: defaults) {
            baseline = existing
        } else {
            let captured = FocusFilterBackup(
                companion: state.companion,
                focusMinutes: state.settings.focusMinutes,
                shortBreakMinutes: state.settings.shortBreakMinutes,
                soundEnabled: state.settings.soundEnabled
            )
            SharedStorage.writeFocusFilterBackup(captured, to: defaults)
            baseline = captured
        }

        // Apply overrides relative to the ordinary baseline so switching Focus modes never leaks prior overrides.
        let targetCompanion = companion ?? baseline.companion
        if targetCompanion.isAvailable(in: owned) {
            state.companion = targetCompanion
        } else if !state.companion.isAvailable(in: owned) {
            state.companion = .mochi
        }
        var updatedSettings = state.settings
        updatedSettings.focusMinutes = focusMinutes.map { min(max($0, 1), 180) } ?? baseline.focusMinutes
        updatedSettings.shortBreakMinutes = shortBreakMinutes.map { min(max($0, 1), 60) } ?? baseline.shortBreakMinutes
        updatedSettings.soundEnabled = muteSound.map { !$0 } ?? baseline.soundEnabled
        state.updateSettings(updatedSettings)
    }

    @discardableResult
    static func perform(_ command: TimerExternalCommand, defaults: UserDefaults = SharedStorage.defaults) async -> StudyState {
        if let handler = liveStoreHandler, let liveState = handler(command) {
            return liveState
        }

        let now = Date()
        let (initialState, repaired) = StudyState.restoreWithRepairFlag(defaults.data(forKey: SharedStorage.studyStateKey))
        var state = initialState
        let reconciled = state.reconcile(at: now)

        let needsVerifiedEntitlements: Bool
        switch command {
        case .selectCompanion(let target):
            needsVerifiedEntitlements = target.pack != nil || state.companion.pack != nil
        case .applyFocusFilter(let target, _, _, _):
            needsVerifiedEntitlements = (target?.pack != nil) || state.companion.pack != nil || SharedStorage.readFocusFilterBackup(from: defaults)?.companion.pack != nil
        default:
            needsVerifiedEntitlements = state.companion.pack != nil
        }

        let owned: Set<String>
        if needsVerifiedEntitlements {
            owned = await verifiedOwnedProductIDs(defaults: defaults)
        } else {
            owned = Set(defaults.stringArray(forKey: SharedStorage.ownedProductsKey) ?? [])
        }

        switch command {
        case .togglePauseResume:
            switch state.session.status {
            case .running, .preparing:
                state.session.pause(at: now)
            case .ready, .paused, .preparationPaused:
                state.session.startImmediately(at: now)
            case .complete:
                state.advance()
                state.session.startImmediately(at: now)
            }
        case .setRunning(let shouldRun):
            if shouldRun {
                switch state.session.status {
                case .ready, .paused, .preparationPaused:
                    state.session.startImmediately(at: now)
                case .complete:
                    state.advance()
                    state.session.startImmediately(at: now)
                case .running, .preparing:
                    break
                }
            } else if state.session.status == .running || state.session.status == .preparing {
                state.session.pause(at: now)
            }
        case .pause:
            if state.session.status == .running || state.session.status == .preparing {
                state.session.pause(at: now)
            }
        case .resume:
            switch state.session.status {
            case .ready, .paused, .preparationPaused:
                state.session.startImmediately(at: now)
            case .running, .preparing, .complete:
                break
            }
        case .startFocus:
            if state.session.status == .complete || state.session.phase != .focus {
                state.session.prepare(.focus, seconds: state.settings.seconds(for: .focus))
            }
            if state.session.status != .running {
                state.session.startImmediately(at: now)
            }
        case .reset:
            state.reset()
        case .selectCompanion(let companion):
            if companion.isAvailable(in: owned) {
                state.companion = companion
            }
        case .applyFocusFilter(let companion, let focusMinutes, let shortBreakMinutes, let muteSound):
            applyFocusFilter(
                to: &state,
                companion: companion,
                focusMinutes: focusMinutes,
                shortBreakMinutes: shortBreakMinutes,
                muteSound: muteSound,
                owned: owned,
                defaults: defaults
            )
        }

        let effectiveCompanion = state.companion.isAvailable(in: owned) ? state.companion : .mochi
        if !state.companion.isAvailable(in: owned) {
            state.companion = .mochi
        }
        let hasSnapshot = SharedStorage.currentRevision(in: defaults) > 0
            && defaults.data(forKey: SharedStorage.widgetSnapshotKey) != nil
        guard repaired || reconciled || state != initialState || !hasSnapshot else {
            return state
        }
        _ = try? SharedStorage.commitState(state, effectiveCompanion: effectiveCompanion, to: defaults, postNotification: true)

        await TimerNotificationScheduler.reconcile(state: state, companion: effectiveCompanion)
        await syncExternalExtensions(state: state, companion: effectiveCompanion)
        return state
    }

    static func syncExternalExtensions(state: StudyState, companion: Companion) async {
        #if canImport(ActivityKit)
        let contentState = TimerActivityAttributes.ContentState.from(state: state, companion: companion)
        let activities = Activity<TimerActivityAttributes>.activities
        if !activities.isEmpty {
            let content = ActivityContent(state: contentState, staleDate: state.session.deadline)
            for activity in activities {
                switch state.session.status {
                case .ready:
                    await activity.end(content, dismissalPolicy: .immediate)
                case .complete:
                    await activity.end(content, dismissalPolicy: .after(Date().addingTimeInterval(20)))
                case .running, .paused, .preparing, .preparationPaused:
                    await activity.update(content)
                }
            }
        }
        #endif
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadControls(ofKind: "BankeFocusControl")
        }
        #endif
    }
}
