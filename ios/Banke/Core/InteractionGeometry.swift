import Foundation
import CoreGraphics

/// Four purpose-composed formats, also chosen by window shape in iPad multitasking.
enum DeviceRoomFormat: String, CaseIterable {
    case phone = "phone"
    case phoneLandscape = "phone-landscape"
    case padPortrait = "pad-portrait"
    case padLandscape = "pad-landscape"

    var isLandscape: Bool { self == .phoneLandscape || self == .padLandscape }
    static func resolve(size: CGSize, isPad: Bool) -> Self {
        let ratio = size.width / max(1, size.height)
        if ratio > 1 { return ratio > 1.75 ? .phoneLandscape : .padLandscape }
        return isPad && ratio >= 0.6 ? .padPortrait : .phone
    }
    // Reuse the painted Duo rooms; crop the architecture, never the ledge.
    func asset(room: DuoRoom) -> String { room.asset }
    var aspect: CGFloat { 1.5 }
    func imageFrame(size: CGSize, ledgeY: CGFloat, room: DuoRoom, characterX: CGFloat) -> CGRect {
        let height = max(size.width * (isLandscape ? 1.3 : 1) / aspect,
                         max(0, ledgeY) / room.perchFraction)
        let width = height * aspect
        // Keep the clear center of the original painting behind the companion.
        let x = min(0, max(size.width - width, characterX - width * (isLandscape ? 0.4 : 0.5)))
        return CGRect(x: x, y: ledgeY - height * room.perchFraction, width: width, height: height)
    }

}

/// Register the bottom of each illustrated ledge to the fold, filling behind the header.
struct TabletopSceneLayout {
    let hingeY: CGFloat
    let sceneHeight: CGFloat
    let timerTop: CGFloat
    let timerHeight: CGFloat

    init(size: CGSize, division: CGRect, companion: Companion = .mochi) {
        let resolvedHingeY = min(size.height, max(0, division.midY))
        hingeY = resolvedHingeY
        let artBottom = Companion.tabletopCompanions.map {
            Self.artFrame(companion: $0, width: size.width, hingeY: resolvedHingeY).maxY
        }.max() ?? hingeY
        sceneHeight = min(size.height, max(division.maxY, artBottom + 12))
        // A fixed lower-pane composition: feet can sit behind the glass, but
        // selecting a taller character must never move or resize the clock.
        let lowerHeight = max(0, size.height - division.maxY)
        timerTop = min(size.height, division.maxY + min(32, lowerHeight * 0.08))
        timerHeight = max(0, size.height - timerTop)
    }

    func clockHeight(width: CGFloat) -> CGFloat {
        let cardWidth = min(900, max(0, width - 40))
        let widthLimit = max(96, (cardWidth - 40 - 42) * 96 / 304)
        // Reserve the phase label, controls, progress bar, padding and gaps.
        // On shallow panes or at accessibility sizes, the panel scrolls from its top.
        return max(96, min(widthLimit, timerHeight - 184))
    }

    static func ledgeFraction(_ companion: Companion) -> CGFloat {
        companion.duoRoom.ledgeFraction
    }

    static func artFrame(companion: Companion, width: CGFloat, hingeY: CGFloat) -> CGRect {
        let fraction = ledgeFraction(companion)
        let upperCoverage: CGFloat = max(0, hingeY) / fraction
        let height: CGFloat = max(0, max(width / 1.5, upperCoverage))
        let artWidth: CGFloat = height * 1.5
        let origin = CGPoint(x: (width - artWidth) / 2, y: hingeY - height * fraction)
        return CGRect(origin: origin, size: CGSize(width: artWidth, height: height))
    }
}

/// The web cylinder uses a 120° orbit with a gentler 54° turn of each portrait.
struct CarouselFrame: Equatable {
    let x: Double
    let scale: Double
    let yaw: Double
    let opacity: Double
    let depth: Double
    init(offset: Double) {
        let angle = offset * 2 * Double.pi / 3
        depth = cos(angle)
        x = sin(angle) * 0.3
        scale = 1 / (1 - (depth - 1) * 0.48)
        yaw = offset * 54
        opacity = abs(offset) > 1.5 ? 0 : min(1, max(0, (depth + 0.25) / 0.75))
    }
}

