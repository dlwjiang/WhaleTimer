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

    static func reconcile(
        state: StudyState,
        companion: Companion,
        expectedRevision: Int? = nil,
        defaults: UserDefaults = SharedStorage.defaults
    ) async {
        let isCurrent: () -> Bool = {
            guard let expectedRevision else { return true }
            return SharedStorage.currentRevision(in: defaults) == expectedRevision
        }
        guard isCurrent() else { return }
        let center = UNUserNotificationCenter.current()
        guard state.settings.notificationsEnabled,
              state.session.status == .running,
              let deadline = state.session.deadline else {
            // A single clear also covers legacy reminders. Avoid an extra synchronous
            // round trip to the notification service before clearing the same request.
            center.removeAllPendingNotificationRequests()
            if !isCurrent() {
                await reconcileLatestPersisted(defaults: defaults)
            }
            return
        }
        let settings = await center.notificationSettings()
        guard isCurrent() else {
            await reconcileLatestPersisted(defaults: defaults)
            return
        }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        let interval = deadline.timeIntervalSinceNow
        guard interval > 0 else {
            center.removePendingNotificationRequests(withIdentifiers: [completionIdentifier])
            if !isCurrent() {
                await reconcileLatestPersisted(defaults: defaults)
            }
            return
        }
        // Adding with the same identifier replaces any existing completion reminder atomically
        // without leaving an unscheduled gap while awaiting notification settings.
        let request = UNNotificationRequest(
            identifier: completionIdentifier,
            content: makeContent(state: state, companion: companion),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
        )
        try? await center.add(request)
        if !isCurrent() {
            await reconcileLatestPersisted(defaults: defaults)
        }
    }

    static func reconcileLatestPersisted(defaults: UserDefaults) async {
        let center = UNUserNotificationCenter.current()
        var attempts = 0
        while !Task.isCancelled {
            attempts += 1
            let persisted: (revision: Int, state: StudyState, companion: Companion) = SharedStorage.withTransaction(in: defaults) {
                let revision = SharedStorage.currentRevision(in: defaults)
                let snapshot = SharedStorage.readSnapshot(from: defaults)
                let state = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
                return (revision, state, snapshot.companion)
            }
            guard persisted.state.settings.notificationsEnabled,
                  persisted.state.session.status == .running,
                  let deadline = persisted.state.session.deadline else {
                center.removeAllPendingNotificationRequests()
                if SharedStorage.currentRevision(in: defaults) == persisted.revision {
                    return
                }
                if attempts > 8 { try? await Task.sleep(for: .milliseconds(15)) }
                continue
            }
            let settings = await center.notificationSettings()
            guard SharedStorage.currentRevision(in: defaults) == persisted.revision else {
                if attempts > 8 { try? await Task.sleep(for: .milliseconds(15)) }
                continue
            }
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
            let interval = deadline.timeIntervalSinceNow
            guard interval > 0 else {
                center.removePendingNotificationRequests(withIdentifiers: [completionIdentifier])
                if SharedStorage.currentRevision(in: defaults) == persisted.revision {
                    return
                }
                if attempts > 8 { try? await Task.sleep(for: .milliseconds(15)) }
                continue
            }
            let request = UNNotificationRequest(
                identifier: completionIdentifier,
                content: makeContent(state: persisted.state, companion: persisted.companion),
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
            )
            try? await center.add(request)
            if SharedStorage.currentRevision(in: defaults) == persisted.revision {
                return
            }
            if attempts > 8 { try? await Task.sleep(for: .milliseconds(15)) }
        }
    }
}

