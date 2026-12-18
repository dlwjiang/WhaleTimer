import AppIntents
import Foundation

enum CompanionAppEnum: String, AppEnum {
    case mochi, pip, pebble, jun, bean, maple, luna, atlas, wisp, nova, orbit, comet, maris, wick, cove

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Companion")
    }

    static var caseDisplayRepresentations: [CompanionAppEnum: DisplayRepresentation] {
        [
            .mochi: DisplayRepresentation(title: "Mochi"),
            .pip: DisplayRepresentation(title: "Pip"),
            .pebble: DisplayRepresentation(title: "Pebble"),
            .jun: DisplayRepresentation(title: "Jun"),
            .bean: DisplayRepresentation(title: "Bean"),
            .maple: DisplayRepresentation(title: "Maple"),
            .luna: DisplayRepresentation(title: "Luna"),
            .atlas: DisplayRepresentation(title: "Atlas"),
            .wisp: DisplayRepresentation(title: "Wisp"),
            .nova: DisplayRepresentation(title: "Nova"),
            .orbit: DisplayRepresentation(title: "Orbit"),
            .comet: DisplayRepresentation(title: "Comet"),
            .maris: DisplayRepresentation(title: "Maris"),
            .wick: DisplayRepresentation(title: "Wick"),
            .cove: DisplayRepresentation(title: "Cove"),
        ]
    }

    var companion: Companion {
        Companion(rawValue: rawValue) ?? .mochi
    }
}

enum FocusRhythmAppEnum: String, AppEnum {
    case sprint15
    case classic25
    case deep50

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Focus Rhythm")
    }

    static var caseDisplayRepresentations: [FocusRhythmAppEnum: DisplayRepresentation] {
        [
            .sprint15: DisplayRepresentation(title: "15 / 3"),
            .classic25: DisplayRepresentation(title: "25 / 5"),
            .deep50: DisplayRepresentation(title: "50 / 10"),
        ]
    }

    var focusMinutes: Int {
        switch self {
        case .sprint15: 15
        case .classic25: 25
        case .deep50: 50
        }
    }

    var shortBreakMinutes: Int {
        switch self {
        case .sprint15: 3
        case .classic25: 5
        case .deep50: 10
        }
    }
}

struct ToggleTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pause or Resume Timer"
    static var description = IntentDescription("Start, pause, or resume your current Tick & Kin timer.")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = await TimerCommandBridge.perform(.togglePauseResume)
        return .result()
    }
}

@available(iOS 18.0, *)
struct SetTimerRunningIntent: SetValueIntent {
    static var title: LocalizedStringResource = "Pause or Resume Timer"
    static var description = IntentDescription("Start, pause, or resume your current Tick & Kin timer.")
    static var openAppWhenRun = false

    @Parameter(title: "Focus")
    var value: Bool

    init() {
        self.value = true
    }

    init(value: Bool) {
        self.value = value
    }

    func perform() async throws -> some IntentResult {
        _ = await TimerCommandBridge.perform(.setRunning(value))
        return .result()
    }
}

struct PauseTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Pause Timer"
    static var description = IntentDescription("Pause your running Tick & Kin timer.")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = await TimerCommandBridge.perform(.pause)
        return .result()
    }
}

struct ResumeTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Resume Timer"
    static var description = IntentDescription("Resume your paused Tick & Kin timer.")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = await TimerCommandBridge.perform(.resume)
        return .result()
    }
}

struct StartFocusIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Focus Session"
    static var description = IntentDescription("Start a focus session in Tick & Kin.")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let state = await TimerCommandBridge.perform(.startFocus)
        let minutes = max(1, Int(ceil(state.session.remaining / 60)))
        let spoken = L10n.text("%@ is ready — %lld min focus started.", state.companion.name, Int64(minutes))
        return .result(dialog: IntentDialog("\(spoken)"))
    }
}

struct ResetTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Reset Timer"
    static var description = IntentDescription("Reset the current Tick & Kin session.")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = await TimerCommandBridge.perform(.reset)
        return .result()
    }
}

struct SwitchCompanionIntent: AppIntent {
    static var title: LocalizedStringResource = "Switch Companion"
    static var description = IntentDescription("Choose which unlocked companion joins your study corner.")
    static var openAppWhenRun = false

    @Parameter(title: "Companion")
    var companion: CompanionAppEnum

    func perform() async throws -> some IntentResult {
        _ = await TimerCommandBridge.perform(.selectCompanion(companion.companion))
        return .result()
    }
}

struct StudyFocusFilter: SetFocusFilterIntent {
    static var title: LocalizedStringResource = "Set Tick & Kin Study Corner"
    static var description: IntentDescription? = IntentDescription("Choose your companion, rhythm, and sound preference for this Focus.")

    @Parameter(title: "Companion")
    var companion: CompanionAppEnum?

    @Parameter(title: "Focus Rhythm")
    var rhythm: FocusRhythmAppEnum?

    @Parameter(title: "Mute Sound")
    var muteSound: Bool?

    var displayRepresentation: DisplayRepresentation {
        var parts: [String] = []
        if let companion { parts.append(companion.companion.name) }
        if let rhythm { parts.append("\(rhythm.focusMinutes) / \(rhythm.shortBreakMinutes)") }
        if muteSound == true { parts.append(L10n.text("Muted")) }
        let subtitle = parts.isEmpty ? L10n.text("Default study corner") : parts.joined(separator: " · ")
        return DisplayRepresentation(title: "Tick & Kin", subtitle: "\(subtitle)")
    }

    func perform() async throws -> some IntentResult {
        _ = await TimerCommandBridge.perform(
            .applyFocusFilter(
                companion: companion?.companion,
                focusMinutes: rhythm?.focusMinutes,
                shortBreakMinutes: rhythm?.shortBreakMinutes,
                muteSound: muteSound
            )
        )
        return .result()
    }
}
