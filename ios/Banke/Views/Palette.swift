import SwiftUI
import UIKit

// Shared ink and material colors adapted for both sunlit paper (Light) and cozy desk-lamp evening (Dark).
enum Palette {
    static let paper = Color.adaptive(light: 0xedf2f7, dark: 0x121722)
    static let ink = Color.adaptive(light: 0x253451, dark: 0xeef2f9)
    static let subduedInk = Color.adaptive(light: 0x59618e, dark: 0xb9c5dc)
    static let secondaryInk = Color.adaptive(light: 0x6d6987, dark: 0x9aa8c4)
    static let cardFill = Color.adaptive(light: 0xffffff, lightAlpha: 0.68, dark: 0x1c2434, darkAlpha: 0.78)
    static let cardStroke = Color.adaptive(light: 0xffffff, lightAlpha: 0.92, dark: 0xffffff, darkAlpha: 0.14)
    static let fern = Color.adaptive(light: 0x426bd0, dark: 0x7ba1f7)
    static let moss = Color.adaptive(light: 0xcad9fa, dark: 0x283654)
    static let clay = Color.adaptive(light: 0xa9502e, dark: 0xe58a66)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255,
                  opacity: alpha)
    }

    static func adaptive(light: UInt32, lightAlpha: CGFloat = 1,
                         dark: UInt32, darkAlpha: CGFloat = 1) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            let alpha = traits.userInterfaceStyle == .dark ? darkAlpha : lightAlpha
            return UIColor(red: CGFloat((hex >> 16) & 255) / 255,
                           green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255,
                           alpha: alpha)
        })
    }
}

extension AppearanceMode {
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct CompanionTheme {
    static func transitionAnimation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.45)
    }

    let accent: Color
    let soft: Color
    let top: Color
    let bottom: Color
    let edge: Color
    let hinge: Color
    let digit: Color
    let clock: ClockMaterial

    init(_ companion: Companion, colorScheme: ColorScheme = .light) {
        clock = ClockMaterial(companion)
        let dark = colorScheme == .dark
        // Preserve the web's blue and warm scholarly material recipes while ensuring
        // crisp contrast in Evening (Dark) mode.
        if companion == .mochi || companion == .pebble {
            accent = dark ? Color(hex: 0x8bb0ff) : Color(hex: 0x426bd0)
            soft = dark ? Color(hex: 0x1c283d) : Color(hex: 0xeaf0ff)
            top = Color(hex: 0x233b5d); bottom = Color(hex: 0x395d83)
            edge = Color(hex: 0x13263f); hinge = Color(hex: 0x8bbcd4)
            digit = Color(hex: 0xeef9ff)
        } else if companion == .pip {
            accent = dark ? Color(hex: 0xeb986c) : Color(hex: 0xa9502e)
            soft = dark ? Color(hex: 0x2a1f1c) : Color(hex: 0xfff0e5)
            top = Color(hex: 0x4b3028); bottom = Color(hex: 0x78523d)
            edge = Color(hex: 0x321d18); hinge = Color(hex: 0xd7a464)
            digit = Color(hex: 0xfff0d5)
        } else {
            let pack = companion.pack ?? .midnightCafe
            switch pack {
            case .midnightCafe:
                accent = dark ? Color(hex: 0xe29d7b) : Color(hex: 0x9a583d)
                soft = dark ? Color(hex: 0x281e1d) : Color(hex: 0xffeee0)
                top = Color(hex: 0x382e32); bottom = Color(hex: 0x68504b)
                edge = Color(hex: 0x262333); hinge = Color(hex: 0xe4b27d); digit = Color(hex: 0xffecd0)
            case .moonlightAcademy:
                accent = dark ? Color(hex: 0xc2a4f5) : Color(hex: 0x7a58ae)
                soft = dark ? Color(hex: 0x231d30) : Color(hex: 0xf2ebfd)
                top = Color(hex: 0xddd2ee); bottom = Color(hex: 0xf8f3ff)
                edge = Color(hex: 0xaa98c2); hinge = Color(hex: 0xa894bd); digit = Color(hex: 0x514066)
            case .dawnPatrol:
                accent = dark ? Color(hex: 0x85dbca) : Color(hex: 0x186659)
                soft = dark ? Color(hex: 0x192e30) : Color(hex: 0xffefdf)
                top = Color(hex: 0x16433f); bottom = Color(hex: 0x36796c)
                edge = Color(hex: 0x103632); hinge = Color(hex: 0xffbf87); digit = Color(hex: 0xfff4dc)
            case .orbitalNightShift:
                accent = dark ? Color(hex: 0x76ced4) : Color(hex: 0x286f76)
                soft = dark ? Color(hex: 0x16272e) : Color(hex: 0xe0f3f2)
                top = Color(hex: 0x173a49); bottom = Color(hex: 0x326c76)
                edge = Color(hex: 0x102d3b); hinge = Color(hex: 0x9cddd4); digit = Color(hex: 0xecfffa)
            }
        }
    }
}

/// Additional surface stops from character-theme.css; the face ends, ink and
/// pivots remain in CompanionTheme. Premium rooms use the same material model.
struct ClockMaterial {
    let topStart: Color
    let bottomStart: Color
    let base: Color
    let seam: Color
    let separator: Color
    let shadow: Color
    let textShadow: Color
    let textShadowRadius: CGFloat

