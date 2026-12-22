import Foundation

/// Decides when to offer a gentle, non-interrupting App Store rating prompt.
/// Counts distinct completed focus sessions and becomes eligible at most once
/// per marketing version after the user has settled into the app.
enum ReviewPromptPolicy {
    static let completedFocusCountKey = "banke.review.completedFocusCount.v1"
    static let lastCountedSessionIDKey = "banke.review.lastCountedSessionID.v1"
    static let lastPromptedVersionKey = "banke.review.lastPromptedVersion.v1"

    static let requiredCompletedFocusSessions = 3
    static let minimumFocusDuration: TimeInterval = 60

    /// Records a newly completed session if it has not been counted yet and returns
    /// whether the app is now eligible to present a gentle review prompt for `appVersion`.
    /// Call `markPromptRequested(for:in:)` once the prompt is actually shown so an
    /// early user action (like immediately starting a break) does not burn eligibility.
    @discardableResult
    static func recordCompletedSession(
        _ session: FocusSession,
        appVersion: String,
        in defaults: UserDefaults
    ) -> Bool {
        guard session.status == .complete,
              session.phase == .focus,
              session.duration >= minimumFocusDuration else {
            return false
        }

        let sessionKey = session.id.uuidString
        let lastID = defaults.string(forKey: lastCountedSessionIDKey)
        var count = defaults.integer(forKey: completedFocusCountKey)
        if lastID != sessionKey {
            count += 1
            defaults.set(count, forKey: completedFocusCountKey)
            defaults.set(sessionKey, forKey: lastCountedSessionIDKey)
        }

        return isEligible(completedCount: count, appVersion: appVersion, in: defaults)
    }

    static func markPromptRequested(for appVersion: String, in defaults: UserDefaults) {
        guard !appVersion.isEmpty else { return }
        defaults.set(appVersion, forKey: lastPromptedVersionKey)
    }

    private static func isEligible(completedCount: Int, appVersion: String, in defaults: UserDefaults) -> Bool {
        guard completedCount >= requiredCompletedFocusSessions,
              !appVersion.isEmpty else {
            return false
        }
        return defaults.string(forKey: lastPromptedVersionKey) != appVersion
    }
}
