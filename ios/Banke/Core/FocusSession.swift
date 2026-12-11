import Foundation

enum SessionPhase: String, Codable, Sendable {
    case focus, shortBreak, longBreak
    var title: String {
        switch self {
        case .focus: L10n.text("Focus")
        case .shortBreak: L10n.text("Short break")
        case .longBreak: L10n.text("Long break")
        }
    }
}

enum SessionStatus: String, Codable, Sendable { case ready, preparing, preparationPaused, running, paused, complete }

enum AppearanceMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: L10n.text("Automatic")
        case .light: L10n.text("Daylight")
        case .dark: L10n.text("Evening")
        }
    }
}

struct TimerSettings: Codable, Equatable, Sendable {
    var focusMinutes = 25
    var shortBreakMinutes = 5
    var longBreakMinutes = 15
    var shortBreaksEnabled = true
    var longBreaksEnabled = true
    var soundEnabled = true
    var notificationsEnabled = false
    var keepAwake = true
    var appearanceMode: AppearanceMode = .system

    init() {}
    private enum CodingKeys: String, CodingKey {
        case focusMinutes, shortBreakMinutes, longBreakMinutes, soundEnabled, notificationsEnabled, keepAwake
        case shortBreaksEnabled, longBreaksEnabled, appearanceMode
    }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        focusMinutes = try values.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25
        shortBreakMinutes = try values.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5
        longBreakMinutes = try values.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15
        shortBreaksEnabled = try values.decodeIfPresent(Bool.self, forKey: .shortBreaksEnabled) ?? true
        longBreaksEnabled = try values.decodeIfPresent(Bool.self, forKey: .longBreaksEnabled) ?? true
        soundEnabled = try values.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        // The existing master switch is authoritative. Legacy voice/effect
        // switches are intentionally ignored and disappear on the next save.
        notificationsEnabled = try values.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? false
        keepAwake = try values.decodeIfPresent(Bool.self, forKey: .keepAwake) ?? true
        appearanceMode = try values.decodeIfPresent(AppearanceMode.self, forKey: .appearanceMode) ?? .system
    }

    func seconds(for phase: SessionPhase) -> TimeInterval {
        switch phase {
        case .focus: Double(min(180, max(1, focusMinutes)) * 60)
        case .shortBreak: Double(min(60, max(1, shortBreakMinutes)) * 60)
        case .longBreak: Double(min(90, max(1, longBreakMinutes)) * 60)
        }
    }

    func phaseAfterFocus(completedInCycle: Int) -> SessionPhase {
        if completedInCycle >= 4 && longBreaksEnabled { return .longBreak }
        return shortBreaksEnabled ? .shortBreak : .focus
    }
}

enum CountdownTransition {
    static func shouldAnimate(from previous: Int?, to current: Int, elapsed: TimeInterval) -> Bool {
        guard let previous else { return false }
        // A delayed frame, resume or duration edit must settle immediately.
        return previous - current == 1 && elapsed >= 0.45 && elapsed < 1.5
    }
}

enum TimerDurationInput {
    static func acceptsDraft(_ text: String) -> Bool {
        // Empty is a valid intermediate edit. Decimal digits include localized
        // keyboards, but exclude signs, fractions and numeric symbols like ².
        text.unicodeScalars.allSatisfy { CharacterSet.decimalDigits.contains($0) }
    }

    static func minutes(_ text: String, in range: ClosedRange<Int>) -> Int? {
        let digits = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !digits.isEmpty, acceptsDraft(digits) else { return nil }
        // Accept localized decimal digits and clamp even very large pasted values.
        let number = digits.reduce(0) { min(range.upperBound, $0 * 10 + ($1.wholeNumberValue ?? 0)) }
        return min(range.upperBound, max(range.lowerBound, number))
    }
}

/// A deadline, never the number of UI ticks, determines completion.
/// Breaks start explicitly so time away cannot fabricate completed focus sessions.
struct FocusSession: Codable, Equatable, Sendable {
    private(set) var id = UUID()
    private(set) var phase: SessionPhase = .focus
    private(set) var status: SessionStatus = .ready
    private(set) var duration: TimeInterval = 25 * 60
    private(set) var remaining: TimeInterval = 25 * 60
    private(set) var deadline: Date?
    private(set) var completedAt: Date?

    var progress: Double { 1 - remaining / duration }

    mutating func prepare(_ phase: SessionPhase, seconds: TimeInterval) {
        self = FocusSession()
        self.phase = phase
        self.duration = seconds.isFinite ? min(10800, max(1, seconds)) : 1500
        self.remaining = duration
    }

    mutating func beginPreparation() {
        guard phase == .focus, status == .ready || status == .preparationPaused else { return }
        status = .preparing
    }
    mutating func finishPreparation(at now: Date) {
        guard status == .preparing else { return }
        status = .ready
        start(at: now)
    }

