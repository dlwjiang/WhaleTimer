import SwiftUI
import UserNotifications
import AVFoundation
import UIKit

private extension Notification.Name {
    static let bankeExternalStateChanged = Notification.Name("app.banke.timer.internalExternalStateChanged")
}

private enum DarwinStateNotifier {
    private static var registered = false

    static func registerIfNeeded() {
        guard !registered else { return }
        registered = true
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = SharedStorage.darwinStateNotificationName as CFString
        CFNotificationCenterAddObserver(
            center,
            nil,
            { _, _, _, _, _ in
                NotificationCenter.default.post(name: .bankeExternalStateChanged, object: nil)
            },
            name,
            nil,
            .deliverImmediately
        )
    }
}

/// Isolated 1-Hz display state so countdown ticks re-render only the flip clock
/// and progress bar instead of invalidating the full companion room and header.
@MainActor
final class TimerClockModel: ObservableObject {
    private(set) var remainingSeconds: Int
    private(set) var progress: Double
    private(set) var isRunning: Bool
    private(set) var status: SessionStatus
    private(set) var sessionID: UUID
    private(set) var completedFromRunning = false

    init(session: FocusSession) {
        remainingSeconds = Int(ceil(session.remaining))
        progress = session.progress
        isRunning = session.status == .running
        status = session.status
        sessionID = session.id
    }

    func sync(with session: FocusSession) {
        let nextSeconds = Int(ceil(session.remaining))
        let nextRunning = session.status == .running
        let nextProgress = session.progress
        let nextCompletedFromRunning = session.status == .complete
            && status == .running
            && session.id == sessionID
        guard nextSeconds != remainingSeconds
            || nextRunning != isRunning
            || session.status != status
            || session.id != sessionID
            || nextCompletedFromRunning != completedFromRunning
            || abs(nextProgress - progress) > 0.0005 else { return }
        objectWillChange.send()
        remainingSeconds = nextSeconds
        progress = nextProgress
        isRunning = nextRunning
        status = session.status
        sessionID = session.id
        completedFromRunning = nextCompletedFromRunning
    }
}

@MainActor
final class StudyStore: ObservableObject {
    private(set) var state: StudyState
    @Published var notificationMessage: String?
    @Published var storageMessage: String?
    @Published private(set) var reviewPromptNonce = 0
    let clock: TimerClockModel
    let audio = CompanionAudio()
    var companionAccess: CompanionAccessModel { purchases.access }
    var onStateDidChange: ((StudyState, Companion) -> Void)?
    var onForegroundReconcile: ((StudyState, Companion) -> Void)?

    private struct TickLoopKey: Equatable {
        let isForeground: Bool
        let isRunning: Bool
        let deadline: Date?
    }

    private struct NotificationScheduleKey: Equatable {
        let enabled: Bool
        let deadline: Date?
        let title: String
        let body: String
        let soundEnabled: Bool
    }

    private let purchases: PurchaseStore
    private let defaults: UserDefaults
    private let storageKey = SharedStorage.studyStateKey
    private var lastKnownRevision: Int
    private var externalChangeObserver: NSObjectProtocol?
    private var notificationTask: Task<Void, Never>?
    private var notificationCheckTask: Task<Void, Never>?
    private var preparationTask: Task<Void, Never>?
    private var tickTask: Task<Void, Never>?
    private var activeTickLoopKey: TickLoopKey?
    private var scheduledNotificationKey: NotificationScheduleKey?
    private var inFlightNotificationKey: NotificationScheduleKey?
    private var notificationTaskRevision: Int?
    private var notificationGeneration = 0
    private var wantsReminder = false
    private var lastCountdownSecond: Int?
    private var isForeground = true
    private var pendingFocusFilterRestoreToken: Int?
    private var pendingFocusFilterRestoreCompanionCommitRevision: Int?
    private var pendingCompletionAnnouncementSessionID: UUID?
    private var lastAnnouncedCompletedSessionID: UUID?

