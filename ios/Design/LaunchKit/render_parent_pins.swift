// Compile & run from ios/ directory:
// swiftc -O -module-cache-path /tmp/swift-modcache Banke/Core/*.swift Design/LaunchKit/render_parent_pins.swift -o /tmp/render-parent-pins && /tmp/render-parent-pins
import AppKit
import CoreImage
import CoreText
import Foundation

private let iosRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let imgDir = iosRoot.appendingPathComponent("Design/LaunchKit/images")
private let catalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")

// MARK: - Helpers

private func color(_ hex: Int, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 255) / 255,
        green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255,
        alpha: alpha
    )
}

private func serifFont(_ size: CGFloat, weight: NSFont.Weight = .bold) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let desc = base.fontDescriptor.withDesign(.serif) {
        return NSFont(descriptor: desc, size: size) ?? NSFont(name: "Georgia-Bold", size: size) ?? base
    }
    return NSFont(name: "Georgia-Bold", size: size) ?? base
}

private func sansFont(_ size: CGFloat, weight: NSFont.Weight = .bold) -> NSFont {
    if weight == .bold, let m = NSFont(name: "Manrope-Bold", size: size) { return m }
    return NSFont.systemFont(ofSize: size, weight: weight)
}

private func roundedFont(_ size: CGFloat, weight: NSFont.Weight = .bold) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let desc = base.fontDescriptor.withDesign(.rounded) {
        return NSFont(descriptor: desc, size: size) ?? base
    }
    return base
}

private var imageCache: [String: CGImage] = [:]

private func loadImage(_ url: URL) -> CGImage {
    if let cached = imageCache[url.path] { return cached }
    guard let img = NSImage(contentsOf: url),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fatalError("Missing image: \(url.path)")
    }
    imageCache[url.path] = cg
    return cg
}

private func asset(_ name: String, _ file: String) -> CGImage {
    loadImage(catalog.appendingPathComponent("\(name).imageset/\(file).png"))
}

private func poseCell(_ companion: Companion, pose: CompanionPose) -> CGImage {
    let key = "pose:\(companion.rawValue):\(pose.rawValue)"
    if let cached = imageCache[key] { return cached }
    let sheet = asset(companion.duoSprite, "poses")
    let cw = sheet.width / 2, ch = sheet.height / 2
    let cell = sheet.cropping(to: CGRect(x: (pose.frameIndex % 2) * cw, y: (pose.frameIndex / 2) * ch, width: cw, height: ch))!
    imageCache[key] = cell
    return cell
}

private func makeContext(width: Int, height: Int) -> CGContext {
    CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

private func savePNG(_ filename: String, width: Int, height: Int, draw: (CGContext, CGFloat, CGFloat) -> Void) throws {
    let ctx = makeContext(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    ctx.interpolationQuality = .high
    draw(ctx, CGFloat(width), CGFloat(height))
    NSGraphicsContext.restoreGraphicsState()
    let url = imgDir.appendingPathComponent(filename)
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    print("Wrote image \(url.lastPathComponent) (\(width)x\(height))")
    fflush(stdout)
}

// MARK: - Primitives

private func drawCenteredText(
    _ string: String,
    centerX: CGFloat,
    y: CGFloat,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0,
    maxWidth: CGFloat? = nil
) {
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    para.lineSpacing = font.pointSize * 0.14
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor,
        .kern: kern,
        .paragraphStyle: para
    ]
    let ns = string as NSString
    if let mw = maxWidth {
        let box = ns.boundingRect(with: CGSize(width: mw, height: 1000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs)
        ns.draw(in: CGRect(x: centerX - mw / 2, y: y - box.height / 2, width: mw, height: box.height + 8), withAttributes: attrs)
    } else {
        let sz = ns.size(withAttributes: attrs)
        ns.draw(at: CGPoint(x: centerX - sz.width / 2, y: y - sz.height / 2), withAttributes: attrs)
    }
}

private func drawLeftText(
    _ string: String,
    x: CGFloat,
    y: CGFloat,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0,
    maxWidth: CGFloat? = nil
) {
    let para = NSMutableParagraphStyle()
    para.alignment = .left
    para.lineSpacing = font.pointSize * 0.16
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor,
        .kern: kern,
        .paragraphStyle: para
    ]
    let ns = string as NSString
    if let mw = maxWidth {
        let box = ns.boundingRect(with: CGSize(width: mw, height: 400), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs)
        ns.draw(in: CGRect(x: x, y: y - box.height, width: mw, height: box.height + 6), withAttributes: attrs)
    } else {
        ns.draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
    }
}

private func drawSoftPill(
    _ ctx: CGContext,
    rect: CGRect,
    radius: CGFloat? = nil,
    fillHex: Int,
    fillAlpha: CGFloat = 0.94,
    strokeHex: Int? = 0xffffff,
    strokeAlpha: CGFloat = 0.80,
    shadowAlpha: CGFloat = 0.14
) {
    let r = radius ?? rect.height / 2
    let path = NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r)
    ctx.saveGState()
    if shadowAlpha > 0 {
        ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 22, color: color(0x16323a, alpha: shadowAlpha).cgColor)
    }
    color(fillHex, alpha: fillAlpha).setFill()
    path.fill()
    ctx.restoreGState()
    if let sh = strokeHex {
        color(sh, alpha: strokeAlpha).setStroke()
        path.lineWidth = 2
        path.stroke()
    }
}