    init(_ companion: Companion) {
        switch companion {
        case .mochi, .pebble:
            self.init(topStart: 0x34567d, bottomStart: 0x294363, base: 0x192e4b,
                      seam: 0x10213a, separator: 0x536e91, shadow: 0x182d4d, shadowAlpha: 0x25)
        case .pip:
            self.init(topStart: 0x714c38, bottomStart: 0x58382c, base: 0x3c251e,
                      seam: 0x342018, separator: 0x946747, shadow: 0x57301c, shadowAlpha: 0x30)
        case .jun, .bean, .maple:
            self.init(topStart: 0x604744, bottomStart: 0x493739, base: 0x30262c,
                      seam: 0x262333, separator: 0x946b52, shadow: 0x382733, shadowAlpha: 0x30)
        case .luna, .atlas, .wisp:
            self.init(topStart: 0xfaf7ff, bottomStart: 0xe8ddf4, base: 0xc7b7dc,
                      seam: 0xbcaaca, separator: 0x806c97, shadow: 0x66517d, shadowAlpha: 0x28,
                      lightTextShadow: true)
        case .maris, .wick, .cove:
            self.init(topStart: 0x29675e, bottomStart: 0x20524c, base: 0x143b36,
                      seam: 0x103632, separator: 0x457e70, shadow: 0x143b36, shadowAlpha: 0x30)
        case .nova, .orbit, .comet:
            self.init(topStart: 0x2b5966, bottomStart: 0x204b58, base: 0x142f3d,
                      seam: 0x102d3b, separator: 0x568c95, shadow: 0x142f3d, shadowAlpha: 0x30)
        }
    }

    private init(topStart: UInt32, bottomStart: UInt32, base: UInt32, seam: UInt32,
                 separator: UInt32, shadow: UInt32, shadowAlpha: UInt32, lightTextShadow: Bool = false) {
        self.topStart = Color(hex: topStart)
        self.bottomStart = Color(hex: bottomStart)
        self.base = Color(hex: base)
        self.seam = Color(hex: seam)
        self.separator = Color(hex: separator)
        self.shadow = Color(hex: shadow).opacity(Double(shadowAlpha) / 255)
        textShadow = lightTextShadow ? .white.opacity(160.0 / 255) : .black.opacity(1.0 / 3)
        textShadowRadius = lightTextShadow ? 0 : 1
    }
}

struct GlassSurface: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = Palette.paper
    var radius: CGFloat = 26
    var native = false
    var openness: Double = 1.0
    var hinge: HingeOpenness? = nil

    @ViewBuilder
    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        if native, !reduceTransparency, #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(tint.opacity(isDark ? 0.24 : 0.08)), in: .rect(cornerRadius: radius))
        } else if let hinge {
            content.background {
                ObservedFallbackGlassBackground(hinge: hinge, tint: tint, radius: radius,
                                                reduceTransparency: reduceTransparency, isDark: isDark)
            }
        } else {
            content.background {
                FallbackGlassBackground(openness: openness, tint: tint, radius: radius,
                                        reduceTransparency: reduceTransparency, isDark: isDark)
            }
        }
    }
}

private struct ObservedFallbackGlassBackground: View {
    @ObservedObject var hinge: HingeOpenness
    let tint: Color
    let radius: CGFloat
    let reduceTransparency: Bool
    let isDark: Bool

    var body: some View {
        FallbackGlassBackground(openness: hinge.value, tint: tint, radius: radius,
                                reduceTransparency: reduceTransparency, isDark: isDark)
    }
}

private struct FallbackGlassBackground: View {
    let openness: Double
    let tint: Color
    let radius: CGFloat
    let reduceTransparency: Bool
    let isDark: Bool

    var body: some View {
        let specularBoost = (1 - min(1, max(0, openness))) * 0.14
        let sheenColors: [Color] = isDark
            ? [.white.opacity(0.10 + specularBoost * 0.4), .clear, tint.opacity(0.18)]
            : [.white.opacity(0.45 + specularBoost), .white.opacity(0.06), tint.opacity(0.16)]
        let strokeColors: [Color] = isDark
            ? [.white.opacity(0.24 + specularBoost * 0.5), .white.opacity(0.08)]
            : [.white.opacity(0.95), .white.opacity(0.35 + specularBoost)]
        RoundedRectangle(cornerRadius: radius)
            .fill(reduceTransparency ? tint : tint.opacity(isDark ? 0.62 : 0.18))
            .background {
                if !reduceTransparency {
                    if isDark {
                        RoundedRectangle(cornerRadius: radius).fill(.thinMaterial).opacity(0.75)
                    } else {
                        RoundedRectangle(cornerRadius: radius).fill(.ultraThinMaterial).opacity(0.55)
                    }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .fill(LinearGradient(colors: sheenColors, startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(LinearGradient(colors: strokeColors, startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(isDark ? 0.34 : 0.07), radius: 18, y: 8)
    }
}

struct GlassKey: ButtonStyle {
    let theme: CompanionTheme
    var engaged = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .font(.system(.subheadline, weight: .semibold))
            .foregroundStyle(theme.accent)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(theme.accent.opacity(engaged ? (isDark ? 0.22 : 0.15) : (isDark ? 0.08 : 0.04)),
                        in: RoundedRectangle(cornerRadius: 18))
            .modifier(GlassSurface(tint: theme.soft, radius: 18))
            .background {
                RoundedRectangle(cornerRadius: 18).fill(theme.soft.opacity(isDark ? 0.88 : 1))
                    .shadow(color: theme.accent.opacity(engaged ? 0 : (isDark ? 0.32 : 0.22)), radius: 0, y: 3)
            }
            // Running changes the surface, not the label's resting baseline.
            .offset(y: configuration.isPressed && !reduceMotion ? 3 : 0)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

extension View {
    func paperCard() -> some View { padding(24).modifier(GlassSurface()) }
}
