import SwiftUI

struct SettingsView: View {
    @AppStorage(L10n.preferenceKey) private var languagePreference = "system"
    @EnvironmentObject private var store: StudyStore
    @EnvironmentObject private var purchases: PurchaseStore
    @EnvironmentObject private var audio: CompanionAudio
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var durationField: SessionPhase?
    @State private var durationDrafts: [SessionPhase: String] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    durationRow(.focus)
                    Toggle("Short breaks", isOn: setting(\.shortBreaksEnabled))
                    durationRow(.shortBreak)
                        .disabled(!store.state.settings.shortBreaksEnabled)
                    Toggle("Long breaks", isOn: setting(\.longBreaksEnabled))
                    durationRow(.longBreak)
                        .disabled(!store.state.settings.longBreaksEnabled)
                    let presets = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                    presets {
                        preset("Gentle", focus: 15, rest: 3)
                        preset("Classic", focus: 25, rest: 5)
                        preset("Deep", focus: 50, rest: 10)
                    }.buttonStyle(.bordered)
                    preset("Quick try · 1 min focus + 1 min break", focus: 1, rest: 1)
                } header: { Text("Your rhythm") } footer: {
                    Text("Long breaks follow four focus sessions. If long breaks are off, an enabled short break takes their place. With both off, continue to your next focus session. Running and paused sessions keep their remaining time.")
                }
                Section("Sounds and voices") {
                    Toggle("Sound enabled", isOn: setting(\.soundEnabled))
                    Button("Preview voice") { store.previewVoice(store.companion) }
                    Button("Stop preview") { store.stopVoicePreview() }
                    if let caption = audio.caption, audio.captionCompanion == store.companion {
                        Text(caption).font(.callout).foregroundStyle(.secondary)
                    }
                    Text("Captions remain visible when muted. Voices follow your selected language.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("Sound enabled includes button sounds, the completion bell, and companion voices, even in silent mode. Adjust volume with your iPhone’s media volume controls.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Toggle("Keep screen awake while timing", isOn: setting(\.keepAwake))
                    if store.state.settings.notificationsEnabled {
                        Toggle("Session reminders", isOn: setting(\.notificationsEnabled))
                    } else {
                        Button("Enable session reminders") { Task { await store.requestNotifications() } }
                    }
                    if let message = store.notificationMessage { Text(L10n.text(message)).font(.footnote) }
                    Text("Reminders use iOS notifications. Focus modes and system settings may silence them.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Language") {
                    Picker("Language", selection: $languagePreference) {
                        Text("Follow device language").tag("system")
                        ForEach(AppLanguage.allCases) { language in Text(verbatim: language.nativeName).tag(language.rawValue) }
                    }
                    Text("All languages are free. Changing language does not reset your timer.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Your companions") {
                    ForEach(Companion.allCases) { companion in
                        if companion.isAvailable(in: purchases.ownedProductIDs) {
                            Button { store.select(companion) } label: {
                                companionRow(companion, locked: false)
                            }
                        } else {
                            NavigationLink {
                                CompanionShopContent(initialPack: companion.pack)
                            } label: { companionRow(companion, locked: true) }
                            .accessibilityHint("View companion packs")
                        }
                    }
                }
                Section {
                    NavigationLink("Companion packs", destination: CompanionShopContent())
                } footer: { Text("Mochi, Pip, Pebble, the timer, and all languages are free.") }
                Section {
                    Text("Your timer stays on this device. No account or ads. Purchases use the App Store.")
                    Text("On iPhone Duo, folding changes the layout, never the timer.")
                } header: { Text("Made for your study corner") }
                Section("Help and legal") {
                    Link(L10n.text("Support"), destination: URL(string: "https://tick-and-kin.theory-a.com/support/")!)
                    Link(L10n.text("Privacy policy"), destination: URL(string: "https://tick-and-kin.theory-a.com/privacy/")!)
                    Link(L10n.text("Terms of use"), destination: URL(string: "https://tick-and-kin.theory-a.com/terms/")!)
                }
            }
            .navigationTitle(L10n.text("Your rhythm"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { finishDurationEntry(); dismiss() }
                }
            }
        }
        .onChange(of: durationField) { old, _ in commitDuration(old) }
        .onDisappear { finishDurationEntry(); store.stopVoicePreview() }
    }

    private func durationKey(_ phase: SessionPhase) -> WritableKeyPath<TimerSettings, Int> {
        switch phase {
        case .focus: \.focusMinutes
        case .shortBreak: \.shortBreakMinutes
        case .longBreak: \.longBreakMinutes
        }
    }

    private func durationRange(_ phase: SessionPhase) -> ClosedRange<Int> {
        1...(phase == .focus ? 180 : phase == .shortBreak ? 60 : 90)
    }

    private func durationRow(_ phase: SessionPhase) -> some View {
        let range = durationRange(phase)
        let value = store.state.settings[keyPath: durationKey(phase)]
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout())
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                Text(phase.title)
                Text(L10n.text("%lld–%lld min", range.lowerBound, range.upperBound))
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Spacer(minLength: 0)
                DurationTextField(text: Binding(
                    get: { durationDrafts[phase] ?? String(value) },
                    set: { durationDrafts[phase] = $0 }),
                    isFocused: Binding(get: { durationField == phase }, set: { focused in
                        if focused { durationField = phase }
                        else if durationField == phase { commitDuration(phase); durationField = nil }
                    }),
                    label: L10n.text("%@ duration in minutes", phase.title),
                    hint: L10n.text("%lld–%lld min", range.lowerBound, range.upperBound),
                    identifier: "duration-\(phase.rawValue)")
                    .frame(minWidth: 52, maxWidth: 76)
                Text("min").foregroundStyle(.secondary)
                Stepper(phase.title, onIncrement: { stepDuration(phase, by: 1) },
                        onDecrement: { stepDuration(phase, by: -1) })
                    .labelsHidden().fixedSize()
                    .accessibilityValue(L10n.text("%lld min", value))
            }
        }
    }

    private func commitDuration(_ phase: SessionPhase?) {
        guard let phase, let draft = durationDrafts.removeValue(forKey: phase),
              let minutes = TimerDurationInput.minutes(draft, in: durationRange(phase)) else { return }
        setting(durationKey(phase)).wrappedValue = minutes
    }

    private func finishDurationEntry() {
        commitDuration(durationField)
        durationField = nil
    }

    private func stepDuration(_ phase: SessionPhase, by amount: Int) {
        finishDurationEntry()
        let binding = setting(durationKey(phase))
        let range = durationRange(phase)
        binding.wrappedValue = min(range.upperBound, max(range.lowerBound, binding.wrappedValue + amount))
    }

    private func companionRow(_ companion: Companion, locked: Bool) -> some View {
        HStack {
            CompanionShelfPreview(companions: [companion])
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .saturation(locked ? 0.12 : 1).opacity(locked ? 0.65 : 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(companion.name)
                Text(locked ? companion.pack?.title ?? companion.role : companion.role)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if locked {
                Label("Locked", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
            } else if companion == store.companion {
                Image(systemName: "checkmark.circle.fill")
            }
        }
    }

    private func setting<T>(_ keyPath: WritableKeyPath<TimerSettings, T>) -> Binding<T> {
        Binding(get: { store.state.settings[keyPath: keyPath] }, set: { value in
            var settings = store.state.settings
            settings[keyPath: keyPath] = value
            store.updateSettings(settings)
        })
    }

    private func preset(_ title: String, focus: Int, rest: Int) -> some View {
        Button(L10n.text(title)) {
            finishDurationEntry()
            var settings = store.state.settings
            settings.focusMinutes = focus
            settings.shortBreakMinutes = rest
            store.updateSettings(settings)
        }
    }
}

/// Validate before UIKit inserts text, including paste and hardware-keyboard
/// input. A number-pad hint alone doesn't constrain a SwiftUI String binding.
struct DurationTextField: UIViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    let label: String
    let hint: String
    let identifier: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = .numberPad
        field.returnKeyType = .done
        field.borderStyle = .roundedRect
        field.textAlignment = .right
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.adjustsFontForContentSizeCategory = true
        field.adjustsFontSizeToFitWidth = true
        field.minimumFontSize = 17
        field.addTarget(context.coordinator, action: #selector(Coordinator.edited(_:)), for: .editingChanged)
        let toolbar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 0, height: 44))
        toolbar.items = [UIBarButtonItem(systemItem: .flexibleSpace),
            UIBarButtonItem(title: L10n.text("Done"), style: .done,
                            target: context.coordinator, action: #selector(Coordinator.done))]
        field.inputAccessoryView = toolbar
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        field.font = .preferredFont(forTextStyle: .body)
        field.isEnabled = context.environment.isEnabled
        field.accessibilityLabel = label
        field.accessibilityHint = hint
        field.accessibilityIdentifier = identifier
        if !isFocused, field.isFirstResponder { field.resignFirstResponder() }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 76, height: max(44, uiView.intrinsicContentSize.height))
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: DurationTextField
        init(_ parent: DurationTextField) { self.parent = parent }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
            let current = field.text ?? ""
            guard let range = Range(range, in: current) else { return false }
            return TimerDurationInput.acceptsDraft(current.replacingCharacters(in: range, with: string))
        }

        @objc func edited(_ field: UITextField) { parent.text = field.text ?? "" }
        @objc func done() { parent.isFocused = false }

        func textFieldDidBeginEditing(_ field: UITextField) {
            parent.isFocused = true
            DispatchQueue.main.async { [weak field] in
                guard let field, field.isFirstResponder else { return }
                field.selectAll(nil)
            }
        }

        func textFieldDidEndEditing(_ field: UITextField) { parent.isFocused = false }
        func textFieldShouldReturn(_ field: UITextField) -> Bool { field.resignFirstResponder(); return true }
    }
}

