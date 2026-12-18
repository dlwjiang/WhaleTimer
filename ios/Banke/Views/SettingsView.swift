import SwiftUI
import UIKit

struct SettingsView: View {
    @AppStorage(L10n.preferenceKey) private var languagePreference = "system"
    @EnvironmentObject private var store: StudyStore
    @EnvironmentObject private var purchases: PurchaseStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var durationField: SessionPhase?
    @State private var durationDrafts: [SessionPhase: String] = [:]
    @State private var liveDragMinutes: [SessionPhase: Double] = [:]

    private var theme: CompanionTheme {
        CompanionTheme(store.companion, colorScheme: colorScheme)
    }

    private var shortBreakAccent: Color {
        Color.adaptive(light: 0xC4762C, dark: 0xE6A556)
    }

    private var longBreakAccent: Color {
        if store.companion.pack == .orbitalNightShift {
            return Color.adaptive(light: 0x5264A8, dark: 0x8CA2EB)
        }
        return Color.adaptive(light: 0x2C786C, dark: 0x5BC2B0)
    }

    private var rhythmAnimation: Animation? {
        reduceMotion ? nil : .spring(duration: 0.30, bounce: 0.14)
    }

    private var hasAnyBreakEnabled: Bool {
        store.state.settings.shortBreaksEnabled || store.state.settings.longBreaksEnabled
    }

