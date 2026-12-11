import WidgetKit
import SwiftUI
import AppIntents

@available(iOS 18.0, *)
struct BankeControlValue: Sendable {
    let companion: Companion
    let isRunning: Bool
    let phase: SessionPhase
    let status: SessionStatus

    var inactiveLabel: String {
        switch status {
        case .paused, .preparationPaused:
            return L10n.text("Paused")
        case .complete:
            return L10n.text("Complete")
        case .ready, .preparing, .running:
            return L10n.text("Ready")
        }
    }
}

@available(iOS 18.0, *)
struct BankeControlValueProvider: ControlValueProvider {
    var previewValue: BankeControlValue {
        BankeControlValue(companion: .mochi, isRunning: true, phase: .focus, status: .running)
    }

    func currentValue() async throws -> BankeControlValue {
        let snapshot = SharedStorage.readSnapshot().normalized(at: Date())
        return BankeControlValue(
            companion: snapshot.companion,
            isRunning: snapshot.isRunning,
            phase: snapshot.phase,
            status: snapshot.status
        )
    }
}

@available(iOS 18.0, *)
struct BankeControlWidget: ControlWidget {
    static let kind = "BankeFocusControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: BankeControlValueProvider()) { state in
            ControlWidgetToggle(
                state.companion.name,
                isOn: state.isRunning,
                action: SetTimerRunningIntent()
            ) { isRunning in
                Label(
                    isRunning ? state.phase.title : state.inactiveLabel,
                    systemImage: isRunning ? "pause.circle.fill" : "play.circle.fill"
                )
            }
            .tint(CompanionAccent.forCompanion(state.companion).primary)
        }
        .displayName("Tick & Kin Focus")
        .description("Start, pause, or resume your Tick & Kin focus timer.")
    }
}
