import SwiftUI

/// Pure-code ambient life parameterized strictly by the 6 shared rooms so all
/// 12 companions gain subtle desk atmosphere with zero additional art assets.
struct RoomAtmosphereView: View {
    let room: DuoRoom
    let isDark: Bool
    var openness: Double = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if reduceMotion || scenePhase != .active {
            EmptyView()
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    drawParticles(in: &context, size: size, time: time)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func drawParticles(in context: inout GraphicsContext, size: CGSize, time: Double) {
        guard size.width > 20, size.height > 20 else { return }
        let foldGlow = 1.0 + (1.0 - min(1, max(0, openness))) * 0.2
        switch room {
        case .window:
            // Slow sunlit dust motes drifting across the window beam.
            let tint = isDark ? Color(hex: 0xcfe0ff) : Color(hex: 0xfff3d4)
            for i in 0..<14 {
                let seed = Double(i) * 1.6180339
                let phase = (time * (0.018 + Double(i % 4) * 0.004) + seed).truncatingRemainder(dividingBy: 1.0)
                let x = (0.12 + 0.76 * ((seed * 3.17).truncatingRemainder(dividingBy: 1.0)) + sin(time * 0.4 + seed) * 0.03) * size.width
                let y = (0.10 + phase * 0.62) * size.height
                let pulse = sin(phase * .pi)
                let radius = CGFloat(1.4 + Double(i % 3) * 0.7)
                let alpha = (isDark ? 0.24 : 0.34) * pulse * foldGlow
                context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                             with: .color(tint.opacity(alpha)))
            }
        case .study:
            // Warm floating desk-lamp motes.
            let tint = isDark ? Color(hex: 0xffd79e) : Color(hex: 0xffe6b3)
            for i in 0..<12 {
                let seed = Double(i) * 2.13
                let phase = (time * (0.015 + Double(i % 3) * 0.005) + seed).truncatingRemainder(dividingBy: 1.0)
                let x = (0.15 + 0.70 * ((seed * 1.73).truncatingRemainder(dividingBy: 1.0)) + cos(time * 0.35 + seed) * 0.025) * size.width
                let y = (0.68 - phase * 0.56) * size.height
                let pulse = sin(phase * .pi)
                let radius = CGFloat(1.5 + Double(i % 3) * 0.65)
                context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                             with: .color(tint.opacity((isDark ? 0.30 : 0.36) * pulse * foldGlow)))
            }
        case .river, .harbor:
            // Soft water sparkles shimmering along the river band.
            let tint = isDark ? Color(hex: 0xbde8ff) : Color.white
            for i in 0..<14 {
                let seed = Double(i) * 1.91
                let x = (0.10 + 0.80 * ((seed * 2.41).truncatingRemainder(dividingBy: 1.0))) * size.width
                let y = (0.34 + 0.34 * ((seed * 1.37).truncatingRemainder(dividingBy: 1.0))) * size.height
                let twinkle = max(0, sin(time * (1.1 + Double(i % 4) * 0.35) + seed * 4))
                let width = CGFloat(4.0 + twinkle * 7.0)
                let height = CGFloat(1.3)
                context.fill(Path(roundedRect: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height),
                                  cornerRadius: 1),
                             with: .color(tint.opacity((isDark ? 0.24 : 0.32) * twinkle * twinkle * foldGlow)))
            }
        case .cafe:
            // Delicate curling steam wisps rising gently from the counter.
            let tint = isDark ? Color(hex: 0xffe9cf) : Color(hex: 0xfff8ee)
            for i in 0..<6 {
                let seed = Double(i) * 1.47
                let phase = (time * (0.045 + Double(i % 3) * 0.012) + seed).truncatingRemainder(dividingBy: 1.0)
                let baseX = (0.24 + 0.52 * (Double(i) / 5.0)) * size.width
                let sway = sin(phase * .pi * 2.2 + seed) * 7.0
                let y = (0.72 - phase * 0.32) * size.height
                let radius = CGFloat(6.0 + phase * 10.0)
                let alpha = sin(phase * .pi) * (isDark ? 0.14 : 0.18) * foldGlow
                context.fill(Path(ellipseIn: CGRect(x: baseX + sway - radius, y: y - radius * 0.7,
                                                    width: radius * 2, height: radius * 1.4)),
                             with: .color(tint.opacity(alpha)))
            }
        case .academy:
            // Twinkling starlight points in the observatory arch.
            let tint = Color(hex: 0xf4ecff)
            for i in 0..<18 {
                let seed = Double(i) * 2.39
                let x = (0.08 + 0.84 * ((seed * 1.83).truncatingRemainder(dividingBy: 1.0))) * size.width
                let y = (0.06 + 0.48 * ((seed * 2.71).truncatingRemainder(dividingBy: 1.0))) * size.height
                let twinkle = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(time * (0.9 + Double(i % 5) * 0.3) + seed * 3), 2)
                let r = CGFloat(1.2 + Double(i % 3) * 0.55)
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(tint.opacity((isDark ? 0.52 : 0.34) * twinkle * foldGlow)))
            }
        case .orbit:
            // Slow distant star drift across the orbital viewport.
            let tint = Color(hex: 0xdffbf8)
            for i in 0..<22 {
                let seed = Double(i) * 1.77
                let speed = 0.008 + Double(i % 4) * 0.004
                let xNorm = (seed * 2.19 + time * speed).truncatingRemainder(dividingBy: 1.0)
                let x = xNorm * size.width
                let y = (0.06 + 0.56 * ((seed * 3.11).truncatingRemainder(dividingBy: 1.0))) * size.height
                let twinkle = 0.4 + 0.6 * (0.5 + 0.5 * sin(time * (1.2 + Double(i % 3) * 0.4) + seed))
                let r = CGFloat(1.0 + Double(i % 3) * 0.5)
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(tint.opacity((isDark ? 0.55 : 0.36) * twinkle * foldGlow)))
            }
        }
    }
}