/// Coordinates timer commands triggered by Live Activities, interactive Widgets,
/// Control Center, Siri, and Focus Filters whether the app is foregrounded or suspended.
@MainActor
enum TimerCommandBridge {
    static var liveStoreHandler: (@MainActor (TimerExternalCommand) async -> StudyState?)?
    private static var notificationQueueTail: Task<Void, Never>?
    private static var extensionSyncQueueTail: Task<Void, Never>?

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
    /// Returns `false` if entitlement-dependent restoration was deferred because ownership
    /// is not yet resolved (leaving the backup intact for later completion).
    @discardableResult
    static func applyFocusFilter(
        to state: inout StudyState,
        companion: Companion?,
        focusMinutes: Int?,
        shortBreakMinutes: Int?,
        muteSound: Bool?,
        owned: Set<String>,
        defaults: UserDefaults,
        entitlementsResolved: Bool = true,
        applyCompanionOverride: Bool = true
    ) -> Bool {
        let hasOverride = companion != nil || focusMinutes != nil || shortBreakMinutes != nil || muteSound != nil
        if !hasOverride {
            // Focus deactivated: restore the user's pre-Focus baseline if one was saved.
            guard let backup = SharedStorage.readFocusFilterBackup(from: defaults) else { return true }
            if backup.companion.pack != nil && !entitlementsResolved {
                // Keep the backup intact until verified StoreKit entitlements finish loading.
                return false
            }
            if applyCompanionOverride {
                if backup.companion.isAvailable(in: owned) {
                    state.companion = backup.companion
                } else {
                    state.companion = .mochi
                }
            }
            var restored = state.settings
            restored.focusMinutes = backup.focusMinutes
            restored.shortBreakMinutes = backup.shortBreakMinutes
            restored.soundEnabled = backup.soundEnabled
            state.updateSettings(restored)
            SharedStorage.writeFocusFilterBackup(nil, to: defaults)
            return true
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
        if applyCompanionOverride {
            let targetCompanion = companion ?? baseline.companion
            if targetCompanion.pack == nil || (entitlementsResolved && targetCompanion.isAvailable(in: owned)) {
                state.companion = targetCompanion
            } else if entitlementsResolved {
                // Reject an unavailable Focus override by resolving against the ordinary baseline
                // rather than leaking the preceding Focus mode's override.
                state.companion = baseline.companion.isAvailable(in: owned) ? baseline.companion : .mochi
            }
        }
        var updatedSettings = state.settings
        updatedSettings.focusMinutes = focusMinutes.map { min(max($0, 1), 180) } ?? baseline.focusMinutes
        updatedSettings.shortBreakMinutes = shortBreakMinutes.map { min(max($0, 1), 60) } ?? baseline.shortBreakMinutes
        updatedSettings.soundEnabled = muteSound.map { !$0 } ?? baseline.soundEnabled
        state.updateSettings(updatedSettings)
        return true
    }

    private static func commandNeedsVerifiedEntitlements(
        _ command: TimerExternalCommand,
        state: StudyState,
        defaults: UserDefaults
    ) -> Bool {
        switch command {
        case .selectCompanion(let target):
            return target.pack != nil || state.companion.pack != nil
        case .applyFocusFilter(let target, _, _, _):
            return (target?.pack != nil)
                || state.companion.pack != nil
                || SharedStorage.readFocusFilterBackup(from: defaults)?.companion.pack != nil
        default:
            return state.companion.pack != nil
        }
    }

    private static func applyCommand(
        _ command: TimerExternalCommand,
        to state: inout StudyState,
        now: Date,
        owned: Set<String>,
        defaults: UserDefaults,
        applyCompanionOverride: Bool = true
    ) {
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
                case .ready, .paused, .preparationPaused, .preparing:
                    state.session.startImmediately(at: now)
                case .complete:
                    state.advance()
                    state.session.startImmediately(at: now)
                case .running:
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
            case .ready, .paused, .preparationPaused, .preparing:
                state.session.startImmediately(at: now)
            case .running, .complete:
                break
            }
        case .startFocus:
            state.startFocus(at: now)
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
                defaults: defaults,
                applyCompanionOverride: applyCompanionOverride
            )
        }
    }

    @discardableResult
    static func perform(_ command: TimerExternalCommand, defaults: UserDefaults = SharedStorage.defaults) async -> StudyState {
        await perform(
            command,
            defaults: defaults,
            nowProvider: Date.init,
            verifyEntitlements: { await verifiedOwnedProductIDs(defaults: $0) },
            reconcileNotifications: { state, companion, revision, defaults in
                await TimerNotificationScheduler.reconcile(
                    state: state,
                    companion: companion,
                    expectedRevision: revision,
                    defaults: defaults
                )
            },
            syncExtensions: { state, companion, revision, defaults in
                await syncExternalExtensions(
                    state: state,
                    companion: companion,
                    expectedRevision: revision,
                    defaults: defaults
                )
            }
        )
    }

    /// Testable internal entry point that performs entitlement verification before entering
    /// the synchronized read-modify-write transaction and guards asynchronous side effects
    /// against superseding revisions.
    @discardableResult
    static func perform(
        _ command: TimerExternalCommand,
        defaults: UserDefaults = SharedStorage.defaults,
        nowProvider: () -> Date = Date.init,
        verifyEntitlements: @MainActor (UserDefaults) async -> Set<String>,
        reconcileNotifications: @MainActor @escaping (StudyState, Companion, Int, UserDefaults) async -> Void,
        syncExtensions: @MainActor @escaping (StudyState, Companion, Int, UserDefaults) async -> Void
    ) async -> StudyState {
        if let handler = liveStoreHandler, let liveState = await handler(command) {
            return liveState
        }

        // Atomically claim cross-process command ordering tokens and snapshot the
        // current state and committed companion revision before any async StoreKit
        // verification so newer commands, Focus changes, or verified companion commits
        // always win cleanly without heuristic state comparisons.
        let invokedAt = nowProvider()
        let preflight: (
            focusToken: Int?,
            companionToken: Int?,
            timerCommandToken: Int?,
            peekState: StudyState,
            companionCommitRevision: Int
        ) = SharedStorage.withTransaction(in: defaults) {
            let focusToken: Int?
            let companionToken: Int?
            let timerCommandToken: Int?
            switch command {
            case .applyFocusFilter:
                let nextFocus = defaults.integer(forKey: SharedStorage.focusFilterGenerationKey) + 1
                defaults.set(nextFocus, forKey: SharedStorage.focusFilterGenerationKey)
                focusToken = nextFocus
                companionToken = nil
                timerCommandToken = nil
            case .selectCompanion:
                focusToken = nil
                let nextCompanion = defaults.integer(forKey: SharedStorage.companionSelectionGenerationKey) + 1
                defaults.set(nextCompanion, forKey: SharedStorage.companionSelectionGenerationKey)
                companionToken = nextCompanion
                timerCommandToken = nil
            case .togglePauseResume, .setRunning, .pause, .resume, .startFocus, .reset:
                focusToken = nil
                companionToken = nil
                let nextTimerCommand = defaults.integer(forKey: SharedStorage.timerCommandGenerationKey) + 1
                defaults.set(nextTimerCommand, forKey: SharedStorage.timerCommandGenerationKey)
                timerCommandToken = nextTimerCommand
            }
            let state = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
            let commitRevision = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey)
            return (focusToken, companionToken, timerCommandToken, state, commitRevision)
        }
        let focusToken = preflight.focusToken
        let companionToken = preflight.companionToken
        let timerCommandToken = preflight.timerCommandToken
        var initialCompanionCommitRevision = preflight.companionCommitRevision
        var invokedProbe = preflight.peekState
        _ = invokedProbe.reconcile(at: invokedAt)
        let wasRunningAtInvocation = invokedProbe.session.status == .running
        var verifiedOwned: Set<String>?
        if commandNeedsVerifiedEntitlements(command, state: preflight.peekState, defaults: defaults) {
            verifiedOwned = await verifyEntitlements(defaults)
        }
        if let focusToken, SharedStorage.currentFocusFilterGeneration(in: defaults) != focusToken {
            return StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        }
        if case .selectCompanion = command,
           let companionToken,
           SharedStorage.currentCompanionSelectionGeneration(in: defaults) != companionToken {
            return StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        }
        if let timerCommandToken, SharedStorage.currentTimerCommandGeneration(in: defaults) != timerCommandToken {
            return StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        }

        var committed: SharedStorage.CommittedTransaction?
        for attempt in 0..<2 {
            var needsEntitlementRetry = false
            // Preserve live `.preparing` status so out-of-process Pause / Toggle pauses
            // the spoken lead-in to `.preparationPaused` instead of starting the timer.
            let tx = try? SharedStorage.transactState(
                in: defaults,
                recoverPreparing: false,
                postNotification: true
            ) { state, _ in
                if let focusToken, defaults.integer(forKey: SharedStorage.focusFilterGenerationKey) != focusToken {
                    return (state.companion, false)
                }
                if case .selectCompanion = command,
                   let companionToken,
                   defaults.integer(forKey: SharedStorage.companionSelectionGenerationKey) != companionToken {
                    return (state.companion, false)
                }
                if let timerCommandToken, defaults.integer(forKey: SharedStorage.timerCommandGenerationKey) != timerCommandToken {
                    return (state.companion, false)
                }
                if verifiedOwned == nil && commandNeedsVerifiedEntitlements(command, state: state, defaults: defaults) {
                    initialCompanionCommitRevision = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey)
                    needsEntitlementRetry = true
                    return (state.companion, false)
                }
                let owned = verifiedOwned ?? Set(defaults.stringArray(forKey: SharedStorage.ownedProductsKey) ?? [])
                let now = nowProvider()
                let reconciled = state.reconcile(at: now)
                let companionStillCurrent = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey) == initialCompanionCommitRevision
                let companionBeforeCommand = state.companion

                // A toggle invoked while the session was still running (user tapped Pause)
                // that crosses expiry during async verification must settle on `.complete`
                // rather than auto-advancing into the break. Conversely, a toggle invoked
                // AFTER expiry (user tapped Start on a completed widget) advances immediately.
                let settledToggleAtExpiry: Bool
                if case .togglePauseResume = command,
                   wasRunningAtInvocation,
                   state.session.status == .complete {
                    settledToggleAtExpiry = true
                } else {
                    settledToggleAtExpiry = false
                }
                if !settledToggleAtExpiry {
                    applyCommand(
                        command,
                        to: &state,
                        now: now,
                        owned: owned,
                        defaults: defaults,
                        applyCompanionOverride: companionStillCurrent
                    )
                }
                switch command {
                case .selectCompanion(let target):
                    if target.isAvailable(in: owned) {
                        let nextCommitRev = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey) + 1
                        defaults.set(nextCommitRev, forKey: SharedStorage.companionCommitRevisionKey)
                    }
                case .applyFocusFilter:
                    if companionStillCurrent && state.companion != companionBeforeCommand {
                        let nextCommitRev = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey) + 1
                        defaults.set(nextCommitRev, forKey: SharedStorage.companionCommitRevisionKey)
                    }
                default:
                    break
                }
                let effectiveCompanion: Companion
                if companionStillCurrent {
                    effectiveCompanion = state.companion.isAvailable(in: owned) ? state.companion : .mochi
                    if !state.companion.isAvailable(in: owned) {
                        if state.companion != .mochi {
                            let nextCommitRev = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey) + 1
                            defaults.set(nextCommitRev, forKey: SharedStorage.companionCommitRevisionKey)
                        }
                        state.companion = .mochi
                    }
                } else {
                    // A newer verified companion selection committed after our entitlement
                    // snapshot was taken; preserve it rather than downgrading against stale data.
                    effectiveCompanion = state.companion
                }
                return (effectiveCompanion, reconciled)
            }

            if needsEntitlementRetry && attempt == 0 {
                verifiedOwned = await verifyEntitlements(defaults)
                continue
            }
            committed = tx
            break
        }

        guard let tx = committed else {
            return StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        }
        guard tx.didCommit else {
            return tx.state
        }

        let revision = tx.revision
        let state = tx.state
        let companion = tx.effectiveCompanion
        let wantsReminder = state.settings.notificationsEnabled
            && state.session.status == .running
            && state.session.deadline != nil
        let previousNotificationTail = notificationQueueTail
        let notificationTask = Task { @MainActor in
            // Cancel pending reminders immediately for non-running states (e.g. Reset/Pause)
            // without waiting on an earlier registration callback, then re-verify after the
            // prior task settles so a late-landing registration can never survive.
            if !wantsReminder && SharedStorage.currentRevision(in: defaults) == revision {
                await reconcileNotifications(state, companion, revision, defaults)
            }
            if let previousNotificationTail {
                await previousNotificationTail.value
                guard SharedStorage.currentRevision(in: defaults) == revision else { return }
                await reconcileNotifications(state, companion, revision, defaults)
            } else if wantsReminder {
                guard SharedStorage.currentRevision(in: defaults) == revision else { return }
                await reconcileNotifications(state, companion, revision, defaults)
            }
        }
        notificationQueueTail = notificationTask

        let previousExtensionTail = extensionSyncQueueTail
        let extensionTask = Task { @MainActor in
            await previousExtensionTail?.value
            guard SharedStorage.currentRevision(in: defaults) == revision else { return }
            await syncExtensions(state, companion, revision, defaults)
        }
        extensionSyncQueueTail = extensionTask

        await notificationTask.value
        await extensionTask.value
        return state
    }

    static func syncExternalExtensions(
        state: StudyState,
        companion: Companion,
        expectedRevision: Int? = nil,
        defaults: UserDefaults = SharedStorage.defaults
    ) async {
        let isCurrent: () -> Bool = {
            guard let expectedRevision else { return true }
            return SharedStorage.currentRevision(in: defaults) == expectedRevision
        }
        guard isCurrent() else { return }
        #if canImport(ActivityKit)
        let contentState = TimerActivityAttributes.ContentState.from(state: state, companion: companion)
        let activities = Activity<TimerActivityAttributes>.activities
        if !activities.isEmpty {
            let content = ActivityContent(state: contentState, staleDate: state.session.deadline)
            var didEndActivity = false
            for activity in activities {
                guard isCurrent() else { break }
                switch state.session.status {
                case .ready:
                    didEndActivity = true
                    await activity.end(content, dismissalPolicy: .immediate)
                case .complete:
                    didEndActivity = true
                    await activity.end(content, dismissalPolicy: .after(Date().addingTimeInterval(20)))
                case .running, .paused, .preparing, .preparationPaused:
                    await activity.update(content)
                }
            }
            if !isCurrent() {
                var repairAttempts = 0
                while !Task.isCancelled {
                    let latestRevision = SharedStorage.currentRevision(in: defaults)
                    let latestSnapshot = SharedStorage.readSnapshot(from: defaults)
                    let latestState = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
                    let latestContent = ActivityContent(
                        state: TimerActivityAttributes.ContentState.from(state: latestState, companion: latestSnapshot.companion),
                        staleDate: latestState.session.deadline
                    )
                    let latestActivities = Activity<TimerActivityAttributes>.activities
                    let dismissedSessionID = SharedStorage.dismissedLiveActivitySessionID(in: defaults)
                    if latestActivities.isEmpty,
                       didEndActivity,
                       latestState.session.status == .running,
                       latestState.session.deadline != nil,
                       dismissedSessionID != latestState.session.id,
                       ActivityAuthorizationInfo().areActivitiesEnabled,
                       SharedStorage.currentRevision(in: defaults) == latestRevision {
                        let attributes = TimerActivityAttributes(startedAt: Date())
                        _ = try? Activity.request(attributes: attributes, content: latestContent, pushType: nil)
                    } else {
                        for activity in latestActivities {
                            guard SharedStorage.currentRevision(in: defaults) == latestRevision else { break }
                            switch latestState.session.status {
                            case .ready:
                                await activity.end(latestContent, dismissalPolicy: .immediate)
                            case .complete:
                                await activity.end(latestContent, dismissalPolicy: .after(Date().addingTimeInterval(20)))
                            case .running, .paused, .preparing, .preparationPaused:
                                await activity.update(latestContent)
                            }
                        }
                    }
                    // Verify no newer revision landed while the repair awaited ActivityKit.
                    if SharedStorage.currentRevision(in: defaults) == latestRevision {
                        break
                    }
                    repairAttempts += 1
                    if repairAttempts >= 8 {
                        try? await Task.sleep(for: .milliseconds(15))
                    }
                }
            }
        }
        #endif
        guard isCurrent() else { return }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadControls(ofKind: "BankeFocusControl")
        }
        #endif
    }
}
