import Foundation
import Testing
@testable import BankeCore

private func makeIsolatedDefaults() -> UserDefaults {
    let suite = "app.banke.timer.tests.review.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

private func completedSession(phase: SessionPhase = .focus, seconds: TimeInterval = 25 * 60) -> FocusSession {
    var session = FocusSession()
    session.prepare(phase, seconds: seconds)
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    session.start(at: start)
    _ = session.reconcile(at: start.addingTimeInterval(seconds))
    return session
}

@Test func promptsOnlyAfterThirdDistinctCompletedFocusSession() {
    let defaults = makeIsolatedDefaults()

    #expect(!ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults))
    #expect(!ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults))
    #expect(ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults))
    #expect(defaults.integer(forKey: ReviewPromptPolicy.completedFocusCountKey) == 3)
}

@Test func duplicateSessionIDDoesNotDoubleCount() {
    let defaults = makeIsolatedDefaults()
    let same = completedSession()

    #expect(!ReviewPromptPolicy.recordCompletedSession(same, appVersion: "1.2.1", in: defaults))
    #expect(!ReviewPromptPolicy.recordCompletedSession(same, appVersion: "1.2.1", in: defaults))
    #expect(!ReviewPromptPolicy.recordCompletedSession(same, appVersion: "1.2.1", in: defaults))
    #expect(defaults.integer(forKey: ReviewPromptPolicy.completedFocusCountKey) == 1)
}

@Test func breaksAndIncompleteSessionsNeverCountOrPrompt() {
    let defaults = makeIsolatedDefaults()
    var runningFocus = FocusSession()
    runningFocus.prepare(.focus, seconds: 1500)
    runningFocus.start(at: Date(timeIntervalSince1970: 1_800_000_000))

    #expect(!ReviewPromptPolicy.recordCompletedSession(runningFocus, appVersion: "1.2.1", in: defaults))
    #expect(!ReviewPromptPolicy.recordCompletedSession(completedSession(phase: .shortBreak, seconds: 300), appVersion: "1.2.1", in: defaults))
    #expect(!ReviewPromptPolicy.recordCompletedSession(completedSession(phase: .longBreak, seconds: 900), appVersion: "1.2.1", in: defaults))
    #expect(!ReviewPromptPolicy.recordCompletedSession(completedSession(phase: .focus, seconds: 30), appVersion: "1.2.1", in: defaults))
    #expect(defaults.integer(forKey: ReviewPromptPolicy.completedFocusCountKey) == 0)
}

@Test func markingPromptSuppressesSameVersionAndAllowsNextVersion() {
    let defaults = makeIsolatedDefaults()

    _ = ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults)
    _ = ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults)
    #expect(ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults))

    // If user jumped into a break before prompt fired, eligibility stays open on the next session.
    #expect(ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults))

    // Once actually requested, the same version does not prompt again.
    ReviewPromptPolicy.markPromptRequested(for: "1.2.1", in: defaults)
    #expect(!ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.2.1", in: defaults))

    // A future release becomes eligible again.
    #expect(ReviewPromptPolicy.recordCompletedSession(completedSession(), appVersion: "1.3.0", in: defaults))
}