enum InteractionGeometry {
    static func carouselDirection(x: Double, y: Double, predictedX: Double, width: Double) -> Int {
        guard abs(x) > abs(y) * 1.3 else { return 0 }
        let threshold = max(48, min(90, width * 0.14))
        let flick = abs(x) >= 32 && abs(predictedX) > threshold * 1.5 && predictedX.sign == x.sign
        return abs(x) >= threshold || flick ? (x < 0 ? 1 : -1) : 0
    }
    static func resetFraction(translation: Double, travel: Double) -> Double {
        travel > 0 ? min(1, max(0, translation / travel)) : 0
    }
    static func shouldReset(fraction: Double, cancelled: Bool = false) -> Bool {
        !cancelled && fraction >= 0.88
    }
}

/// Scene registration is kept with the asset identity so every layout uses the same landmarks.
struct TabletopArt {
    let asset: String
    let ledgeFraction: CGFloat
    let mouth: CGPoint
}

enum DuoRoom: String, CaseIterable {
    case window, study, river, cafe, academy, orbit, harbor
    var asset: String { "duo-room-\(rawValue)" }
    /// Front of the seat surface, distinct from the bottom edge used by Duo's hinge.
    var perchFraction: CGFloat { landmarks.front / 1024 }
    var ledgeFraction: CGFloat { landmarks.bottom / 1024 }

    /// Shelf front and lower lip in the 1536×1024 source paintings.
    private var landmarks: (front: CGFloat, bottom: CGFloat) {
        switch self {
        case .window: (662, 730)
        case .study: (685, 765)
        case .river: (657, 723)
        case .cafe: (656, 716)
        case .academy: (678, 748)
        case .orbit: (666, 763)
        case .harbor: (658, 754)
        }
    }
}

extension Companion {
    var duoRoom: DuoRoom {
        switch self {
        case .mochi: .window
        case .pip: .study
        case .pebble: .river
        case .jun, .bean, .maple: .cafe
        case .luna, .atlas, .wisp: .academy
        case .nova, .orbit, .comet: .orbit
        case .maris, .wick, .cove: .harbor
        }
    }
    var duoSprite: String { "duo-sprite-\(rawValue)" }
}

extension Companion {
    static var tabletopCompanions: [Companion] { allCases.filter { $0.tabletopArt != nil } }
    var tabletopArt: TabletopArt? {
        let mouth: CGPoint
        switch self {
        case .mochi: mouth = CGPoint(x: 0.53, y: 0.45)
        case .pip: mouth = CGPoint(x: 0.52, y: 0.36)
        case .pebble: mouth = CGPoint(x: 0.47, y: 0.38)
        case .maple: mouth = CGPoint(x: 0.54, y: 0.36)
        case .wisp: mouth = CGPoint(x: 0.53, y: 0.42)
        case .comet: mouth = CGPoint(x: 0.51, y: 0.43)
        case .jun: mouth = CGPoint(x: 0.52, y: 0.405)
        case .bean: mouth = CGPoint(x: 0.54, y: 0.385)
        case .luna: mouth = CGPoint(x: 0.53, y: 0.395)
        case .atlas: mouth = CGPoint(x: 0.55, y: 0.345)
        case .nova: mouth = CGPoint(x: 0.52, y: 0.375)
        case .maris, .wick, .cove: mouth = CompanionSpriteRegistration(self).mouth
        case .orbit: mouth = CGPoint(x: 0.53, y: 0.45)
        }
        return TabletopArt(asset: duoRoom.asset, ledgeFraction: duoRoom.ledgeFraction, mouth: mouth)
    }
}

/// Fit the header beside the Duo status controls, otherwise retain the safe-area row.
struct TabletopHeaderLayout {
    let frame: CGRect

