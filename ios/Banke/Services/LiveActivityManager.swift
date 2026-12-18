import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Keeps Dynamic Island, Lock Screen Live Activities, and WidgetKit timelines synchronized
/// with the authoritative `StudyStore` state without redundant system calls.
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private struct RenderSignature: Equatable {
        let sessionID: UUID
        let language: AppLanguage
        let phase: SessionPhase
        let status: SessionStatus
        let companion: Companion
        let durationSeconds: Int
        let deadline: Date?
        let staticRemainingSeconds: Int?
        let completedInCycle: Int
    }

    private let defaults: UserDefaults
    private var lastSyncedSignature: RenderSignature?
    private var latestDesired: (state: StudyState, companion: Companion)?
    private var dismissedSessionID: UUID?
    private var programmaticallyEndedActivityIDs: Set<String> = []
    private var observedActivityTasks: [String: Task<Void, Never>] = [:]
    private var observedActivitySessionIDs: [String: UUID] = [:]
    private var syncGeneration = 0
    private var syncTask: Task<Void, Never>?
    private var enablementTask: Task<Void, Never>?

    private init(defaults: UserDefaults = SharedStorage.defaults) {
        self.defaults = defaults
        self.dismissedSessionID = SharedStorage.dismissedLiveActivitySessionID(in: defaults)
        #if canImport(ActivityKit)
        enablementTask = Task { @MainActor [weak self] in
            for await enabled in ActivityAuthorizationInfo().activityEnablementUpdates {
                guard let self, !Task.isCancelled else { return }
                self.syncGeneration += 1
                // Keep `syncTask` intact as the serialization tail so any in-flight
                // `activity.end()` completes before a post-re-enablement task runs.
                self.syncTask?.cancel()
                self.lastSyncedSignature = nil
                if !enabled {
                    self.setDismissedSessionID(nil)
                } else if let desired = self.latestDesired {
                    self.sync(state: desired.state, companion: desired.companion)
                }
            }
        }
        #endif
    }

    private func setDismissedSessionID(_ id: UUID?) {
        dismissedSessionID = id
        SharedStorage.setDismissedLiveActivitySessionID(id, in: defaults)
    }

    /// Called on foreground return so sessions started while Live Activities were
    /// disabled (or started from a background widget/intent) recover their Live Activity
    /// once enabled, without re-spawning one the user intentionally dismissed.
    func reconcileForeground(state: StudyState, companion: Companion) {
        sync(state: state, companion: companion, forceActivitySync: true)
    }

    func sync(state: StudyState, companion: Companion, forceActivitySync: Bool = false) {
        latestDesired = (state, companion)
        let sessionID = state.session.id
        let isRunning = state.session.status == .running && state.session.deadline != nil
        if let persistedDismissed = SharedStorage.dismissedLiveActivitySessionID(in: defaults),
           persistedDismissed == sessionID {
            dismissedSessionID = persistedDismissed
        }
        if state.session.status == .ready || state.session.status == .complete {
            setDismissedSessionID(nil)
        } else if let dismissedSessionID, dismissedSessionID != sessionID {
            setDismissedSessionID(nil)
        }

        let clockRollbackCapped = isRunning && (state.session.deadline.map { $0.timeIntervalSinceNow - state.session.remaining > 1.0 } ?? false)
        let signature = RenderSignature(
            sessionID: sessionID,
            language: L10n.language,
            phase: state.session.phase,
            status: state.session.status,
            companion: companion,
            durationSeconds: Int(ceil(state.session.duration)),
            deadline: isRunning ? state.session.deadline : nil,
            staticRemainingSeconds: (!isRunning || clockRollbackCapped) ? Int(ceil(state.session.remaining)) : nil,
            completedInCycle: state.completedInCycle
        )

        let signatureChanged = signature != lastSyncedSignature
        #if canImport(ActivityKit)
        let activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        if !activitiesEnabled {
            setDismissedSessionID(nil)
        }
        let needsMissingActivity = isRunning
            && activitiesEnabled
            && Activity<TimerActivityAttributes>.activities.isEmpty
            && dismissedSessionID != sessionID
        let hasStrayDismissedActivity = activitiesEnabled
            && dismissedSessionID == sessionID
            && !Activity<TimerActivityAttributes>.activities.isEmpty
        #else
        let needsMissingActivity = false
        let hasStrayDismissedActivity = false
        #endif

        guard signatureChanged || needsMissingActivity || hasStrayDismissedActivity || forceActivitySync else { return }
        lastSyncedSignature = signature

        if signatureChanged {
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            if #available(iOS 18.0, *) {
                ControlCenter.shared.reloadControls(ofKind: "BankeFocusControl")
            }
            #endif
        }

        #if canImport(ActivityKit)
        syncGeneration += 1
        let generation = syncGeneration
        let previousTask = syncTask
        previousTask?.cancel()
        guard activitiesEnabled else {
            // Preserve `syncTask` as the serialization tail so re-enablement waits
            // for any already-suspended ActivityKit operation before publishing.
            return
        }
        let contentState = TimerActivityAttributes.ContentState.from(state: state, companion: companion)
        let staleDate = isRunning ? state.session.deadline : nil
        let status = state.session.status

        syncTask = Task { @MainActor [weak self] in
            await previousTask?.value
            guard let self, !Task.isCancelled, self.syncGeneration == generation else { return }
            let existing = Activity<TimerActivityAttributes>.activities
            let content = ActivityContent(state: contentState, staleDate: staleDate)

            switch status {
            case .ready:
                self.setDismissedSessionID(nil)
                for activity in existing {
                    guard !Task.isCancelled, self.syncGeneration == generation else { return }
                    self.programmaticallyEndedActivityIDs.insert(activity.id)
                    await activity.end(content, dismissalPolicy: .immediate)
                }
            case .complete:
                self.setDismissedSessionID(nil)
                for activity in existing {
                    guard !Task.isCancelled, self.syncGeneration == generation else { return }
                    self.programmaticallyEndedActivityIDs.insert(activity.id)
                    await activity.end(content, dismissalPolicy: .after(Date().addingTimeInterval(20)))
                }
            case .running:
                if self.dismissedSessionID == sessionID {
                    for stray in existing {
                        guard !Task.isCancelled, self.syncGeneration == generation else { return }
                        self.programmaticallyEndedActivityIDs.insert(stray.id)
                        await stray.end(nil, dismissalPolicy: .immediate)
                    }
                } else if let primary = existing.first {
                    self.observeActivityDismissal(primary, sessionID: sessionID)
                    await primary.update(content)
                    for duplicate in existing.dropFirst() {
                        guard !Task.isCancelled, self.syncGeneration == generation else { return }
                        self.programmaticallyEndedActivityIDs.insert(duplicate.id)
                        await duplicate.end(nil, dismissalPolicy: .immediate)
                    }
                } else {
                    guard !Task.isCancelled, self.syncGeneration == generation else { return }
                    let attributes = TimerActivityAttributes(startedAt: Date())
                    if let created = try? Activity.request(attributes: attributes, content: content, pushType: nil) {
                        self.observeActivityDismissal(created, sessionID: sessionID)
                    }
                }
            case .paused, .preparing, .preparationPaused:
                if self.dismissedSessionID == sessionID {
                    for stray in existing {
                        guard !Task.isCancelled, self.syncGeneration == generation else { return }
                        self.programmaticallyEndedActivityIDs.insert(stray.id)
                        await stray.end(nil, dismissalPolicy: .immediate)
                    }
                } else if let primary = existing.first {
                    self.observeActivityDismissal(primary, sessionID: sessionID)
                    await primary.update(content)
                    for duplicate in existing.dropFirst() {
                        guard !Task.isCancelled, self.syncGeneration == generation else { return }
                        self.programmaticallyEndedActivityIDs.insert(duplicate.id)
                        await duplicate.end(nil, dismissalPolicy: .immediate)
                    }
                }
            }
        }
        #endif
    }

    #if canImport(ActivityKit)
    private func observeActivityDismissal(_ activity: Activity<TimerActivityAttributes>, sessionID: UUID) {
        let activityID = activity.id
        // Always refresh the tracked session ID so reusing an existing Live Activity
        // across sessions (for example, break -> focus) records dismissal against the
        // current session rather than the previous one.
        observedActivitySessionIDs[activityID] = sessionID
        guard observedActivityTasks[activityID] == nil else { return }
        observedActivityTasks[activityID] = Task { @MainActor [weak self] in
            defer {
                self?.observedActivityTasks.removeValue(forKey: activityID)
                self?.observedActivitySessionIDs.removeValue(forKey: activityID)
            }
            for await activityState in activity.activityStateUpdates {
                guard let self, !Task.isCancelled else { return }
                if activityState == .dismissed {
                    let endedByApp = self.programmaticallyEndedActivityIDs.remove(activityID) != nil
                    if !endedByApp && ActivityAuthorizationInfo().areActivitiesEnabled {
                        // Prefer the activity's live content sessionID so an out-of-process
                        // bridge update (e.g. break -> focus) attributes dismissal to the
                        // session the user actually dismissed even before the app reloads.
                        let dismissed = activity.content.state.sessionID
                            ?? self.observedActivitySessionIDs[activityID]
                            ?? sessionID
                        // Ignore delayed `.dismissed` callbacks from an older session so they
                        // cannot overwrite the current session's dismissal record.
                        if self.latestDesired == nil || self.latestDesired?.state.session.id == dismissed {
                            self.setDismissedSessionID(dismissed)
                            if let desired = self.latestDesired,
                               desired.state.session.id == dismissed,
                               (!Activity<TimerActivityAttributes>.activities.isEmpty || self.syncTask != nil) {
                                // If a replacement activity was spawned (or is mid-flight) before this `.dismissed`
                                // callback arrived, immediately end it so the user's dismissal sticks.
                                self.sync(state: desired.state, companion: desired.companion, forceActivitySync: true)
                            }
                        }
                    }
                    return
                }
                if activityState == .ended {
                    let endedByApp = self.programmaticallyEndedActivityIDs.remove(activityID) != nil
                    if !endedByApp,
                       let desired = self.latestDesired,
                       desired.state.session.status == .running,
                       desired.state.session.deadline != nil,
                       self.dismissedSessionID != desired.state.session.id,
                       ActivityAuthorizationInfo().areActivitiesEnabled {
                        // A stale out-of-process `activity.end()` ended the activity underneath
                        // an active foreground running session; immediately reconcile to restore it.
                        self.lastSyncedSignature = nil
                        self.sync(state: desired.state, companion: desired.companion)
                    }
                    return
                }
            }
        }
    }
    #endif
}