/// Pure-code Evening color grade: transforms all 6 sunlit rooms into cozy
/// desk-lamp / moonlit scenes in Dark Mode without duplicating PNG assets.
struct EveningSceneGrade: ViewModifier {
    let isDark: Bool
    var focusCenter: UnitPoint = UnitPoint(x: 0.5, y: 0.58)
    var openness: Double = 1.0

    @ViewBuilder
    func body(content: Content) -> some View {
        if !isDark && openness >= 0.99 {
            content
        } else {
            let foldWarmth = (1.0 - min(1, max(0, openness))) * 0.06
            content
                .brightness(isDark ? -0.14 + foldWarmth * 0.4 : foldWarmth * 0.3)
                .saturation(isDark ? 0.86 : 1.0)
                .overlay {
                    if isDark {
                        ZStack {
                            Color(hex: 0x16223b).opacity(0.32).blendMode(.multiply)
                            RadialGradient(
                                colors: [Color(hex: 0xffd79e).opacity(0.14 + foldWarmth), .clear, Color(hex: 0x0b101c).opacity(0.42)],
                                center: focusCenter, startRadius: 20, endRadius: 420)
                        }
                        .allowsHitTesting(false)
                    }
                }
        }
    }
}

/// Isolates Duo hinge openness updates so native-glass containers (`StudyView`,
/// header, `TimerPanel`) do not invalidate when only fallback sheen, room grade,
/// parallax, or crease shadows depend on hinge angle.
@MainActor
final class HingeOpenness: ObservableObject {
    @Published var value: Double = 1.0
}

/// Subtle physical fold-crease shadow along the Duo hinge that deepens naturally
/// as the device folds toward tabletop posture (~90–135°) and fades flat at 180°.
struct HingeCreaseShadow: View {
    let division: CGRect
    @ObservedObject var hinge: HingeOpenness
    let isDark: Bool

    var body: some View {
        let intensity = max(0, min(1, (0.96 - hinge.value) / 0.56))
        if intensity > 0.01 {
            let horizontal = division.width > division.height
            let span: CGFloat = horizontal ? max(30, division.height + 24) : max(30, division.width + 24)
            let shadowColor = Color.black.opacity((isDark ? 0.42 : 0.20) * intensity)
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: shadowColor.opacity(0.45), location: 0.35),
                    .init(color: shadowColor, location: 0.5),
                    .init(color: shadowColor.opacity(0.45), location: 0.65),
                    .init(color: .clear, location: 1)
                ],
                startPoint: horizontal ? .top : .leading,
                endPoint: horizontal ? .bottom : .trailing
            )
            .frame(width: horizontal ? division.width : span,
                   height: horizontal ? span : division.height)
            .position(x: division.midX, y: division.midY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