private func drawRoomCrop(_ ctx: CGContext, room: DuoRoom, box: CGRect, radius: CGFloat = 0, panX: CGFloat = 0, seatRatio: CGFloat = 0.285) {
    ctx.saveGState()
    if radius > 0 {
        NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius).addClip()
    } else {
        ctx.clip(to: box)
    }
    let w = box.width, h = box.height
    let seat = box.minY + h * seatRatio
    let paintingH = max(w / 1.5, h * (1 - seatRatio) / room.perchFraction, h * seatRatio / (1 - room.perchFraction)) * 1.06
    let paintingW = paintingH * 1.5
    let left = box.midX - paintingW * 0.5 + panX
    let bottom = seat - paintingH * (1 - room.perchFraction)
    ctx.draw(asset(room.asset, "room"), in: CGRect(x: left, y: bottom, width: paintingW, height: paintingH))
    ctx.restoreGState()
}

private func drawSprite(
    _ ctx: CGContext,
    _ companion: Companion,
    pose: CompanionPose,
    centerX: CGFloat,
    seatY: CGFloat,
    stageH: CGFloat,
    scaleMul: CGFloat = 1.0
) {
    let cell = poseCell(companion, pose: pose)
    let metrics = ShelfCharacterMetrics(companion)
    let bounds = DeviceRoomSprite.unionBounds(companion)
    let spriteScale = stageH * metrics.comfortableHeight / 520.0 * scaleMul
    let drawW = 1.5 * spriteScale
    let drawH = spriteScale
    let x = centerX - drawW * bounds.midX
    let y = seatY - drawH * (1 - metrics.seatY)

    ctx.saveGState()
    let shW = drawW * bounds.width * 0.62, shH = spriteScale * 0.075
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let shGrad = CGGradient(colorsSpace: cs, colors: [color(0x132830, alpha: 0.30).cgColor, color(0x132830, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
    ctx.saveGState()
    ctx.translateBy(x: centerX, y: seatY)
    ctx.scaleBy(x: 1, y: shH / max(1, shW))
    ctx.drawRadialGradient(shGrad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: shW / 2, options: [])
    ctx.restoreGState()

    ctx.draw(cell, in: CGRect(x: x, y: y, width: drawW, height: drawH))
    ctx.restoreGState()
}

private struct ClockColors {
    let topStart: Int, topEnd: Int, botStart: Int, botEnd: Int, seam: Int, hinge: Int, digit: Int, sep: Int
    static let dawn   = ClockColors(topStart: 0x16433f, topEnd: 0x29675e, botStart: 0x20524c, botEnd: 0x36796c, seam: 0x103632, hinge: 0xffbf87, digit: 0xfff4dc, sep: 0x457e70)
    static let window = ClockColors(topStart: 0x233b5d, topEnd: 0x34567d, botStart: 0x294363, botEnd: 0x395d83, seam: 0x10213a, hinge: 0x8bbcd4, digit: 0xeef9ff, sep: 0x536e91)
}

private func drawFlipClock(
    _ ctx: CGContext,
    timeString: String,
    centerX: CGFloat,
    centerY: CGFloat,
    tileW: CGFloat,
    tileH: CGFloat,
    palette: ClockColors
) {
    let chars = Array(timeString)
    let gap = tileW * 0.13
    let colonW = tileW * 0.28
    let totalW = tileW * 4 + colonW + gap * 4
    var x = centerX - totalW / 2
    let y = centerY - tileH / 2
    let radius = tileW * 0.15

    for ch in chars {
        let s = String(ch)
        if s == ":" {
            let dot = tileW * 0.14
            let cx = x + colonW / 2
            color(palette.sep).setFill()
            NSBezierPath(ovalIn: CGRect(x: cx - dot / 2, y: y + tileH * 0.62, width: dot, height: dot)).fill()
            NSBezierPath(ovalIn: CGRect(x: cx - dot / 2, y: y + tileH * 0.26, width: dot, height: dot)).fill()
            x += colonW + gap
            continue
        }
        let r = CGRect(x: x, y: y, width: tileW, height: tileH)
        let path = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -tileH * 0.05), blur: tileH * 0.14, color: color(palette.seam, alpha: 0.32).cgColor)
        color(palette.seam).setFill()
        path.fill()
        ctx.restoreGState()

        ctx.saveGState()
        path.addClip()
        NSGradient(starting: color(palette.topStart), ending: color(palette.topEnd))!.draw(in: CGRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2), angle: -90)
        NSGradient(starting: color(palette.botStart), ending: color(palette.botEnd))!.draw(in: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2), angle: -90)

        let f = roundedFont(tileH * 0.68, weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: color(palette.digit)]
        let sz = (s as NSString).size(withAttributes: attrs)
        (s as NSString).draw(at: CGPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2 - tileH * 0.02), withAttributes: attrs)

        color(palette.seam, alpha: 0.80).setFill()
        CGRect(x: r.minX, y: r.midY - 1.5, width: r.width, height: 3).fill()
        color(palette.hinge).setFill()
        let hw = max(3, tileW * 0.055), hh = max(8, tileH * 0.10)
        CGRect(x: r.minX + hw * 0.7, y: r.midY - hh / 2, width: hw, height: hh).fill()
        CGRect(x: r.maxX - hw * 1.7, y: r.midY - hh / 2, width: hw, height: hh).fill()
        ctx.restoreGState()
        x += tileW + gap
    }
}

