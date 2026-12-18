import SwiftUI

/// Drag anywhere across the pill (or tap to confirm); releasing before 88%
/// springs back without changing the timer.
struct SlideToReset: View {
    let theme: CompanionTheme
    var compact = false
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .caption) private var controlHeight: CGFloat = 60
    @GestureState private var translation: CGFloat = 0
    @State private var confirmAccessibleReset = false
    @State private var lastHapticStep = 0

    var body: some View {
        GeometryReader { proxy in
            let knobSize = max(44, controlHeight - 12)
            let travel = max(0, proxy.size.width - knobSize - 12)
            let fraction = InteractionGeometry.resetFraction(translation: translation, travel: travel)
            ZStack(alignment: .leading) {
                Text(compact ? LocalizedStringKey("Start over") : LocalizedStringKey("Slide to start over"))
                    .font(.system(.caption, weight: .semibold))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : compact ? 1 : 2)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.8)
                    .multilineTextAlignment(.center).padding(.leading, knobSize + 8).padding(.trailing, 10)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(theme.accent.opacity(1 - fraction))
                RoundedRectangle(cornerRadius: 15)
                    .fill(theme.accent.opacity(0.12 + fraction * 0.12))
                    .frame(width: knobSize + travel * fraction)
                    .padding(6)
                Image(systemName: InteractionGeometry.shouldReset(fraction: fraction) ? "checkmark" : "arrow.right")
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(theme.accent)
                    .frame(width: knobSize, height: knobSize)
                    .modifier(GlassSurface(tint: theme.soft, radius: 15))
                    .offset(x: 6 + travel * fraction)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18))
            .modifier(GlassSurface(tint: theme.soft, radius: 18))
            .gesture(
                DragGesture(minimumDistance: 3)
                    .updating($translation) { value, state, _ in
                        guard scenePhase == .active, abs(value.translation.width) > abs(value.translation.height) else {
                            state = 0
                            return
                        }
                        state = value.translation.width
                    }
                    .onChanged { value in
                        guard scenePhase == .active, abs(value.translation.width) > abs(value.translation.height) else {
                            lastHapticStep = 0
                            return
                        }
                        let progress = InteractionGeometry.resetFraction(translation: value.translation.width, travel: travel)
                        let step = InteractionGeometry.shouldReset(fraction: progress) ? 4 : Int(progress * 4)
                        if step > lastHapticStep {
                            lastHapticStep = step
                            if step >= 4 { Haptics.resetThreshold() }
                            else { Haptics.resetTick(progress: progress) }
                        } else if step < lastHapticStep {
                            lastHapticStep = step
                        }
                    }
                    .onEnded { value in
                        lastHapticStep = 0
                        guard scenePhase == .active, abs(value.translation.width) > abs(value.translation.height) else { return }
                        let progress = InteractionGeometry.resetFraction(translation: value.translation.width, travel: travel)
                        if InteractionGeometry.shouldReset(fraction: progress) {
                            action()
                        }
                    }
            )
            .onTapGesture {
                guard scenePhase == .active else { return }
                Haptics.keyTap()
                confirmAccessibleReset = true
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: translation == 0)
        }
        .frame(minWidth: 130, minHeight: controlHeight, maxHeight: controlHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Start over")
        .accessibilityHint("Activate to confirm a fresh focus session. You can also drag the handle to the right.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { confirmAccessibleReset = true }
        .focusable()
        .onKeyPress(.return) { confirmAccessibleReset = true; return .handled }
        .onKeyPress(.space) { confirmAccessibleReset = true; return .handled }
        .confirmationDialog("Start a fresh focus session?", isPresented: $confirmAccessibleReset, titleVisibility: .visible) {
            Button("Start over", role: .destructive, action: action)
            Button("Cancel", role: .cancel) { }
        }
        .accessibilityIdentifier("timer-reset-slider")
    }
}
