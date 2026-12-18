import ActivityKit
import WidgetKit
import SwiftUI
import AppIntents

struct BankeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            let accent = CompanionAccent.forCompanion(context.state.companion)
            LockScreenLiveActivityView(state: context.state, isStale: context.isStale)
                .activityBackgroundTint(accent.surfaceDarkTop.opacity(0.94))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let now = Date()
            let state = context.state
            let isStale = context.isStale
            let accent = CompanionAccent.forCompanion(state.companion)
            let active = state.effectiveIsActive(at: now, isStale: isStale)
            let phaseText = state.effectivePhaseLabel(at: now, isStale: isStale)
            let pose: CompanionPose = state.isExpired(at: now, isStale: isStale) ? .happy : .resolve(phase: state.phase, status: state.status)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        LiveActivityAvatar(accent: accent, pose: pose, size: 32, dimmed: false)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(state.companion.name)
                                .font(.custom("Manrope-Bold", size: 13))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(phaseText)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.72))
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    LiveActivityCountdownText(
                        state: state,
                        isStale: isStale,
                        now: now,
                        font: .custom("Manrope-Bold", size: 24),
                        alignment: .trailing
                    )
                    .foregroundStyle(accent.clockIsLight ? .white : accent.clockDigit)
                    .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        LiveActivityProgressBar(state: state, isStale: isStale, now: now, tint: accent.clockHinge)
                            .frame(maxWidth: .infinity)

                        Button(intent: ToggleTimerIntent()) {
                            Image(systemName: active ? "pause.fill" : "play.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(accent.actionFill))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                }
            } compactLeading: {
                LiveActivityAvatar(accent: accent, pose: pose, size: 20, dimmed: false)
            } compactTrailing: {
                LiveActivityCountdownText(
                    state: state,
                    isStale: isStale,
                    now: now,
                    font: .custom("Manrope-Bold", size: 13),
                    alignment: .trailing
                )
                .foregroundStyle(.white)
                .frame(minWidth: 38, alignment: .trailing)
            } minimal: {
                LiveActivityAvatar(accent: accent, pose: pose, size: 20, dimmed: false)
            }
        }
    }
}

/// Shared countdown view that captures `now` once per render so `now...deadline`
/// can never construct an inverted `ClosedRange` at expiry, and expired/stale
/// activities always display `00:00` instead of reverting to the original duration.
private struct LiveActivityCountdownText: View {
    let state: TimerActivityAttributes.ContentState
    let isStale: Bool
    let now: Date
    let font: Font
    var alignment: TextAlignment = .center

    var body: some View {
        if !isStale, state.isRunning, let deadline = state.effectiveDeadline(at: now), deadline > now {
            Text(timerInterval: now...deadline, countsDown: true)
                .font(font)
                .monospacedDigit()
                .multilineTextAlignment(alignment)
                .contentTransition(.numericText(countsDown: true))
        } else {
            Text(state.effectiveFormattedRemaining(at: now, isStale: isStale))
                .font(font)
                .monospacedDigit()
                .multilineTextAlignment(alignment)
        }
    }
}

private struct LiveActivityProgressBar: View {
    let state: TimerActivityAttributes.ContentState
    let isStale: Bool
    let now: Date
    let tint: Color

    var body: some View {
        if !isStale, state.isRunning, let deadline = state.effectiveDeadline(at: now), deadline > now, state.duration > 0 {
            let start = min(now, deadline.addingTimeInterval(-state.duration))
            ProgressView(timerInterval: start...deadline, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(tint)
        } else {
            ProgressView(value: state.effectiveProgress(at: now, isStale: isStale))
                .tint(tint)
        }
    }
}

private struct LiveActivityAvatar: View {
    let accent: CompanionAccent
    let pose: CompanionPose
    let size: CGFloat
    let dimmed: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(accent.deskLedgeDark.opacity(dimmed ? 0.35 : 0.85))
            Image(accent.avatar(pose: pose))
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .opacity(dimmed ? 0.78 : 1.0)
        }
        .overlay(
            Circle().strokeBorder(Color.white.opacity(dimmed ? 0.12 : 0.20), lineWidth: 0.75)
        )
        .frame(width: size, height: size)
    }
}