    private var presetHeader: some View {
        RhythmPresetStrip(
            settings: store.state.settings,
            accent: theme.accent,
            onSelect: applyPreset
        )
        .textCase(nil)
        .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 12, trailing: 0))
    }

    var body: some View {
        NavigationStack {
            Form {
                if hasAnyBreakEnabled {
                    Section {
                        RhythmCyclePreview(
                            focusMinutes: effectiveMinutes(for: .focus),
                            shortMinutes: effectiveMinutes(for: .shortBreak),
                            longMinutes: effectiveMinutes(for: .longBreak),
                            shortEnabled: store.state.settings.shortBreaksEnabled,
                            longEnabled: store.state.settings.longBreaksEnabled,
                            focusColor: theme.accent,
                            shortColor: shortBreakAccent,
                            longColor: longBreakAccent
                        )
                        .listRowInsets(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                    } header: {
                        presetHeader
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        phasePrecisionHeader(
                            phase: .focus,
                            title: SessionPhase.focus.title,
                            accent: theme.accent
                        )
                        CalibratedDurationSlider(
                            phase: .focus,
                            marks: Self.marks(for: .focus),
                            value: store.state.settings.focusMinutes,
                            accent: theme.accent,
                            onInteractionStart: finishDurationEntry,
                            onLiveChange: { updateLiveDrag(.focus, minutes: $0) },
                            onCommit: { commitSlider(.focus, minutes: $0) }
                        )
                    }
                    .padding(.vertical, 4)
                } header: {
                    if !hasAnyBreakEnabled {
                        presetHeader
                    }
                }

                Section {
                    breakCard(
                        phase: .shortBreak,
                        toggleTitle: "Short breaks",
                        enabledSubtitle: "Between focus sessions",
                        disabledSubtitle: "Off",
                        isEnabled: animatedSetting(\.shortBreaksEnabled),
                        accent: shortBreakAccent
                    )
                }

                Section {
                    breakCard(
                        phase: .longBreak,
                        toggleTitle: "Long breaks",
                        enabledSubtitle: "After 4 focus sessions",
                        disabledSubtitle: "Off · after 4 focus sessions",
                        isEnabled: animatedSetting(\.longBreaksEnabled),
                        accent: longBreakAccent
                    )
                } footer: {
                    Text("Running and paused sessions keep their remaining time.")
                }

                Section("Sounds and voices") {
                    Toggle("Sound enabled", isOn: setting(\.soundEnabled))
                    SettingsVoicePreviewControls(
                        companion: store.companion,
                        audio: store.audio,
                        speechState: store.audio.speechState,
                        playbackState: store.audio.playbackState,
                        onPreview: { store.previewVoice(store.companion) },
                        onStop: { store.stopVoicePreview() }
                    )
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
                Section("Appearance") {
                    Picker("Appearance", selection: setting(\.appearanceMode)) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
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
            .listSectionSpacing(.compact)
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

    // MARK: - Rhythm Row Builders

    private static func marks(for phase: SessionPhase) -> [Int] {
        switch phase {
        case .focus: [1, 15, 25, 45, 60, 90, 180]
        case .shortBreak: [1, 3, 5, 10, 15, 30, 60]
        case .longBreak: [1, 10, 15, 20, 30, 60, 90]
        }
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

    private func effectiveMinutes(for phase: SessionPhase) -> Double {
        liveDragMinutes[phase] ?? Double(store.state.settings[keyPath: durationKey(phase)])
    }

    private func displayedIntMinutes(for phase: SessionPhase) -> Int {
        let range = durationRange(phase)
        let rounded = Int(effectiveMinutes(for: phase).rounded())
        return min(range.upperBound, max(range.lowerBound, rounded))
    }

    private func updateLiveDrag(_ phase: SessionPhase, minutes: Double?) {
        if let minutes {
            liveDragMinutes[phase] = minutes
        } else {
            liveDragMinutes.removeValue(forKey: phase)
        }
    }

    private func commitSlider(_ phase: SessionPhase, minutes: Int) {
        let range = durationRange(phase)
        let clamped = min(range.upperBound, max(range.lowerBound, minutes))
        liveDragMinutes.removeValue(forKey: phase)
        durationDrafts.removeValue(forKey: phase)
        guard store.state.settings[keyPath: durationKey(phase)] != clamped else { return }
        withAnimation(rhythmAnimation) {
            var settings = store.state.settings
            settings[keyPath: durationKey(phase)] = clamped
            store.updateSettings(settings)
        }
    }

    private func phasePrecisionHeader(phase: SessionPhase, title: String, accent: Color) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        return layout {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 4)
            }
            precisionControls(for: phase, accent: accent)
        }
    }

    private func breakCard(
        phase: SessionPhase,
        toggleTitle: String,
        enabledSubtitle: String,
        disabledSubtitle: String,
        isEnabled: Binding<Bool>,
        accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.text(toggleTitle))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(L10n.text(isEnabled.wrappedValue ? enabledSubtitle : disabledSubtitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .contentTransition(.opacity)
                }
                Spacer(minLength: 8)
                Toggle(L10n.text(toggleTitle), isOn: isEnabled)
                    .labelsHidden()
                    .tint(accent)
            }

            if isEnabled.wrappedValue {
                Divider()
                let precisionLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
                precisionLayout {
                    durationPill(for: phase, accent: accent)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer(minLength: 8)
                    }
                    stepperControl(for: phase)
                }
                CalibratedDurationSlider(
                    phase: phase,
                    marks: Self.marks(for: phase),
                    value: store.state.settings[keyPath: durationKey(phase)],
                    accent: accent,
                    onInteractionStart: finishDurationEntry,
                    onLiveChange: { updateLiveDrag(phase, minutes: $0) },
                    onCommit: { commitSlider(phase, minutes: $0) }
                )
            }
        }
        .padding(.vertical, 4)
    }

    private func precisionControls(for phase: SessionPhase, accent: Color) -> some View {
        HStack(spacing: 10) {
            durationPill(for: phase, accent: accent)
            stepperControl(for: phase)
        }
    }

    private func durationPill(for phase: SessionPhase, accent: Color) -> some View {
        let range = durationRange(phase)
        let displayed = displayedIntMinutes(for: phase)
        return HStack(spacing: 3) {
            DurationTextField(
                text: Binding(
                    get: {
                        if durationField == phase {
                            return durationDrafts[phase] ?? String(displayed)
                        }
                        return String(displayed)
                    },
                    set: { durationDrafts[phase] = $0 }
                ),
                isFocused: Binding(
                    get: { durationField == phase },
                    set: { focused in
                        if focused { durationField = phase }
                        else if durationField == phase { commitDuration(phase); durationField = nil }
                    }
                ),
                label: L10n.text("%@ duration in minutes", phase.title),
                hint: L10n.text("%lld–%lld min", range.lowerBound, range.upperBound),
                identifier: "duration-\(phase.rawValue)"
            )
            .frame(minWidth: dynamicTypeSize.isAccessibilitySize ? 52 : 28,
                   maxWidth: dynamicTypeSize.isAccessibilitySize ? 96 : 44)
            Text("min")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 1)
        .fixedSize(horizontal: true, vertical: false)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(uiColor: .tertiarySystemFill))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(durationField == phase ? accent : .clear, lineWidth: 1.5)
        )
    }

    private func stepperControl(for phase: SessionPhase) -> some View {
        let range = durationRange(phase)
        let current = displayedIntMinutes(for: phase)
        return AcceleratingStepper(
            phaseTitle: phase.title,
            canDecrement: current > range.lowerBound,
            canIncrement: current < range.upperBound,
            onStep: { delta in stepDuration(phase, by: delta) }
        )
    }

    private func commitDuration(_ phase: SessionPhase?) {
        guard let phase, let draft = durationDrafts.removeValue(forKey: phase),
              let minutes = TimerDurationInput.minutes(draft, in: durationRange(phase)) else { return }
        withAnimation(rhythmAnimation) {
            setting(durationKey(phase)).wrappedValue = minutes
        }
    }

    private func finishDurationEntry() {
        commitDuration(durationField)
        durationField = nil
    }

    private func stepDuration(_ phase: SessionPhase, by amount: Int) {
        finishDurationEntry()
        let binding = setting(durationKey(phase))
        let range = durationRange(phase)
        let next = min(range.upperBound, max(range.lowerBound, binding.wrappedValue + amount))
        guard next != binding.wrappedValue else { return }
        withAnimation(rhythmAnimation) {
            binding.wrappedValue = next
        }
    }

    private func applyPreset(_ preset: RhythmPreset) {
        finishDurationEntry()
        liveDragMinutes.removeAll()
        Haptics.keyTap()
        withAnimation(rhythmAnimation) {
            var settings = store.state.settings
            settings.focusMinutes = preset.focus
            settings.shortBreakMinutes = preset.shortBreak
            if let longBreak = preset.longBreak {
                settings.longBreakMinutes = longBreak
            }
            settings.shortBreaksEnabled = preset.enablesShortBreak
            settings.longBreaksEnabled = preset.enablesLongBreak
            store.updateSettings(settings)
        }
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

    private func animatedSetting(_ keyPath: WritableKeyPath<TimerSettings, Bool>) -> Binding<Bool> {
        Binding(get: { store.state.settings[keyPath: keyPath] }, set: { value in
            finishDurationEntry()
            liveDragMinutes.removeAll()
            withAnimation(rhythmAnimation) {
                var settings = store.state.settings
                settings[keyPath: keyPath] = value
                store.updateSettings(settings)
            }
        })
    }
}