private func drawBrandBadge(_ ctx: CGContext, centerX: CGFloat, y: CGFloat, text: String) {
    let font = sansFont(23, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font, .kern: 2.0])
    let iconS: CGFloat = 32
    let pillW = 22 + iconS + 12 + sz.width + 26
    let pillH: CGFloat = 56
    let rect = CGRect(x: centerX - pillW / 2, y: y - pillH / 2, width: pillW, height: pillH)
    drawSoftPill(ctx, rect: rect, fillHex: 0xfffaf0, fillAlpha: 0.92, strokeHex: 0xffffff, strokeAlpha: 0.85)
    ctx.draw(asset("brand-hourglass", "image"), in: CGRect(x: rect.minX + 18, y: rect.midY - iconS / 2, width: iconS, height: iconS))
    drawLeftText(text, x: rect.minX + 18 + iconS + 12, y: rect.midY - sz.height / 2 - 1, font: font, color: color(0x163b42), kern: 2.0)
}

private func drawSpeechBubble(_ ctx: CGContext, text: String, centerX: CGFloat, bottomY: CGFloat, fontSize: CGFloat = 27) {
    let font = sansFont(fontSize, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font])
    let w = sz.width + 64, h = sz.height + 36
    let rect = CGRect(x: centerX - w / 2, y: bottomY, width: w, height: h)
    drawSoftPill(ctx, rect: rect, radius: h / 2, fillHex: 0xfffdf7, fillAlpha: 0.96, strokeHex: 0xebe0cc, strokeAlpha: 0.9, shadowAlpha: 0.20)
    drawCenteredText(text, centerX: centerX, y: rect.midY, font: font, color: color(0x14383f))
}