private struct LockScreenLiveActivityView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let state: TimerActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if #available(iOS 18.0, *) {
            ActivityFamilyAdaptiveLockScreenView(
                state: state,
                isStale: isStale,
                isLuminanceReduced: isLuminanceReduced
            )
        } else {
            LockScreenLiveActivityContent(
                state: state,
                isStale: isStale,
                isLuminanceReduced: isLuminanceReduced,
                isCompactFamily: false
            )
        }
    }
}

@available(iOS 18.0, *)
private struct ActivityFamilyAdaptiveLockScreenView: View {
    @Environment(\.activityFamily) private var activityFamily
    let state: TimerActivityAttributes.ContentState
    let isStale: Bool
    let isLuminanceReduced: Bool

    var body: some View {
        LockScreenLiveActivityContent(
            state: state,
            isStale: isStale,
            isLuminanceReduced: isLuminanceReduced,
            isCompactFamily: activityFamily == .small
        )
    }
}

private struct LockScreenLiveActivityContent: View {
    let state: TimerActivityAttributes.ContentState
    let isStale: Bool
    let isLuminanceReduced: Bool
    let isCompactFamily: Bool

    var body: some View {
        let now = Date()
        let accent = CompanionAccent.forCompanion(state.companion)
        let running = state.effectiveIsRunning(at: now, isStale: isStale)
        let active = state.effectiveIsActive(at: now, isStale: isStale)
        let phaseText = state.effectivePhaseLabel(at: now, isStale: isStale)
        let pose: CompanionPose = state.isExpired(at: now, isStale: isStale) ? .happy : .resolve(phase: state.phase, status: state.status)
        let liveDeadline: Date? = running ? state.effectiveDeadline(at: now) : nil
        let staticSecs = (state.status == .complete || state.isExpired(at: now, isStale: isStale))
            ? 0
            : max(0, state.remainingSeconds)

        if isCompactFamily {
            HStack(spacing: 8) {
                LiveActivityAvatar(accent: accent, pose: pose, size: 28, dimmed: isLuminanceReduced)
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.companion.name)
                        .font(.custom("Manrope-Bold", size: 13))
                        .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.84 : 1))
                        .lineLimit(1)
                    Text(phaseText)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.56 : 0.72))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                LiveActivityCountdownText(
                    state: state,
                    isStale: isStale,
                    now: now,
                    font: .custom("Manrope-Bold", size: 18),
                    alignment: .trailing
                )
                .foregroundStyle(isLuminanceReduced ? .white.opacity(0.86) : (accent.clockIsLight ? .white : accent.clockDigit))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        } else {
            HStack(spacing: 12) {
                LiveActivityAvatar(accent: accent, pose: pose, size: 44, dimmed: isLuminanceReduced)

                VStack(alignment: .leading, spacing: 3) {
                    Text(state.companion.name)
                        .font(.custom("Manrope-Bold", size: 15))
                        .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.86 : 1))
                        .lineLimit(1)
                    Text(phaseText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.54 : 0.72))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                WidgetFlipClock(
                    accent: accent,
                    entryDate: now,
                    deadline: liveDeadline,
                    staticSeconds: staticSecs,
                    availableWidth: 118,
                    maxTileHeight: 34,
                    fullColor: !isLuminanceReduced
                )

                Button(intent: ToggleTimerIntent()) {
                    Image(systemName: active ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.80 : 1))
                        .frame(width: 36, height: 36)
                        .background(
                            Circle()
                                .fill(isLuminanceReduced ? Color.white.opacity(0.10) : accent.actionFill)
                                .overlay(
                                    Circle().strokeBorder(
                                        Color.white.opacity(isLuminanceReduced ? 0.24 : 0.18),
                                        lineWidth: 0.75
                                    )
                                )
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}