// MARK: - Presets Ribbon

private struct RhythmPreset: Identifiable {
    let id: String
    let titleKey: String
    let focus: Int
    let shortBreak: Int
    let longBreak: Int?
    let enablesShortBreak: Bool
    let enablesLongBreak: Bool

    var ratioLabel: String { "\(focus) / \(shortBreak)" }

    func isActive(in settings: TimerSettings) -> Bool {
        guard settings.shortBreaksEnabled == enablesShortBreak,
              settings.longBreaksEnabled == enablesLongBreak,
              settings.focusMinutes == focus,
              settings.shortBreakMinutes == shortBreak else { return false }
        if let longBreak {
            return settings.longBreakMinutes == longBreak
        }
        return true
    }

    static let all: [RhythmPreset] = [
        RhythmPreset(id: "gentle", titleKey: "Gentle", focus: 15, shortBreak: 3, longBreak: 10,
                     enablesShortBreak: true, enablesLongBreak: true),
        RhythmPreset(id: "classic", titleKey: "Classic", focus: 25, shortBreak: 5, longBreak: 15,
                     enablesShortBreak: true, enablesLongBreak: true),
        RhythmPreset(id: "deep", titleKey: "Deep", focus: 50, shortBreak: 10, longBreak: 30,
                     enablesShortBreak: true, enablesLongBreak: true),
        RhythmPreset(id: "quick", titleKey: "Quick", focus: 1, shortBreak: 1, longBreak: nil,
                     enablesShortBreak: true, enablesLongBreak: false),
    ]
}

