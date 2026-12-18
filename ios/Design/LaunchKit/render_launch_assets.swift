// Compile & run from ios/ directory:
// swiftc -module-cache-path /tmp/swift-modcache Banke/Core/*.swift Design/LaunchKit/render_launch_assets.swift -o /tmp/render-launch-kit
// /tmp/render-launch-kit
import AppKit
import CoreImage
import CoreText
import Foundation

private let iosRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let outRoot = iosRoot.appendingPathComponent("Design/LaunchKit")
private let imgDir = outRoot.appendingPathComponent("images")
private let vidDir = outRoot.appendingPathComponent("videos")
private let catalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")
private let shotsDir = iosRoot.appendingPathComponent("Release/1.1.0/screenshots/iphone")
private let altDir = iosRoot.appendingPathComponent("Design/HeaderAlternatives")
private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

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

private func easeOutCubic(_ t: CGFloat) -> CGFloat {
    let x = max(0, min(1, t))
    return 1 - pow(1 - x, 3)
}

private func easeOutBack(_ t: CGFloat) -> CGFloat {
    let x = max(0, min(1, t))
    let c1: CGFloat = 1.70158
    let c3 = c1 + 1
    return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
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
}

// MARK: - Shared Drawing Primitives

private func drawCenteredText(
    _ string: String,
    centerX: CGFloat,
    y: CGFloat,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0,
    maxWidth: CGFloat? = nil,
    shadowColor: NSColor? = nil,
    shadowBlur: CGFloat = 0
) {
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    para.lineHeightMultiple = 1.08
    var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor, .kern: kern, .paragraphStyle: para]
    if let sc = shadowColor {
        let sh = NSShadow()
        sh.shadowColor = sc; sh.shadowBlurRadius = shadowBlur; sh.shadowOffset = CGSize(width: 0, height: -2)
        attrs[.shadow] = sh
    }
    let attrStr = NSAttributedString(string: string, attributes: attrs)
    if let mw = maxWidth {
        let rect = attrStr.boundingRect(with: CGSize(width: mw, height: 1000), options: [.usesLineFragmentOrigin, .usesFontLeading])
        attrStr.draw(with: CGRect(x: centerX - mw / 2, y: y - rect.height / 2, width: mw, height: rect.height + 12), options: [.usesLineFragmentOrigin, .usesFontLeading])
    } else {
        let sz = attrStr.size()
        attrStr.draw(at: CGPoint(x: centerX - sz.width / 2, y: y - sz.height / 2))
    }
}

private func drawLeftText(
    _ string: String,
    x: CGFloat,
    y: CGFloat,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0
) -> CGSize {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor, .kern: kern]
    let attr = NSAttributedString(string: string, attributes: attrs)
    let sz = attr.size()
    attr.draw(at: CGPoint(x: x, y: y))
    return sz
}

private func drawSoftPill(
    _ ctx: CGContext,
    rect: CGRect,
    radius: CGFloat? = nil,
    fillHex: Int = 0xfffaf0,
    fillAlpha: CGFloat = 0.86,
    strokeHex: Int = 0xffffff,
    strokeAlpha: CGFloat = 0.90,
    shadowAlpha: CGFloat = 0.14
) {
    let r = radius ?? rect.height / 2
    let path = NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r)
    ctx.saveGState()
    if shadowAlpha > 0 {
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 20, color: color(0x163b42, alpha: shadowAlpha).cgColor)
    }
    color(fillHex, alpha: fillAlpha).setFill()
    path.fill()
    ctx.restoreGState()
    color(strokeHex, alpha: strokeAlpha).setStroke()
    path.lineWidth = 2
    path.stroke()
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
    scaleMul: CGFloat = 1.0,
    bobY: CGFloat = 0,
    alpha: CGFloat = 1.0,
    lanternGlow: CGFloat = 0
) {
    guard alpha > 0.005 else { return }
    let cell = poseCell(companion, pose: pose)
    let metrics = ShelfCharacterMetrics(companion)
    let bounds = DeviceRoomSprite.unionBounds(companion)
    let spriteScale = stageH * metrics.comfortableHeight / 520.0 * scaleMul
    let drawW = 1.5 * spriteScale
    let drawH = spriteScale
    let x = centerX - drawW * bounds.midX
    let y = seatY - drawH * (1 - metrics.seatY) + bobY

    ctx.saveGState()
    ctx.setAlpha(alpha)

    // Contact shadow
    let shW = drawW * bounds.width * 0.62
    let shH = spriteScale * 0.075
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let shGrad = CGGradient(
        colorsSpace: cs,
        colors: [color(0x0e282a, alpha: 0.36).cgColor, color(0x0e282a, alpha: 0).cgColor] as CFArray,
        locations: [0, 1]
    )!
    ctx.saveGState()
    ctx.translateBy(x: centerX, y: seatY)
    ctx.scaleBy(x: 1, y: shH / max(1, shW))
    ctx.drawRadialGradient(shGrad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: shW / 2, options: [])
    ctx.restoreGState()

    if lanternGlow > 0.01 {
        let gCenter = CGPoint(x: x + drawW * 0.655, y: y + drawH * 0.46)
        let gGrad = CGGradient(
            colorsSpace: cs,
            colors: [
                color(0xffe68a, alpha: 0.72 * lanternGlow).cgColor,
                color(0xffbc57, alpha: 0.28 * lanternGlow).cgColor,
                color(0xffa947, alpha: 0.0).cgColor
            ] as CFArray,
            locations: [0, 0.45, 1]
        )!
        ctx.drawRadialGradient(gGrad, startCenter: gCenter, startRadius: 0, endCenter: gCenter, endRadius: spriteScale * 0.42, options: [])
    }

    ctx.draw(cell, in: CGRect(x: x, y: y, width: drawW, height: drawH))
    ctx.restoreGState()
}