    init(width: CGFloat, topInset: CGFloat, headerHeight: CGFloat,
         occlusions: [CGRect], division: CGRect? = nil, allowsInline: Bool = true) {
        // Duo rotates the status area between a horizontal capsule and a
        // vertical rail. The rail can be outside the rectangular safe area.
        let statusArea = occlusions.filter {
            ($0.midX > width * 0.6 || $0.midX < width * 0.4)
                && $0.minY >= -1 && $0.maxY <= 210
                && $0.width >= 44 && $0.height > 0
        }.max { $0.width * $0.height < $1.width * $1.height }
        let controlHeight = statusArea?.height ?? 52
        let height = allowsInline ? (controlHeight <= 60 ? max(44, controlHeight) : 52) : max(56, headerHeight)
        let margin: CGFloat = width < 600 ? 16 : 24
        var fallbackOriginX = margin
        var fallbackWidth = max(0, min(620, width - 2 * margin))
        if let division, division.height > division.width {
            // Keep fallback strictly within the widest pane so a vertical Book
            // fold never splits the glass header at AX or narrow widths.
            let leftWidth = max(0, division.minX - 8 - margin)
            let rightStart = division.maxX + 8
            let rightWidth = max(0, width - margin - rightStart)
            if rightWidth > leftWidth {
                fallbackOriginX = rightStart
                fallbackWidth = min(620, rightWidth)
            } else {
                fallbackOriginX = margin
                fallbackWidth = min(620, leftWidth)
            }
        }
        var fallback = CGRect(x: fallbackOriginX, y: max(12, topInset + 6),
                              width: fallbackWidth, height: height)
        for rect in occlusions.sorted(by: { $0.minY < $1.minY }) where rect.intersects(fallback) {
            fallback.origin.y = rect.maxY + 12
        }
        guard allowsInline, topInset >= 44 || statusArea != nil else { frame = fallback; return }
        let centerY: CGFloat
        if let statusArea {
            if statusArea.height <= 60 {
                centerY = statusArea.midY
            } else if statusArea.height > statusArea.width {
                // A vertical rail includes the camera and status controls. Place
                // our bar at the top beside the rail, not beside its lower clock.
                centerY = max(16, statusArea.minY + 16) + height / 2
            } else {
                centerY = statusArea.maxY - 34
            }
        } else {
            centerY = max(40, topInset - 28)
        }
        let y = max(16, centerY - height / 2)
        let band = CGRect(x: margin, y: y, width: max(0, width - 2 * margin), height: height)
        var obstacles = occlusions
        if let division, division.height > division.width { obstacles.append(division) }
        if statusArea == nil {
            obstacles.append(CGRect(x: max(0, width - 164), y: 0, width: 164,
                                    height: max(topInset, band.maxY)))
        }
        let blocked = obstacles.filter { $0.intersects(band) }.sorted { $0.minX < $1.minX }
        var left = band.minX
        var gaps: [CGRect] = []
        for rect in blocked {
            let right = min(band.maxX, rect.minX - 8)
            if right > left { gaps.append(CGRect(x: left, y: y, width: right - left, height: height)) }
            left = max(left, rect.maxX + 8)
        }
        if left < band.maxX { gaps.append(CGRect(x: left, y: y, width: band.maxX - left, height: height)) }
        if var gap = gaps.first(where: { $0.width >= 300 }) {
            gap.size.width = min(620, gap.width)
            frame = gap
        } else {
            frame = fallback
        }
    }
}

/// All live layouts differ only in their shelf coordinate and available stage.
enum CompanionArtworkLayout {
    case seated(hingeY: CGFloat)
    case perched(y: CGFloat)

    func frame(companion: Companion, width: CGFloat, height: CGFloat,
               viewport: CGSize? = nil, minimumY: CGFloat = 0) -> CGRect {
        let shelf: CGFloat
        switch self {
        case .seated(let hinge):
            let room = companion.duoRoom
            let painting = room.hingeFrame(width: width, hingeY: hinge)
            shelf = painting.minY + painting.height * room.perchFraction
        case .perched(let y): shelf = y
        }
        return ShelfComposition(viewport: viewport ?? CGSize(width: width, height: height),
            stage: CGSize(width: width, height: height), shelfY: shelf,
            minimumY: minimumY, maximumY: height + 32).frame(companion: companion)
    }
}

