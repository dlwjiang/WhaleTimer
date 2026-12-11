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

    init(session: FocusSession) {
        remainingSeconds = Int(ceil(session.remaining))
        progress = session.progress
        isRunning = session.status == .running
    }

    func sync(with session: FocusSession) {
        let nextSeconds = Int(ceil(session.remaining))
        let nextRunning = session.status == .running
        let nextProgress = session.progress
        guard nextSeconds != remainingSeconds
            || nextRunning != isRunning
            || abs(nextProgress - progress) > 0.0005 else { return }
        objectWillChange.send()
        remainingSeconds = nextSeconds
        progress = nextProgress
        isRunning = nextRunning
    }
}

@MainActor
final class StudyStore: ObservableObject {
    private(set) var state: StudyState
    @Published var notificationMessage: String?
    @Published var storageMessage: String?
    let clock: TimerClockModel
    let audio = CompanionAudio()
    var companionAccess: CompanionAccessModel { purchases.access }
    var onStateDidChange: ((StudyState, Companion) -> Void)?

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
    private var notificationGeneration = 0
    private var wantsReminder = false
    private var lastCountdownSecond: Int?
    private var isForeground = true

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
        if !purchases.hasLoadedEntitlements { return state.companion }
        return state.companion.isAvailable(in: purchases.ownedProductIDs) ? state.companion : .mochi
    }

    func reconcileCompanionAccess() {
        guard purchases.hasLoadedEntitlements else { return }
        if !state.companion.isAvailable(in: purchases.ownedProductIDs) {
            mutateState { $0.companion = .mochi }
            didChange()
        } else {
            onStateDidChange?(state, companion)
        }
    }

    private var audibleVoice: Bool { state.settings.soundEnabled }
    private var audibleEffects: Bool { state.settings.soundEnabled }

    func tick(now: Date = Date(), audible: Bool = true) {
        // Calling a mutating method on @Published state publishes even when it
        // returns without changing anything. Idle polling must stay read-only.
        guard session.status == .running else { return }
        var updated = state
        let completed = updated.reconcile(at: now)
        // Poll accurately for boundaries, but update the clock only when a
        // displayed second changes. Never publish a queue of old ticks.
        guard completed || Int(ceil(updated.session.remaining)) != Int(ceil(session.remaining)) else { return }
        if completed {
            objectWillChange.send()
            state = updated
            clock.sync(with: state.session)
            save(force: true)
            scheduleNotification()
            updateTickLoop()
            onStateDidChange?(state, companion)
            if audible {
                announceCompletion()
            }
        } else {
            state = updated
            clock.sync(with: state.session)
            let second = Int(ceil(session.remaining))
            if audible, (1...5).contains(second), second != lastCountdownSecond {
                audio.say(String(second), companion: companion, audible: audibleVoice)
            }
            lastCountdownSecond = second
        }
        updateIdleTimer()
    }

    private func announceCompletion() {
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
    }

    func primaryAction(at now: Date = Date()) {
        reloadFromExternalChange()
        let statusBeforeTick = session.status
        tick(now: now, audible: false)
        // If the user tapped Pause right as the session reached 0:00, settle on
        // .complete rather than immediately launching the break. `tick` already
        // committed, rescheduled, and notified observers for the completion.
        if statusBeforeTick == .running && session.status == .complete {
            announceCompletion()
            return
        }
        Haptics.keyTap()
        switch session.status {
        case .running, .preparing:
            stopPreparationTaskAndAudio()
            mutateState { $0.session.pause(at: now) }
            audio.effect("pause", enabled: audibleEffects)
            audio.say("pause", companion: companion, audible: audibleVoice)
        case .paused:
            mutateState { $0.session.start(at: now) }
            audio.effect("play", enabled: audibleEffects)
            audio.say("resume", companion: companion, audible: audibleVoice)
        case .preparationPaused:
            beginSession()
        case .ready:
            beginSession()
        case .complete:
            lastCountdownSecond = nil
            mutateState { $0.advance() }
            if session.phase == .focus { beginSession() }
            else {
                mutateState { $0.session.start(at: now) }
                audio.effect("play", enabled: audibleEffects)
            }
        }
        didChange()
    }

    private func beginSession() {
        lastCountdownSecond = nil
        audio.stopSpeech()
        audio.effect("play", enabled: audibleEffects)
        // Short/long breaks begin directly. A fresh focus gets the web's spoken lead-in.
        guard session.phase == .focus else {
            mutateState { $0.session.start(at: Date()) }
            return
        }
        mutateState { $0.session.beginPreparation() }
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
            self.mutateState { $0.session.finishPreparation(at: Date()) }
            self.preparationTask = nil
            self.didChange()
        }
    }

    private func stopPreparationTaskAndAudio() {
        preparationTask?.cancel(); preparationTask = nil
        audio.stopSpeech()
    }

    private func cancelPreparation(commit: Bool = true) {
        preparationTask?.cancel(); preparationTask = nil
        if session.status == .preparing {
            mutateState { $0.session.pause(at: Date()) }
            if commit { didChange() }
        }
        audio.stopSpeech()
    }

    func reset() {
        reloadFromExternalChange()
        stopPreparationTaskAndAudio()
        mutateState { $0.reset() }
        lastCountdownSecond = nil
        audio.effect("pause", enabled: audibleEffects)
        audio.say("reset", companion: companion, audible: audibleVoice)
        didChange()
    }

    func skipBreak() {
        guard session.phase != .focus || session.status == .complete else { return }
        reset()
    }

    func select(_ companion: Companion) {
        reloadFromExternalChange()
        guard companion.isAvailable(in: purchases.ownedProductIDs), companion != self.companion else { return }
        if session.status == .preparing { cancelPreparation(commit: false) }
        tick()
        mutateState { $0.companion = companion }
        didChange()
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
        let pausedPreparation = session.status == .preparing
        cancelPreparation(commit: false)
        if pausedPreparation { save(force: true) }
        if notificationMessage != nil { notificationMessage = nil }
        scheduleNotification(force: true)
        objectWillChange.send()
        onStateDidChange?(state, companion)
    }

    func updateSettings(_ settings: TimerSettings) {
        reloadFromExternalChange()
        if state.settings.soundEnabled != settings.soundEnabled {
            audio.stop()
        }
        mutateState { $0.updateSettings(settings) }
        didChange()
    }

    func reloadFromExternalChange() {
        let diskRevision = SharedStorage.currentRevision(in: defaults)
        // Skip reloading our own persisted state so brief .inactive -> .active
        // transitions never interrupt an active spoken lead-in.
        guard diskRevision != lastKnownRevision else { return }
        lastKnownRevision = diskRevision

        var restored = StudyState.restore(defaults.data(forKey: storageKey), recoverPreparing: false)
        let completedOnReconcile = restored.reconcile(at: Date())
        let changed = restored.session.id != state.session.id
            || restored.session.status != state.session.status
            || restored.session.phase != state.session.phase
            || restored.session.deadline != state.session.deadline
            || restored.session.completedAt != state.session.completedAt
            || restored.companion != state.companion
            || restored.settings != state.settings
            || restored.completedInCycle != state.completedInCycle
        guard changed || completedOnReconcile else { return }
        if restored.session.status != .preparing {
            preparationTask?.cancel(); preparationTask = nil
        }
        objectWillChange.send()
        state = restored
        clock.sync(with: state.session)
        if completedOnReconcile {
            save(force: true)
        }
        scheduleNotification(force: true)
        updateIdleTimer()
        updateTickLoop()
        onStateDidChange?(state, companion)
    }

    @discardableResult
    func handleExternalCommand(_ command: TimerExternalCommand) -> StudyState {
        reloadFromExternalChange()
        let now = Date()
        switch command {
        case .togglePauseResume:
            if isForeground {
                primaryAction(at: now)
                return state
            }
            tick(now: now, audible: false)
            switch session.status {
            case .running, .preparing:
                stopPreparationTaskAndAudio()
                mutateState { $0.session.pause(at: now) }
            case .ready, .paused, .preparationPaused:
                mutateState { $0.session.startImmediately(at: now) }
            case .complete:
                mutateState {
                    $0.advance()
                    $0.session.startImmediately(at: now)
                }
            }
            didChange()
        case .setRunning(let shouldRun):
            tick(now: now, audible: false)
            if shouldRun {
                switch session.status {
                case .ready, .paused, .preparationPaused:
                    mutateState { $0.session.startImmediately(at: now) }
                    if isForeground {
                        audio.effect("play", enabled: audibleEffects)
                        audio.say("resume", companion: companion, audible: audibleVoice)
                    }
                    didChange()
                case .complete:
                    mutateState {
                        $0.advance()
                        $0.session.startImmediately(at: now)
                    }
                    if isForeground {
                        audio.effect("play", enabled: audibleEffects)
                    }
                    didChange()
                case .running, .preparing:
                    break
                }
            } else {
                guard session.status == .running || session.status == .preparing else { return state }
                stopPreparationTaskAndAudio()
                mutateState { $0.session.pause(at: now) }
                if isForeground {
                    audio.effect("pause", enabled: audibleEffects)
                    audio.say("pause", companion: companion, audible: audibleVoice)
                }
                didChange()
            }
        case .pause:
            tick(now: now, audible: false)
            guard session.status == .running || session.status == .preparing else { return state }
            stopPreparationTaskAndAudio()
            mutateState { $0.session.pause(at: now) }
            if isForeground {
                audio.effect("pause", enabled: audibleEffects)
                audio.say("pause", companion: companion, audible: audibleVoice)
            }
            didChange()
        case .resume:
            tick(now: now, audible: false)
            switch session.status {
            case .ready, .paused, .preparationPaused:
                mutateState { $0.session.startImmediately(at: now) }
                if isForeground {
                    audio.effect("play", enabled: audibleEffects)
                    audio.say("resume", companion: companion, audible: audibleVoice)
                }
                didChange()
            case .running, .preparing, .complete:
                break
            }
        case .startFocus:
            stopPreparationTaskAndAudio()
            tick(now: now, audible: false)
            if session.phase != .focus || session.status == .complete {
                mutateState {
                    $0.session.prepare(.focus, seconds: $0.settings.seconds(for: .focus))
                    $0.session.startImmediately(at: now)
                }
            } else if session.status != .running {
                mutateState { $0.session.startImmediately(at: now) }
            }
            didChange()
        case .reset:
            reset()
        case .selectCompanion(let target):
            select(target)
        case .applyFocusFilter(let targetCompanion, let focusMinutes, let shortBreakMinutes, let muteSound):
            let previousSound = state.settings.soundEnabled
            let owned = purchases.ownedProductIDs
            mutateState { current in
                TimerCommandBridge.applyFocusFilter(
                    to: &current,
                    companion: targetCompanion,
                    focusMinutes: focusMinutes,
                    shortBreakMinutes: shortBreakMinutes,
                    muteSound: muteSound,
                    owned: owned,
                    defaults: defaults
                )
            }
            if previousSound != state.settings.soundEnabled {
                audio.stop()
            }
            didChange()
        }
        return state
    }

    func requestNotifications() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            mutateState { $0.settings.notificationsEnabled = granted }
            notificationMessage = granted ? nil : "Notifications are off. Enable them in iOS Settings."
            didChange()
        } catch {
            mutateState { $0.settings.notificationsEnabled = false }
            notificationMessage = "Couldn’t enable reminders. Please try again."
            didChange()
        }
    }

    func foreground() {
        isForeground = true
        reloadFromExternalChange()
        tick(audible: false)
        updateIdleTimer()
        updateTickLoop()
        scheduleNotification(force: true)
        refreshNotificationAuthorization()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }

    func background() {
        isForeground = false
        updateTickLoop()
        let pausedPreparation = session.status == .preparing
        cancelPreparation(commit: false)
        audio.stop()
        // Adopt any out-of-process command before reconciling/saving so a stale
        // app copy can never overwrite an external widget or Siri mutation.
        reloadFromExternalChange()
        tick(audible: false)
        if pausedPreparation {
            didChange()
        } else {
            save()
        }
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func save(force: Bool = false) {
        let diskRevision = SharedStorage.currentRevision(in: defaults)
        if !force && diskRevision > lastKnownRevision {
            reloadFromExternalChange()
            return
        }
        do {
            lastKnownRevision = try SharedStorage.commitState(
                state,
                effectiveCompanion: companion,
                to: defaults,
                postNotification: false
            )
            if storageMessage != nil { storageMessage = nil }
        } catch {
            storageMessage = "Couldn’t save the latest session. Keep the app open and try again."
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

    private func mutateState(_ mutation: (inout StudyState) -> Void) {
        objectWillChange.send()
        mutation(&state)
        clock.sync(with: state.session)
    }

    private func didChange() {
        save(force: true)
        scheduleNotification()
        updateIdleTimer()
        updateTickLoop()
        onStateDidChange?(state, companion)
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
                    self.tick(now: now, audible: true)
                    return
                }
                let nextBoundary = Double(Int(ceil(remaining)) - 1)
                let wait = max(0.02, remaining - nextBoundary + 0.015)
                do { try await Task.sleep(for: .seconds(wait)) } catch { return }
                guard !Task.isCancelled, self.isForeground else { return }
                self.tick(now: Date(), audible: true)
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

        if !force, scheduledNotificationKey == key, notificationMessage == nil {
            return
        }

        notificationGeneration += 1
        let generation = notificationGeneration
        wantsReminder = key.enabled
        notificationTask?.cancel()
        notificationTask = nil

        let center = UNUserNotificationCenter.current()
        let identifier = TimerNotificationScheduler.completionIdentifier
        guard key.enabled, let deadline = key.deadline, let content else {
            center.removeAllPendingNotificationRequests()
            scheduledNotificationKey = key
            return
        }

        scheduledNotificationKey = nil
        notificationTask = Task { @MainActor [weak self] in
            let settings = await center.notificationSettings()
            guard let self, !Task.isCancelled, self.notificationGeneration == generation else { return }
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
                if Task.isCancelled || self.notificationGeneration != generation {
                    // Only remove if no newer reminder superseded this one.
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