private struct ClockColors {
    let topStart: Int, topEnd: Int, botStart: Int, botEnd: Int, seam: Int, hinge: Int, digit: Int, sep: Int
    static let dawn   = ClockColors(topStart: 0x16433f, topEnd: 0x29675e, botStart: 0x20524c, botEnd: 0x36796c, seam: 0x103632, hinge: 0xffbf87, digit: 0xfff4dc, sep: 0x457e70)
    static let window = ClockColors(topStart: 0x233b5d, topEnd: 0x34567d, botStart: 0x294363, botEnd: 0x395d83, seam: 0x10213a, hinge: 0x8bbcd4, digit: 0xeef9ff, sep: 0x536e91)
    static let cafe   = ClockColors(topStart: 0x382e32, topEnd: 0x604744, botStart: 0x493739, botEnd: 0x68504b, seam: 0x262333, hinge: 0xe4b27d, digit: 0xffecd0, sep: 0x946b52)
    static let luna   = ClockColors(topStart: 0xddd2ee, topEnd: 0xfaf7ff, botStart: 0xe8ddf4, botEnd: 0xf8f3ff, seam: 0xbcaaca, hinge: 0xa894bd, digit: 0x514066, sep: 0x806c97)
}

private func drawFlipClock(
    _ ctx: CGContext,
    timeString: String, // e.g. "25:00"
    centerX: CGFloat,
    centerY: CGFloat,
    tileW: CGFloat,
    tileH: CGFloat,
    palette: ClockColors,
    flipProgress: CGFloat = 0 // 0..1 visual pulse on last digit
) {
    let chars = Array(timeString)
    let gap = tileW * 0.13
    let colonW = tileW * 0.28
    let totalW = tileW * 4 + colonW + gap * 4
    var x = centerX - totalW / 2
    let y = centerY - tileH / 2
    let radius = tileW * 0.15

    for (idx, ch) in chars.enumerated() {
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
        ctx.setShadow(offset: CGSize(width: 0, height: -tileH * 0.05), blur: tileH * 0.14, color: color(palette.seam, alpha: 0.34).cgColor)
        color(palette.seam).setFill()
        path.fill()
        ctx.restoreGState()

        ctx.saveGState()
        path.addClip()
        let topRect = CGRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2)
        let botRect = CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2)
        NSGradient(starting: color(palette.topStart), ending: color(palette.topEnd))!.draw(in: topRect, angle: -90)
        NSGradient(starting: color(palette.botStart), ending: color(palette.botEnd))!.draw(in: botRect, angle: -90)

        let f = roundedFont(tileH * 0.68, weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: color(palette.digit)]
        let sz = (s as NSString).size(withAttributes: attrs)
        let flipScaleY: CGFloat = (idx == chars.count - 1 && flipProgress > 0 && flipProgress < 1)
            ? max(0.25, abs(cos(flipProgress * .pi)))
            : 1.0
        ctx.saveGState()
        ctx.translateBy(x: r.midX, y: r.midY)
        ctx.scaleBy(x: 1, y: flipScaleY)
        (s as NSString).draw(at: CGPoint(x: -sz.width / 2, y: -sz.height / 2 - tileH * 0.02), withAttributes: attrs)
        ctx.restoreGState()

        // Seam + brass hinges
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

private func drawIPhoneFrame(_ ctx: CGContext, screenshot: CGImage, center: CGPoint, height: CGFloat, angleDeg: CGFloat = 0, shadowAlpha: CGFloat = 0.36) {
    let aspect = CGFloat(screenshot.width) / CGFloat(screenshot.height)
    let bezel = height * 0.022
    let rim = height * 0.0085
    let sh = height - (bezel + rim) * 2
    let sw = sh * aspect
    let bw = sw + (bezel + rim) * 2
    let bodyRect = CGRect(x: -bw / 2, y: -height / 2, width: bw, height: height)
    let bezelRect = bodyRect.insetBy(dx: rim, dy: rim)
    let screenRect = bezelRect.insetBy(dx: bezel, dy: bezel)
    let oR = bw * 0.165, bR = oR - rim * 0.8, sR = bR - bezel * 0.75

    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)
    if angleDeg != 0 { ctx.rotate(by: angleDeg * .pi / 180) }

    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -height * 0.025), blur: height * 0.06, color: color(0x102830, alpha: shadowAlpha).cgColor)
    color(0x1b2026).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    ctx.saveGState()
    bodyPath.addClip()
    NSGradient(colors: [color(0xe7dfd4), color(0xc9bfb2), color(0xb3a89a), color(0xd8cfc4)])!.draw(in: bodyRect, angle: -35)
    ctx.restoreGState()
    color(0xffffff, alpha: 0.6).setStroke(); bodyPath.lineWidth = 2; bodyPath.stroke()

    let bezelPath = NSBezierPath(roundedRect: bezelRect, xRadius: bR, yRadius: bR)
    color(0x14171c).setFill(); bezelPath.fill()

    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: sR, yRadius: sR)
    ctx.saveGState()
    screenPath.addClip()
    ctx.draw(screenshot, in: screenRect)
    ctx.restoreGState()

    let diW = sw * 0.245, diH = sw * 0.062
    let diRect = CGRect(x: -diW / 2, y: screenRect.maxY - diH - sw * 0.022, width: diW, height: diH)
    color(0x0c0e11).setFill()
    NSBezierPath(roundedRect: diRect, xRadius: diH / 2, yRadius: diH / 2).fill()
    ctx.restoreGState()
}

private func drawAppIcon(_ ctx: CGContext, rect: CGRect) {
    let icon = loadImage(catalog.appendingPathComponent("AppIcon.appiconset/icon.png"))
    let path = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.height * 0.225)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 22, color: color(0x163b42, alpha: 0.22).cgColor)
    color(0xffffff).setFill(); path.fill()
    ctx.restoreGState()
    ctx.saveGState(); path.addClip(); ctx.draw(icon, in: rect); ctx.restoreGState()
    color(0xffffff, alpha: 0.85).setStroke(); path.lineWidth = 2; path.stroke()
}

private func drawSpeechBubble(_ ctx: CGContext, text: String, centerX: CGFloat, bottomY: CGFloat, alpha: CGFloat = 1.0, fontSize: CGFloat = 34) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let font = sansFont(fontSize, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font])
    let padX: CGFloat = 34, padY: CGFloat = 20
    let w = sz.width + padX * 2, h = sz.height + padY * 2
    let rect = CGRect(x: centerX - w / 2, y: bottomY, width: w, height: h)
    drawSoftPill(ctx, rect: rect, radius: h / 2, fillHex: 0xfffcf5, fillAlpha: 0.94, shadowAlpha: 0.20)
    drawCenteredText(text, centerX: centerX, y: rect.midY, font: font, color: color(0x163b42))
    ctx.restoreGState()
}

