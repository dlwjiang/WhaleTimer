import SwiftUI
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Lightweight companion styling shared between the main app, Live Activities, and Widgets
/// using the same warm room-paper and flip-clock material recipes as `Palette.swift`.
struct CompanionAccent {
    /// Accent color for glyphs, progress indicators, and highlights.
    let primary: Color
    /// High-contrast button fill (>= 4.75:1 WCAG AA against white foreground text/icons).
    let actionFill: Color
    /// Soft tint used in light-mode highlights.
    let tint: Color
    /// Warm sunlit room paper gradient for Light Mode widget surfaces.
    let surfaceTop: Color
    let surfaceBottom: Color
    /// Cozy desk-lamp evening gradient for Dark Mode widgets & Live Activities.
    let surfaceDarkTop: Color
    let surfaceDarkBottom: Color
    /// Subtle painted desk ledge shelf grounding the companion.
    let deskLedgeLight: Color
    let deskLedgeDark: Color
    /// Richer wood/stone front lip & apron tones so the desk shelf reads physically grounded.
    let deskLipLight: Color
    let deskLipDark: Color
    /// Calibrated seat height from bottom of the 240×240 `widget-*` portrait (0 = bottom, 1 = top).
    let widgetSeatFromBottom: CGFloat
    /// Warm studio ink for light widget typography.
    let inkLight: Color
    /// Flip-clock split-card material recipe (matches `CompanionTheme` & `ClockMaterial`).
    let clockTopStart: Color
    let clockTopEnd: Color
    let clockBottomStart: Color
    let clockBottomEnd: Color
    let clockBase: Color
    let clockSeam: Color
    let clockEdge: Color
    let clockHinge: Color
    let clockSeparator: Color
    let clockDigit: Color
    let clockIsLight: Bool
    /// Pre-cropped lightweight portrait image asset in `WidgetAssets.xcassets`.
    let portraitAsset: String
    let symbol: String

    private static func hex(_ value: UInt32, alpha: Double = 1) -> Color {
        Color(
            red: Double((value >> 16) & 255) / 255,
            green: Double((value >> 8) & 255) / 255,
            blue: Double(value & 255) / 255,
            opacity: alpha
        )
    }

    static func widgetSeatFromBottom(for companion: Companion) -> CGFloat {
        // Measured directly from `ShelfCharacterMetrics.seatY` through `make_widget_assets.swift`
        // across the union bounds of all four frames so pose transitions never shift vertically.
        switch companion {
        case .mochi:  0.2313
        case .pip:    0.3039
        case .pebble: 0.2316
        case .jun:    0.2977
        case .bean:   0.1370
        case .maple:  0.2358
        case .luna:   0.2845
        case .atlas:  0.0462
        case .wisp:   0.2277
        case .nova:   0.2697
        case .orbit:  0.2416
        case .comet:  0.2630
        case .maris:  0.2879
        case .wick:   0.2108
        case .cove:   0.2119
        }
    }

    func portrait(pose: CompanionPose) -> String {
        pose == .idle ? portraitAsset : "\(portraitAsset)-\(pose.rawValue)"
    }

    func avatar(pose: CompanionPose) -> String {
        "widget-avatar-\(portrait(pose: pose).dropFirst("widget-".count))"
    }

