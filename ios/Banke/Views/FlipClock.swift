import SwiftUI

/// The split-flap clock face with stable place-value digit IDs, gravity-weighted
/// flap drops, hinge cast shadows, and tiled paper grain.
struct FlipClock: View {
    let seconds: Int
    let theme: CompanionTheme
    var maximumHeight: CGFloat = 96
    var isRunning: Bool = true
    var allowCompletionFlip: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var previousTokens: [String: String] = [:]
    @State private var previousSeconds: Int?
    @State private var lastUpdate: Date?
    @State private var eventSequence = 0
    @State private var digitEvents: [String: DigitFlipEvent] = [:]

    private struct Token: Identifiable {
        let id: String
        let character: Character
    }

    private static func makeTokens(for seconds: Int) -> [Token] {
        let minutes = max(0, seconds) / 60
        let secs = max(0, seconds) % 60
        let minuteText = String(format: "%02d", minutes)
        let secondText = String(format: "%02d", secs)
        var result: [Token] = []
        let minChars = Array(minuteText)
        // Right-to-left place-value IDs prevent state shift across 100:00 -> 99:59.
        for (offset, char) in minChars.enumerated() {
            let place = minChars.count - 1 - offset
            result.append(Token(id: "m\(place)", character: char))
        }
        result.append(Token(id: "colon", character: ":"))
        let secChars = Array(secondText)
        for (offset, char) in secChars.enumerated() {
            let place = secChars.count - 1 - offset
            result.append(Token(id: "s\(place)", character: char))
        }
        return result
    }

    private static func digitMap(from tokens: [Token]) -> [String: String] {
        var map: [String: String] = [:]
        map.reserveCapacity(tokens.count)
        for token in tokens where token.character != ":" {
            map[token.id] = String(token.character)
        }
        return map
    }