private func drawBrandBadge(_ ctx: CGContext, centerX: CGFloat, y: CGFloat, text: String = "TICK & KIN  ·  iOS") {
    let font = sansFont(26, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font, .kern: 2.2])
    let iconS: CGFloat = 38
    let pillW = 24 + iconS + 14 + sz.width + 26
    let pillH: CGFloat = 62
    let rect = CGRect(x: centerX - pillW / 2, y: y - pillH / 2, width: pillW, height: pillH)
    drawSoftPill(ctx, rect: rect, fillHex: 0xfffaf0, fillAlpha: 0.86)
    ctx.draw(asset("brand-hourglass", "image"), in: CGRect(x: rect.minX + 20, y: rect.midY - iconS / 2, width: iconS, height: iconS))
    _ = drawLeftText(text, x: rect.minX + 20 + iconS + 14, y: rect.midY - sz.height / 2 - 1, font: font, color: color(0x163b42), kern: 2.2)
}

// MARK: - Static Launch Kit Images

private func renderStaticImages() throws {
    // 1. Carousel Slide 1 (1080x1350): The Hook
    try savePNG("carousel-01-hook.png", width: 1080, height: 1350) { ctx, w, h in
        drawRoomCrop(ctx, room: .harbor, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.34)
        // Top warm veil for readable hook
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff5e3, alpha: 0.92).cgColor, color(0xfff3de, alpha: 0.72).cgColor, color(0xfff3de, alpha: 0).cgColor] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.52), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "TICK & KIN  ·  COZY FOCUS TIMER")
        drawCenteredText("Tired of focus apps\nthat charge $8/mo\nor kill your tree?", centerX: w / 2, y: h - 290, font: serifFont(74, weight: .bold), color: color(0x14383f), kern: -1.5, maxWidth: w - 110)

        drawSprite(ctx, .maris, pose: .happy, centerX: w * 0.50, seatY: h * 0.34, stageH: h * 0.46, lanternGlow: 1.0)
        // Bottom cream card with tactile flip clock
        let panel = CGRect(x: 78, y: 66, width: w - 156, height: 264)
        drawSoftPill(ctx, rect: panel, radius: 42, fillHex: 0xfffaf0, fillAlpha: 0.94, shadowAlpha: 0.16)
        drawFlipClock(ctx, timeString: "25:00", centerX: w / 2, centerY: panel.midY + 26, tileW: 112, tileH: 142, palette: .dawn)
        drawCenteredText("Swipe to meet your study companions  →", centerX: w / 2, y: panel.minY + 38, font: sansFont(28, weight: .bold), color: color(0x9a4629))
    }

    // 2. Carousel Slide 2 (1080x1350): Free Starter Trio
    try savePNG("carousel-02-free.png", width: 1080, height: 1350) { ctx, w, h in
        NSGradient(starting: color(0xfff5e2), ending: color(0xfae8d2))!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)
        drawBrandBadge(ctx, centerX: w / 2, y: h - 78, text: "ALWAYS FREE  ·  NO ACCOUNT")
        drawCenteredText("Start free with\nthree companions.", centerX: w / 2, y: h - 228, font: serifFont(78, weight: .bold), color: color(0x14383f), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Tactile flip clock, gentle voices, offline-ready.", centerX: w / 2, y: h - 355, font: sansFont(34, weight: .bold), color: color(0x8e3e22))

        let starters: [(Companion, CompanionPose, String)] = [
            (.mochi, .happy, "Mochi · Quiet desk cat"),
            (.pip, .focus, "Pip · Botanical study buddy"),
            (.pebble, .happy, "Pebble · Gentle river otter")
        ]
        for (i, item) in starters.enumerated() {
            let cardH: CGFloat = 246
            let y = h - 650 - CGFloat(i) * (cardH + 28)
            let box = CGRect(x: 68, y: y, width: w - 136, height: cardH)
            drawRoomCrop(ctx, room: item.0.duoRoom, box: box, radius: 32, seatRatio: 0.22)
            // Soft right scrim for label
            ctx.saveGState()
            NSBezierPath(roundedRect: box, xRadius: 32, yRadius: 32).addClip()
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let grad = CGGradient(colorsSpace: cs, colors: [color(0xfff8ec, alpha: 0).cgColor, color(0xfff8ec, alpha: 0.90).cgColor, color(0xfff8ec, alpha: 0.97).cgColor] as CFArray, locations: [0, 0.34, 1])!
            ctx.drawLinearGradient(grad, start: CGPoint(x: box.minX + box.width * 0.24, y: 0), end: CGPoint(x: box.maxX, y: 0), options: [])
            ctx.restoreGState()

            drawSprite(ctx, item.0, pose: item.1, centerX: box.minX + 185, seatY: box.minY + cardH * 0.22, stageH: cardH * 0.98)
            _ = drawLeftText(item.0.name, x: box.minX + 360, y: box.midY + 6, font: serifFont(52, weight: .bold), color: color(0x14383f))
            let desc = item.2.components(separatedBy: " · ").last ?? ""
            _ = drawLeftText(desc, x: box.minX + 360, y: box.midY - 40, font: sansFont(30, weight: .bold), color: color(0x4b6568))
        }

        drawCenteredText("No ads  ·  No subscription  ·  Works 100% offline", centerX: w / 2, y: 62, font: sansFont(30, weight: .bold), color: color(0x163b42))
    }

    // 3. Carousel Slide 3 (1080x1350): 4 Worlds Showcase
    try savePNG("carousel-03-worlds.png", width: 1080, height: 1350) { ctx, w, h in
        NSGradient(starting: color(0xfff4e0), ending: color(0xefe6f5))!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)
        drawBrandBadge(ctx, centerX: w / 2, y: h - 72, text: "OPTIONAL ONE-TIME PACKS")
        drawCenteredText("Pick a world\nto focus in.", centerX: w / 2, y: h - 204, font: serifFont(76, weight: .bold), color: color(0x14383f), kern: -1.5, maxWidth: w - 100)

        let packs: [(CompanionPack, String)] = [
            (.midnightCafe, "Midnight Café"),
            (.moonlightAcademy, "Moonlight Academy"),
            (.orbitalNightShift, "Orbital Night Shift"),
            (.dawnPatrol, "Dawn Patrol (New!)")
        ]
        for (i, item) in packs.enumerated() {
            let col = i % 2, row = i / 2
            let cardW: CGFloat = 466, cardH: CGFloat = 326
            let x = 60 + CGFloat(col) * (cardW + 28)
            let y = 626 - CGFloat(row) * (cardH + 90)
            let box = CGRect(x: x, y: y, width: cardW, height: cardH)
            drawRoomCrop(ctx, room: item.0.companions[0].duoRoom, box: box, radius: 28, seatRatio: 0.27)
            for (ci, comp) in item.0.companions.enumerated() {
                let cx = box.minX + cardW * [0.21, 0.50, 0.79][ci]
                let pose: CompanionPose = ci == 1 ? .focus : .idle
                drawSprite(ctx, comp, pose: pose, centerX: cx, seatY: box.minY + cardH * 0.27, stageH: cardH * 0.76)
            }
            drawCenteredText(item.1, centerX: box.midX, y: y - 38, font: sansFont(32, weight: .bold), color: color(0x14383f))
        }
        drawCenteredText("$3.99 per pack  ·  or $8.99 for all 12 companions", centerX: w / 2, y: 74, font: sansFont(31, weight: .bold), color: color(0x9a4629))
    }

    // 4. Carousel Slide 4 (1080x1350): Dawn Patrol 1.2 + CTA
    try savePNG("carousel-04-dawn.png", width: 1080, height: 1350) { ctx, w, h in
        drawRoomCrop(ctx, room: .harbor, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.30)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff6e7, alpha: 0.94).cgColor, color(0xfff3de, alpha: 0.72).cgColor, color(0xfff3de, alpha: 0).cgColor] as CFArray, locations: [0, 0.44, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.50), options: [])

        drawAppIcon(ctx, rect: CGRect(x: w / 2 - 58, y: h - 166, width: 116, height: 116))
        drawCenteredText("Meet Dawn Patrol", centerX: w / 2, y: h - 252, font: serifFont(82, weight: .bold), color: color(0x14383f), kern: -1.5)
        drawCenteredText("New in Tick & Kin 1.2 · Widgets & Live Activities", centerX: w / 2, y: h - 332, font: sansFont(34, weight: .bold), color: color(0x8e3e22))

        drawSprite(ctx, .maris, pose: .happy, centerX: w * 0.22, seatY: h * 0.30, stageH: h * 0.42, lanternGlow: 0.9)
        drawSprite(ctx, .wick,  pose: .focus, centerX: w * 0.50, seatY: h * 0.30, stageH: h * 0.42)
        drawSprite(ctx, .cove,  pose: .happy, centerX: w * 0.78, seatY: h * 0.30, stageH: h * 0.42)

        let cta = CGRect(x: 110, y: 68, width: w - 220, height: 112)
        drawSoftPill(ctx, rect: cta, radius: 56, fillHex: 0x16433f, fillAlpha: 0.96, strokeHex: 0xffbf87, strokeAlpha: 0.55, shadowAlpha: 0.28)
        drawCenteredText("Search \"Tick & Kin\" on the App Store", centerX: w / 2, y: cta.midY, font: sansFont(36, weight: .bold), color: color(0xfff4dc))
    }

    // 5. Reddit / Product Hunt / X Hero Card (1600x900)
    try savePNG("card-no-sub-hero.png", width: 1600, height: 900) { ctx, w, h in
        let pano = loadImage(altDir.appendingPathComponent("harbor-panorama-16x9.jpg"))
        ctx.draw(pano, in: CGRect(x: 0, y: 0, width: w, height: h))
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let scrim = CGGradient(colorsSpace: cs, colors: [color(0xfff5e3, alpha: 0.94).cgColor, color(0xfff2dc, alpha: 0.82).cgColor, color(0xffe9cf, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
        ctx.drawLinearGradient(scrim, start: CGPoint(x: 0, y: h * 0.5), end: CGPoint(x: w * 0.62, y: h * 0.5), options: [])

        let lx: CGFloat = 74
        drawAppIcon(ctx, rect: CGRect(x: lx, y: h - 144, width: 78, height: 78))
        _ = drawLeftText("TICK & KIN  1.2", x: lx + 98, y: h - 102, font: sansFont(24, weight: .bold), color: color(0x163b42), kern: 2.5)
        _ = drawLeftText("FOR iPHONE & iPAD", x: lx + 98, y: h - 132, font: sansFont(18, weight: .bold), color: color(0x9a4629), kern: 1.5)

        _ = drawLeftText("A cozy flip-clock", x: lx, y: h - 286, font: serifFont(72, weight: .bold), color: color(0x14383f), kern: -1.6)
        _ = drawLeftText("focus companion.", x: lx, y: h - 366, font: serifFont(72, weight: .bold), color: color(0x14383f), kern: -1.6)

        let bullets = [
            "Free timer + 3 starter companions (Mochi, Pip & Pebble)",
            "15 illustrated companions · 7 painted rooms · 4 poses each",
            "Gentle spoken voices · Widgets & Live Activities",
            "No ads · No account · Works offline · No subscription"
        ]
        for (i, b) in bullets.enumerated() {
            let by = h - 460 - CGFloat(i) * 52
            color(0x186659).setFill()
            NSBezierPath(ovalIn: CGRect(x: lx + 4, y: by + 9, width: 12, height: 12)).fill()
            _ = drawLeftText(b, x: lx + 30, y: by, font: sansFont(25, weight: .bold), color: color(0x214449))
        }

        let badge = CGRect(x: lx, y: 64, width: 520, height: 68)
        drawSoftPill(ctx, rect: badge, fillHex: 0x16433f, fillAlpha: 0.94, strokeHex: 0xffbf87, strokeAlpha: 0.5)
        drawCenteredText("tick-and-kin.theory-a.com", centerX: badge.midX, y: badge.midY, font: sansFont(26, weight: .bold), color: color(0xfff4dc))

        let shot = loadImage(shotsDir.appendingPathComponent("07-dawn-patrol.png"))
        drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.725, y: h * 0.50), height: h * 0.86)
        drawSprite(ctx, .cove, pose: .happy, centerX: w * 0.895, seatY: h * 0.255, stageH: h * 0.48)
    }

    // 6. Pinterest Vertical Pin (1000x1500)
    try savePNG("pinterest-pin-dawn.png", width: 1000, height: 1500) { ctx, w, h in
        drawRoomCrop(ctx, room: .harbor, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.30)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff5e3, alpha: 0.94).cgColor, color(0xfff3de, alpha: 0.78).cgColor, color(0xfff3de, alpha: 0).cgColor] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.56), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 84, text: "COZY iOS STUDY TIMER")
        drawCenteredText("A cozy corner for\nyour next focus\nsession.", centerX: w / 2, y: h - 305, font: serifFont(76, weight: .bold), color: color(0x14383f), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Flip clock · Gentle voices · Zero subscriptions", centerX: w / 2, y: h - 486, font: sansFont(30, weight: .bold), color: color(0x9a4629))

        let shot = loadImage(shotsDir.appendingPathComponent("07-dawn-patrol.png"))
        drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.35), height: h * 0.54)
        drawSprite(ctx, .wick, pose: .focus, centerX: w * 0.17, seatY: h * 0.24, stageH: h * 0.30)
        drawSprite(ctx, .cove, pose: .happy, centerX: w * 0.84, seatY: h * 0.24, stageH: h * 0.30)

        let foot = CGRect(x: 150, y: 44, width: w - 300, height: 72)
        drawSoftPill(ctx, rect: foot, fillHex: 0xfffaf0, fillAlpha: 0.94)
        drawCenteredText("Tick & Kin · Free on the App Store", centerX: w / 2, y: foot.midY, font: sansFont(28, weight: .bold), color: color(0x163b42))
    }
}