    static func forCompanion(_ companion: Companion) -> CompanionAccent {
        let portrait = "widget-\(companion.rawValue)"
        let seat = widgetSeatFromBottom(for: companion)
        switch companion {
        case .mochi:
            return CompanionAccent(
                primary: hex(0x426bd0),
                actionFill: hex(0x3354a8),
                tint: hex(0xeaf0ff),
                surfaceTop: hex(0xfdf7ee),
                surfaceBottom: hex(0xf5e7d2),
                surfaceDarkTop: hex(0x192336),
                surfaceDarkBottom: hex(0x111826),
                deskLedgeLight: hex(0xe2c7a2),
                deskLedgeDark: hex(0x2d3d59),
                deskLipLight: hex(0xc7a379),
                deskLipDark: hex(0x1d283d),
                widgetSeatFromBottom: seat,
                inkLight: hex(0x24344f),
                clockTopStart: hex(0x34567d),
                clockTopEnd: hex(0x233b5d),
                clockBottomStart: hex(0x294363),
                clockBottomEnd: hex(0x395d83),
                clockBase: hex(0x192e4b),
                clockSeam: hex(0x10213a),
                clockEdge: hex(0x13263f),
                clockHinge: hex(0x8bbcd4),
                clockSeparator: hex(0x536e91),
                clockDigit: hex(0xeef9ff),
                clockIsLight: false,
                portraitAsset: portrait,
                symbol: "leaf.fill"
            )
        case .pip:
            return CompanionAccent(
                primary: hex(0xa9502e),
                actionFill: hex(0x8f4022),
                tint: hex(0xfff0e5),
                surfaceTop: hex(0xfff5e4),
                surfaceBottom: hex(0xf9dfb8),
                surfaceDarkTop: hex(0x261d1a),
                surfaceDarkBottom: hex(0x191311),
                deskLedgeLight: hex(0xe3b884),
                deskLedgeDark: hex(0x463127),
                deskLipLight: hex(0xc5925d),
                deskLipDark: hex(0x2d1f18),
                widgetSeatFromBottom: seat,
                inkLight: hex(0x3d241b),
                clockTopStart: hex(0x714c38),
                clockTopEnd: hex(0x4b3028),
                clockBottomStart: hex(0x58382c),
                clockBottomEnd: hex(0x78523d),
                clockBase: hex(0x3c251e),
                clockSeam: hex(0x342018),
                clockEdge: hex(0x321d18),
                clockHinge: hex(0xd7a464),
                clockSeparator: hex(0x946747),
                clockDigit: hex(0xfff0d5),
                clockIsLight: false,
                portraitAsset: portrait,
                symbol: "bird.fill"
            )
        case .pebble:
            return CompanionAccent(
                primary: hex(0x346b7d),
                actionFill: hex(0x275766),
                tint: hex(0xe6f2f5),
                surfaceTop: hex(0xfcf5eb),
                surfaceBottom: hex(0xf3e0c9),
                surfaceDarkTop: hex(0x172330),
                surfaceDarkBottom: hex(0x101822),
                deskLedgeLight: hex(0xdcc09f),
                deskLedgeDark: hex(0x293f52),
                deskLipLight: hex(0xbd9b76),
                deskLipDark: hex(0x192938),
                widgetSeatFromBottom: seat,
                inkLight: hex(0x213647),
                clockTopStart: hex(0x34567d),
                clockTopEnd: hex(0x233b5d),
                clockBottomStart: hex(0x294363),
                clockBottomEnd: hex(0x395d83),
                clockBase: hex(0x192e4b),
                clockSeam: hex(0x10213a),
                clockEdge: hex(0x13263f),
                clockHinge: hex(0x8bbcd4),
                clockSeparator: hex(0x536e91),
                clockDigit: hex(0xeef9ff),
                clockIsLight: false,
                portraitAsset: portrait,
                symbol: "drop.fill"
            )
        case .jun, .bean, .maple:
            let symbol = companion == .jun ? "book.closed.fill" : (companion == .bean ? "cup.and.saucer.fill" : "flame.fill")
            return CompanionAccent(
                primary: hex(0x9a583d),
                actionFill: hex(0x87482f),
                tint: hex(0xffeee0),
                surfaceTop: hex(0xfff4e6),
                surfaceBottom: hex(0xf6dac0),
                surfaceDarkTop: hex(0x271e20),
                surfaceDarkBottom: hex(0x1a1416),
                deskLedgeLight: hex(0xdfb690),
                deskLedgeDark: hex(0x463436),
                deskLipLight: hex(0xc19069),
                deskLipDark: hex(0x2c2022),
                widgetSeatFromBottom: seat,
                inkLight: hex(0x3a2521),
                clockTopStart: hex(0x604744),
                clockTopEnd: hex(0x382e32),
                clockBottomStart: hex(0x493739),
                clockBottomEnd: hex(0x68504b),
                clockBase: hex(0x30262c),
                clockSeam: hex(0x262333),
                clockEdge: hex(0x262333),
                clockHinge: hex(0xe4b27d),
                clockSeparator: hex(0x946b52),
                clockDigit: hex(0xffecd0),
                clockIsLight: false,
                portraitAsset: portrait,
                symbol: symbol
            )
        case .luna, .atlas, .wisp:
            let symbol = companion == .luna ? "moon.stars.fill" : (companion == .atlas ? "books.vertical.fill" : "sparkles")
            return CompanionAccent(
                primary: hex(0x7a58ae),
                actionFill: hex(0x644397),
                tint: hex(0xf2ebfd),
                surfaceTop: hex(0xfbf3f7),
                surfaceBottom: hex(0xeee0f4),
                surfaceDarkTop: hex(0x211b31),
                surfaceDarkBottom: hex(0x151122),
                deskLedgeLight: hex(0xd7c1e3),
                deskLedgeDark: hex(0x3c3156),
                deskLipLight: hex(0xb89cc9),
                deskLipDark: hex(0x271f3b),
                widgetSeatFromBottom: seat,
                inkLight: hex(0x392b50),
                clockTopStart: hex(0xfaf7ff),
                clockTopEnd: hex(0xddd2ee),
                clockBottomStart: hex(0xe8ddf4),
                clockBottomEnd: hex(0xf8f3ff),
                clockBase: hex(0xc7b7dc),
                clockSeam: hex(0xbcaaca),
                clockEdge: hex(0xaa98c2),
                clockHinge: hex(0x9a84b2),
                clockSeparator: hex(0x806c97),
                clockDigit: hex(0x493760),
                clockIsLight: true,
                portraitAsset: portrait,
                symbol: symbol
            )
        case .maris, .wick, .cove:
            let symbol = companion == .maris ? "sunrise.fill" : (companion == .wick ? "map.fill" : "water.waves")
            return CompanionAccent(
                primary: hex(0x186659),
                actionFill: hex(0x15594e),
                tint: hex(0xffefdf),
                surfaceTop: hex(0xfff4e4),
                surfaceBottom: hex(0xf6d4b8),
                surfaceDarkTop: hex(0x192e30),
                surfaceDarkBottom: hex(0x102325),
                deskLedgeLight: hex(0x87baae),
                deskLedgeDark: hex(0x254d48),
                deskLipLight: hex(0x549689),
                deskLipDark: hex(0x183b37),
                widgetSeatFromBottom: seat,
                inkLight: hex(0x193d38),
                clockTopStart: hex(0x29675e),
                clockTopEnd: hex(0x16433f),
                clockBottomStart: hex(0x20524c),
                clockBottomEnd: hex(0x36796c),
                clockBase: hex(0x143b36),
                clockSeam: hex(0x103632),
                clockEdge: hex(0x103632),
                clockHinge: hex(0xffbf87),
                clockSeparator: hex(0x457e70),
                clockDigit: hex(0xfff4dc),
                clockIsLight: false,
                portraitAsset: portrait,
                symbol: symbol
            )
        case .nova, .orbit, .comet:
            let symbol = companion == .nova ? "star.fill" : (companion == .orbit ? "globe.americas.fill" : "sparkle")
            return CompanionAccent(
                primary: hex(0x286f76),
                actionFill: hex(0x1e5c63),
                tint: hex(0xe0f3f2),
                surfaceTop: hex(0xfaf4e8),
                surfaceBottom: hex(0xe5edea),
                surfaceDarkTop: hex(0x13242e),
                surfaceDarkBottom: hex(0x0c171f),
                deskLedgeLight: hex(0xc0d6d2),
                deskLedgeDark: hex(0x234252),
                deskLipLight: hex(0x9ab8b4),
                deskLipDark: hex(0x152b36),
                widgetSeatFromBottom: seat,
                inkLight: hex(0x17353d),
                clockTopStart: hex(0x2b5966),
                clockTopEnd: hex(0x173a49),
                clockBottomStart: hex(0x204b58),
                clockBottomEnd: hex(0x326c76),
                clockBase: hex(0x142f3d),
                clockSeam: hex(0x102d3b),
                clockEdge: hex(0x102d3b),
                clockHinge: hex(0x9cddd4),
                clockSeparator: hex(0x568c95),
                clockDigit: hex(0xecfffa),
                clockIsLight: false,
                portraitAsset: portrait,
                symbol: symbol
            )
        }
    }
}