private struct RhythmPresetStrip: View {
    let settings: TimerSettings
    let accent: Color
    let onSelect: (RhythmPreset) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let presets = RhythmPreset.all
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    presetButton(presets[0])
                    presetButton(presets[1])
                }
                HStack(spacing: 8) {
                    presetButton(presets[2])
                    presetButton(presets[3])
                }
            }
        } else {
            HStack(spacing: 8) {
                ForEach(presets) { preset in
                    presetButton(preset)
                }
            }
        }
    }

    private func presetButton(_ preset: RhythmPreset) -> some View {
        let active = preset.isActive(in: settings)
        let isDark = colorScheme == .dark
        return Button {
            onSelect(preset)
        } label: {
            VStack(spacing: 2) {
                Text(L10n.text(preset.titleKey))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(active ? accent : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(verbatim: preset.ratioLabel)
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(active ? accent.opacity(0.88) : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(active
                          ? accent.opacity(isDark ? 0.22 : 0.12)
                          : Color(uiColor: .secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(active ? accent : Color.primary.opacity(isDark ? 0.08 : 0.06),
                                  lineWidth: active ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? [.isSelected] : [])
        .accessibilityValue(L10n.text("%lld min", preset.focus) + ", " + L10n.text("%lld min", preset.shortBreak))
    }
}

// MARK: - Live 4-Session Cycle Visualization

private struct RhythmCyclePreview: View {
    let focusMinutes: Double
    let shortMinutes: Double
    let longMinutes: Double
    let shortEnabled: Bool
    let longEnabled: Bool
    let focusColor: Color
    let shortColor: Color
    let longColor: Color

    private var roundedFocus: Int { max(1, Int(focusMinutes.rounded())) }
    private var roundedShort: Int { max(1, Int(shortMinutes.rounded())) }
    private var roundedLong: Int { max(1, Int(longMinutes.rounded())) }

    private var totalCycleMinutes: Int {
        var total = 4 * roundedFocus
        if shortEnabled { total += 3 * roundedShort }
        if longEnabled { total += roundedLong }
        else if shortEnabled { total += roundedShort }
        return total
    }

    private var formattedTotal: String {
        let total = totalCycleMinutes
        if total < 60 { return L10n.text("%lld min", total) }
        let hours = total / 60
        let mins = total % 60
        return mins == 0 ? L10n.text("%lldh", hours) : L10n.text("%lldh %lldm", hours, mins)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("4-session cycle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer(minLength: 4)
                Text(verbatim: formattedTotal)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }

            CycleBarStrip(
                focusMinutes: focusMinutes,
                shortMinutes: shortMinutes,
                longMinutes: longMinutes,
                shortEnabled: shortEnabled,
                longEnabled: longEnabled,
                focusColor: focusColor,
                shortColor: shortColor,
                longColor: longColor
            )
            .frame(height: 16)
            .accessibilityHidden(true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    legendItem(color: focusColor, striped: false,
                               label: L10n.text("4× Focus"), minutes: roundedFocus)
                    if shortEnabled {
                        legendItem(color: shortColor, striped: false,
                                   label: L10n.text("Short"), minutes: roundedShort)
                    }
                    if longEnabled {
                        legendItem(color: longColor, striped: true,
                                   label: L10n.text("Long"), minutes: roundedLong)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)

                VStack(alignment: .leading, spacing: 4) {
                    legendItem(color: focusColor, striped: false,
                               label: L10n.text("4× Focus"), minutes: roundedFocus)
                    HStack(spacing: 12) {
                        if shortEnabled {
                            legendItem(color: shortColor, striped: false,
                                       label: L10n.text("Short"), minutes: roundedShort)
                        }
                        if longEnabled {
                            legendItem(color: longColor, striped: true,
                                       label: L10n.text("Long"), minutes: roundedLong)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func legendItem(color: Color, striped: Bool, label: String, minutes: Int) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .overlay {
                    if striped {
                        DiagonalStripeOverlay()
                            .clipShape(Circle())
                    }
                }
                .frame(width: 8, height: 8)
            Text(verbatim: "\(label) · \(L10n.text("%lld min", minutes))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

private struct CycleBarStrip: View, Animatable {
    var focusMinutes: Double
    var shortMinutes: Double
    var longMinutes: Double
    let shortEnabled: Bool
    let longEnabled: Bool
    let focusColor: Color
    let shortColor: Color
    let longColor: Color

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(focusMinutes, AnimatablePair(shortMinutes, longMinutes)) }
        set {
            focusMinutes = newValue.first
            shortMinutes = newValue.second.first
            longMinutes = newValue.second.second
        }
    }

    private struct Segment {
        let phase: SessionPhase
        let duration: Double
    }

    private var segments: [Segment] {
        var result: [Segment] = []
        for idx in 0..<4 {
            result.append(Segment(phase: .focus, duration: max(0.5, focusMinutes)))
            if idx < 3 {
                if shortEnabled {
                    result.append(Segment(phase: .shortBreak, duration: max(0.5, shortMinutes)))
                }
            } else {
                if longEnabled {
                    result.append(Segment(phase: .longBreak, duration: max(0.5, longMinutes)))
                } else if shortEnabled {
                    result.append(Segment(phase: .shortBreak, duration: max(0.5, shortMinutes)))
                }
            }
        }
        return result
    }

    var body: some View {
        GeometryReader { proxy in
            let segs = segments
            let gap: CGFloat = 3
            let innerPadding: CGFloat = 3
            let innerWidth = max(0, proxy.size.width - innerPadding * 2)
            let avail = max(0, innerWidth - CGFloat(max(0, segs.count - 1)) * gap)
            let totalDuration = max(0.001, segs.reduce(0) { $0 + $1.duration })
            let rawWidths = segs.map { avail * CGFloat($0.duration / totalDuration) }
            let minBar: CGFloat = 4
            let widths: [CGFloat] = {
                guard rawWidths.contains(where: { $0 < minBar }) else { return rawWidths }
                let floored = rawWidths.map { max(minBar, $0) }
                let sum = floored.reduce(0, +)
                let scale = sum > 0 ? avail / sum : 1
                return floored.map { $0 * scale }
            }()

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(uiColor: .tertiarySystemFill))

                HStack(spacing: gap) {
                    ForEach(Array(segs.enumerated()), id: \.offset) { idx, seg in
                        let fill = seg.phase == .focus ? focusColor
                            : seg.phase == .shortBreak ? shortColor : longColor
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(fill)
                            .overlay {
                                if seg.phase == .longBreak {
                                    DiagonalStripeOverlay()
                                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                }
                            }
                            .frame(width: max(0, widths[idx]), height: max(0, proxy.size.height - innerPadding * 2))
                    }
                }
                .padding(innerPadding)
            }
        }
    }
}

private struct DiagonalStripeOverlay: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            let spacing: CGFloat = 5
            var x = -size.height
            while x < size.width + size.height {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += spacing
            }
            context.stroke(path, with: .color(.white.opacity(0.28)), lineWidth: 1.5)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Calibrated Piecewise-Linear Slider

private struct CalibratedScale {
    let marks: [Int]

    var minValue: Int { marks.first ?? 1 }
    var maxValue: Int { marks.last ?? 60 }

    func position(for value: Double) -> Double {
        guard marks.count >= 2 else { return 0 }
        let clamped = min(Double(maxValue), max(Double(minValue), value))
        let segments = marks.count - 1
        for i in 0..<segments {
            let lo = Double(marks[i])
            let hi = Double(marks[i + 1])
            if clamped <= hi || i == segments - 1 {
                let t = hi > lo ? (clamped - lo) / (hi - lo) : 0
                return (Double(i) + t) / Double(segments)
            }
        }
        return 1
    }

    func exactMinutes(for position: Double) -> Double {
        guard marks.count >= 2 else { return Double(minValue) }
        let clamped = min(1, max(0, position))
        let segments = marks.count - 1
        let scaled = clamped * Double(segments)
        let idx = min(segments - 1, Int(scaled))
        let frac = scaled - Double(idx)
        let lo = Double(marks[idx])
        let hi = Double(marks[idx + 1])
        return lo + frac * (hi - lo)
    }

    func minutes(for position: Double) -> Int {
        min(maxValue, max(minValue, Int(exactMinutes(for: position).rounded())))
    }
}

private struct CalibratedDurationSlider: View {
    let phase: SessionPhase
    let marks: [Int]
    let value: Int
    let accent: Color
    let onInteractionStart: () -> Void
    let onLiveChange: (Double?) -> Void
    let onCommit: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var thumbPosition: Double = 0
    @State private var isDragging = false
    @State private var lastHapticMinute: Int?

    private var scale: CalibratedScale { CalibratedScale(marks: marks) }
    private var thumbDiameter: CGFloat { 26 }
    private var thumbRadius: CGFloat { thumbDiameter / 2 }
    private var snapAnimation: Animation? {
        reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.14)
    }

    private var shownMinutes: Int {
        isDragging ? scale.minutes(for: thumbPosition) : value
    }

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let usableWidth = max(1, width - thumbDiameter)
                let thumbCenterX = thumbRadius + CGFloat(thumbPosition) * usableWidth
                let calloutHalfWidth: CGFloat = 44
                let calloutX = min(max(calloutHalfWidth, thumbCenterX), max(calloutHalfWidth, width - calloutHalfWidth))

                ZStack(alignment: .leading) {
                    // Inactive track rail
                    Capsule()
                        .fill(Color(uiColor: .tertiarySystemFill))
                        .frame(height: 5)
                        .padding(.horizontal, thumbRadius)

                    // Filled progress track
                    Capsule()
                        .fill(accent)
                        .frame(width: max(0, CGFloat(thumbPosition) * usableWidth), height: 5)
                        .padding(.leading, thumbRadius)

                    // Subtle calibration ticks aligned with each landmark
                    ForEach(Array(marks.enumerated()), id: \.offset) { idx, _ in
                        let frac = marks.count > 1 ? CGFloat(idx) / CGFloat(marks.count - 1) : 0
                        let x = thumbRadius + frac * usableWidth
                        Circle()
                            .fill(frac <= CGFloat(thumbPosition)
                                  ? Color.white.opacity(0.65)
                                  : Color.secondary.opacity(0.30))
                            .frame(width: 3, height: 3)
                            .position(x: x, y: proxy.size.height / 2)
                            .allowsHitTesting(false)
                    }

                    // Tactile thumb
                    Circle()
                        .fill(Color.white)
                        .frame(width: thumbDiameter, height: thumbDiameter)
                        .overlay(
                            Circle()
                                .strokeBorder(isDragging ? accent : Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08),
                                              lineWidth: isDragging ? 2 : 0.75)
                        )
                        .shadow(color: .black.opacity(isDragging ? 0.20 : 0.14),
                                radius: isDragging ? 6 : 3,
                                y: isDragging ? 3 : 1.5)
                        .scaleEffect(isDragging ? 1.12 : 1.0)
                        .position(x: thumbCenterX, y: proxy.size.height / 2)
                        .animation(reduceMotion ? nil : .spring(duration: 0.18, bounce: 0.2), value: isDragging)
                        .allowsHitTesting(false)

                    // Native horizontal-first pan + tap overlay (never blocks vertical Form scrolling)
                    HorizontalTrackTouchOverlay(
                        thumbInset: thumbRadius,
                        onDragBegan: { fraction in
                            onInteractionStart()
                            isDragging = true
                            lastHapticMinute = value
                            handleDrag(fraction: fraction)
                        },
                        onDragChanged: { fraction in
                            handleDrag(fraction: fraction)
                        },
                        onDragEnded: { fraction in
                            let finalMin = scale.minutes(for: fraction)
                            let snappedPos = scale.position(for: Double(finalMin))
                            isDragging = false
                            lastHapticMinute = nil
                            withAnimation(snapAnimation) {
                                thumbPosition = snappedPos
                            }
                            onLiveChange(nil)
                            onCommit(finalMin)
                        },
                        onDragCancelled: {
                            isDragging = false
                            lastHapticMinute = nil
                            withAnimation(snapAnimation) {
                                thumbPosition = scale.position(for: Double(value))
                            }
                            onLiveChange(nil)
                        },
                        onTap: { fraction in
                            let target = scale.minutes(for: fraction)
                            jumpTo(minutes: target)
                        }
                    )
                }
                .overlay(alignment: .topLeading) {
                    if isDragging {
                        Text(L10n.text("%lld min", shownMinutes))
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(accent))
                            .shadow(color: accent.opacity(0.32), radius: 6, y: 3)
                            .position(x: calloutX, y: -16)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.82).combined(with: .opacity))
                            .allowsHitTesting(false)
                    }
                }
            }
            .frame(height: 34)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(phase.title)
            .accessibilityValue(L10n.text("%lld min", shownMinutes))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    jumpTo(minutes: min(scale.maxValue, value + 1))
                case .decrement:
                    jumpTo(minutes: max(scale.minValue, value - 1))
                @unknown default:
                    break
                }
            }

            // Evenly-spaced tappable landmarks aligned under the slider ticks
            GeometryReader { proxy in
                let usableWidth = max(1, proxy.size.width - thumbDiameter)
                ZStack {
                    ForEach(Array(marks.enumerated()), id: \.offset) { idx, mark in
                        let frac = marks.count > 1 ? CGFloat(idx) / CGFloat(marks.count - 1) : 0
                        let x = thumbRadius + frac * usableWidth
                        let isSelected = shownMinutes == mark
                        Button {
                            jumpTo(minutes: mark)
                        } label: {
                            Text(verbatim: String(mark))
                                .font(.caption2.weight(isSelected ? .bold : .medium).monospacedDigit())
                                .foregroundStyle(isSelected ? accent : .secondary)
                                .frame(minWidth: 28, minHeight: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .position(x: x, y: proxy.size.height / 2)
                        .accessibilityLabel(L10n.text("%lld min", mark))
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
            }
            .frame(height: 24)
        }
        .onAppear {
            thumbPosition = scale.position(for: Double(value))
        }
        .onChange(of: value) { _, newValue in
            guard !isDragging else { return }
            withAnimation(snapAnimation) {
                thumbPosition = scale.position(for: Double(newValue))
            }
        }
    }

    private func handleDrag(fraction: Double) {
        let clamped = min(1, max(0, fraction))
        thumbPosition = clamped
        let exact = scale.exactMinutes(for: clamped)
        let rounded = scale.minutes(for: clamped)
        onLiveChange(exact)
        if rounded != lastHapticMinute {
            lastHapticMinute = rounded
            Haptics.carouselStep()
        }
    }

    private func jumpTo(minutes target: Int) {
        onInteractionStart()
        let clamped = min(scale.maxValue, max(scale.minValue, target))
        let targetPos = scale.position(for: Double(clamped))
        Haptics.keyTap()
        withAnimation(snapAnimation) {
            thumbPosition = targetPos
        }
        onCommit(clamped)
    }
}

/// Captures horizontal drags and taps on the slider track while yielding vertical drags
/// directly to the enclosing Form / ScrollView.
private struct HorizontalTrackTouchOverlay: UIViewRepresentable {
    let thumbInset: CGFloat
    let onDragBegan: (Double) -> Void
    let onDragChanged: (Double) -> Void
    let onDragEnded: (Double) -> Void
    let onDragCancelled: () -> Void
    let onTap: (Double) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.require(toFail: pan)
        view.addGestureRecognizer(tap)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: HorizontalTrackTouchOverlay
        init(_ parent: HorizontalTrackTouchOverlay) { self.parent = parent }

        private func fraction(for point: CGPoint, in view: UIView) -> Double {
            let usable = max(1, view.bounds.width - parent.thumbInset * 2)
            let raw = Double((point.x - parent.thumbInset) / usable)
            let clamped = min(1, max(0, raw))
            return view.effectiveUserInterfaceLayoutDirection == .rightToLeft ? 1 - clamped : clamped
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let view = pan.view else { return true }
            let velocity = pan.velocity(in: view)
            return abs(velocity.x) >= abs(velocity.y)
        }

        @objc func handlePan(_ pan: UIPanGestureRecognizer) {
            guard let view = pan.view else { return }
            let frac = fraction(for: pan.location(in: view), in: view)
            switch pan.state {
            case .began:
                parent.onDragBegan(frac)
            case .changed:
                parent.onDragChanged(frac)
            case .ended:
                parent.onDragEnded(frac)
            case .cancelled, .failed:
                parent.onDragCancelled()
            default:
                break
            }
        }

        @objc func handleTap(_ tap: UITapGestureRecognizer) {
            guard tap.state == .ended, let view = tap.view else { return }
            parent.onTap(fraction(for: tap.location(in: view), in: view))
        }
    }
}

// MARK: - Press-and-Hold Accelerating Stepper

private struct AcceleratingStepper: View {
    let phaseTitle: String
    let canDecrement: Bool
    let canIncrement: Bool
    let onStep: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            RepeatingStepButton(
                systemImage: "minus",
                accessibilityLabel: L10n.text("Decrease %@", phaseTitle),
                enabled: canDecrement,
                stepDirection: -1,
                onStep: onStep
            )
            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(width: 1, height: 18)
            RepeatingStepButton(
                systemImage: "plus",
                accessibilityLabel: L10n.text("Increase %@", phaseTitle),
                enabled: canIncrement,
                stepDirection: 1,
                onStep: onStep
            )
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(uiColor: .tertiarySystemFill))
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .fixedSize()
    }
}