// MARK: - Video Streaming Encoder (Swift -> ffmpeg)

private struct AudioCue {
    let relativePath: String
    let delayMs: Int
    let gain: Double
}

private func renderVideo(
    filename: String,
    width: Int,
    height: Int,
    fps: Int,
    durationSec: Double,
    audioCues: [AudioCue],
    drawFrame: (CGContext, CGFloat, CGFloat, Double) -> Void
) throws {
    let rawVideoURL = URL(fileURLWithPath: "/tmp/\(filename).raw.mp4")
    let finalURL = vidDir.appendingPathComponent(filename)
    try? FileManager.default.removeItem(at: rawVideoURL)
    try? FileManager.default.removeItem(at: finalURL)

    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffmpeg")
    proc.arguments = [
        "-y", "-loglevel", "error",
        "-f", "rawvideo", "-vcodec", "rawvideo", "-pix_fmt", "rgba",
        "-s", "\(width)x\(height)", "-r", "\(fps)", "-i", "-",
        "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
        "-movflags", "+faststart",
        rawVideoURL.path
    ]
    let pipe = Pipe()
    proc.standardInput = pipe
    try proc.run()

    let totalFrames = Int(round(durationSec * Double(fps)))
    let ctx = makeContext(width: width, height: height)
    let byteCount = width * height * 4

    for frame in 0..<totalFrames {
        autoreleasepool {
            let t = Double(frame) / Double(fps)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            ctx.interpolationQuality = .high
            drawFrame(ctx, CGFloat(width), CGFloat(height), t)
            NSGraphicsContext.restoreGraphicsState()
            if let dataPtr = ctx.data {
                let data = Data(bytes: dataPtr, count: byteCount)
                pipe.fileHandleForWriting.write(data)
            }
        }
    }
    pipe.fileHandleForWriting.closeFile()
    proc.waitUntilExit()
    guard proc.terminationStatus == 0 else {
        fatalError("ffmpeg video encode failed for \(filename)")
    }

    // Mix real bundled audio cues with silent floor bed so AAC track matches exact duration
    var args = ["-y", "-loglevel", "error", "-i", rawVideoURL.path]
    var filterParts: [String] = []
    var mixLabels: [String] = []

    // Input 1: silent stereo bed for exact video duration
    let durStr = String(format: "%.2f", durationSec)
    args += ["-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo:d=\(durStr)"]
    mixLabels.append("[1:a]")

    for (i, cue) in audioCues.enumerated() {
        let inputIdx = i + 2
        args += ["-i", iosRoot.appendingPathComponent(cue.relativePath).path]
        let lbl = "[a\(i)]"
        filterParts.append("[\(inputIdx):a]aformat=sample_rates=44100:channel_layouts=stereo,volume=\(cue.gain),adelay=\(cue.delayMs)|\(cue.delayMs)\(lbl)")
        mixLabels.append(lbl)
    }

    let filterComplex = filterParts.joined(separator: ";") + ";" + mixLabels.joined() + "amix=inputs=\(mixLabels.count):duration=first:normalize=0,atrim=0:\(durStr),alimiter=limit=0.92[aout]"
    args += [
        "-filter_complex", filterComplex,
        "-map", "0:v:0", "-map", "[aout]",
        "-c:v", "copy", "-c:a", "aac", "-b:a", "192k",
        "-t", durStr, "-movflags", "+faststart",
        finalURL.path
    ]

    let mux = Process()
    mux.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffmpeg")
    mux.arguments = args
    try mux.run()
    mux.waitUntilExit()
    try? FileManager.default.removeItem(at: rawVideoURL)
    guard mux.terminationStatus == 0 else {
        fatalError("ffmpeg audio mux failed for \(filename)")
    }
    print("Wrote video \(finalURL.lastPathComponent) (\(width)x\(height), \(durationSec)s)")
}