#if canImport(ActivityKit)
struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let phase: SessionPhase
        let status: SessionStatus
        let companion: Companion
        let deadline: Date?
        let remainingSeconds: Int
        let duration: TimeInterval
        let completedInCycle: Int
        var sessionID: UUID? = nil

        var isRunning: Bool { status == .running && deadline != nil }

        func effectiveDeadline(at now: Date) -> Date? {
            guard isRunning, let deadline else { return nil }
            return min(deadline, now.addingTimeInterval(Double(max(0, remainingSeconds))))
        }

        func isExpired(at now: Date, isStale: Bool) -> Bool {
            guard status == .running else { return false }
            if isStale { return true }
            if let deadline = effectiveDeadline(at: now), deadline <= now { return true }
            return false
        }

        func effectiveIsRunning(at now: Date, isStale: Bool) -> Bool {
            isRunning && !isExpired(at: now, isStale: isStale)
        }

        func effectiveIsActive(at now: Date, isStale: Bool) -> Bool {
            effectiveIsRunning(at: now, isStale: isStale) || status == .preparing
        }

        var progress: Double {
            guard duration > 0 else { return 0 }
            return min(1, max(0, 1 - Double(remainingSeconds) / duration))
        }

        func effectiveProgress(at now: Date, isStale: Bool) -> Double {
            if status == .complete || isExpired(at: now, isStale: isStale) { return 1 }
            guard duration > 0 else { return 0 }
            if let deadline = effectiveDeadline(at: now) {
                let remaining = max(0, deadline.timeIntervalSince(now))
                return min(1, max(0, 1 - remaining / duration))
            }
            return progress
        }

        var phaseLabel: String {
            if status == .complete {
                return phase == .focus ? L10n.text("Focus complete") : L10n.text("Break complete")
            }
            return phase.title
        }

        func effectivePhaseLabel(at now: Date, isStale: Bool) -> String {
            if status == .complete || isExpired(at: now, isStale: isStale) {
                return phase == .focus ? L10n.text("Focus complete") : L10n.text("Break complete")
            }
            return phase.title
        }

        var formattedRemaining: String {
            let mins = max(0, remainingSeconds) / 60
            let secs = max(0, remainingSeconds) % 60
            return String(format: "%02d:%02d", mins, secs)
        }

        func effectiveFormattedRemaining(at now: Date, isStale: Bool) -> String {
            if status == .complete || isExpired(at: now, isStale: isStale) {
                return "00:00"
            }
            return formattedRemaining
        }

        static func from(state: StudyState, companion: Companion) -> ContentState {
            ContentState(
                phase: state.session.phase,
                status: state.session.status,
                companion: companion,
                deadline: state.session.deadline,
                remainingSeconds: Int(ceil(state.session.remaining)),
                duration: state.session.duration,
                completedInCycle: state.completedInCycle,
                sessionID: state.session.id
            )
        }
    }

    let startedAt: Date
}
#endif