struct CompanionSpriteRegistration {
    let seat: CGFloat
    let mouth: CGPoint

    init(_ companion: Companion, pose: CompanionPose = .idle) {
        seat = ShelfCharacterMetrics(companion).seatY
        // Measured on 180×120 previews in row-major sheet order.
        let points: [(CGFloat, CGFloat)] = switch companion {
        case .mochi: [(108, 46), (111, 57), (100, 56), (110, 51)]
        case .pip: [(100, 40), (99, 44), (100, 41), (100, 41)]
        case .pebble: [(78, 39), (76, 47), (76, 37), (77, 38)]
        case .jun: [(94, 42), (94, 46), (94, 42), (93, 41)]
        case .bean: [(110, 45), (111, 54), (109, 46), (111, 51)]
        case .maple: [(110, 39), (111, 45), (111, 38), (110, 40)]
        case .luna: [(95, 40), (96, 44), (96, 42), (95, 40)]
        case .atlas: [(104, 37), (102, 43), (104, 37), (102, 35)]
        case .wisp: [(99, 48), (99, 52), (98, 50), (97, 47)]
        case .nova: [(91, 41), (94, 46), (92, 41), (92, 40)]
        case .orbit: [(96, 54), (96, 55), (96, 54), (96, 54)]
        case .maris: [(93, 37), (93, 42), (94, 39), (92, 36)]
        case .wick: [(108, 37), (105, 43), (108, 44), (104, 34)]
        case .cove: [(107, 39), (106, 48), (106, 54), (108, 43)]
        case .comet: [(96, 50), (96, 54), (96, 50), (96, 49)]
        }
        let (x, y) = points[pose.frameIndex]
        mouth = CGPoint(x: x / 180, y: y / 120)
    }
}

/// One frame contains all poses so the character stays seated during transitions.
enum DeviceRoomSprite {
    static func bounds(companion: Companion, pose: CompanionPose) -> CGRect {
        allBounds(companion)[pose.frameIndex]
    }

    static func unionBounds(_ companion: Companion) -> CGRect {
        allBounds(companion).reduce(CGRect.null) { $0.union($1) }
    }

    static func perchedFrame(companion: Companion, width: CGFloat, height: CGFloat, ledgeY: CGFloat,
                             horizontalInset: CGFloat = 44, topInset: CGFloat = 24,
                             bottomInset: CGFloat = 8) -> CGRect {
        ShelfComposition(viewport: CGSize(width: width, height: height),
            stage: CGSize(width: width, height: height), shelfY: ledgeY,
            minimumY: topInset, maximumY: height - bottomInset,
            horizontalInset: horizontalInset, preferredHorizontalInset: horizontalInset).frame(companion: companion)
    }
    static func frame(companion: Companion, width: CGFloat, floorY: CGFloat) -> CGRect {
        let union = unionBounds(companion)
        let aspect: CGFloat = 1.5
        let h = min(500, max(64, width - 88) / (aspect * union.width), max(64, floorY - 24) / union.height)
        let w = h * aspect
        return CGRect(x: width / 2 - union.midX * w,
                      y: floorY - union.maxY * h, width: w, height: h)
    }
    // Pixel bounds from Design/DuoLayers/manifest.json, in CompanionPose order.
    private static func allBounds(_ companion: Companion) -> [CGRect] {
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x / 900, y: y / 600, width: w / 900, height: h / 600)
        }
        switch companion {
        case .mochi: return [rect(194, 15, 490, 578), rect(198, 15, 490, 578), rect(178, 15, 506, 578), rect(215, 15, 467, 576)]
        case .pip: return [rect(301, 5, 298, 570), rect(303, 5, 307, 570), rect(297, 5, 301, 570), rect(298, 5, 306, 570)]
        case .pebble: return [rect(232, 19, 449, 560), rect(224, 19, 453, 560), rect(235, 19, 444, 560), rect(225, 19, 454, 560)]
        case .jun: return [rect(301, 18, 306, 555), rect(315, 18, 246, 555), rect(304, 18, 255, 555), rect(292, 18, 316, 555)]
        case .bean: return [rect(241, 28, 422, 515), rect(249, 28, 437, 564), rect(242, 28, 414, 515), rect(240, 28, 427, 513)]
        case .maple: return [rect(234, 12, 431, 567), rect(234, 12, 433, 567), rect(233, 12, 433, 567), rect(233, 12, 431, 567)]
        case .luna: return [rect(287, 16, 325, 557), rect(286, 16, 326, 557), rect(287, 16, 325, 557), rect(283, 16, 367, 557)]
        case .atlas: return [rect(276, 24, 347, 536), rect(271, 24, 351, 536), rect(270, 24, 355, 536), rect(229, 24, 444, 536)]
        case .wisp: return [rect(261, 45, 387, 485), rect(260, 45, 386, 485), rect(265, 45, 372, 485), rect(263, 45, 380, 485)]
        case .nova: return [rect(267, 16, 429, 560), rect(275, 16, 444, 560), rect(269, 16, 432, 560), rect(265, 16, 450, 560)]
        case .orbit: return [rect(300, 24, 290, 540), rect(298, 24, 303, 540), rect(302, 24, 289, 540), rect(260, 24, 375, 540)]
        case .maris: return [rect(298, 21, 281, 553), rect(299, 21, 278, 553), rect(290, 21, 289, 553), rect(286, 21, 337, 553)]
        case .wick: return [rect(224, 31, 420, 540), rect(224, 31, 456, 540), rect(223, 31, 425, 540), rect(214, 31, 486, 540)]
        case .cove: return [rect(233, 49, 427, 526), rect(237, 49, 440, 526), rect(235, 63, 409, 512), rect(243, 19, 411, 556)]
        case .comet: return [rect(314, 23, 273, 557), rect(312, 23, 276, 557), rect(315, 23, 272, 557), rect(315, 23, 273, 557)]
        }
    }
}