// MARK: - Pin 1: Offline iPad Homework Timer (1000x1500)

private func renderHomeworkIPadPin() throws {
    try savePNG("pinterest-pin-homework-ipad.png", width: 1000, height: 1500) { ctx, w, h in
        drawRoomCrop(ctx, room: .river, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.34)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(
            colorsSpace: cs,
            colors: [
                color(0xf4f9fc, alpha: 0.98).cgColor,
                color(0xf2f8fb, alpha: 0.86).cgColor,
                color(0xf2f8fb, alpha: 0.0).cgColor
            ] as CFArray,
            locations: [0, 0.46, 1]
        )!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.56), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "IPAD HOMEWORK TIMER")
        drawCenteredText(
            "The offline iPad\nhomework timer that\nstops the nagging.",
            centerX: w / 2,
            y: h - 295,
            font: serifFont(74, weight: .bold),
            color: color(0x14383f),
            kern: -1.4,
            maxWidth: w - 96
        )
        drawCenteredText(
            "Soft spoken breaks · Zero ads · Free on iOS",
            centerX: w / 2,
            y: h - 486,
            font: sansFont(29, weight: .bold),
            color: color(0x9a4629)
        )

        drawSpeechBubble(ctx, text: "“Well done! Time for a little break.”", centerX: w / 2, bottomY: h * 0.575, fontSize: 27)

        drawSprite(ctx, .mochi, pose: .happy, centerX: w * 0.21, seatY: h * 0.34, stageH: h * 0.34)
        drawSprite(ctx, .pebble, pose: .happy, centerX: w * 0.50, seatY: h * 0.34, stageH: h * 0.36)
        drawSprite(ctx, .pip, pose: .focus, centerX: w * 0.79, seatY: h * 0.34, stageH: h * 0.34)

        let panel = CGRect(x: 92, y: 148, width: w - 184, height: 226)
        drawSoftPill(ctx, rect: panel, radius: 36, fillHex: 0xfffaf0, fillAlpha: 0.96, strokeHex: 0xffffff, strokeAlpha: 0.9, shadowAlpha: 0.22)
        drawFlipClock(ctx, timeString: "05:00", centerX: w / 2, centerY: panel.midY + 20, tileW: 96, tileH: 122, palette: .dawn)
        drawCenteredText(
            "5-MIN SPRINT · 100% OFFLINE · NO ACCOUNT",
            centerX: w / 2,
            y: panel.minY + 34,
            font: sansFont(21, weight: .bold),
            color: color(0x1e4d47),
            kern: 1.8
        )

        let foot = CGRect(x: 118, y: 44, width: w - 236, height: 74)
        drawSoftPill(ctx, rect: foot, fillHex: 0x16433f, fillAlpha: 0.96, strokeHex: 0xffbf87, strokeAlpha: 0.6)
        drawCenteredText("Free on iPhone & iPad · Tick & Kin", centerX: w / 2, y: foot.midY, font: sansFont(28, weight: .bold), color: color(0xfff4dc))
    }
}

// MARK: - Pin 2: 4 Rules That Ended 4 PM Homework Battles (1000x1500)