    var body: some View {
        let items = Self.makeTokens(for: seconds)
        GeometryReader { proxy in
            let count = items.filter { $0.character != ":" }.count
            let width = max(1, min(maximumHeight * 76 / 96,
                (proxy.size.width - CGFloat(count) * 6 - 18) / CGFloat(count)))
            let height = min(maximumHeight, width * 96 / 76)
            HStack(spacing: 6) {
                ForEach(items) { token in
                    if token.character == ":" {
                        // Center the visible marks on the hinge, independent of
                        // the font's baseline and asymmetric glyph bearings.
                        VStack(spacing: height * 0.09) {
                            ForEach(0..<2, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: height * 0.006)
                                    .fill(theme.clock.separator)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: height * 0.006)
                                            .fill(LinearGradient(stops: [
                                                .init(color: .white.opacity(0.38), location: 0),
                                                .init(color: .white.opacity(0.06), location: 0.38),
                                                .init(color: .black.opacity(0.20), location: 1)
                                            ], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    }
                                    .frame(width: height * 0.055, height: height * 0.065)
                                    .shadow(color: theme.clock.separator.opacity(0.75), radius: 0,
                                            y: max(1, height * 0.008))
                                    .shadow(color: .black.opacity(0.16), radius: max(0.5, height * 0.006),
                                            y: max(1.5, height * 0.014))
                            }
                        }.frame(width: 12, height: height)
                    } else {
                        FlipDigit(value: String(token.character), flipEvent: digitEvents[token.id], theme: theme)
                            .frame(width: width, height: height)
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: maximumHeight)
        .accessibilityHidden(true)
        .onAppear {
            primeBaseline(for: seconds)
        }
        .onChange(of: isRunning) { _, running in
            if running {
                // Prime timestamp right when timing begins or resumes so the
                // very first second rollover (e.g., 25:00 -> 24:59) flips smoothly.
                primeBaseline(for: seconds)
            }
        }
        .onChange(of: seconds) { _, newSeconds in
            handleSecondsChange(to: newSeconds)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                previousSeconds = nil
                lastUpdate = nil
                resetActiveFlips()
            }
        }
    }

    private func primeBaseline(for value: Int) {
        previousTokens = Self.digitMap(from: Self.makeTokens(for: value))
        previousSeconds = value
        lastUpdate = Date()
    }

    private func handleSecondsChange(to newSeconds: Int) {
        let now = Date()
        let shouldAnimate = (isRunning || (allowCompletionFlip && newSeconds == 0))
            && !reduceMotion
            && scenePhase == .active
            && CountdownTransition.shouldAnimate(
                from: previousSeconds,
                to: newSeconds,
                elapsed: lastUpdate.map { now.timeIntervalSince($0) } ?? .infinity
            )
        let oldTokens = previousTokens
        let newTokens = Self.digitMap(from: Self.makeTokens(for: newSeconds))
        previousTokens = newTokens
        previousSeconds = newSeconds
        lastUpdate = now

        if shouldAnimate {
            for (id, newChar) in newTokens {
                guard let oldChar = oldTokens[id], oldChar != newChar else { continue }
                eventSequence += 1
                digitEvents[id] = DigitFlipEvent(sequence: eventSequence, outgoing: oldChar)
            }
            // Drop any stale place IDs that disappeared on a rollover (e.g., 100:00 -> 99:59).
            for id in digitEvents.keys where newTokens[id] == nil {
                digitEvents.removeValue(forKey: id)
            }
        } else {
            resetActiveFlips(keepingOnly: newTokens)
        }
    }

    private func resetActiveFlips(keepingOnly activeTokens: [String: String]? = nil) {
        for (id, event) in digitEvents {
            if let activeTokens, activeTokens[id] == nil {
                digitEvents.removeValue(forKey: id)
                continue
            }
            guard event.outgoing != nil else { continue }
            eventSequence += 1
            digitEvents[id] = DigitFlipEvent(sequence: eventSequence, outgoing: nil)
        }
    }
}

private struct DigitFlipEvent: Equatable {
    let sequence: Int
    let outgoing: String?
}

private struct FlipDigit: View {
    let value: String
    let flipEvent: DigitFlipEvent?
    let theme: CompanionTheme
    @State private var outgoing = ""
    @State private var flipping = false
    @State private var flipProgress = 0.0
    private let flipDuration = 0.45

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                // Only the fixed housing casts a shadow. A shadow on the whole
                // stack can project the moving flap's edge across the numeral.
                RoundedRectangle(cornerRadius: 9).fill(theme.clock.base)
                    .shadow(color: theme.edge, radius: 0, y: 3)
                    .shadow(color: theme.clock.shadow, radius: 4.5, y: 5)
                VStack(spacing: 0) {
                    half(value, top: true, size: size)
                    half(flipping ? outgoing : value, top: false, size: size)
                        .overlay {
                            if flipping {
                                FlapCastShadow(progress: flipProgress)
                                    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9))
                            }
                        }
                }
                if flipping {
                    VStack(spacing: 0) {
                        half(outgoing, top: true, size: size)
                            .modifier(FlapRotation(progress: flipProgress, top: true))
                        Color.clear.frame(height: size.height / 2)
                    }.zIndex(1)
                    VStack(spacing: 0) {
                        Color.clear.frame(height: size.height / 2)
                        half(value, top: false, size: size)
                            .modifier(FlapRotation(progress: flipProgress, top: false))
                    }.zIndex(2)
                }
                // The hinge belongs to the fixed housing, above both moving
                // flaps, so it stays visible throughout the rotation.
                Rectangle().fill(theme.clock.seam).frame(height: 1)
                    .offset(y: -0.5).zIndex(3)
                HStack {
                    pivot
                    Spacer()
                    pivot
                }.padding(.horizontal, -1).zIndex(4)
            }
        }
        .task(id: flipEvent) {
            var reset = Transaction(); reset.disablesAnimations = true
            let wasFlipping = flipping
            if wasFlipping || flipProgress != 0 {
                withTransaction(reset) { flipping = false; flipProgress = 0 }
            }
            guard let outgoingValue = flipEvent?.outgoing, !wasFlipping,
                  !outgoingValue.isEmpty, outgoingValue != value else { return }
            outgoing = outgoingValue
            withTransaction(reset) {
                flipProgress = 0; flipping = true
            }
            // Both halves follow the same presentation progress; no sleep-driven
            // handoff can expose an edge-on face while the other half is moving.
            withAnimation(.linear(duration: flipDuration)) { flipProgress = 1 }
            do { try await Task.sleep(for: .seconds(flipDuration)) } catch { return }
            withTransaction(reset) { flipping = false }
        }
    }

    private var pivot: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(theme.hinge)
            .overlay {
                RoundedRectangle(cornerRadius: 1).fill(LinearGradient(stops: [
                    .init(color: .white.opacity(0.62), location: 0),
                    .init(color: .white.opacity(0.14), location: 0.36),
                    .init(color: .black.opacity(0.08), location: 0.65),
                    .init(color: .black.opacity(0.30), location: 1)
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .frame(width: 3, height: 7).shadow(color: .black.opacity(0.28), radius: 0.5, y: 1)
    }

    private func half(_ text: String, top: Bool, size: CGSize) -> some View {
        LinearGradient(colors: top ? [theme.clock.topStart, theme.top] : [theme.clock.bottomStart, theme.bottom], startPoint: .top, endPoint: .bottom)
        .frame(width: size.width, height: size.height / 2)
        .overlay(alignment: top ? .top : .bottom) {
            Image("paper-texture").resizable(resizingMode: .tile)
                .saturation(0).colorMultiply(Color(white: 0.55)).contrast(5)
                .frame(width: size.width, height: size.height)
                .clipped().opacity(0.13).blendMode(.luminosity)
        }
        .clipped()
        .compositingGroup()
        .overlay(alignment: top ? .top : .bottom) {
            // Both flaps crop the same centered, full-height digit.
            Text(text)
                .font(.custom("Manrope-Bold", fixedSize: size.height * 0.75)).monospacedDigit()
                .foregroundStyle(theme.digit)
                .frame(width: size.width, height: size.height)
                .shadow(color: theme.clock.textShadow, radius: theme.clock.textShadowRadius, y: 1)
        }
        .clipped()
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: top ? 9 : 0, bottomLeadingRadius: top ? 0 : 9, bottomTrailingRadius: top ? 0 : 9, topTrailingRadius: top ? 9 : 0))
        // Rasterize the face and glyph together before applying perspective.
        .drawingGroup()
    }
}