    mutating func start(at now: Date) {
        guard status == .ready || status == .paused else { return }
        deadline = now.addingTimeInterval(remaining)
        status = .running
    }

    /// Starts immediately from ready, paused, or an interrupted spoken lead-in.
    /// Used by external commands (Widgets, Live Activities, Siri) that do not play
    /// the foreground 3-2-1 countdown.
    mutating func startImmediately(at now: Date) {
        guard status == .ready || status == .paused || status == .preparationPaused else { return }
        deadline = now.addingTimeInterval(remaining)
        status = .running
    }

    @discardableResult
    mutating func reconcile(at now: Date) -> Bool {
        guard status == .running, let deadline else { return false }
        // A backwards clock adjustment must not refill the countdown.
        remaining = min(remaining, max(0, deadline.timeIntervalSince(now)))
        guard remaining == 0 else { return false }
        completedAt = deadline
        self.deadline = nil
        status = .complete
        return true
    }

    mutating func pause(at now: Date) {
        if status == .preparing { status = .preparationPaused; return }
        reconcile(at: now)
        guard status == .running else { return }
        deadline = nil
        status = .paused
    }

    var isValid: Bool {
        duration.isFinite && duration >= 1 && duration <= 10800 &&
        remaining.isFinite && remaining >= 0 && remaining <= duration &&
        ((status == .running) == (deadline != nil)) &&
        ((status == .complete) == (completedAt != nil)) &&
        (status != .complete || remaining == 0) &&
        (![SessionStatus.ready, .preparing, .preparationPaused].contains(status) || remaining == duration) &&
        (![SessionStatus.preparing, .preparationPaused].contains(status) || phase == .focus) &&
        (deadline?.timeIntervalSince1970.isFinite ?? true) &&
        (completedAt?.timeIntervalSince1970.isFinite ?? true)
    }
}

struct StudyState: Codable, Equatable, Sendable {
    var version = 1
    var settings = TimerSettings()
    var session = FocusSession()
    var companion: Companion = .mochi
    var completedInCycle = 0

    var nextPhase: SessionPhase {
        session.phase == .focus ? settings.phaseAfterFocus(completedInCycle: completedInCycle) : .focus
    }

    mutating func updateSettings(_ settings: TimerSettings) {
        self.settings = settings
        guard session.status == .ready || session.status == .preparationPaused else { return }
        if (session.phase == .shortBreak && !settings.shortBreaksEnabled) ||
            (session.phase == .longBreak && !settings.longBreaksEnabled) {
            reset()
        } else {
            session.prepare(session.phase, seconds: settings.seconds(for: session.phase))
        }
    }

    @discardableResult
    mutating func reconcile(at now: Date) -> Bool {
        guard session.reconcile(at: now) else { return false }
        // Only the running → complete transition advances the current break cycle.
        // Reopening a completed session cannot count it a second time.
        if session.phase == .focus {
            completedInCycle = min(4, completedInCycle + 1)
        }
        return true
    }

    mutating func advance() {
        guard session.status == .complete else { return }
        let next = nextPhase
        if next == .focus && completedInCycle >= 4 { completedInCycle = 0 }
        session.prepare(next, seconds: settings.seconds(for: next))
    }

    mutating func reset() {
        if completedInCycle >= 4 { completedInCycle = 0 }
        session.prepare(.focus, seconds: settings.seconds(for: .focus))
    }

    static func restore(_ data: Data?, recoverPreparing: Bool = true) -> StudyState {
        restoreWithRepairFlag(data, recoverPreparing: recoverPreparing).state
    }

    static func restoreWithRepairFlag(_ data: Data?, recoverPreparing: Bool = true) -> (state: StudyState, repaired: Bool) {
        guard let data, var state = try? JSONDecoder().decode(Self.self, from: data),
              state.version == 1 else { return (StudyState(), true) }
        var repaired = false
        // Sanitize out-of-range settings cleanly without discarding valid companion/cycle data.
        if !(1...180).contains(state.settings.focusMinutes) { state.settings.focusMinutes = 25; repaired = true }
        if !(1...60).contains(state.settings.shortBreakMinutes) { state.settings.shortBreakMinutes = 5; repaired = true }
        if !(1...90).contains(state.settings.longBreakMinutes) { state.settings.longBreakMinutes = 15; repaired = true }
        let clampedCycle = min(4, max(0, state.completedInCycle))
        if clampedCycle != state.completedInCycle { state.completedInCycle = clampedCycle; repaired = true }
        if !state.session.isValid {
            state.session.prepare(.focus, seconds: state.settings.seconds(for: .focus))
            repaired = true
        }
        if recoverPreparing && state.session.status == .preparing {
            state.session.pause(at: Date())
            repaired = true
        }
        return (state, repaired)
    }
}