private func renderADHDCheatSheetPin() throws {
    try savePNG("pinterest-pin-adhd-routine.png", width: 1000, height: 1500) { ctx, w, h in
        // Warm parchment canvas
        NSGradient(starting: color(0xfff9ee), ending: color(0xf5e8d2))!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)

        // Bottom painted study world strip blended gently into parchment
        let stageBox = CGRect(x: 0, y: 0, width: w, height: 520)
        drawRoomCrop(ctx, room: .study, box: stageBox, seatRatio: 0.35)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let seamGrad = CGGradient(
            colorsSpace: cs,
            colors: [
                color(0xf7ecd9, alpha: 1.0).cgColor,
                color(0xf7ecd9, alpha: 0.85).cgColor,
                color(0xf7ecd9, alpha: 0.0).cgColor
            ] as CFArray,
            locations: [0, 0.32, 1]
        )!
        ctx.drawLinearGradient(seamGrad, start: CGPoint(x: 0, y: 522), end: CGPoint(x: 0, y: 365), options: [])

        // Header
        drawBrandBadge(ctx, centerX: w / 2, y: h - 76, text: "ADHD HOMEWORK TIPS")
        drawCenteredText(
            "4 simple rules that stopped\n4pm homework fights.",
            centerX: w / 2,
            y: h - 220,
            font: serifFont(66, weight: .bold),
            color: color(0x14383f),
            kern: -1.3,
            maxWidth: w - 88
        )

        // 4 Clean Numbered Cards (subtle neutral border, NO colored left-border bars)
        let rules: [(String, String, String)] = [
            ("1", "Do 5 minutes, not “the whole page”", "Short 3–5 min chunks feel way less overwhelming to start."),
            ("2", "Let the clock be the bad guy", "When a big timer counts down, you stop having to repeat yourself."),
            ("3", "Skip the loud kitchen buzzer", "A soft chime or quiet voice for break time prevents meltdowns."),
            ("4", "Keep the iPad offline & ad-free", "No internet, no pop-ups, and no temptation to tap into YouTube.")
        ]

        let cardX: CGFloat = 62
        let cardW: CGFloat = w - 124
        let cardH: CGFloat = 132
        let gap: CGFloat = 18
        let firstCardTop: CGFloat = h - 340

        for (idx, item) in rules.enumerated() {
            let topY = firstCardTop - CGFloat(idx) * (cardH + gap)
            let rect = CGRect(x: cardX, y: topY - cardH, width: cardW, height: cardH)
            drawSoftPill(ctx, rect: rect, radius: 28, fillHex: 0xfffdf8, fillAlpha: 0.96, strokeHex: 0xe6d9c2, strokeAlpha: 0.95, shadowAlpha: 0.09)

            // Clean numbered circular medallion
            let badgeD: CGFloat = 60
            let badgeRect = CGRect(x: rect.minX + 26, y: rect.midY - badgeD / 2, width: badgeD, height: badgeD)
            color(0x16433f).setFill()
            NSBezierPath(ovalIn: badgeRect).fill()
            drawCenteredText(item.0, centerX: badgeRect.midX, y: badgeRect.midY, font: roundedFont(30, weight: .bold), color: color(0xfff4dc))

            let textX = badgeRect.maxX + 26
            let textW = rect.maxX - textX - 28
            drawLeftText(item.1, x: textX, y: rect.maxY - 24, font: sansFont(29, weight: .bold), color: color(0x14383f), maxWidth: textW)
            drawLeftText(item.2, x: textX, y: rect.maxY - 68, font: NSFont.systemFont(ofSize: 22.5, weight: .medium), color: color(0x475e63), maxWidth: textW)
        }

        // Companions perched cleanly on shelf well above bottom CTA pill
        drawSprite(ctx, .mochi, pose: .happy, centerX: w * 0.22, seatY: 182, stageH: 365)
        drawSprite(ctx, .pip, pose: .focus, centerX: w * 0.50, seatY: 182, stageH: 375)
        drawSprite(ctx, .pebble, pose: .happy, centerX: w * 0.78, seatY: 182, stageH: 365)

        let foot = CGRect(x: 92, y: 34, width: w - 184, height: 74)
        drawSoftPill(ctx, rect: foot, fillHex: 0x16433f, fillAlpha: 0.96, strokeHex: 0xffbf87, strokeAlpha: 0.6)
        drawCenteredText("Tick & Kin · Free Offline iPad Timer (No Subs)", centerX: w / 2, y: foot.midY, font: sansFont(26, weight: .bold), color: color(0xfff4dc))
    }
}

@main
struct RenderParentPins {
    static func main() throws {
        CTFontManagerRegisterFontsForURL(iosRoot.appendingPathComponent("Banke/Fonts/Manrope-Bold.ttf") as CFURL, .process, nil)
        try renderHomeworkIPadPin()
        try renderADHDCheatSheetPin()
    }
}
