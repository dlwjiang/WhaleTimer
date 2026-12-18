import WidgetKit
import SwiftUI
import AppIntents
import CoreText
import UIKit

struct BankeTimerEntry: TimelineEntry {
    let date: Date
    let snapshot: TimerWidgetSnapshot
}

struct BankeTimerProvider: TimelineProvider {
    func placeholder(in context: Context) -> BankeTimerEntry {
        BankeTimerEntry(
            date: Date(),
            snapshot: TimerWidgetSnapshot(
                phase: .focus,
                status: .ready,
                companion: .mochi,
                duration: 25 * 60,
                remaining: 25 * 60,
                deadline: nil,
                completedInCycle: 1,
                updatedAt: Date()
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (BankeTimerEntry) -> Void) {
        let now = Date()
        completion(BankeTimerEntry(date: now, snapshot: SharedStorage.readNormalizedSnapshot(at: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BankeTimerEntry>) -> Void) {
        let now = Date()
        let snapshot = SharedStorage.readNormalizedSnapshot(at: now)
        var entries = [BankeTimerEntry(date: now, snapshot: snapshot)]

        if snapshot.isRunning, let deadline = snapshot.effectiveDeadline(at: now), deadline > now {
            let remaining = deadline.timeIntervalSince(now)
            // Schedule a clean transition from 5-tile H:MM:SS to 4-tile MM:SS once
            // the displayed countdown drops below 1:00:00. Leading-zero minutes
            // (10:00 -> 09:59) are handled continuously inside WidgetFlipClock.
            if remaining > 3599 {
                entries.append(BankeTimerEntry(date: deadline.addingTimeInterval(-3599), snapshot: snapshot))
            }
            let completedSnapshot = TimerWidgetSnapshot(
                phase: snapshot.phase,
                status: .complete,
                companion: snapshot.companion,
                duration: snapshot.duration,
                remaining: 0,
                deadline: nil,
                completedInCycle: snapshot.phase == .focus ? min(4, snapshot.completedInCycle + 1) : snapshot.completedInCycle,
                updatedAt: deadline
            )
            entries.append(BankeTimerEntry(date: deadline, snapshot: completedSnapshot))
            completion(Timeline(entries: entries, policy: .never))
        } else {
            completion(Timeline(entries: entries, policy: .never))
        }
    }
}

struct BankeTimerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: BankeTimerEntry

    private var snapshot: TimerWidgetSnapshot { entry.snapshot.normalized(at: entry.date) }
    private var accent: CompanionAccent { CompanionAccent.forCompanion(snapshot.companion) }
    private var isDark: Bool { colorScheme == .dark }
    private var isFullColor: Bool { renderingMode == .fullColor }
    private var primaryInk: Color { isDark ? Color.white.opacity(0.94) : accent.inkLight }
    private var secondaryInk: Color { isDark ? Color.white.opacity(0.64) : accent.inkLight.opacity(0.62) }

    var body: some View {
        switch family {
        case .accessoryCircular:
            circularAccessory
        case .accessoryRectangular:
            rectangularAccessory
        case .systemMedium:
            mediumWidget
        default:
            smallWidget
        }
    }

    private var phaseLabel: String {
        if snapshot.status == .complete {
            return snapshot.phase == .focus ? L10n.text("Focus complete") : L10n.text("Break complete")
        }
        return snapshot.phase.title
    }

    private var statusBadge: String {
        switch snapshot.status {
        case .running, .preparing: return phaseLabel
        case .paused, .preparationPaused: return L10n.text("Paused")
        case .complete: return L10n.text("Complete")
        case .ready: return L10n.text("Ready")
        }
    }

    private var staticTimeText: String {
        let secs = Int(ceil(snapshot.effectiveRemaining(at: entry.date)))
        return String(format: "%02d:%02d", max(0, secs) / 60, max(0, secs) % 60)
    }

    private var activeProgressRange: ClosedRange<Date>? {
        guard snapshot.isRunning, let deadline = snapshot.effectiveDeadline(at: entry.date),
              deadline > entry.date, snapshot.duration > 0 else { return nil }
        let start = min(entry.date, deadline.addingTimeInterval(-snapshot.duration))
        return start...deadline
    }

    private var actionTitle: String {
        if snapshot.isActive { return L10n.text("Pause") }
        if snapshot.status == .paused || snapshot.status == .preparationPaused { return L10n.text("Resume") }
        return L10n.text("Start")
    }

    @ViewBuilder
    private func countdownText(size: CGFloat, alignment: TextAlignment = .center) -> some View {
        let font = Font.custom("Manrope-Bold", size: size)
        if snapshot.isRunning, let deadline = snapshot.effectiveDeadline(at: entry.date), deadline > entry.date {
            Text(timerInterval: entry.date...deadline, countsDown: true)
                .font(font)
                .monospacedDigit()
                .multilineTextAlignment(alignment)
                .contentTransition(.numericText(countsDown: true))
        } else {
            Text(staticTimeText)
                .font(font)
                .monospacedDigit()
                .multilineTextAlignment(alignment)
        }
    }

    private var activeDeadline: Date? {
        guard snapshot.isRunning, let deadline = snapshot.effectiveDeadline(at: entry.date), deadline > entry.date else { return nil }
        return deadline
    }

    private var staticSeconds: Int {
        max(0, Int(ceil(snapshot.effectiveRemaining(at: entry.date))))
    }

    private var companionPose: CompanionPose {
        .resolve(phase: snapshot.phase, status: snapshot.status)
    }

    private var smallWidget: some View {
        let filledDots = min(4, max(0, snapshot.completedInCycle))
        return GeometryReader { geo in
            let shelfTopFromBottom: CGFloat = max(38, min(44, geo.size.height * 0.265))
            let shelfDeckDepth: CGFloat = 5
            let shelfLipThickness: CGFloat = 3.5
            let apronHeight = max(0, shelfTopFromBottom - shelfLipThickness)
            let innerWidth = max(110, geo.size.width - 24)

            ZStack(alignment: .bottom) {
                deskShelf(
                    shelfTopFromBottom: shelfTopFromBottom,
                    deckDepth: shelfDeckDepth,
                    lipThickness: shelfLipThickness
                )

                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 8) {
                            companionAvatar(size: 38, pose: companionPose)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(snapshot.companion.name)
                                    .font(.custom("Manrope-Bold", size: 13))
                                    .foregroundStyle(primaryInk)
                                    .lineLimit(1)
                                Text(statusBadge)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(secondaryInk)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }

                        Spacer(minLength: 0)

                        WidgetFlipClock(
                            accent: accent,
                            entryDate: entry.date,
                            deadline: activeDeadline,
                            staticSeconds: staticSeconds,
                            availableWidth: innerWidth,
                            maxTileHeight: 40,
                            fullColor: isFullColor
                        )
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(.top, 12)
                    .padding(.bottom, shelfLipThickness + 4)
                    .frame(maxHeight: .infinity)

                    HStack(spacing: 6) {
                        cyclePips(filled: filledDots, pipWidth: 11, height: 3.5)
                        Spacer(minLength: 0)
                        Button(intent: ToggleTimerIntent()) {
                            Image(systemName: snapshot.isActive ? "pause.fill" : "play.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(
                                    Circle()
                                        .fill(isFullColor ? accent.actionFill : Color.primary.opacity(0.22))
                                        .overlay(
                                            Circle()
                                                .strokeBorder(Color.white.opacity(isFullColor ? 0.20 : 0.12), lineWidth: 0.75)
                                        )
                                        .shadow(color: accent.actionFill.opacity(isFullColor ? 0.26 : 0), radius: 3, y: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                        .widgetAccentable()
                    }
                    .frame(height: apronHeight)
                }
                .padding(.horizontal, 12)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var mediumWidget: some View {
        let filledDots = min(4, max(0, snapshot.completedInCycle))
        return GeometryReader { geo in
            let shelfTopFromBottom = max(38, min(46, geo.size.height * 0.275))
            let shelfDeckDepth: CGFloat = 11
            let shelfLipThickness: CGFloat = 5
            let apronHeight = max(0, shelfTopFromBottom - shelfLipThickness)
            let seatFraction = accent.widgetSeatFromBottom
            // Seat rests back onto the horizontal top deck (flush companions sit near deck center;
            // dangling-leg companions sit near the front edge so legs hang naturally over the lip).
            let seatBackInset: CGFloat = snapshot.companion == .bean || snapshot.companion == .atlas ? 4.5 : 2.0
            let seatYFromBottom = shelfTopFromBottom + seatBackInset
            let maxAbove = max(60, geo.size.height - seatYFromBottom - 8)
            let maxBelow = max(12, seatYFromBottom - 5)
            // Portraits are tightly cropped, so restore the same relative scale as the room.
            let portraitSize = min(
                118 * (snapshot.companion.shelfScaleLimit?.fraction ?? 1),
                maxAbove / max(0.5, 1.0 - seatFraction),
                maxBelow / max(0.01, seatFraction)
            )
            let seatOffsetFromImageBottom = portraitSize * seatFraction
            let imageBottomMargin = seatYFromBottom - seatOffsetFromImageBottom
            let companionColumnWidth = max(108, min(124, geo.size.width * 0.345))

            ZStack(alignment: .bottomLeading) {
                // Physical beveled studio desk shelf spanning edge-to-edge behind dangling feet.
                deskShelf(
                    shelfTopFromBottom: shelfTopFromBottom,
                    deckDepth: shelfDeckDepth,
                    lipThickness: shelfLipThickness
                )

                // Grounded two-stage contact shadow right on the desk top directly beneath the seat.
                if isFullColor {
                    ZStack {
                        Ellipse()
                            .fill(Color.black.opacity(isDark ? 0.38 : 0.15))
                            .frame(width: portraitSize * 0.60, height: 9)
                            .blur(radius: 3)
                        Ellipse()
                            .fill(Color.black.opacity(isDark ? 0.54 : 0.26))
                            .frame(width: portraitSize * 0.40, height: 4.5)
                            .blur(radius: 1.2)
                    }
                    .frame(width: companionColumnWidth)
                    .padding(.leading, 8)
                    .padding(.bottom, max(0, seatYFromBottom - 4.5))
                }

                // Companion seated directly on the desk top with legs dangling over the front lip.
                Image(accent.portrait(pose: companionPose))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: portraitSize, height: portraitSize)
                    .widgetAccentable()
                    .frame(width: companionColumnWidth, alignment: .center)
                    .padding(.leading, 8)
                    .padding(.bottom, imageBottomMargin)

                // Right desk board: identity + grounded flip-clock above the lip, controls on the apron.
                VStack(alignment: .leading, spacing: 0) {
                    // Upper desk space (resting directly on the sunlit desk top plane).
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(snapshot.companion.name)
                                .font(.custom("Manrope-Bold", size: 15))
                                .foregroundStyle(primaryInk)
                                .lineLimit(1)
                            Text(verbatim: "·")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(secondaryInk.opacity(0.75))
                            Text(statusBadge)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(secondaryInk)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }

                        Spacer(minLength: 0)

                        WidgetFlipClock(
                            accent: accent,
                            entryDate: entry.date,
                            deadline: activeDeadline,
                            staticSeconds: staticSeconds,
                            availableWidth: max(140, geo.size.width - companionColumnWidth - 27),
                            maxTileHeight: 56,
                            fullColor: isFullColor
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.top, 11)
                    .padding(.bottom, shelfLipThickness + 4)
                    .frame(maxHeight: .infinity)

                    // Lower desk apron strip: cycle pips + Pause/Start capsule centered on the fascia.
                    HStack(alignment: .center, spacing: 8) {
                        cyclePips(filled: filledDots, pipWidth: 14, height: 4)
                        Spacer(minLength: 0)
                        Button(intent: ToggleTimerIntent()) {
                            Label(
                                actionTitle,
                                systemImage: snapshot.isActive ? "pause.fill" : "play.fill"
                            )
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule()
                                    .fill(isFullColor ? accent.actionFill : Color.primary.opacity(0.24))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color.white.opacity(isFullColor ? 0.20 : 0.12), lineWidth: 0.75)
                                    )
                                    .shadow(color: accent.actionFill.opacity(isFullColor ? 0.28 : 0), radius: 4, y: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                        .widgetAccentable()
                    }
                    .frame(height: apronHeight)
                }
                .padding(.leading, companionColumnWidth + 12)
                .padding(.trailing, 15)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomLeading)
        }
    }

    @ViewBuilder
    private func deskShelf(
        shelfTopFromBottom: CGFloat,
        deckDepth: CGFloat,
        lipThickness: CGFloat
    ) -> some View {
        let apronHeight = max(0, shelfTopFromBottom - lipThickness)
        VStack(spacing: 0) {
            if isFullColor {
                // Soft back-edge seam where the room wall meets the desk top.
                Rectangle()
                    .fill(isDark ? Color.black.opacity(0.32) : accent.deskLipLight.opacity(0.45))
                    .frame(height: 1)

                // Sunlit horizontal desk top plane (in perspective) that the companion sits on.
                LinearGradient(
                    colors: isDark
                        ? [accent.deskLedgeDark.opacity(0.88), accent.deskLedgeDark]
                        : [accent.deskLedgeLight.opacity(0.82), accent.deskLedgeLight],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: deckDepth)

                // Crisp front bevel edge / overhang lip with specular highlight.
                ZStack(alignment: .top) {
                    LinearGradient(
                        colors: isDark
                            ? [accent.deskLipDark.opacity(0.95), accent.deskLipDark]
                            : [accent.deskLipLight.opacity(0.92), accent.deskLipLight],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    Rectangle()
                        .fill(Color.white.opacity(isDark ? 0.14 : 0.55))
                        .frame(height: 1)
                }
                .frame(height: lipThickness)

                // Lower front desk fascia with soft shadow cast immediately under the lip.
                ZStack(alignment: .top) {
                    LinearGradient(
                        colors: isDark
                            ? [accent.deskLipDark.opacity(0.82), accent.surfaceDarkBottom]
                            : [accent.deskLedgeLight.opacity(0.86), accent.deskLedgeLight.opacity(0.68)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    LinearGradient(
                        colors: [Color.black.opacity(isDark ? 0.34 : 0.11), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 7)
                }
                .frame(height: apronHeight)
            } else {
                // Clean hairline shelf silhouette for iOS Tinted / Accented Home Screen modes.
                Rectangle()
                    .fill(Color.primary.opacity(0.24))
                    .frame(height: 1.5)
                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: shelfTopFromBottom)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func companionAvatar(size: CGFloat, pose: CompanionPose) -> some View {
        ZStack {
            if isFullColor {
                Circle()
                    .fill(isDark ? accent.deskLedgeDark.opacity(0.82) : Color.white.opacity(0.68))
            }
            Image(accent.avatar(pose: pose))
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .widgetAccentable()
        }
        .overlay(
            Circle().strokeBorder(
                isFullColor
                    ? (isDark ? Color.white.opacity(0.14) : Color.white.opacity(0.82))
                    : Color.primary.opacity(0.24),
                lineWidth: 0.75
            )
        )
        .frame(width: size, height: size)
    }

    private func cyclePips(filled: Int, pipWidth: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { idx in
                Capsule()
                    .fill(
                        idx < filled
                            ? (isFullColor ? accent.actionFill : Color.primary)
                            : primaryInk.opacity(0.16)
                    )
                    .frame(width: pipWidth, height: height)
            }
        }
    }

    @ViewBuilder
    private var circularAccessory: some View {
        if let range = activeProgressRange {
            ProgressView(timerInterval: range, countsDown: false) {
                Image(systemName: accent.symbol)
            } currentValueLabel: {
                countdownText(size: 11)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .progressViewStyle(.circular)
        } else {
            Gauge(value: snapshot.effectiveProgress(at: entry.date), in: 0...1) {
                Image(systemName: accent.symbol)
            } currentValueLabel: {
                countdownText(size: 11)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .gaugeStyle(.accessoryCircular)
        }
    }

    private var rectangularAccessory: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: accent.symbol)
                    .font(.caption2)
                Text(verbatim: "\(snapshot.companion.name) · \(phaseLabel)")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            countdownText(size: 20, alignment: .leading)
                .lineLimit(1)
            if let range = activeProgressRange {
                ProgressView(timerInterval: range, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.linear)
            } else {
                ProgressView(value: snapshot.effectiveProgress(at: entry.date))
                    .progressViewStyle(.linear)
            }
        }
    }
}

/// Authentic miniature Tick & Kin mechanical split-flap clock matching `FlipClock.swift`:
/// individual 76:96 split-flap digit cards with top/bottom gradient halves, dark hinge crease,
/// protruding metallic side pivot pins, 3D underside edge, and floating 3D square colon dots.
/// While running, slices a single trailing-aligned `Text(timerInterval:countsDown:)` using exact
/// CoreText monospaced glyph metrics so every individual tile ticks live without layout shift.
struct WidgetFlipClock: View {
    let accent: CompanionAccent
    let entryDate: Date
    let deadline: Date?
    let staticSeconds: Int
    let availableWidth: CGFloat
    var maxTileHeight: CGFloat = 56
    var fullColor: Bool = true

    private enum TileSource {
        case fixed(String)
        case liveSlice(prefix: String = "", offsetFromRight: CGFloat)
    }

    private static func timerMetrics(fontSize: CGFloat) -> (digitWidth: CGFloat, colonWidth: CGFloat) {
        if let uiFont = UIFont(name: "Manrope-Bold", size: fontSize) {
            let features: [[UIFontDescriptor.FeatureKey: Any]] = [[
                .type: kNumberSpacingType,
                .selector: kMonospacedNumbersSelector
            ]]
            let monoDesc = uiFont.fontDescriptor.addingAttributes([.featureSettings: features])
            let monoFont = UIFont(descriptor: monoDesc, size: fontSize)
            let digitAttr = NSAttributedString(string: "0", attributes: [.font: monoFont])
            let colonAttr = NSAttributedString(string: ":", attributes: [.font: monoFont])
            let d = CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(digitAttr), nil, nil, nil))
            let c = CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(colonAttr), nil, nil, nil))
            if d > 0, c > 0 {
                return (d, c)
            }
        }
        return (fontSize * 0.6200, fontSize * 0.3425)
    }

    private var displayedSecondsAtEntry: Int {
        if let deadline, deadline > entryDate {
            return max(0, Int(ceil(deadline.timeIntervalSince(entryDate))))
        }
        return max(0, staticSeconds)
    }

    private var showsHours: Bool {
        displayedSecondsAtEntry >= 3600
    }

    var body: some View {
        let tileCount = showsHours ? 5 : 4
        let digitGap: CGFloat = availableWidth < 145 ? 2.5 : (showsHours ? 3 : 4)
        let colonWidth: CGFloat = availableWidth < 145 ? 7 : (showsHours ? 8 : 10)
        let colonCount = showsHours ? 2 : 1
        let interGroupGaps = CGFloat(tileCount - 1) * digitGap + CGFloat(colonCount) * (colonWidth + digitGap)
        let maxTileWidth = maxTileHeight * 76 / 96
        let tileWidth = max(18, min(maxTileWidth, (availableWidth - interGroupGaps) / CGFloat(tileCount)))
        let tileHeight = min(maxTileHeight, tileWidth * 96 / 76)
        let fontSize = tileHeight * 0.72
        let metrics = Self.timerMetrics(fontSize: fontSize)
        let d = metrics.digitWidth
        let c = metrics.colonWidth
        let stripWidth = 8 * d + 3 * c + 24

        let tiles = buildTiles(digitWidth: d, colonWidth: c)

        HStack(spacing: digitGap) {
            if let hourTile = tiles.hour {
                flipTile(hourTile, width: tileWidth, height: tileHeight, fontSize: fontSize, digitWidth: d, stripWidth: stripWidth)
                colonView(width: colonWidth, height: tileHeight)
            }
            flipTile(tiles.m1, width: tileWidth, height: tileHeight, fontSize: fontSize, digitWidth: d, stripWidth: stripWidth)
            flipTile(tiles.m0, width: tileWidth, height: tileHeight, fontSize: fontSize, digitWidth: d, stripWidth: stripWidth)
            colonView(width: colonWidth, height: tileHeight)
            flipTile(tiles.s1, width: tileWidth, height: tileHeight, fontSize: fontSize, digitWidth: d, stripWidth: stripWidth)
            flipTile(tiles.s0, width: tileWidth, height: tileHeight, fontSize: fontSize, digitWidth: d, stripWidth: stripWidth)
        }
    }

    private struct TilePlan {
        let hour: TileSource?
        let m1: TileSource
        let m0: TileSource
        let s1: TileSource
        let s0: TileSource
    }

    private func buildTiles(digitWidth d: CGFloat, colonWidth c: CGFloat) -> TilePlan {
        if let deadline, deadline > entryDate {
            // Leading zero prefixes keep every tile populated across Apple's
            // H:MM:SS -> MM:SS -> M:SS format transitions without re-layout
            // (crucial on Live Activities and across fractional-second boundaries):
            //   "00:" + timer at 4d+2c -> "2" (2:59:59), "1" (1:00:00), "0" (59:59 / 9:59 / 0:00)
            //   "0"   + timer at 3d+c  -> "2" (25:00),   "1" (10:00),   "0" (9:59 / 0:00)
            let hourTile: TileSource? = showsHours
                ? .liveSlice(prefix: "00:", offsetFromRight: 4 * d + 2 * c)
                : nil
            return TilePlan(
                hour: hourTile,
                m1: .liveSlice(prefix: "0", offsetFromRight: 3 * d + c),
                m0: .liveSlice(offsetFromRight: 2 * d + c),
                s1: .liveSlice(offsetFromRight: d),
                s0: .liveSlice(offsetFromRight: 0)
            )
        }

        let total = max(0, staticSeconds)
        if total >= 3600 {
            let h = total / 3600
            let m = (total % 3600) / 60
            let s = total % 60
            return TilePlan(
                hour: .fixed(String(h)),
                m1: .fixed(String(m / 10)),
                m0: .fixed(String(m % 10)),
                s1: .fixed(String(s / 10)),
                s0: .fixed(String(s % 10))
            )
        }
        let m = total / 60
        let s = total % 60
        return TilePlan(
            hour: nil,
            m1: .fixed(String(m / 10)),
            m0: .fixed(String(m % 10)),
            s1: .fixed(String(s / 10)),
            s0: .fixed(String(s % 10))
        )
    }

    @ViewBuilder
    private func flipTile(
        _ source: TileSource,
        width: CGFloat,
        height: CGFloat,
        fontSize: CGFloat,
        digitWidth: CGFloat,
        stripWidth: CGFloat
    ) -> some View {
        let radius = max(5, height * 9 / 96)
        let edgeDrop = max(1.8, height * 3 / 96)
        let pinWidth = max(2, height * 3 / 96)
        let pinHeight = max(4.5, height * 7 / 96)

        ZStack {
            if fullColor {
                // Grounded housing + 3D bottom lip matching FlipClock.swift.
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(accent.clockBase)
                    .shadow(color: accent.clockEdge, radius: 0, y: edgeDrop)
                    .shadow(color: Color.black.opacity(0.22), radius: max(1.8, height * 3.5 / 96), y: max(2.2, height * 4 / 96))

                // Top & bottom split flap gradient faces.
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [accent.clockTopStart, accent.clockTopEnd],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    LinearGradient(
                        colors: [accent.clockBottomStart, accent.clockBottomEnd],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.primary.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.22), lineWidth: 0.75)
                    )
            }

            // Digit face (either fixed character or live-ticking CoreText-aligned slice).
            tileDigit(source, height: height, fontSize: fontSize, digitWidth: digitWidth, stripWidth: stripWidth)
                .foregroundStyle(fullColor ? accent.clockDigit : Color.primary)
                .shadow(
                    color: fullColor ? (accent.clockIsLight ? Color.white.opacity(0.62) : Color.black.opacity(0.33)) : .clear,
                    radius: accent.clockIsLight ? 0 : 1,
                    y: 1
                )

            // Center split-flap crease above the numeral.
            Rectangle()
                .fill(fullColor ? accent.clockSeam : Color.primary.opacity(0.22))
                .frame(height: 1)
                .offset(y: -0.5)

            if fullColor {
                Rectangle()
                    .fill(Color.white.opacity(accent.clockIsLight ? 0.55 : 0.08))
                    .frame(height: 0.5)
                    .offset(y: 0.4)
            }

            // Twin metallic side hinge pivots protruding slightly from each card.
            HStack {
                hingePin(width: pinWidth, height: pinHeight)
                Spacer(minLength: 0)
                hingePin(width: pinWidth, height: pinHeight)
            }
            .padding(.horizontal, -0.75)
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder
    private func tileDigit(
        _ source: TileSource,
        height: CGFloat,
        fontSize: CGFloat,
        digitWidth: CGFloat,
        stripWidth: CGFloat
    ) -> some View {
        switch source {
        case .fixed(let digit):
            Text(digit)
                .font(.custom("Manrope-Bold", fixedSize: fontSize))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: digitWidth, height: height, alignment: .center)
        case .liveSlice(let prefix, let offsetFromRight):
            if let deadline, deadline > entryDate {
                Color.clear
                    .frame(width: digitWidth, height: height)
                    .overlay(alignment: .trailing) {
                        liveSliceText(prefix: prefix, deadline: deadline)
                            .font(.custom("Manrope-Bold", fixedSize: fontSize))
                            .monospacedDigit()
                            .lineLimit(1)
                            .multilineTextAlignment(.trailing)
                            .contentTransition(.numericText(countsDown: true))
                            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                            .environment(\.layoutDirection, .leftToRight)
                            .frame(width: stripWidth, height: height, alignment: .trailing)
                            .offset(x: offsetFromRight)
                    }
                    .clipped()
            }
        }
    }

    private func liveSliceText(prefix: String, deadline: Date) -> Text {
        let timerText = Text(timerInterval: entryDate...deadline, countsDown: true)
        if prefix.isEmpty {
            return timerText
        }
        return Text("\(Text(verbatim: prefix))\(timerText)")
    }

    private func hingePin(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 1, style: .continuous)
            .fill(fullColor ? accent.clockHinge : Color.primary.opacity(0.45))
            .overlay {
                if fullColor {
                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: .white.opacity(0.62), location: 0),
                                    .init(color: .white.opacity(0.14), location: 0.36),
                                    .init(color: .black.opacity(0.08), location: 0.65),
                                    .init(color: .black.opacity(0.30), location: 1)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .frame(width: width, height: height)
            .shadow(color: fullColor ? .black.opacity(0.28) : .clear, radius: 0.5, y: 0.8)
    }

    private func colonView(width: CGFloat, height: CGFloat) -> some View {
        let dotW = max(2.8, height * 0.068)
        let dotH = max(3.2, height * 0.078)
        let dotRadius = max(0.8, height * 0.015)
        return VStack(spacing: max(4, height * 0.10)) {
            ForEach(0..<2, id: \.self) { _ in
                RoundedRectangle(cornerRadius: dotRadius, style: .continuous)
                    .fill(fullColor ? accent.clockSeparator : Color.primary.opacity(0.55))
                    .overlay {
                        if fullColor {
                            RoundedRectangle(cornerRadius: dotRadius, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: .white.opacity(0.38), location: 0),
                                            .init(color: .white.opacity(0.06), location: 0.38),
                                            .init(color: .black.opacity(0.20), location: 1)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                    }
                    .frame(width: dotW, height: dotH)
                    .shadow(color: fullColor ? accent.clockSeparator.opacity(0.65) : .clear, radius: 0, y: 0.8)
                    .shadow(color: fullColor ? .black.opacity(0.16) : .clear, radius: 0.5, y: 1.2)
            }
        }
        .frame(width: width, height: height)
    }
}

struct BankeTimerWidget: Widget {
    let kind = "BankeTimerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BankeTimerProvider()) { entry in
            BankeTimerWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    WidgetSurfaceBackground(companion: entry.snapshot.companion)
                }
        }
        .configurationDisplayName("Tick & Kin")
        .description("See your study companion and flip-clock countdown at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

private struct WidgetSurfaceBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetFamily) private var family
    let companion: Companion

    var body: some View {
        let accent = CompanionAccent.forCompanion(companion)
        let isDark = colorScheme == .dark
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: isDark
                    ? [accent.surfaceDarkTop, accent.surfaceDarkBottom]
                    : [accent.surfaceTop, accent.surfaceBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Warm sunlit window / desk-lamp halo behind the companion.
            RadialGradient(
                colors: [
                    (isDark ? Color(red: 1.0, green: 0.85, blue: 0.62).opacity(0.14) : Color.white.opacity(0.55)),
                    .clear
                ],
                center: family == .systemMedium ? UnitPoint(x: 0.20, y: 0.42) : UnitPoint(x: 0.25, y: 0.25),
                startRadius: 6,
                endRadius: family == .systemMedium ? 130 : 95
            )
        }
    }
}