/// The room and character renderer consume the same painted shelf landmark.
extension DuoRoom {
    func hingeFrame(width: CGFloat, hingeY: CGFloat) -> CGRect {
        let height = max(width / 1.5, hingeY / ledgeFraction)
        return CGRect(x: (width - height * 1.5) / 2,
                      y: hingeY - height * ledgeFraction, width: height * 1.5, height: height)
    }
}

/// One intrinsic calibration per character, shared by every screen and expression.
/// Seat is measured in sprite-cell coordinates. Optical weight controls scene
/// occupancy; comfortable height prevents large windows inflating the pet endlessly.
/// Fitted against the approved references in Verification/ShelfCalibration.
struct ShelfCharacterMetrics {
    let seatY: CGFloat
    let opticalWeight: CGFloat
    let comfortableHeight: CGFloat
    init(_ companion: Companion) {
        (seatY, opticalWeight, comfortableHeight) = switch companion {
        case .mochi: (0.77, 0.74, 360)
        case .pip: (0.6922, 1.0, 512)
        case .pebble: (0.7645, 0.81, 410)
        case .jun: (0.6871, 1.02, 528)
        case .bean: (0.8737, 0.88, 375)
        case .maple: (0.7652, 0.95, 420)
        case .luna: (0.7, 1.02, 500)
        case .atlas: (0.93, 0.955, 380)
        case .wisp: (0.7133, 0.94, 490)
        case .nova: (0.7192, 1.07, 540)
        case .orbit: (0.7369, 0.9, 480)
        case .comet: (0.7342, 0.96, 486)
        case .maris: (0.70, 1.02, 520)
        case .wick: (0.78, 0.83, 398)
        case .cove: (0.78, 0.82, 393)
        }
    }
}

extension Companion {
    /// Maximum visible height relative to the human in the same group.
    /// Include ears, antennae and held items so no pose outgrows its group.
    var shelfScaleLimit: (human: Companion, fraction: CGFloat)? {
        switch self {
        case .pip, .jun, .luna, .nova, .maris: nil
        case .mochi: (.pip, 0.71)
        case .pebble: (.pip, 0.78)
        case .bean: (.jun, 0.74)
        case .maple: (.jun, 0.83)
        case .atlas: (.luna, 0.75)
        case .wisp: (.luna, 0.84)
        case .orbit: (.nova, 0.85)
        case .comet: (.nova, 0.89)
        case .wick, .cove: (.maris, 0.75)
        }
    }
}