    init(purchases: PurchaseStore, defaults: UserDefaults = SharedStorage.defaults) {
        self.purchases = purchases
        self.defaults = defaults
        self.lastKnownRevision = SharedStorage.currentRevision(in: defaults)
        var (restored, repaired) = StudyState.restoreWithRepairFlag(defaults.data(forKey: storageKey))
        let reconciled = restored.reconcile(at: Date())
        self.state = restored
        self.clock = TimerClockModel(session: restored.session)
        let effectiveCompanion = restored.companion
        if repaired || reconciled || !Self.hasMatchingSnapshot(for: restored, effectiveCompanion: effectiveCompanion, revision: lastKnownRevision, in: defaults) {
            save()
        }
        scheduleNotification(force: true)
        updateTickLoop()
        audio.onInterruption = { [weak self] in self?.cancelPreparation(commit: true) }

        DarwinStateNotifier.registerIfNeeded()
        externalChangeObserver = NotificationCenter.default.addObserver(
            forName: .bankeExternalStateChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reloadFromExternalChange()
            }
        }
    }

    deinit {
        if let externalChangeObserver {
            NotificationCenter.default.removeObserver(externalChangeObserver)
        }
        tickTask?.cancel()
        preparationTask?.cancel()
        notificationTask?.cancel()
        notificationCheckTask?.cancel()
    }

    var session: FocusSession { state.session }

    /// Keep the persisted companion visible until StoreKit finishes loading
    /// entitlements so paid users never see a cold-start flash of Mochi.
    var companion: Companion {
        effectiveCompanion(for: state)
    }

    private func effectiveCompanion(for candidate: StudyState) -> Companion {
        if !purchases.hasLoadedEntitlements { return candidate.companion }
        return candidate.companion.isAvailable(in: purchases.ownedProductIDs) ? candidate.companion : .mochi
    }

    private func bumpTimerCommandGeneration() {
        let next = defaults.integer(forKey: SharedStorage.timerCommandGenerationKey) + 1
        defaults.set(next, forKey: SharedStorage.timerCommandGenerationKey)
    }

    private func bumpCompanionCommitRevision() {
        let next = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey) + 1
        defaults.set(next, forKey: SharedStorage.companionCommitRevisionKey)
    }

    func reconcileCompanionAccess() {
        guard purchases.hasLoadedEntitlements else { return }
        let owned = purchases.ownedProductIDs
        let restoreToken = pendingFocusFilterRestoreToken
        let restoreCompanionCommitRevision = pendingFocusFilterRestoreCompanionCommitRevision
        pendingFocusFilterRestoreToken = nil
        pendingFocusFilterRestoreCompanionCommitRevision = nil
        let previousSound = state.settings.soundEnabled
        let outcome = commitMutation { current -> Bool in
            var mutated = false
            let companionBefore = current.companion
            if let restoreToken,
               defaults.integer(forKey: SharedStorage.focusFilterGenerationKey) == restoreToken {
                let companionStillCurrent: Bool
                if let restoreCompanionCommitRevision {
                    companionStillCurrent = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey) == restoreCompanionCommitRevision
                } else {
                    companionStillCurrent = true
                }
                let before = current
                TimerCommandBridge.applyFocusFilter(
                    to: &current,
                    companion: nil,
                    focusMinutes: nil,
                    shortBreakMinutes: nil,
                    muteSound: nil,
                    owned: owned,
                    defaults: defaults,
                    entitlementsResolved: true,
                    applyCompanionOverride: companionStillCurrent
                )
                mutated = current != before
            }
            if !current.companion.isAvailable(in: owned) {
                current.companion = .mochi
                mutated = true
            }
            if current.companion != companionBefore {
                bumpCompanionCommitRevision()
            }
            return mutated
        }
        if previousSound != state.settings.soundEnabled {
            audio.stop()
        }
        if outcome.result || outcome.changed {
            didChange(alreadySaved: true)
        } else {
            onStateDidChange?(state, companion)
        }
    }

    private var audibleVoice: Bool { state.settings.soundEnabled }
    private var audibleEffects: Bool { state.settings.soundEnabled }

    func tick(now explicitNow: Date? = nil, audible: Bool = true) {
        // Calling a mutating method on @Published state publishes even when it
        // returns without changing anything. Idle polling must stay read-only.
        guard session.status == .running else { return }
        enum TickStep {
            case idle
            case externalChanged
            case advanceInMemory
            case persist(StudyState, Date, completed: Bool)
        }
        // Sample wall-clock `Date()` INSIDE the storage transaction so a tick that
        // waits behind an external Resume/Pause always reconciles at a post-lock
        // timestamp and can never extrapolate `remaining` across an unread revision.
        let step: TickStep = SharedStorage.withTransaction(in: defaults) {
            if SharedStorage.currentRevision(in: defaults) != lastKnownRevision {
                return .externalChanged
            }
            let now = explicitNow ?? Date()
            var updated = state
            let completed = updated.reconcile(at: now)
            let deadlineRebased = updated.session.deadline != session.deadline
            // Poll accurately for boundaries, but update the clock only when a
            // displayed second changes or a clock rollback rebases the deadline.
            guard completed || deadlineRebased || Int(ceil(updated.session.remaining)) != Int(ceil(session.remaining)) else {
                return .idle
            }
            if completed || deadlineRebased {
                return .persist(updated, now, completed: completed)
            }
            state = updated
            return .advanceInMemory
        }
        switch step {
        case .idle:
            return
        case .externalChanged:
            reloadFromExternalChange(at: explicitNow, audibleCompletion: audible)
            return
        case .persist(let updated, let now, let completed):
            if completed {
                if saveTickReconciliation(updated: updated, at: now, notifyObjectWillChange: true, audibleCompletion: audible) {
                    scheduleNotification(force: true)
                    updateTickLoop()
                    onStateDidChange?(state, companion)
                    if audible && state.session.status == .complete {
                        announceCompletion()
                    }
                }
            } else {
                if saveTickReconciliation(updated: updated, at: now, notifyObjectWillChange: false, audibleCompletion: audible) {
                    scheduleNotification(force: true)
                    updateTickLoop()
                    onStateDidChange?(state, companion)
                }
            }
        case .advanceInMemory:
            clock.sync(with: state.session)
            let second = Int(ceil(session.remaining))
            if audible, (1...5).contains(second), second != lastCountdownSecond {
                audio.say(String(second), companion: companion, audible: audibleVoice)
            }
            lastCountdownSecond = second
        }
        updateIdleTimer()
    }

    private static var currentAppVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    func markReviewPromptRequested() {
        ReviewPromptPolicy.markPromptRequested(for: Self.currentAppVersion, in: defaults)
    }

    private func announceCompletion() {
        guard lastAnnouncedCompletedSessionID != session.id else { return }
        lastAnnouncedCompletedSessionID = session.id
        pendingCompletionAnnouncementSessionID = nil
        Haptics.completion()
        audio.effect("bell", enabled: audibleEffects)
        let speechDelay: Duration = (audibleEffects && audibleVoice) ? .milliseconds(550) : .zero
        if session.phase == .focus && state.nextPhase == .focus {
            // The bundled completion line invites a break; use a neutral caption instead.
            let line = L10n.text("Well done! Ready when you are.")
            audio.say("focusComplete", companion: companion, audible: false,
                      captionOverride: line, delay: .zero)
            UIAccessibility.post(notification: .announcement, argument: line)
        } else {
            let cue = session.phase == .focus ? "focusComplete" : "breakComplete"
            audio.say(cue, companion: companion, audible: audibleVoice, delay: speechDelay)
            UIAccessibility.post(notification: .announcement, argument: L10n.voice(cue, companion: companion))
        }
        if !SharedStorage.isExtensionProcess,
           ReviewPromptPolicy.recordCompletedSession(
               session,
               appVersion: Self.currentAppVersion,
               in: defaults
           ) {
            reviewPromptNonce &+= 1
        }
    }

    private enum PrimaryActionOutcome {
        case settledOnCompletion
        case adoptedExternalState
        case paused
        case resumed
        case beganPreparation
        case startedDirect
    }

    func primaryAction(at now: Date = Date()) {
        let previousSession = state.session
        let outcome = commitMutation(at: now, reconcileAdopted: false) { current -> PrimaryActionOutcome in
            _ = current.clampRunningSession(to: previousSession, at: now)
            _ = current.reconcile(at: now)
            let sameSession = previousSession.id == current.session.id
            // If another process already replaced the visible session (e.g. external
            // Reset, Start Focus, or break advance), adopt the replacement session
            // without applying an operation intended for its predecessor.
            if !sameSession {
                return .adoptedExternalState
            }
            // If the user was not looking at a completed screen (e.g. Pause, Keep going,
            // or Start) when this session reached `.complete` here or externally, settle
            // on `.complete` and announce once rather than immediately launching a break.
            if previousSession.status != .complete && current.session.status == .complete {
                return .settledOnCompletion
            }
            // If a stale Pause/Start/Continue tap lands just after another process
            // changed the session status out from under the visible button, adopt
            // the external state rather than reversing the user's intent.
            let userIntendedPause = previousSession.status == .running || previousSession.status == .preparing
            let userIntendedStart = previousSession.status == .ready
                || previousSession.status == .paused
                || previousSession.status == .preparationPaused
            if userIntendedPause && current.session.status != .running && current.session.status != .preparing {
                return .adoptedExternalState
            }
            if userIntendedStart && (current.session.status == .running || current.session.status == .preparing) {
                return .adoptedExternalState
            }
            if previousSession.status == .complete && current.session.status != .complete {
                return .adoptedExternalState
            }
            switch current.session.status {
            case .running, .preparing:
                current.session.pause(at: now)
                bumpTimerCommandGeneration()
                return .paused
            case .paused:
                current.session.start(at: now)
                bumpTimerCommandGeneration()
                return .resumed
            case .preparationPaused, .ready:
                bumpTimerCommandGeneration()
                if current.session.phase == .focus {
                    current.session.beginPreparation()
                    return .beganPreparation
                }
                current.session.start(at: now)
                return .startedDirect
            case .complete:
                bumpTimerCommandGeneration()
                current.advance()
                if current.session.phase == .focus {
                    current.session.beginPreparation()
                    return .beganPreparation
                }
                current.session.start(at: now)
                return .startedDirect
            }
        }

        switch outcome.result {
        case .settledOnCompletion:
            didChange(alreadySaved: true)
            announceCompletion()
            return
        case .adoptedExternalState:
            if session.status != .preparing {
                stopPreparationTaskAndAudio()
            }
            didChange(alreadySaved: true)
            return
        case .paused:
            Haptics.keyTap()
            stopPreparationTaskAndAudio()
            audio.effect("pause", enabled: audibleEffects)
            audio.say("pause", companion: companion, audible: audibleVoice)
        case .resumed:
            Haptics.keyTap()
            audio.effect("play", enabled: audibleEffects)
            audio.say("resume", companion: companion, audible: audibleVoice)
        case .beganPreparation:
            Haptics.keyTap()
            startPreparationLeadIn()
        case .startedDirect:
            Haptics.keyTap()
            lastCountdownSecond = nil
            audio.stopSpeech()
            audio.effect("play", enabled: audibleEffects)
        }
        didChange(alreadySaved: true)
    }

    private func startPreparationLeadIn() {
        lastCountdownSecond = nil
        preparationTask?.cancel()
        audio.stopSpeech()
        audio.effect("play", enabled: audibleEffects)
        preparationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for cue in ["3", "2", "1", "go"] {
                guard !Task.isCancelled, self.session.status == .preparing else { return }
                let started = Date()
                _ = await self.audio.speak(cue, companion: self.companion, audible: self.audibleVoice)
                guard !Task.isCancelled, self.session.status == .preparing else { return }
                let beat = cue == "go" ? 0.0 : max(0, 0.8 - Date().timeIntervalSince(started))
                do { try await Task.sleep(for: .seconds(beat)) } catch { return }
            }
            guard !Task.isCancelled, self.session.status == .preparing else { return }
            let finished = self.commitMutation { current -> Bool in
                guard current.session.status == .preparing else { return false }
                current.session.finishPreparation(at: Date())
                return true
            }
            self.preparationTask = nil
            if finished.result || finished.changed {
                self.didChange(alreadySaved: true)
            }
        }
    }

    private func stopPreparationTaskAndAudio() {
        preparationTask?.cancel(); preparationTask = nil
        audio.stopSpeech()
    }

    private func cancelPreparation(commit: Bool = true) {
        preparationTask?.cancel(); preparationTask = nil
        audio.stopSpeech()
        guard commit else { return }
        let outcome = commitMutation { current -> Bool in
            guard current.session.status == .preparing else { return false }
            current.session.pause(at: Date())
            bumpTimerCommandGeneration()
            return true
        }
        if outcome.result || outcome.changed {
            didChange(alreadySaved: true)
        }
    }

    func reset(at now: Date = Date(), requireCurrentSession: Bool = true) {
        let expectedSessionID = state.session.id
        let outcome = commitMutation(at: now) { current -> Bool in
            _ = current.reconcile(at: now)
            if requireCurrentSession && current.session.id != expectedSessionID {
                return false
            }
            current.reset()
            bumpTimerCommandGeneration()
            return true
        }
        guard outcome.result else {
            if session.status != .preparing {
                stopPreparationTaskAndAudio()
            }
            if outcome.changed {
                didChange(alreadySaved: true)
            }
            return
        }
        stopPreparationTaskAndAudio()
        lastCountdownSecond = nil
        audio.effect("pause", enabled: audibleEffects)
        audio.say("reset", companion: companion, audible: audibleVoice)
        didChange(alreadySaved: true)
    }

    func skipBreak(at now: Date = Date()) {
        let outcome = commitMutation(at: now) { current -> Bool in
            guard current.session.phase != .focus || current.session.status == .complete else { return false }
            _ = current.reconcile(at: now)
            current.reset()
            bumpTimerCommandGeneration()
            return true
        }
        guard outcome.result else {
            if outcome.changed {
                didChange(alreadySaved: true)
            }
            return
        }
        stopPreparationTaskAndAudio()
        lastCountdownSecond = nil
        audio.effect("pause", enabled: audibleEffects)
        audio.say("reset", companion: companion, audible: audibleVoice)
        didChange(alreadySaved: true)
    }

    func select(_ companion: Companion) {
        selectCompanion(companion, companionToken: nil)
    }

    private func selectCompanion(_ companion: Companion, companionToken: Int?) {
        guard companion.isAvailable(in: purchases.ownedProductIDs) else { return }
        let token = companionToken ?? SharedStorage.nextCompanionSelectionGeneration(in: defaults)
        let outcome = commitMutation { current -> (changedCompanion: Bool, pausedPreparation: Bool, stale: Bool) in
            guard defaults.integer(forKey: SharedStorage.companionSelectionGenerationKey) == token else {
                return (false, false, true)
            }
            bumpCompanionCommitRevision()
            let currentEffective = effectiveCompanion(for: current)
            guard companion != currentEffective else { return (false, false, false) }
            let wasPreparing = current.session.status == .preparing
            if wasPreparing {
                current.session.pause(at: Date())
            }
            _ = current.reconcile(at: Date())
            current.companion = companion
            return (true, wasPreparing, false)
        }
        if outcome.result.stale {
            if outcome.changed {
                didChange(alreadySaved: true)
            }
            return
        }
        if outcome.result.pausedPreparation {
            stopPreparationTaskAndAudio()
        }
        if outcome.result.changedCompanion || outcome.changed {
            didChange(alreadySaved: true)
        }
    }

    func greet() {
        guard session.status != .preparing else { return }
        Haptics.companionPoke()
        audio.say("poke", companion: companion, audible: audibleVoice)
    }

    func previewVoice(_ companion: Companion) {
        guard session.status != .preparing else { return }
        audio.say("greeting", companion: companion, audible: audibleVoice, preview: true)
    }

    func stopVoicePreview() { if audio.previewing { audio.stopSpeech() } }

    func languageChanged() {
        // Keep a running deadline intact; an interrupted lead-in remains paused.
        stopPreparationTaskAndAudio()
        let outcome = commitMutation { current in
            if current.session.status == .preparing {
                current.session.pause(at: Date())
            }
        }
        if outcome.changed && session.status != .running {
            lastCountdownSecond = nil
        }
        if notificationMessage != nil { notificationMessage = nil }
        scheduleNotification(force: true)
        updateIdleTimer()
        updateTickLoop()
        objectWillChange.send()
        onStateDidChange?(state, companion)
        flushPendingCompletionAnnouncement()
    }

    func updateSettings(_ settings: TimerSettings) {
        let baseline = state.settings
        let previousSound = state.settings.soundEnabled
        commitMutation { current in
            current.updateSettings(current.settings.mergingChanges(from: settings, relativeTo: baseline))
        }
        if previousSound != state.settings.soundEnabled {
            audio.stop()
        }
        didChange(alreadySaved: true)
    }

    func reloadFromExternalChange(at explicitNow: Date? = nil, audibleCompletion: Bool = true) {
        let snapshot: (revision: Int, data: Data?, observedAt: Date) = SharedStorage.withTransaction(in: defaults) {
            (SharedStorage.currentRevision(in: defaults), defaults.data(forKey: storageKey), explicitNow ?? Date())
        }
        // Skip reloading our own persisted state so brief .inactive -> .active
        // transitions never interrupt an active spoken lead-in.
        guard snapshot.revision != lastKnownRevision else { return }
        lastKnownRevision = snapshot.revision
        scheduledNotificationKey = nil

        let previousSession = state.session
        let previousSound = state.settings.soundEnabled
        var restored = StudyState.restore(snapshot.data, recoverPreparing: false)
        let preReconcileRestoredSession = restored.session
        let deadlineBeforeReconcile = restored.session.deadline
        var now = snapshot.observedAt
        if restored.session.status == .running,
           let resumedDeadline = restored.session.deadline,
           let previousDeadline = previousSession.deadline,
           resumedDeadline > previousDeadline + 0.25 {
            // An external Resume pushed the deadline forward; never let an earlier
            // caller timestamp trigger a false backward-clock rollback rebase.
            let committedAt = resumedDeadline.addingTimeInterval(-restored.session.remaining)
            if now < committedAt {
                now = committedAt
            }
        }
        let completedOnReconcile = restored.reconcile(at: now)
        let clampedToForeground = restored.clampRunningSession(to: previousSession, at: now)
        let deadlineRebased = restored.session.deadline != deadlineBeforeReconcile
        let changed = restored != state
        guard changed || completedOnReconcile || deadlineRebased || clampedToForeground else { return }
        let completedWhileForeground = audibleCompletion
            && isForeground
            && restored.session.status == .complete
            && (previousSession.id != restored.session.id || previousSession.status != .complete)
        if restored.session.status != .preparing {
            preparationTask?.cancel(); preparationTask = nil
        }
        if restored.session.id != previousSession.id || restored.session.status != .running {
            lastCountdownSecond = nil
        }
        if previousSound && !restored.settings.soundEnabled {
            audio.stop()
        } else if previousSession.status == .complete && restored.session.status != .complete {
            audio.stopSpeech()
        }
        objectWillChange.send()
        state = restored
        clock.sync(with: state.session)
        if completedOnReconcile || deadlineRebased || clampedToForeground {
            let observedBound = (previousSession.id == preReconcileRestoredSession.id
                && previousSession.remaining < preReconcileRestoredSession.remaining)
                ? previousSession
                : preReconcileRestoredSession
            saveTickReconciliation(
                updated: state,
                at: now,
                notifyObjectWillChange: true,
                allowPausedClamp: true,
                observedSession: observedBound,
                audibleCompletion: audibleCompletion
            )
        }
        scheduleNotification(force: true)
        updateIdleTimer()
        updateTickLoop()
        onStateDidChange?(state, companion)
        if completedWhileForeground && state.session.status == .complete {
            announceCompletion()
        }
    }

    @discardableResult
    func handleExternalCommandAsync(_ command: TimerExternalCommand) async -> StudyState {
        switch command {
        case .selectCompanion(let target):
            let token = SharedStorage.nextCompanionSelectionGeneration(in: defaults)
            if target.pack != nil && !purchases.hasLoadedEntitlements {
                await purchases.ensureEntitlementsLoaded()
            }
            guard SharedStorage.currentCompanionSelectionGeneration(in: defaults) == token else { return state }
            return handleExternalCommand(command, trackGeneration: false, companionToken: token)
        case .applyFocusFilter(let target, _, _, _):
            let preflight = SharedStorage.nextFocusFilterPreflight(in: defaults)
            let token = preflight.focusToken
            let compCommitRev = preflight.companionCommitRevision
            let needsOwnership = target?.pack != nil
                || state.companion.pack != nil
                || SharedStorage.readFocusFilterBackup(from: defaults)?.companion.pack != nil
            if needsOwnership && !purchases.hasLoadedEntitlements {
                await purchases.ensureEntitlementsLoaded()
            }
            guard SharedStorage.currentFocusFilterGeneration(in: defaults) == token else { return state }
            return handleExternalCommand(
                command,
                trackGeneration: false,
                focusFilterToken: token,
                companionCommitRevision: compCommitRev
            )
        default:
            return handleExternalCommand(command, trackGeneration: false)
        }
    }

    @discardableResult
    func handleExternalCommand(
        _ command: TimerExternalCommand,
        trackGeneration: Bool = true,
        focusFilterToken: Int? = nil,
        companionToken: Int? = nil,
        companionCommitRevision: Int? = nil
    ) -> StudyState {
        let now = Date()
        switch command {
        case .togglePauseResume:
            if isForeground {
                primaryAction(at: now)
                return state
            }
            let outcome = commitMutation(at: now, reconcileAdopted: false) { current -> (pausedPrep: Bool, clearedComplete: Bool) in
                _ = current.reconcile(at: now)
                bumpTimerCommandGeneration()
                switch current.session.status {
                case .running, .preparing:
                    let wasPrep = current.session.status == .preparing
                    current.session.pause(at: now)
                    return (wasPrep, false)
                case .ready, .paused, .preparationPaused:
                    current.session.startImmediately(at: now)
                    return (false, false)
                case .complete:
                    current.advance()
                    current.session.startImmediately(at: now)
                    return (false, true)
                }
            }
            if outcome.result.pausedPrep { stopPreparationTaskAndAudio() }
            if outcome.result.clearedComplete { audio.stopSpeech() }
            didChange(alreadySaved: true)
        case .setRunning(let shouldRun):
            let outcome = commitMutation(at: now) { current -> (mutated: Bool, cue: String?, pausedPrep: Bool, stopSpeech: Bool) in
                _ = current.reconcile(at: now)
                bumpTimerCommandGeneration()
                if shouldRun {
                    switch current.session.status {
                    case .ready, .paused, .preparationPaused:
                        current.session.startImmediately(at: now)
                        return (true, "resume", false, false)
                    case .preparing where preparationTask == nil:
                        current.session.startImmediately(at: now)
                        return (true, "resume", false, false)
                    case .complete:
                        current.advance()
                        current.session.startImmediately(at: now)
                        return (true, "playOnly", false, true)
                    case .running, .preparing:
                        return (false, nil, false, false)
                    }
                } else {
                    guard current.session.status == .running || current.session.status == .preparing else {
                        return (false, nil, false, false)
                    }
                    let wasPrep = current.session.status == .preparing
                    current.session.pause(at: now)
                    return (true, "pause", wasPrep, false)
                }
            }
            if outcome.result.pausedPrep { stopPreparationTaskAndAudio() }
            if outcome.result.stopSpeech { audio.stopSpeech() }
            if outcome.result.mutated {
                if isForeground {
                    switch outcome.result.cue {
                    case "resume":
                        audio.effect("play", enabled: audibleEffects)
                        audio.say("resume", companion: companion, audible: audibleVoice)
                    case "playOnly":
                        audio.effect("play", enabled: audibleEffects)
                    case "pause":
                        audio.effect("pause", enabled: audibleEffects)
                        audio.say("pause", companion: companion, audible: audibleVoice)
                    default:
                        break
                    }
                }
                didChange(alreadySaved: true)
            } else if outcome.changed {
                didChange(alreadySaved: true)
            }
        case .pause:
            let outcome = commitMutation(at: now) { current -> (mutated: Bool, pausedPrep: Bool) in
                _ = current.reconcile(at: now)
                bumpTimerCommandGeneration()
                guard current.session.status == .running || current.session.status == .preparing else {
                    return (false, false)
                }
                let wasPrep = current.session.status == .preparing
                current.session.pause(at: now)
                return (true, wasPrep)
            }
            if outcome.result.pausedPrep { stopPreparationTaskAndAudio() }
            if outcome.result.mutated {
                if isForeground {
                    audio.effect("pause", enabled: audibleEffects)
                    audio.say("pause", companion: companion, audible: audibleVoice)
                }
                didChange(alreadySaved: true)
            } else if outcome.changed {
                didChange(alreadySaved: true)
            }
        case .resume:
            let outcome = commitMutation(at: now) { current -> Bool in
                _ = current.reconcile(at: now)
                bumpTimerCommandGeneration()
                switch current.session.status {
                case .ready, .paused, .preparationPaused:
                    current.session.startImmediately(at: now)
                    return true
                case .preparing where preparationTask == nil:
                    current.session.startImmediately(at: now)
                    return true
                case .running, .preparing, .complete:
                    return false
                }
            }
            if outcome.result {
                if isForeground {
                    audio.effect("play", enabled: audibleEffects)
                    audio.say("resume", companion: companion, audible: audibleVoice)
                }
                didChange(alreadySaved: true)
            } else if outcome.changed {
                didChange(alreadySaved: true)
            }
        case .startFocus:
            stopPreparationTaskAndAudio()
            let outcome = commitMutation(at: now) { current -> Bool in
                let before = current
                _ = current.reconcile(at: now)
                current.startFocus(at: now)
                bumpTimerCommandGeneration()
                return current != before
            }
            if outcome.result || outcome.changed {
                didChange(alreadySaved: true)
            }
        case .reset:
            reset(at: now, requireCurrentSession: false)
        case .selectCompanion(let target):
            selectCompanion(target, companionToken: companionToken)
        case .applyFocusFilter(let targetCompanion, let focusMinutes, let shortBreakMinutes, let muteSound):
            let token: Int
            let effectiveCompanionCommitRevision: Int?
            if let focusFilterToken {
                token = focusFilterToken
                effectiveCompanionCommitRevision = companionCommitRevision
            } else {
                let preflight = SharedStorage.nextFocusFilterPreflight(in: defaults)
                token = preflight.focusToken
                effectiveCompanionCommitRevision = companionCommitRevision ?? preflight.companionCommitRevision
            }
            let previousSound = state.settings.soundEnabled
            let owned = purchases.ownedProductIDs
            let entitlementsResolved = purchases.hasLoadedEntitlements
            let outcome = commitMutation(at: now) { current -> (applied: Bool, stale: Bool) in
                guard defaults.integer(forKey: SharedStorage.focusFilterGenerationKey) == token else {
                    return (false, true)
                }
                let companionStillCurrent: Bool
                if let effectiveCompanionCommitRevision {
                    companionStillCurrent = defaults.integer(forKey: SharedStorage.companionCommitRevisionKey) == effectiveCompanionCommitRevision
                } else {
                    companionStillCurrent = true
                }
                let companionBefore = current.companion
                let applied = TimerCommandBridge.applyFocusFilter(
                    to: &current,
                    companion: targetCompanion,
                    focusMinutes: focusMinutes,
                    shortBreakMinutes: shortBreakMinutes,
                    muteSound: muteSound,
                    owned: owned,
                    defaults: defaults,
                    entitlementsResolved: entitlementsResolved,
                    applyCompanionOverride: companionStillCurrent
                )
                if applied && companionStillCurrent && current.companion != companionBefore {
                    bumpCompanionCommitRevision()
                }
                return (applied, false)
            }
            if outcome.result.stale {
                if outcome.changed {
                    didChange(alreadySaved: true)
                }
                return state
            }
            if !outcome.result.applied {
                pendingFocusFilterRestoreToken = token
                pendingFocusFilterRestoreCompanionCommitRevision = effectiveCompanionCommitRevision
                if outcome.changed {
                    didChange(alreadySaved: true)
                }
                return state
            }
            pendingFocusFilterRestoreToken = nil
            pendingFocusFilterRestoreCompanionCommitRevision = nil
            if previousSound != state.settings.soundEnabled {
                audio.stop()
            }
            if outcome.changed || outcome.wrote {
                didChange(alreadySaved: true)
            }
        }
        return state
    }

    func requestNotifications() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            commitMutation { $0.settings.notificationsEnabled = granted }
            notificationMessage = granted ? nil : "Notifications are off. Enable them in iOS Settings."
            didChange(alreadySaved: true)
        } catch {
            commitMutation { $0.settings.notificationsEnabled = false }
            notificationMessage = "Couldn’t enable reminders. Please try again."
            didChange(alreadySaved: true)
        }
    }

    func foreground() {
        isForeground = true
        reloadFromExternalChange(audibleCompletion: false)
        tick(audible: false)
        updateIdleTimer()
        updateTickLoop()
        scheduleNotification(force: true)
        refreshNotificationAuthorization()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        onForegroundReconcile?(state, companion)
    }

    func background() {
        isForeground = false
        updateTickLoop()
        preparationTask?.cancel(); preparationTask = nil
        audio.stop()
        let now = Date()
        let outcome = commitMutation(at: now) { current -> (pausedPrep: Bool, completedOrRebased: Bool) in
            let wasPreparing = current.session.status == .preparing
            if wasPreparing {
                current.session.pause(at: now)
            }
            let deadlineBefore = current.session.deadline
            let remainingBefore = current.session.remaining
            var probe = current
            let completed = probe.reconcile(at: now)
            let deadlineRebased = probe.session.deadline != deadlineBefore
            // Avoid churning the persisted revision for sub-second elapsed drift on a
            // newly started timer so an in-flight completion reminder is not invalidated.
            if completed || deadlineRebased || (current.session.status == .running && remainingBefore - probe.session.remaining >= 1.0) {
                current = probe
            }
            return (wasPreparing, completed || deadlineRebased)
        }
        if outcome.result.pausedPrep || outcome.result.completedOrRebased || outcome.changed {
            didChange(alreadySaved: true)
        } else {
            reconcileInvalidatedReminderIfNeeded()
        }
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func save(force: Bool = false) {
        do {
            let outcome: (saved: Bool, revision: Int, wrote: Bool) = try SharedStorage.withTransaction(in: defaults) {
                let diskRevision = SharedStorage.currentRevision(in: defaults)
                if !force && diskRevision > lastKnownRevision {
                    return (false, diskRevision, false)
                }
                let existingState = defaults.data(forKey: storageKey)
                    .flatMap { try? JSONDecoder().decode(StudyState.self, from: $0) }
                if existingState == state
                    && Self.hasMatchingSnapshot(for: state, effectiveCompanion: companion, revision: diskRevision, in: defaults) {
                    return (true, diskRevision, false)
                }
                let data = try JSONEncoder().encode(state)
                let nextRevision = diskRevision + 1
                defaults.set(data, forKey: storageKey)
                defaults.set(nextRevision, forKey: SharedStorage.stateRevisionKey)
                SharedStorage.writeSnapshot(from: state, effectiveCompanion: companion, to: defaults)
                return (true, nextRevision, true)
            }
            if outcome.saved {
                lastKnownRevision = outcome.revision
                if storageMessage != nil { storageMessage = nil }
                if outcome.wrote {
                    reconcileInvalidatedReminderIfNeeded()
                }
            } else {
                reloadFromExternalChange()
            }
        } catch {
            storageMessage = "Couldn’t save the latest session. Keep the app open and try again."
        }
    }

    /// Persists a foreground tick's completion or rollback rebase. If another
    /// process wrote a newer revision for the same running session (for example,
    /// a widget rebasing a clock rollback from stale disk `remaining`), preserves
    /// the external metadata while clamping the session to the tighter foreground
    /// bound instead of refilling elapsed time.
    @discardableResult
    private func saveTickReconciliation(
        updated: StudyState,
        at now: Date,
        notifyObjectWillChange: Bool = true,
        allowPausedClamp: Bool = false,
        observedSession: FocusSession? = nil,
        audibleCompletion: Bool = true
    ) -> Bool {
        do {
            let observedSession = observedSession ?? state.session
            let outcome: (mergedState: StudyState?, revision: Int, wrote: Bool, adoptedExternal: Bool) = try SharedStorage.withTransaction(in: defaults) {
                let diskRevision = SharedStorage.currentRevision(in: defaults)
                let adoptedExternal = diskRevision > lastKnownRevision
                var target: StudyState
                if adoptedExternal {
                    var diskState = StudyState.restore(defaults.data(forKey: storageKey), recoverPreparing: false)
                    if diskState.session.id == updated.session.id {
                        if diskState.session.status == .running {
                            _ = diskState.reconcile(at: now)
                            // Clamp against the genuinely observed pre-tick `remaining` (not an
                            // extrapolated post-tick completion) so a rollback rebase is tightened
                            // while an unobserved external pause+resume is never prematurely completed.
                            _ = diskState.clampRunningSession(to: observedSession, at: now)
                            target = diskState
                        } else if diskState.session.status == .complete && updated.session.status == .complete {
                            // Both foreground and extension completed this exact session; adopt
                            // external metadata and let the caller fire completion callbacks.
                            target = diskState
                        } else if allowPausedClamp && diskState.session.status == .paused {
                            _ = diskState.clampRunningSession(to: observedSession, at: now)
                            target = diskState
                        } else {
                            return (nil, diskRevision, false, true)
                        }
                    } else {
                        return (nil, diskRevision, false, true)
                    }
                } else {
                    target = updated
                }
                let targetCompanion = effectiveCompanion(for: target)
                let existingState = defaults.data(forKey: storageKey)
                    .flatMap { try? JSONDecoder().decode(StudyState.self, from: $0) }
                if existingState == target
                    && Self.hasMatchingSnapshot(for: target, effectiveCompanion: targetCompanion, revision: diskRevision, in: defaults) {
                    return (target, diskRevision, false, adoptedExternal)
                }
                let data = try JSONEncoder().encode(target)
                let nextRevision = diskRevision + 1
                defaults.set(data, forKey: storageKey)
                defaults.set(nextRevision, forKey: SharedStorage.stateRevisionKey)
                SharedStorage.writeSnapshot(from: target, effectiveCompanion: targetCompanion, to: defaults)
                return (target, nextRevision, true, adoptedExternal)
            }
            if let mergedState = outcome.mergedState {
                lastKnownRevision = outcome.revision
                if outcome.adoptedExternal {
                    scheduledNotificationKey = nil
                }
                if mergedState != state {
                    let structuralChange = mergedState.session.status != state.session.status
                        || mergedState.companion != state.companion
                        || mergedState.settings != state.settings
                        || mergedState.completedInCycle != state.completedInCycle
                    if notifyObjectWillChange || structuralChange {
                        objectWillChange.send()
                    }
                    state = mergedState
                    clock.sync(with: state.session)
                }
                if storageMessage != nil { storageMessage = nil }
                if outcome.wrote {
                    reconcileInvalidatedReminderIfNeeded()
                }
                return true
            } else {
                reloadFromExternalChange(at: now, audibleCompletion: audibleCompletion)
                return false
            }
        } catch {
            storageMessage = "Couldn’t save the latest session. Keep the app open and try again."
            return false
        }
    }

    @discardableResult
    private func commitMutation<Result>(
        at now: Date = Date(),
        reconcileAdopted: Bool = true,
        _ mutate: (inout StudyState) -> Result
    ) -> (result: Result, wrote: Bool, changed: Bool) {
        let previousState = state
        do {
            let outcome: (state: StudyState, revision: Int, wrote: Bool, adoptedExternal: Bool, result: Result) = try SharedStorage.withTransaction(in: defaults) {
                let diskRevision = SharedStorage.currentRevision(in: defaults)
                let adoptedExternal = diskRevision > lastKnownRevision
                var next: StudyState
                if adoptedExternal {
                    next = StudyState.restore(defaults.data(forKey: storageKey), recoverPreparing: false)
                    if reconcileAdopted {
                        _ = next.clampRunningSession(to: previousState.session, at: now)
                        _ = next.reconcile(at: now)
                    }
                } else {
                    next = state
                }
                let result = mutate(&next)
                let nextCompanion = effectiveCompanion(for: next)
                let existingState = defaults.data(forKey: storageKey)
                    .flatMap { try? JSONDecoder().decode(StudyState.self, from: $0) }
                let unchanged = existingState == next
                    && Self.hasMatchingSnapshot(for: next, effectiveCompanion: nextCompanion, revision: diskRevision, in: defaults)
                if unchanged {
                    return (next, diskRevision, false, adoptedExternal, result)
                }
                let data = try JSONEncoder().encode(next)
                let nextRevision = diskRevision + 1
                defaults.set(data, forKey: storageKey)
                defaults.set(nextRevision, forKey: SharedStorage.stateRevisionKey)
                SharedStorage.writeSnapshot(from: next, effectiveCompanion: nextCompanion, to: defaults)
                return (next, nextRevision, true, adoptedExternal, result)
            }
            lastKnownRevision = outcome.revision
            if outcome.adoptedExternal {
                // Another process may have modified pending notifications; invalidate
                // our local cache so the next scheduleNotification() reconciles cleanly.
                scheduledNotificationKey = nil
                if outcome.state.session.status != .preparing {
                    preparationTask?.cancel(); preparationTask = nil
                }
            }
            let changed = outcome.state != previousState
            if changed {
                if previousState.settings.soundEnabled && !outcome.state.settings.soundEnabled {
                    audio.stop()
                }
                if isForeground,
                   outcome.state.session.status == .complete,
                   (previousState.session.id != outcome.state.session.id
                       || previousState.session.status != .complete) {
                    pendingCompletionAnnouncementSessionID = outcome.state.session.id
                }
                objectWillChange.send()
                state = outcome.state
                clock.sync(with: state.session)
            }
            if storageMessage != nil { storageMessage = nil }
            if outcome.wrote {
                reconcileInvalidatedReminderIfNeeded()
            }
            return (outcome.result, outcome.wrote, changed)
        } catch {
            var next = state
            let result = mutate(&next)
            let changed = next != previousState
            if changed {
                objectWillChange.send()
                state = next
                clock.sync(with: state.session)
            }
            storageMessage = "Couldn’t save the latest session. Keep the app open and try again."
            return (result, false, changed)
        }
    }

    private static func hasMatchingSnapshot(
        for state: StudyState,
        effectiveCompanion: Companion,
        revision: Int,
        in defaults: UserDefaults
    ) -> Bool {
        guard revision > 0,
              let data = defaults.data(forKey: SharedStorage.widgetSnapshotKey),
              let snap = try? JSONDecoder().decode(TimerWidgetSnapshot.self, from: data) else {
            return false
        }
        return snap.phase == state.session.phase
            && snap.status == state.session.status
            && snap.companion == effectiveCompanion
            && snap.duration == state.session.duration
            && snap.remaining == state.session.remaining
            && snap.deadline == state.session.deadline
            && snap.completedInCycle == state.completedInCycle
    }

    private func flushPendingCompletionAnnouncement() {
        guard let pendingID = pendingCompletionAnnouncementSessionID else { return }
        pendingCompletionAnnouncementSessionID = nil
        if isForeground && state.session.id == pendingID && state.session.status == .complete {
            announceCompletion()
        }
    }

    private func didChange(alreadySaved: Bool = false) {
        if !alreadySaved {
            save(force: false)
        }
        scheduleNotification()
        updateIdleTimer()
        updateTickLoop()
        onStateDidChange?(state, companion)
        flushPendingCompletionAnnouncement()
    }

    private func updateTickLoop() {
        let key = TickLoopKey(isForeground: isForeground, isRunning: session.status == .running, deadline: session.deadline)
        let shouldRun = key.isForeground && key.isRunning && key.deadline != nil
        if activeTickLoopKey == key && (shouldRun ? tickTask != nil : tickTask == nil) {
            return
        }
        tickTask?.cancel()
        tickTask = nil
        activeTickLoopKey = key
        guard shouldRun else { return }
        tickTask = Task { @MainActor [weak self] in
            defer {
                if let self, self.activeTickLoopKey == key, !Task.isCancelled {
                    self.tickTask = nil
                    self.activeTickLoopKey = nil
                }
            }
            while !Task.isCancelled {
                guard let self, self.isForeground, self.session.status == .running,
                      let deadline = self.session.deadline else { return }
                let now = Date()
                let remaining = deadline.timeIntervalSince(now)
                if remaining <= 0 {
                    self.tick(audible: true)
                    return
                }
                let nextBoundary = Double(Int(ceil(remaining)) - 1)
                let wait = max(0.02, remaining - nextBoundary + 0.015)
                do { try await Task.sleep(for: .seconds(wait)) } catch { return }
                guard !Task.isCancelled, self.isForeground else { return }
                self.tick(audible: true)
            }
        }
    }

    private func updateIdleTimer() {
        let keepAwake = state.settings.keepAwake && session.status == .running
        if UIApplication.shared.isIdleTimerDisabled != keepAwake {
            UIApplication.shared.isIdleTimerDisabled = keepAwake
        }
    }

    private func refreshNotificationAuthorization() {
        notificationCheckTask?.cancel()
        notificationCheckTask = Task { @MainActor [weak self] in
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            guard let self, !Task.isCancelled else { return }
            let authorized = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
            if authorized {
                if self.notificationMessage == "Notifications are off. Enable them in iOS Settings." {
                    self.notificationMessage = nil
                }
            } else if self.state.settings.notificationsEnabled && settings.authorizationStatus == .denied {
                self.notificationMessage = "Notifications are off. Enable them in iOS Settings."
            }
        }
    }

    private func reconcileInvalidatedReminderIfNeeded() {
        guard state.settings.notificationsEnabled,
              session.status == .running,
              session.deadline != nil,
              scheduledNotificationKey == nil,
              notificationTaskRevision != lastKnownRevision else { return }
        scheduleNotification()
    }

    private func scheduleNotification(force: Bool = false) {
        let shouldSchedule = state.settings.notificationsEnabled && session.status == .running && session.deadline != nil
        let content: UNMutableNotificationContent?
        let key: NotificationScheduleKey
        if shouldSchedule, let deadline = session.deadline {
            let built = TimerNotificationScheduler.makeContent(state: state, companion: companion)
            content = built
            key = NotificationScheduleKey(
                enabled: true,
                deadline: deadline,
                title: built.title,
                body: built.body,
                soundEnabled: state.settings.soundEnabled
            )
        } else {
            content = nil
            key = NotificationScheduleKey(enabled: false, deadline: nil, title: "", body: "", soundEnabled: false)
        }

        if !force, notificationMessage == nil,
           (scheduledNotificationKey == key || (inFlightNotificationKey == key && notificationTaskRevision == lastKnownRevision)) {
            return
        }

        notificationGeneration += 1
        let generation = notificationGeneration
        wantsReminder = key.enabled
        let previousTask = notificationTask
        previousTask?.cancel()

        let center = UNUserNotificationCenter.current()
        let identifier = TimerNotificationScheduler.completionIdentifier
        let expectedRevision = lastKnownRevision
        guard key.enabled, let deadline = key.deadline, let content else {
            if SharedStorage.currentRevision(in: defaults) == expectedRevision {
                center.removeAllPendingNotificationRequests()
            }
            scheduledNotificationKey = key
            inFlightNotificationKey = nil
            notificationTaskRevision = nil
            if let previousTask {
                notificationTask = Task { @MainActor [weak self] in
                    await previousTask.value
                    guard let self, self.notificationGeneration == generation, !self.wantsReminder else { return }
                    if SharedStorage.currentRevision(in: self.defaults) == expectedRevision {
                        center.removeAllPendingNotificationRequests()
                    } else {
                        await TimerNotificationScheduler.reconcileLatestPersisted(defaults: self.defaults)
                    }
                }
            } else if SharedStorage.currentRevision(in: defaults) != expectedRevision {
                notificationTask = Task { @MainActor [weak self] in
                    guard let self else { return }
                    await TimerNotificationScheduler.reconcileLatestPersisted(defaults: self.defaults)
                }
            } else {
                notificationTask = nil
            }
            return
        }

        scheduledNotificationKey = nil
        inFlightNotificationKey = key
        notificationTaskRevision = expectedRevision
        notificationTask = Task { @MainActor [weak self] in
            await previousTask?.value
            defer {
                if let self, self.notificationGeneration == generation {
                    self.inFlightNotificationKey = nil
                    self.notificationTaskRevision = nil
                }
            }
            guard let self, !Task.isCancelled, self.notificationGeneration == generation else { return }
            if SharedStorage.currentRevision(in: self.defaults) != expectedRevision {
                await TimerNotificationScheduler.reconcileLatestPersisted(defaults: self.defaults)
                return
            }
            let settings = await center.notificationSettings()
            guard !Task.isCancelled, self.notificationGeneration == generation else { return }
            if SharedStorage.currentRevision(in: self.defaults) != expectedRevision {
                await TimerNotificationScheduler.reconcileLatestPersisted(defaults: self.defaults)
                return
            }
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                self.notificationMessage = "Notifications are off. Enable them in iOS Settings."
                return
            }
            let interval = deadline.timeIntervalSinceNow
            guard interval > 0 else {
                center.removePendingNotificationRequests(withIdentifiers: [identifier])
                return
            }
            let request = UNNotificationRequest(identifier: identifier, content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false))
            do {
                // Adding with the same identifier replaces any previous completion reminder atomically.
                try await center.add(request)
                let currentRevision = SharedStorage.currentRevision(in: self.defaults)
                if currentRevision != expectedRevision {
                    if self.notificationGeneration == generation || self.notificationTaskRevision != currentRevision {
                        await TimerNotificationScheduler.reconcileLatestPersisted(defaults: self.defaults)
                    }
                } else if Task.isCancelled || self.notificationGeneration != generation {
                    if !self.wantsReminder {
                        center.removePendingNotificationRequests(withIdentifiers: [identifier])
                    }
                } else {
                    self.scheduledNotificationKey = key
                    if self.notificationMessage != nil { self.notificationMessage = nil }
                }
            } catch {
                if !Task.isCancelled && self.notificationGeneration == generation {
                    self.notificationMessage = "Couldn’t schedule this reminder. Your timer still works."
                }
            }
        }
    }
}