private struct RepeatingStepButton: View {
    let systemImage: String
    let accessibilityLabel: String
    let enabled: Bool
    let stepDirection: Int
    let onStep: (Int) -> Void

    @State private var didRepeat = false
    @State private var repeatTask: Task<Void, Never>?

    var body: some View {
        Button {
            if didRepeat {
                didRepeat = false
            } else if enabled {
                Haptics.keyTap()
                onStep(stepDirection)
            }
        } label: {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(enabled ? .primary : .tertiary)
                .frame(width: 40, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(HoldPressButtonStyle(onPressChange: handlePressChange))
        .disabled(!enabled)
        .accessibilityLabel(accessibilityLabel)
        .onDisappear { cancelRepeat() }
    }

    private func handlePressChange(_ pressed: Bool) {
        if pressed && enabled {
            didRepeat = false
            repeatTask?.cancel()
            repeatTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(380))
                var ticks = 0
                while !Task.isCancelled && enabled {
                    didRepeat = true
                    ticks += 1
                    let delta = ticks > 8 ? stepDirection * 5 : stepDirection
                    Haptics.carouselStep()
                    onStep(delta)
                    try? await Task.sleep(for: .milliseconds(95))
                }
            }
        } else {
            cancelRepeat()
        }
    }

    private func cancelRepeat() {
        repeatTask?.cancel()
        repeatTask = nil
    }
}