/// Two continuous compositions (stacked / side-by-side), not device model tables.
/// Sizing depends on the actual window and artwork stage; registration is exact:
/// frame.minY + seatY * frame.height == shelfY, including after a poke.
struct ShelfComposition {
    let viewport: CGSize
    let stage: CGSize
    let shelfY: CGFloat
    var minimumY: CGFloat = 0
    var maximumY: CGFloat? = nil
    var horizontalInset: CGFloat = 12
    var preferredHorizontalInset: CGFloat = 44

    func frame(companion: Companion) -> CGRect {
        let bounds = DeviceRoomSprite.unionBounds(companion)
        var height = fittedHeight(companion, bounds: bounds)
        // Apply the group proportions after fitting. A low header or narrow
        // column can shrink the human more than the smaller companions.
        if let limit = companion.shelfScaleLimit {
            let humanBounds = DeviceRoomSprite.unionBounds(limit.human)
            let humanHeight = fittedHeight(limit.human, bounds: humanBounds) * humanBounds.height
            height = min(height, humanHeight * limit.fraction / bounds.height)
        }
        let width = height * 1.5
        let seat = ShelfCharacterMetrics(companion).seatY
        return CGRect(x: stage.width / 2 - bounds.midX * width,
                      y: shelfY - seat * height, width: width, height: height)
    }

    private func fittedHeight(_ companion: Companion, bounds: CGRect) -> CGFloat {
        let metrics = ShelfCharacterMetrics(companion)
        let aspect: CGFloat = 1.5
        let shortEdge = max(1, min(viewport.width, viewport.height))
        let ratio = max(viewport.width, viewport.height) / shortEdge
        // Window shape changes available head/leg room, never the character's
        // intrinsic proportions. Smooth blending avoids device-family thresholds
        // and size jumps during window resizing.
        let t = min(1, max(0, (ratio - 1.7) / 0.3))
        let narrow = t * t * (3 - 2 * t)
        let landscape = viewport.width > viewport.height
        let seatedBody = max(0.01, metrics.seatY - bounds.minY)
        let hangingLegs = max(0.01, bounds.maxY - metrics.seatY)
        let normalHeadroom = max(1, shelfY - 24)
        let airyHeadroom = landscape ? normalHeadroom : max(normalHeadroom, stage.height * 0.96)
        let headroom = normalHeadroom * narrow + airyHeadroom * (1 - narrow)
        let normalLegroom = max(1, stage.height - 8 - shelfY)
        let legroom = normalLegroom * narrow + max(normalLegroom, stage.height * 0.5) * (1 - narrow)
        let widthBudget = max(1, stage.width - preferredHorizontalInset * 2) / (aspect * bounds.width)
        let naturalHeight = min(widthBudget, headroom / seatedBody, legroom / hangingLegs)
        let weight = metrics.opticalWeight
        let comfort = metrics.comfortableHeight * min(1.4, pow(shortEdge / 834, 0.4))
        // Physical fit takes precedence at tiny sizes and large accessibility
        // text: keep all poses visible without moving the seat off shelf.
        let fit = min(max(1, stage.width - horizontalInset * 2) / (aspect * bounds.width),
                      max(1, shelfY - minimumY) / seatedBody,
                      max(1, (maximumY ?? stage.height) - shelfY) / hangingLegs)
        return max(1, min(naturalHeight * weight, comfort, fit))
    }
}

/// Shared geometry for the Duo stacked canvas, independent of its character.
enum ShelfSceneLayout {
    static func duoPortraitHeight(size: CGSize, availableHeight: CGFloat) -> CGFloat {
        let dense = size.width < 600
        let clockHeight = min(dense ? 112.0 : 160.0, max(76, (size.width - 110) * 96 / 304))
        return max(140, min(450, availableHeight - clockHeight - (dense ? 156 : 184)))
    }
}
