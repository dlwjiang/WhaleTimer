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
        let language: AppLanguage
        let phase: SessionPhase
        let status: SessionStatus
        let companion: Companion
        let durationSeconds: Int
        let deadline: Date?
        let staticRemainingSeconds: Int?
        let completedInCycle: Int
    }

    private var lastSyncedSignature: RenderSignature?
    private var syncTask: Task<Void, Never>?

    private init() {}

    func sync(state: StudyState, companion: Companion) {
        let isRunning = state.session.status == .running && state.session.deadline != nil
        let clockRollbackCapped = isRunning && (state.session.deadline.map { $0.timeIntervalSinceNow - state.session.remaining > 1.0 } ?? false)
        let signature = RenderSignature(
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
        let needsMissingActivity = isRunning
            && ActivityAuthorizationInfo().areActivitiesEnabled
            && Activity<TimerActivityAttributes>.activities.isEmpty
        #else
        let needsMissingActivity = false
        #endif

        guard signatureChanged || needsMissingActivity else { return }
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
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let contentState = TimerActivityAttributes.ContentState.from(state: state, companion: companion)
        let staleDate = state.session.deadline
        let status = state.session.status

        syncTask?.cancel()
        syncTask = Task { @MainActor in
            let existing = Activity<TimerActivityAttributes>.activities
            let content = ActivityContent(state: contentState, staleDate: staleDate)

            switch status {
            case .ready:
                for activity in existing {
                    await activity.end(content, dismissalPolicy: .immediate)
                }
            case .complete:
                for activity in existing {
                    await activity.end(content, dismissalPolicy: .after(Date().addingTimeInterval(20)))
                }
            case .running:
                if let primary = existing.first {
                    await primary.update(content)
                    for duplicate in existing.dropFirst() {
                        await duplicate.end(nil, dismissalPolicy: .immediate)
                    }
                } else {
                    let attributes = TimerActivityAttributes(startedAt: Date())
                    _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
                }
            case .paused, .preparing, .preparationPaused:
                if let primary = existing.first {
                    await primary.update(content)
                    for duplicate in existing.dropFirst() {
                        await duplicate.end(nil, dismissalPolicy: .immediate)
                    }
                }
            }
        }
        #endif
    }
}