private struct HoldPressButtonStyle: ButtonStyle {
    let onPressChange: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.primary.opacity(0.08) : .clear)
            .onChange(of: configuration.isPressed) { _, pressed in
                onPressChange(pressed)
            }
    }
}

// MARK: - Voice Preview & Duration Input

private struct SettingsVoicePreviewControls: View {
    let companion: Companion
    let audio: CompanionAudio
    @ObservedObject var speechState: CompanionSpeechModel
    @ObservedObject var playbackState: CompanionPlaybackModel
    let onPreview: () -> Void
    let onStop: () -> Void

    private var isPreviewActive: Bool {
        audio.previewing && (speechState.speech?.speaker == companion || playbackState.speaking)
    }

    var body: some View {
        if isPreviewActive {
            Button("Stop preview", action: onStop)
        } else {
            Button("Preview voice", action: onPreview)
                .accessibilityLabel(L10n.text("Preview voice for %@", companion.name))
        }
        if let speech = speechState.speech, speech.speaker == companion {
            Text(speech.text).font(.callout).foregroundStyle(.secondary)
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
        field.borderStyle = .none
        field.backgroundColor = .clear
        field.textAlignment = .right
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.adjustsFontForContentSizeCategory = true
        field.adjustsFontSizeToFitWidth = true
        field.minimumFontSize = 15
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
        let baseFont = UIFont.monospacedDigitSystemFont(ofSize: 17, weight: .semibold)
        field.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: baseFont)
        field.isEnabled = context.environment.isEnabled
        field.accessibilityLabel = label
        field.accessibilityHint = hint
        field.accessibilityIdentifier = identifier
        if let toolbar = field.inputAccessoryView as? UIToolbar,
           let doneItem = toolbar.items?.last {
            doneItem.title = L10n.text("Done")
        }
        if !isFocused, field.isFirstResponder { field.resignFirstResponder() }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        let intrinsic = uiView.intrinsicContentSize
        let desiredWidth = max(24, intrinsic.width + 6)
        let width = proposal.width.map { min($0, desiredWidth) } ?? desiredWidth
        return CGSize(width: width, height: max(34, intrinsic.height))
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