// MARK: - Render the 3 Launch Videos

private func renderVideos() throws {
    // Video 1: Vertical TikTok/Reels/Shorts — Dawn Patrol 6 AM POV (720x1280 @ 30fps, 11.0s — crisp, fast, <4MB!)
    try renderVideo(
        filename: "video-01-tiktok-dawn-patrol.mp4",
        width: 720, height: 1280, fps: 30, durationSec: 11.0,
        audioCues: [
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/greeting.m4a", delayMs: 350, gain: 1.05),
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/3.m4a", delayMs: 2800, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/2.m4a", delayMs: 3500, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/1.m4a", delayMs: 4200, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/go.m4a", delayMs: 4950, gain: 1.05),
            AudioCue(relativePath: "Banke/completion.wav", delayMs: 8600, gain: 0.72)
        ]
    ) { ctx, w, h, t in
        let pan = CGFloat(sin(t * 0.45)) * 18
        drawRoomCrop(ctx, room: .harbor, box: CGRect(x: 0, y: 0, width: w, height: h), panX: pan, seatRatio: 0.36)

        // Warm upper mist for readable top caption
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff5e3, alpha: 0.90).cgColor, color(0xfff3de, alpha: 0.56).cgColor, color(0xfff3de, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.58), options: [])

        let bob = CGFloat(sin(t * 3.2)) * 4.5
        let seatY = h * 0.36

        if t < 8.6 {
            // Top hook headline
            drawBrandBadge(ctx, centerX: w / 2, y: h - 78, text: "TICK & KIN  ·  iOS")
            if t < 6.4 {
                drawCenteredText("POV: studying at 6 AM\nwith a tiny lighthouse keeper", centerX: w / 2, y: h - 205, font: serifFont(48, weight: .bold), color: color(0x14383f), kern: -0.8, maxWidth: w - 80)
            } else {
                let a = easeOutCubic(CGFloat((t - 6.4) / 0.45))
                ctx.saveGState(); ctx.setAlpha(a)
                drawCenteredText("Meet Dawn Patrol\nMaris, Wick & Cove", centerX: w / 2, y: h - 205, font: serifFont(52, weight: .bold), color: color(0x14383f), kern: -1.0, maxWidth: w - 80)
                ctx.restoreGState()
            }

            // Companions on ledge
            let marisPose: CompanionPose = t < 4.95 ? .idle : (t < 6.4 ? .focus : .happy)
            let marisX: CGFloat = t < 6.4 ? w * 0.50 : w * (0.50 - 0.27 * easeOutCubic(CGFloat((t - 6.4) / 0.55)))
            let glow: CGFloat = marisPose == .happy ? CGFloat(0.85 + 0.15 * sin(t * 7)) : (marisPose == .idle ? 0.35 : 0)
            drawSprite(ctx, .maris, pose: marisPose, centerX: marisX, seatY: seatY, stageH: h * 0.44, bobY: bob, lanternGlow: glow)

            if t >= 6.45 {
                let p = easeOutBack(CGFloat((t - 6.45) / 0.55))
                let a = easeOutCubic(CGFloat((t - 6.45) / 0.35))
                drawSprite(ctx, .wick, pose: .focus, centerX: w * 0.52, seatY: seatY, stageH: h * 0.40, scaleMul: 0.75 + 0.25 * p, bobY: -bob * 0.8, alpha: a)
                let p2 = easeOutBack(CGFloat((t - 6.65) / 0.55))
                let a2 = easeOutCubic(CGFloat((t - 6.65) / 0.35))
                drawSprite(ctx, .cove, pose: .happy, centerX: w * 0.80, seatY: seatY, stageH: h * 0.40, scaleMul: 0.75 + 0.25 * p2, bobY: bob * 0.9, alpha: a2)
            }

            // Speech bubble synced to voice
            if t >= 0.35 && t < 2.55 {
                let a = min(easeOutCubic(CGFloat((t - 0.35) / 0.25)), easeOutCubic(CGFloat((2.55 - t) / 0.25)))
                drawSpeechBubble(ctx, text: "“Let’s find a little light together.”", centerX: w / 2, bottomY: h * 0.67, alpha: a, fontSize: 25)
            } else if t >= 2.8 && t < 5.9 {
                let txt = t < 3.5 ? "Three..." : (t < 4.2 ? "Two..." : (t < 4.95 ? "One..." : "Let’s begin!"))
                drawSpeechBubble(ctx, text: txt, centerX: w / 2, bottomY: h * 0.67, alpha: 1.0, fontSize: 28)
            }

            // Lower tactile flip-clock card
            let card = CGRect(x: 56, y: 68, width: w - 112, height: 220)
            drawSoftPill(ctx, rect: card, radius: 34, fillHex: 0xfffaf0, fillAlpha: 0.94, shadowAlpha: 0.20)
            let timeStr: String
            var flipP: CGFloat = 0
            if t < 5.0 {
                timeStr = "25:00"
            } else if t < 6.0 {
                timeStr = "24:59"
                flipP = CGFloat((t - 5.0) / 0.22)
            } else if t < 7.0 {
                timeStr = "24:58"
                flipP = CGFloat((t - 6.0) / 0.22)
            } else {
                timeStr = "24:57"
                flipP = CGFloat((t - 7.0) / 0.22)
            }
            drawFlipClock(ctx, timeString: timeStr, centerX: w / 2, centerY: card.midY + 18, tileW: 84, tileH: 108, palette: .dawn, flipProgress: min(1, max(0, flipP)))
            drawCenteredText(t < 5.0 ? "READY TO FOCUS" : "FOCUSING · DAWN PATROL", centerX: w / 2, y: card.minY + 34, font: sansFont(20, weight: .bold), color: color(0x186659), kern: 2.2)
        } else {
            // Closing card (8.6..11.0s)
            let a = easeOutCubic(CGFloat((t - 8.6) / 0.45))
            color(0xfff5e3, alpha: 0.92 * a).setFill()
            CGRect(x: 0, y: 0, width: w, height: h).fill()

            ctx.saveGState(); ctx.setAlpha(a)
            drawAppIcon(ctx, rect: CGRect(x: w / 2 - 78, y: h * 0.64, width: 156, height: 156))
            drawCenteredText("Tick & Kin", centerX: w / 2, y: h * 0.56, font: serifFont(76, weight: .bold), color: color(0x14383f), kern: -1.5)
            drawCenteredText("Cozy flip-clock focus companion", centerX: w / 2, y: h * 0.495, font: sansFont(30, weight: .bold), color: color(0x8e3e22))
            drawCenteredText("Free timer + 3 companions\nWidgets & Live Activities · No subscription", centerX: w / 2, y: h * 0.405, font: sansFont(25, weight: .bold), color: color(0x3a5459), maxWidth: w - 100)
            let cta = CGRect(x: 110, y: h * 0.24, width: w - 220, height: 84)
            drawSoftPill(ctx, rect: cta, fillHex: 0x16433f, fillAlpha: 0.96, strokeHex: 0xffbf87, strokeAlpha: 0.55)
            drawCenteredText("Download on the App Store", centerX: w / 2, y: cta.midY, font: sansFont(28, weight: .bold), color: color(0xfff4dc))
            ctx.restoreGState()
        }
    }

    // Video 2: Vertical World Switcher Reel (720x1280 @ 30fps, 10.5s)
    try renderVideo(
        filename: "video-02-world-switcher-reel.mp4",
        width: 720, height: 1280, fps: 30, durationSec: 10.5,
        audioCues: [
            AudioCue(relativePath: "Banke/Audio/Voices/en/mochi/greeting.m4a", delayMs: 250, gain: 1.05),
            AudioCue(relativePath: "Banke/Audio/Voices/en/mochi/go.m4a", delayMs: 3900, gain: 0.95),
            AudioCue(relativePath: "Banke/completion.wav", delayMs: 8800, gain: 0.72)
        ]
    ) { ctx, w, h, t in
        if t < 2.1 {
            NSGradient(starting: color(0xfff4e0), ending: color(0xf6dfd2))!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)
            drawBrandBadge(ctx, centerX: w / 2, y: h * 0.84, text: "TICK & KIN  1.2")
            drawCenteredText("Which focus world\nmatches your vibe?", centerX: w / 2, y: h * 0.68, font: serifFont(64, weight: .bold), color: color(0x14383f), kern: -1.4, maxWidth: w - 90)
            let bob = CGFloat(sin(t * 4)) * 5
            drawSprite(ctx, .mochi, pose: .happy, centerX: w * 0.5, seatY: h * 0.30, stageH: h * 0.36, bobY: bob)
            drawSpeechBubble(ctx, text: "“A little company. A little progress.”", centerX: w / 2, bottomY: h * 0.14, alpha: easeOutCubic(CGFloat(t / 0.35)), fontSize: 24)
        } else if t < 8.8 {
            let worlds: [(DuoRoom, String, String, [(Companion, CompanionPose)], ClockColors)] = [
                (.window, "Sunny Window", "Mochi · Always Free", [(.mochi, .happy)], .window),
                (.cafe, "Midnight Café", "Jun, Bean & Maple", [(.jun, .idle), (.bean, .happy), (.maple, .focus)], .cafe),
                (.academy, "Moonlight Academy", "Luna, Atlas & Wisp", [(.luna, .focus), (.atlas, .idle), (.wisp, .happy)], .luna),
                (.harbor, "Dawn Patrol", "Maris, Wick & Cove · New!", [(.maris, .happy), (.wick, .focus), (.cove, .happy)], .dawn)
            ]
            let idx = min(3, Int((t - 2.1) / 1.675))
            let localT = (t - 2.1) - Double(idx) * 1.675
            let world = worlds[idx]
            let pan = CGFloat(localT) * 16 - 12

            drawRoomCrop(ctx, room: world.0, box: CGRect(x: 0, y: 0, width: w, height: h), panX: pan, seatRatio: 0.36)
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff6e7, alpha: 0.90).cgColor, color(0xfff4e0, alpha: 0.50).cgColor, color(0xfff4e0, alpha: 0).cgColor] as CFArray, locations: [0, 0.5, 1])!
            ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.62), options: [])

            let enter = easeOutCubic(CGFloat(localT / 0.25))
            ctx.saveGState(); ctx.setAlpha(enter)
            drawBrandBadge(ctx, centerX: w / 2, y: h - 76, text: "WORLD \(idx + 1) OF 4")
            drawCenteredText(world.1, centerX: w / 2, y: h - 175, font: serifFont(62, weight: .bold), color: color(0x14383f), kern: -1.2)
            drawCenteredText(world.2, centerX: w / 2, y: h - 242, font: sansFont(28, weight: .bold), color: color(0x8e3e22))
            ctx.restoreGState()

            let xs: [CGFloat] = world.3.count == 1 ? [0.50] : [0.22, 0.50, 0.78]
            for (ci, pair) in world.3.enumerated() {
                let p = easeOutBack(CGFloat((localT - Double(ci) * 0.08) / 0.38))
                let bob = CGFloat(sin(t * 3.8 + Double(ci))) * 4
                drawSprite(ctx, pair.0, pose: pair.1, centerX: w * xs[ci], seatY: h * 0.36, stageH: h * (world.3.count == 1 ? 0.44 : 0.38), scaleMul: 0.8 + 0.2 * p, bobY: bob, lanternGlow: pair.0 == .maris ? 0.9 : 0)
            }

            let card = CGRect(x: 64, y: 74, width: w - 128, height: 196)
            drawSoftPill(ctx, rect: card, radius: 32, fillHex: 0xfffaf0, fillAlpha: 0.94, shadowAlpha: 0.18)
            drawFlipClock(ctx, timeString: "25:00", centerX: w / 2, centerY: card.midY, tileW: 82, tileH: 106, palette: world.4)
        } else {
            let a = easeOutCubic(CGFloat((t - 8.8) / 0.35))
            NSGradient(starting: color(0xfff5e2), ending: color(0xefe6f5))!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)
            ctx.saveGState(); ctx.setAlpha(a)
            drawAppIcon(ctx, rect: CGRect(x: w / 2 - 78, y: h * 0.64, width: 156, height: 156))
            drawCenteredText("Tick & Kin", centerX: w / 2, y: h * 0.555, font: serifFont(76, weight: .bold), color: color(0x14383f), kern: -1.5)
            drawCenteredText("15 companions · 7 rooms · Live Activities", centerX: w / 2, y: h * 0.485, font: sansFont(28, weight: .bold), color: color(0x8e3e22))
            drawCenteredText("Free to start · No subscription · Works offline", centerX: w / 2, y: h * 0.43, font: sansFont(24, weight: .bold), color: color(0x3a5459))
            let cta = CGRect(x: 110, y: h * 0.25, width: w - 220, height: 84)
            drawSoftPill(ctx, rect: cta, fillHex: 0x16433f, fillAlpha: 0.96, strokeHex: 0xffbf87, strokeAlpha: 0.55)
            drawCenteredText("Free on the iOS App Store", centerX: w / 2, y: cta.midY, font: sansFont(28, weight: .bold), color: color(0xfff4dc))
            ctx.restoreGState()
        }
    }

    // Video 3: Landscape 16:9 Demo for Product Hunt, X & Reddit (1280x720 @ 30fps, 10.0s)
    try renderVideo(
        filename: "video-03-landscape-demo-x-reddit.mp4",
        width: 1280, height: 720, fps: 30, durationSec: 10.0,
        audioCues: [
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/3.m4a", delayMs: 900, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/2.m4a", delayMs: 1900, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/1.m4a", delayMs: 2900, gain: 1.0),
            AudioCue(relativePath: "Banke/completion.wav", delayMs: 3950, gain: 0.85),
            AudioCue(relativePath: "Banke/Audio/Voices/en/wisp/focusComplete.m4a", delayMs: 4650, gain: 1.08)
        ]
    ) { ctx, w, h, t in
        let pano = loadImage(altDir.appendingPathComponent("harbor-panorama-16x9.jpg"))
        ctx.draw(pano, in: CGRect(x: 0, y: 0, width: w, height: h))
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let scrim = CGGradient(colorsSpace: cs, colors: [color(0xfff5e3, alpha: 0.86).cgColor, color(0xfff2dc, alpha: 0.65).cgColor, color(0xffe9cf, alpha: 0).cgColor] as CFArray, locations: [0, 0.44, 1])!
        ctx.drawLinearGradient(scrim, start: CGPoint(x: 0, y: h * 0.5), end: CGPoint(x: w * 0.54, y: h * 0.5), options: [])

        let seatY = h * 0.255
        let bob = CGFloat(sin(t * 3.5)) * 3.5
        let finished = t >= 3.95

        // Left copy & live animated flip clock
        let lx: CGFloat = 58
        drawAppIcon(ctx, rect: CGRect(x: lx, y: h - 118, width: 62, height: 62))
        _ = drawLeftText("TICK & KIN  1.2  ·  iOS", x: lx + 78, y: h - 98, font: sansFont(20, weight: .bold), color: color(0x163b42), kern: 2.2)

        _ = drawLeftText(finished ? "Well done." : "Make room", x: lx, y: h - 234, font: serifFont(74, weight: .bold), color: color(0x14383f), kern: -1.6)
        _ = drawLeftText(finished ? "Break time." : "for focus.", x: lx, y: h - 310, font: serifFont(74, weight: .bold), color: color(0x14383f), kern: -1.6)

        // Tactile flip-clock card on bottom-left counting 00:03 -> 00:02 -> 00:01 -> 00:00!
        let card = CGRect(x: lx, y: 74, width: 510, height: 222)
        drawSoftPill(ctx, rect: card, radius: 30, fillHex: 0xfffaf0, fillAlpha: 0.94, shadowAlpha: 0.18)
        let timeStr: String
        var flipP: CGFloat = 0
        if t < 1.9 {
            timeStr = "00:03"
        } else if t < 2.9 {
            timeStr = "00:02"; flipP = CGFloat((t - 1.9) / 0.22)
        } else if t < 3.95 {
            timeStr = "00:01"; flipP = CGFloat((t - 2.9) / 0.22)
        } else {
            timeStr = "00:00"; flipP = CGFloat((t - 3.95) / 0.22)
        }
        drawFlipClock(ctx, timeString: timeStr, centerX: card.midX, centerY: card.midY + 20, tileW: 86, tileH: 112, palette: .dawn, flipProgress: min(1, max(0, flipP)))
        drawCenteredText(
            finished ? "SESSION COMPLETE · DAWN PATROL" : "FOCUS SESSION · NO SUBSCRIPTION",
            centerX: card.midX, y: card.minY + 34, font: sansFont(18, weight: .bold), color: color(finished ? 0x9a4629 : 0x186659), kern: 1.8
        )

        // Right half: Maris transitions from focus -> happy (with glowing lantern!), joined by Wick & Cove!
        let marisPose: CompanionPose = finished ? .happy : .focus
        let glow: CGFloat = finished ? CGFloat(0.9 + 0.1 * sin(t * 8)) : 0
        drawSprite(ctx, .maris, pose: marisPose, centerX: w * 0.59, seatY: seatY, stageH: h * 0.64, bobY: bob, lanternGlow: glow)

        if finished {
            let p1 = easeOutBack(CGFloat((t - 4.0) / 0.5))
            let a1 = easeOutCubic(CGFloat((t - 4.0) / 0.3))
            drawSprite(ctx, .wick, pose: .happy, centerX: w * 0.745, seatY: seatY, stageH: h * 0.60, scaleMul: 0.78 + 0.22 * p1, bobY: -bob, alpha: a1)
            let p2 = easeOutBack(CGFloat((t - 4.18) / 0.5))
            let a2 = easeOutCubic(CGFloat((t - 4.18) / 0.3))
            drawSprite(ctx, .cove, pose: .happy, centerX: w * 0.89, seatY: seatY, stageH: h * 0.60, scaleMul: 0.78 + 0.22 * p2, bobY: bob, alpha: a2)
        } else {
            drawSprite(ctx, .wick, pose: .focus, centerX: w * 0.745, seatY: seatY, stageH: h * 0.60, bobY: bob * 0.5)
            drawSprite(ctx, .cove, pose: .focus, centerX: w * 0.89, seatY: seatY, stageH: h * 0.60, bobY: -bob * 0.5)
        }

        if t >= 4.65 && t < 7.6 {
            let a = min(easeOutCubic(CGFloat((t - 4.65) / 0.25)), easeOutCubic(CGFloat((7.6 - t) / 0.3)))
            drawSpeechBubble(ctx, text: "“Well done! Time for a little break.”", centerX: w * 0.73, bottomY: h * 0.78, alpha: a, fontSize: 23)
        }

        // Clean final URL ribbon at 7.6..10.0s
        if t >= 7.6 {
            let a = easeOutCubic(CGFloat((t - 7.6) / 0.35))
            ctx.saveGState(); ctx.setAlpha(a)
            let pill = CGRect(x: w * 0.54, y: h * 0.80, width: 520, height: 74)
            drawSoftPill(ctx, rect: pill, fillHex: 0x16433f, fillAlpha: 0.95, strokeHex: 0xffbf87, strokeAlpha: 0.55)
            drawCenteredText("Free on iOS  ·  tick-and-kin.theory-a.com", centerX: pill.midX, y: pill.midY, font: sansFont(23, weight: .bold), color: color(0xfff4dc))
            ctx.restoreGState()
        }
    }
}

@main
struct RenderLaunchKit {
    static func main() throws {
        try FileManager.default.createDirectory(at: imgDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: vidDir, withIntermediateDirectories: true)
        CTFontManagerRegisterFontsForURL(iosRoot.appendingPathComponent("Banke/Fonts/Manrope-Bold.ttf") as CFURL, .process, nil)
        try renderStaticImages()
        try renderVideos()
    }
}