/// Dynamic cast shadow falling across the lower half as the upper card tips over the hinge.
private struct FlapCastShadow: View, Animatable {
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }

    var body: some View {
        let peak = sin(min(1, max(0, progress)) * .pi)
        LinearGradient(
            colors: [.black.opacity(0.28 * peak), .black.opacity(0.06 * peak), .clear],
            startPoint: .top, endPoint: .bottom
        )
    }
}

/// Gravity-accelerated top-flap drop with subtle physical settle on landing.
private struct FlapRotation: AnimatableModifier {
    var progress: Double
    let top: Bool
    var animatableData: Double { get { progress } set { progress = newValue } }

    private func flapAngle(phase: Double) -> Double {
        if top {
            // Accelerating fall under gravity.
            return -90 * phase * phase
        }
        // Decelerating landing with a delicate micro-settle rebound.
        let base = 90 * (1 - phase) * (1 - phase)
        let settle = phase > 0.72 ? sin((phase - 0.72) / 0.28 * .pi) * 2.2 : 0
        return base - settle
    }

    func body(content: Content) -> some View {
        let phase = min(1, max(0, top ? progress * 2 : (progress - 0.5) * 2))
        let angle = flapAngle(phase: phase)
        let active = top ? progress < 0.5 : progress >= 0.5
        let visible = active && abs(angle) < 89.5
        let shadeOpacity = top ? phase * 0.24 : (1 - phase) * 0.18
        content
            .overlay(Color.black.opacity(visible ? shadeOpacity : 0))
            // An exactly edge-on projection is singular even at zero opacity.
            // Hidden faces use an identity transform instead of a degenerate one.
            .rotation3DEffect(.degrees(visible ? angle : 0), axis: (x: 1, y: 0, z: 0),
                              anchor: top ? .bottom : .top, perspective: 0.35)
            .opacity(visible ? 1 : 0)
    }
}
