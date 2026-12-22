// Compile & run from ios/ directory:
// swiftc -O -module-cache-path /tmp/swift-modcache Banke/Core/*.swift Design/LaunchKit/render_pinterest_all_domains.swift -o /tmp/render-pinterest-all && /tmp/render-pinterest-all
import AppKit
import CoreImage
import CoreText
import Foundation

private let iosRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let outDir = iosRoot.appendingPathComponent("Design/LaunchKit/images/pinterest-batch")
private let catalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")
private let iphoneShots = iosRoot.appendingPathComponent("Release/1.1.0/screenshots/iphone")
private let ipadShots = iosRoot.appendingPathComponent("Release/1.0/screenshots/ipad-13")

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

private func savePNG(_ filename: String, width: Int = 1000, height: Int = 1500, draw: (CGContext, CGFloat, CGFloat) -> Void) throws {
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    let ctx = makeContext(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    ctx.interpolationQuality = .high
    draw(ctx, CGFloat(width), CGFloat(height))
    NSGraphicsContext.restoreGraphicsState()
    let url = outDir.appendingPathComponent(filename)
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    print("Wrote \(filename) (\(width)x\(height))")
    fflush(stdout)
}

// MARK: - Drawing Primitives

private func drawCenteredText(
    _ string: String,
    centerX: CGFloat,
    y: CGFloat,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0,
    maxWidth: CGFloat? = nil,
    lineSpacingMul: CGFloat = 0.14
) {
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    para.lineSpacing = font.pointSize * lineSpacingMul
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
    strokeAlpha: CGFloat = 0.78,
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
    scaleMul: CGFloat = 1.0,
    shadow: Bool = true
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
    if shadow {
        let shW = drawW * bounds.width * 0.60, shH = spriteScale * 0.072
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let shGrad = CGGradient(colorsSpace: cs, colors: [color(0x132830, alpha: 0.30).cgColor, color(0x132830, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
        ctx.saveGState()
        ctx.translateBy(x: centerX, y: seatY)
        ctx.scaleBy(x: 1, y: shH / max(1, shW))
        ctx.drawRadialGradient(shGrad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: shW / 2, options: [])
        ctx.restoreGState()
    }
    ctx.draw(cell, in: CGRect(x: x, y: y, width: drawW, height: drawH))
    ctx.restoreGState()
}

private struct ClockColors {
    let topStart: Int, topEnd: Int, botStart: Int, botEnd: Int, seam: Int, hinge: Int, digit: Int, sep: Int
    static let dawn   = ClockColors(topStart: 0x16433f, topEnd: 0x29675e, botStart: 0x20524c, botEnd: 0x36796c, seam: 0x103632, hinge: 0xffbf87, digit: 0xfff4dc, sep: 0x457e70)
    static let window = ClockColors(topStart: 0x233b5d, topEnd: 0x34567d, botStart: 0x294363, botEnd: 0x395d83, seam: 0x10213a, hinge: 0x8bbcd4, digit: 0xeef9ff, sep: 0x536e91)
    static let cafe   = ClockColors(topStart: 0x382e32, topEnd: 0x604744, botStart: 0x493739, botEnd: 0x68504b, seam: 0x262333, hinge: 0xe4b27d, digit: 0xffecd0, sep: 0x946b52)
    static let green  = ClockColors(topStart: 0x2a4d3c, topEnd: 0x3f6e54, botStart: 0x335b46, botEnd: 0x4b7d5f, seam: 0x1b3327, hinge: 0xd9c28a, digit: 0xf7f5e8, sep: 0x5d876f)
    static let plum   = ClockColors(topStart: 0x31234a, topEnd: 0x4c3770, botStart: 0x3b2a58, botEnd: 0x573f7e, seam: 0x1e1430, hinge: 0xf2c98c, digit: 0xf9f3ff, sep: 0x7b63a3)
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

private func drawIPhoneFrame(_ ctx: CGContext, screenshot: CGImage, center: CGPoint, height: CGFloat) {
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

    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -height * 0.024), blur: height * 0.06, color: color(0x102830, alpha: 0.34).cgColor)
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
    ctx.saveGState(); screenPath.addClip(); ctx.draw(screenshot, in: screenRect); ctx.restoreGState()

    let diW = sw * 0.245, diH = sw * 0.062
    let diRect = CGRect(x: -diW / 2, y: screenRect.maxY - diH - sw * 0.022, width: diW, height: diH)
    color(0x0c0e11).setFill()
    NSBezierPath(roundedRect: diRect, xRadius: diH / 2, yRadius: diH / 2).fill()
    ctx.restoreGState()
}

private func drawIPadFrame(_ ctx: CGContext, screenshot: CGImage, center: CGPoint, width: CGFloat) {
    let aspect = CGFloat(screenshot.height) / CGFloat(screenshot.width)
    let bezel = width * 0.028
    let rim = width * 0.009
    let sw = width - (bezel + rim) * 2
    let sh = sw * aspect
    let bh = sh + (bezel + rim) * 2
    let bodyRect = CGRect(x: -width / 2, y: -bh / 2, width: width, height: bh)
    let bezelRect = bodyRect.insetBy(dx: rim, dy: rim)
    let screenRect = bezelRect.insetBy(dx: bezel, dy: bezel)
    let oR: CGFloat = 34, bR: CGFloat = 28, sR: CGFloat = 18

    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)

    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 38, color: color(0x102830, alpha: 0.34).cgColor)
    color(0x1b2026).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    ctx.saveGState()
    bodyPath.addClip()
    NSGradient(colors: [color(0xe7dfd4), color(0xc9bfb2), color(0xb3a89a), color(0xd8cfc4)])!.draw(in: bodyRect, angle: -30)
    ctx.restoreGState()
    color(0xffffff, alpha: 0.6).setStroke(); bodyPath.lineWidth = 2; bodyPath.stroke()

    let bezelPath = NSBezierPath(roundedRect: bezelRect, xRadius: bR, yRadius: bR)
    color(0x14171c).setFill(); bezelPath.fill()

    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: sR, yRadius: sR)
    ctx.saveGState(); screenPath.addClip(); ctx.draw(screenshot, in: screenRect); ctx.restoreGState()
    ctx.restoreGState()
}

private func drawBrandBadge(_ ctx: CGContext, centerX: CGFloat, y: CGFloat, text: String, dark: Bool = false) {
    let font = sansFont(22, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font, .kern: 2.0])
    let iconS: CGFloat = 32
    let pillW = 20 + iconS + 12 + sz.width + 24
    let pillH: CGFloat = 54
    let rect = CGRect(x: centerX - pillW / 2, y: y - pillH / 2, width: pillW, height: pillH)
    drawSoftPill(ctx, rect: rect, fillHex: dark ? 0x16243a : 0xfffaf0, fillAlpha: dark ? 0.88 : 0.92, strokeHex: dark ? 0x8bbcd4 : 0xffffff, strokeAlpha: dark ? 0.45 : 0.82)
    ctx.draw(asset("brand-hourglass", "image"), in: CGRect(x: rect.minX + 16, y: rect.midY - iconS / 2, width: iconS, height: iconS))
    drawLeftText(text, x: rect.minX + 16 + iconS + 12, y: rect.midY - sz.height / 2 - 1, font: font, color: color(dark ? 0xf5f2ea : 0x163b42), kern: 2.0)
}

private func drawSpeechBubble(_ ctx: CGContext, text: String, centerX: CGFloat, bottomY: CGFloat, fontSize: CGFloat = 25) {
    let font = sansFont(fontSize, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font])
    let w = sz.width + 52, h = sz.height + 30
    let rect = CGRect(x: centerX - w / 2, y: bottomY, width: w, height: h)
    drawSoftPill(ctx, rect: rect, radius: h / 2, fillHex: 0xfffcf5, fillAlpha: 0.96, shadowAlpha: 0.20)
    drawCenteredText(text, centerX: centerX, y: rect.midY, font: font, color: color(0x14383f))
}

private func drawFooterCTA(_ ctx: CGContext, w: CGFloat, text: String, fillHex: Int, textHex: Int, strokeHex: Int? = 0xffffff, strokeAlpha: CGFloat = 0.65) {
    let foot = CGRect(x: 110, y: 42, width: w - 220, height: 70)
    drawSoftPill(ctx, rect: foot, fillHex: fillHex, fillAlpha: 0.96, strokeHex: strokeHex, strokeAlpha: strokeAlpha)
    drawCenteredText(text, centerX: w / 2, y: foot.midY, font: sansFont(26, weight: .bold), color: color(textHex))
}

private func drawTopGradient(_ ctx: CGContext, w: CGFloat, h: CGFloat, topHex: Int, midHex: Int, bottomRatio: CGFloat = 0.56, topAlpha: CGFloat = 0.96, midAlpha: CGFloat = 0.80) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let grad = CGGradient(colorsSpace: cs, colors: [color(topHex, alpha: topAlpha).cgColor, color(midHex, alpha: midAlpha).cgColor, color(midHex, alpha: 0).cgColor] as CFArray, locations: [0, 0.45, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * bottomRatio), options: [])
}

// MARK: - 12 Multi-Domain Pinterest Pins (1000x1500)

private func renderAllPins() throws {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    // =========================================================================
    // BOARD 1: AESTHETIC STUDY & IPAD SETUP
    // =========================================================================

    // 01. Dark Academia Study Clock (fixed CTA, clean App Store framing)
    try savePNG("01-study-dark-academia.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .academy, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.30)
        drawTopGradient(ctx, w: w, h: h, topHex: 0xf7f1fc, midHex: 0xf2e8fa)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "DARK ACADEMIA STUDY CLOCK")
        drawCenteredText("Late-night study,\nwithout the harsh\nalarm.", centerX: w / 2, y: h - 290, font: serifFont(74, weight: .bold), color: color(0x2e2144), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Flip clock · Quiet voice · Works offline", centerX: w / 2, y: h - 468, font: sansFont(28, weight: .bold), color: color(0x6f4b91))

        let shot = loadImage(iphoneShots.appendingPathComponent("06-luna-focus.png"))
        drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.355), height: h * 0.52)
        drawSprite(ctx, .atlas, pose: .focus, centerX: w * 0.16, seatY: h * 0.225, stageH: h * 0.28)
        drawSprite(ctx, .wisp, pose: .happy, centerX: w * 0.84, seatY: h * 0.225, stageH: h * 0.28)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0xfffaf8, textHex: 0x2e2144)
    }

    // 02. Cozy iPad Study Setup
    try savePNG("02-study-ipad-desk.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .study, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.26)
        drawTopGradient(ctx, w: w, h: h, topHex: 0xfbf5e8, midHex: 0xf6ebd7, bottomRatio: 0.50, topAlpha: 0.97, midAlpha: 0.86)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "COZY IPAD STUDY SETUP")
        drawCenteredText("Make your iPad\nfeel like a calm\nstudy desk.", centerX: w / 2, y: h - 274, font: serifFont(70, weight: .bold), color: color(0x1f352b), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Offline flip clock · No ads · No subscription", centerX: w / 2, y: h - 446, font: sansFont(27, weight: .bold), color: color(0x526b4b))

        let shot = loadImage(ipadShots.appendingPathComponent("02-pip-focus.png"))
        drawIPadFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.405), width: 545)

        drawSprite(ctx, .pip, pose: .happy, centerX: w * 0.83, seatY: 205, stageH: h * 0.20)
        drawSpeechBubble(ctx, text: "\"Time for a little break.\"", centerX: w * 0.36, bottomY: 142, fontSize: 24)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0x1f352b, textHex: 0xfbf5e8, strokeHex: 0xd9c28a, strokeAlpha: 0.55)
    }

    // =========================================================================
    // BOARD 2: COZY DESK & FLIP CLOCK IDEAS
    // =========================================================================

    // 03. Midnight Cafe Flip Clock
    try savePNG("03-desk-midnight-cafe.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .cafe, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.34)
        drawTopGradient(ctx, w: w, h: h, topHex: 0xfff5e4, midHex: 0xfcecd6)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "MIDNIGHT CAFÉ FLIP CLOCK")
        drawCenteredText("Rainy café study\nsessions, minus\nthe loud alarm.", centerX: w / 2, y: h - 298, font: serifFont(74, weight: .bold), color: color(0x2d1e1c), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Flip clock · Soft spoken break · Offline", centerX: w / 2, y: h - 486, font: sansFont(28, weight: .bold), color: color(0x8e3e22))

        drawSprite(ctx, .jun, pose: .idle, centerX: w * 0.21, seatY: h * 0.34, stageH: h * 0.33)
        drawSprite(ctx, .bean, pose: .happy, centerX: w * 0.50, seatY: h * 0.34, stageH: h * 0.33)
        drawSprite(ctx, .maple, pose: .focus, centerX: w * 0.79, seatY: h * 0.34, stageH: h * 0.33)

        let panel = CGRect(x: 100, y: 142, width: w - 200, height: 220)
        drawSoftPill(ctx, rect: panel, radius: 34, fillHex: 0xfffaf0, fillAlpha: 0.95, shadowAlpha: 0.22)
        drawFlipClock(ctx, timeString: "25:00", centerX: w / 2, centerY: panel.midY + 18, tileW: 94, tileH: 120, palette: .cafe)
        drawCenteredText("MIDNIGHT CAFÉ · JUN, BEAN & MAPLE", centerX: w / 2, y: panel.minY + 30, font: sansFont(21, weight: .bold), color: color(0x6e4738), kern: 1.8)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0x2d1e1c, textHex: 0xffecd0, strokeHex: 0xe4b27d, strokeAlpha: 0.55)
    }

    // 04. Sunrise Desk / StandBy Mode iPhone Timer
    try savePNG("04-desk-sunrise-iphone.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .harbor, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.30)
        drawTopGradient(ctx, w: w, h: h, topHex: 0xfff4e2, midHex: 0xfde8cd)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "COZY DESK PHONE SETUP")
        drawCenteredText("Turn your phone\ninto a calm sunrise\nflip clock.", centerX: w / 2, y: h - 294, font: serifFont(74, weight: .bold), color: color(0x163b42), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Works in Airplane Mode · No subscription", centerX: w / 2, y: h - 476, font: sansFont(28, weight: .bold), color: color(0x9a4c28))

        let shot = loadImage(iphoneShots.appendingPathComponent("07-dawn-patrol.png"))
        drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.355), height: h * 0.515)
        drawSprite(ctx, .wick, pose: .focus, centerX: w * 0.16, seatY: h * 0.225, stageH: h * 0.28)
        drawSprite(ctx, .cove, pose: .happy, centerX: w * 0.84, seatY: h * 0.225, stageH: h * 0.28)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0xfffaf2, textHex: 0x163b42)
    }

    // =========================================================================
    // BOARD 3: ADHD FOCUS & VISUAL TIMERS
    // =========================================================================

    // 05. Save-Heavy Checklist: 4 Timer Tweaks for ADHD Time Blindness (NO colored left borders!)
    try savePNG("05-adhd-time-blindness.png") { ctx, w, h in
        let bgGrad = CGGradient(colorsSpace: cs, colors: [color(0xfbf6ea).cgColor, color(0xf3ece0).cgColor, color(0xe6efe9).cgColor] as CFArray, locations: [0, 0.55, 1])!
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 80, text: "ADHD TIME BLINDNESS TIPS")
        drawCenteredText("4 timer tweaks\nthat help ADHD\nbrains start.", centerX: w / 2, y: h - 266, font: serifFont(70, weight: .bold), color: color(0x16383e), kern: -1.4, maxWidth: w - 110)

        let tips: [(String, String, String)] = [
            ("01", "Shrink the first block to 5 minutes", "Starting is the hard part. Once the clock is moving, momentum does the rest."),
            ("02", "Keep time visible on your desk", "Put a big flip clock next to your laptop so time doesn't quietly vanish."),
            ("03", "Ditch loud phone buzzers", "A jarring alarm spikes stress right at break time. Try a soft voice cue."),
            ("04", "Drop the streak-guilt games", "A dead virtual tree or broken streak shouldn't punish you for pausing.")
        ]

        var topY: CGFloat = h - 432
        let cardH: CGFloat = 148
        let cardGap: CGFloat = 20
        for (num, title, body) in tips {
            let card = CGRect(x: 72, y: topY - cardH, width: w - 144, height: cardH)
            drawSoftPill(ctx, rect: card, radius: 26, fillHex: 0xfffdf8, fillAlpha: 0.96, strokeHex: 0xd8e0d8, strokeAlpha: 0.85, shadowAlpha: 0.08)

            // Clean circular number badge (no left border!)
            let badge = CGRect(x: card.minX + 26, y: card.midY - 26, width: 52, height: 52)
            color(0xe7f0ea).setFill()
            NSBezierPath(ovalIn: badge).fill()
            drawCenteredText(num, centerX: badge.midX, y: badge.midY - 1, font: sansFont(22, weight: .bold), color: color(0x1f4d43))

            drawLeftText(title, x: card.minX + 98, y: card.maxY - 50, font: sansFont(27, weight: .bold), color: color(0x16383e))
            drawLeftText(body, x: card.minX + 98, y: card.maxY - 62, font: sansFont(21, weight: .medium), color: color(0x4b6166), maxWidth: card.width - 124)
            topY -= (cardH + cardGap)
        }

        // Bottom shelf + Pebble & Mochi
        let shelf = CGRect(x: 72, y: 138, width: w - 144, height: 215)
        drawRoomCrop(ctx, room: .river, box: shelf, radius: 28, seatRatio: 0.24)
        drawSprite(ctx, .pebble, pose: .happy, centerX: shelf.minX + 160, seatY: shelf.minY + 48, stageH: 225, shadow: false)
        drawSprite(ctx, .mochi, pose: .focus, centerX: shelf.maxX - 155, seatY: shelf.minY + 48, stageH: 225, shadow: false)
        drawFlipClock(ctx, timeString: "05:00", centerX: w / 2, centerY: shelf.midY + 8, tileW: 62, tileH: 80, palette: .dawn)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0x16433f, textHex: 0xfff4dc, strokeHex: 0xffbf87, strokeAlpha: 0.5)
    }

    // 06. ADHD Body Doubling Desk Buddy (Mochi)
    try savePNG("06-adhd-body-double.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .window, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.28)
        drawTopGradient(ctx, w: w, h: h, topHex: 0xf4f7fb, midHex: 0xeaf0f7)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "QUIET BODY DOUBLING APP")
        drawCenteredText("A calm desk buddy\nfor days you just\ncan't start.", centerX: w / 2, y: h - 290, font: serifFont(74, weight: .bold), color: color(0x1b2d47), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Visual flip clock · 1–60 min blocks · Offline", centerX: w / 2, y: h - 472, font: sansFont(28, weight: .bold), color: color(0x476589))

        let shot = loadImage(iphoneShots.appendingPathComponent("01-mochi-focus.png"))
        drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.36), height: h * 0.51)
        drawSprite(ctx, .mochi, pose: .happy, centerX: w * 0.16, seatY: h * 0.225, stageH: h * 0.28)
        drawSprite(ctx, .pebble, pose: .idle, centerX: w * 0.84, seatY: h * 0.225, stageH: h * 0.28)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0x1b2d47, textHex: 0xeef6ff, strokeHex: 0x8bbcd4, strokeAlpha: 0.55)
    }

    // =========================================================================
    // BOARD 4: DEEP WORK & WFH ROUTINES
    // =========================================================================

    // 07. Orbital Night Shift Dark Mode Deep Work
    try savePNG("07-work-orbital-night.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .orbit, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.34)
        drawTopGradient(ctx, w: w, h: h, topHex: 0x0b1528, midHex: 0x0d1b33, bottomRatio: 0.54, topAlpha: 0.95, midAlpha: 0.74)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "DEEP WORK FLIP CLOCK", dark: true)
        drawCenteredText("Deep work on\nthe orbital\nnight shift.", centerX: w / 2, y: h - 298, font: serifFont(76, weight: .bold), color: color(0xfff5e4), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Dark-mode flip clock · Offline · Zero ads", centerX: w / 2, y: h - 486, font: sansFont(28, weight: .bold), color: color(0x9ed4ef))

        drawSprite(ctx, .nova, pose: .idle, centerX: w * 0.21, seatY: h * 0.34, stageH: h * 0.33)
        drawSprite(ctx, .orbit, pose: .focus, centerX: w * 0.50, seatY: h * 0.34, stageH: h * 0.33)
        drawSprite(ctx, .comet, pose: .happy, centerX: w * 0.79, seatY: h * 0.34, stageH: h * 0.33)

        let panel = CGRect(x: 100, y: 142, width: w - 200, height: 220)
        drawSoftPill(ctx, rect: panel, radius: 34, fillHex: 0x101f36, fillAlpha: 0.93, strokeHex: 0x8bbcd4, strokeAlpha: 0.45, shadowAlpha: 0.35)
        drawFlipClock(ctx, timeString: "45:00", centerX: w / 2, centerY: panel.midY + 18, tileW: 94, tileH: 120, palette: .window)
        drawCenteredText("ORBITAL NIGHT SHIFT · NOVA, ORBIT & COMET", centerX: w / 2, y: panel.minY + 30, font: sansFont(20, weight: .bold), color: color(0x9ed4ef), kern: 1.6)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0xfff5e4, textHex: 0x0f1d33, strokeHex: 0x8bbcd4, strokeAlpha: 0.5)
    }

    // 08. Anti-Subscription Editorial Card (No colored left borders!)
    try savePNG("08-work-no-subscription.png") { ctx, w, h in
        let bgGrad = CGGradient(colorsSpace: cs, colors: [color(0x14262b).cgColor, color(0x1b3539).cgColor, color(0x102024).cgColor] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 80, text: "NO-SUBSCRIPTION FOCUS TIMER", dark: true)
        drawCenteredText("Stop paying $60/yr\njust to run a\n25-minute timer.", centerX: w / 2, y: h - 282, font: serifFont(70, weight: .bold), color: color(0xfff5e2), kern: -1.4, maxWidth: w - 100)
        drawCenteredText("Everything a desk clock actually needs:", centerX: w / 2, y: h - 446, font: sansFont(27, weight: .semibold), color: color(0xaad1c8))

        let items: [(String, String)] = [
            ("Free core timer & 3 buddies", "No paywall on basic sessions, no trial traps."),
            ("100% offline in Airplane Mode", "Zero ads, zero sign-ups, zero tracking."),
            ("No dying virtual trees", "Pause whenever real life interrupts your block."),
            ("Soft spoken break cues", "Gentle voice in 9 languages, or totally silent.")
        ]

        var topY: CGFloat = h - 498
        let rowH: CGFloat = 128
        let gap: CGFloat = 18
        for (title, sub) in items {
            let box = CGRect(x: 78, y: topY - rowH, width: w - 156, height: rowH)
            drawSoftPill(ctx, rect: box, radius: 24, fillHex: 0x1d3b40, fillAlpha: 0.92, strokeHex: 0x457e70, strokeAlpha: 0.55, shadowAlpha: 0.25)

            // Small warm dot indicator (clean, non-border!)
            let dot = CGRect(x: box.minX + 30, y: box.midY - 8, width: 16, height: 16)
            color(0xffbf87).setFill()
            NSBezierPath(ovalIn: dot).fill()

            drawLeftText(title, x: box.minX + 68, y: box.maxY - 50, font: sansFont(28, weight: .bold), color: color(0xfff5e2))
            drawLeftText(sub, x: box.minX + 68, y: box.maxY - 62, font: sansFont(21, weight: .medium), color: color(0xb7d4ce), maxWidth: box.width - 96)
            topY -= (rowH + gap)
        }

        // Bottom flip clock + Orbit & Mochi
        drawFlipClock(ctx, timeString: "25:00", centerX: w / 2, centerY: 268, tileW: 84, tileH: 108, palette: .dawn)
        drawSprite(ctx, .mochi, pose: .focus, centerX: 168, seatY: 196, stageH: 230, shadow: false)
        drawSprite(ctx, .orbit, pose: .happy, centerX: w - 168, seatY: 196, stageH: 230, shadow: false)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0xfff4dc, textHex: 0x14262b, strokeHex: 0xffbf87, strokeAlpha: 0.7)
    }

    // =========================================================================
    // BOARD 5: POMODORO & EXAM PREP
    // =========================================================================

    // 09. Save-Magnet Pomodoro Cheat Sheet (3 Energy Levels)
    try savePNG("09-pomodoro-cheat-sheet.png") { ctx, w, h in
        let bgGrad = CGGradient(colorsSpace: cs, colors: [color(0xfef9ef).cgColor, color(0xf7eee0).cgColor, color(0xefe6d5).cgColor] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 80, text: "POMODORO STUDY CHEAT SHEET")
        drawCenteredText("Pick the right\nstudy block for\nyour energy.", centerX: w / 2, y: h - 270, font: serifFont(72, weight: .bold), color: color(0x28211b), kern: -1.4, maxWidth: w - 110)

        let tiers: [(String, String, String, ClockColors, Companion, CompanionPose)] = [
            ("15:00", "Low-energy / ADHD start", "15 min work, 5 min break. Great for opening a hard assignment.", .dawn, .pebble, .idle),
            ("25:00", "Classic Pomodoro rhythm", "25 min work, 5 min break. Ideal for flashcards, reading & notes.", .cafe, .bean, .focus),
            ("45:00", "Deep essays & exam prep", "45 min work, 10 min break. Stay in flow on problem sets & papers.", .window, .luna, .happy)
        ]

        var topY: CGFloat = h - 446
        let cardH: CGFloat = 248
        let gap: CGFloat = 24
        for (time, title, desc, pal, buddy, pose) in tiers {
            let card = CGRect(x: 68, y: topY - cardH, width: w - 136, height: cardH)
            drawSoftPill(ctx, rect: card, radius: 30, fillHex: 0xfffdf9, fillAlpha: 0.97, strokeHex: 0xe6dac7, strokeAlpha: 0.9, shadowAlpha: 0.10)

            drawFlipClock(ctx, timeString: time, centerX: card.minX + 188, centerY: card.midY + 34, tileW: 56, tileH: 74, palette: pal)
            drawLeftText(title, x: card.minX + 36, y: card.minY + 62, font: sansFont(27, weight: .bold), color: color(0x28211b))
            drawLeftText(desc, x: card.minX + 36, y: card.minY + 52, font: sansFont(20, weight: .medium), color: color(0x5f554b), maxWidth: card.width - 245)

            let spriteSeatOffset: CGFloat = (buddy == .luna) ? 74 : 44
            let spriteStage: CGFloat = (buddy == .luna) ? 205 : 225
            drawSprite(ctx, buddy, pose: pose, centerX: card.maxX - 118, seatY: card.minY + spriteSeatOffset, stageH: spriteStage, shadow: false)
            topY -= (cardH + gap)
        }

        drawCenteredText("Save this for exam week · Free offline timer on iOS", centerX: w / 2, y: 158, font: sansFont(24, weight: .bold), color: color(0x7c5a41))
        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0x28211b, textHex: 0xfef9ef, strokeHex: 0xd9c28a, strokeAlpha: 0.55)
    }

    // 10. 50/10 Exam Study Timer (Harbor)
    try savePNG("10-pomodoro-exam-50-10.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .harbor, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.34)
        drawTopGradient(ctx, w: w, h: h, topHex: 0xfff5e6, midHex: 0xfdebd1)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "50/10 EXAM STUDY TIMER")
        drawCenteredText("Long exam study\nblocks, with zero\nstreak guilt.", centerX: w / 2, y: h - 294, font: serifFont(74, weight: .bold), color: color(0x163b42), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Custom 1–90 min blocks · Works offline", centerX: w / 2, y: h - 480, font: sansFont(28, weight: .bold), color: color(0x9a4c28))

        drawSprite(ctx, .maris, pose: .idle, centerX: w * 0.22, seatY: h * 0.34, stageH: h * 0.33)
        drawSprite(ctx, .wick, pose: .focus, centerX: w * 0.50, seatY: h * 0.34, stageH: h * 0.33)
        drawSprite(ctx, .cove, pose: .happy, centerX: w * 0.79, seatY: h * 0.34, stageH: h * 0.33)

        let panel = CGRect(x: 100, y: 142, width: w - 200, height: 220)
        drawSoftPill(ctx, rect: panel, radius: 34, fillHex: 0xfffaf2, fillAlpha: 0.95, shadowAlpha: 0.22)
        drawFlipClock(ctx, timeString: "50:00", centerX: w / 2, centerY: panel.midY + 18, tileW: 94, tileH: 120, palette: .dawn)
        drawCenteredText("50 MIN FOCUS · 10 MIN BREAK · DAWN PATROL", centerX: w / 2, y: panel.minY + 30, font: sansFont(20, weight: .bold), color: color(0x3a6462), kern: 1.8)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0x16433f, textHex: 0xfff4dc, strokeHex: 0xffbf87, strokeAlpha: 0.55)
    }

    // =========================================================================
    // BOARD 6: COZY IPHONE WIDGETS & APPS
    // =========================================================================

    // 11. Meet the Buddies Showcase Grid (6 Buddies across cozy rooms)
    try savePNG("11-apps-meet-the-buddies.png") { ctx, w, h in
        let bgGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff9f0).cgColor, color(0xf7efe4).cgColor] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 78, text: "COZY IPHONE & IPAD APP")
        drawCenteredText("Pick a desk buddy\nto keep you\ncompany.", centerX: w / 2, y: h - 258, font: serifFont(70, weight: .bold), color: color(0x1f2d34), kern: -1.4, maxWidth: w - 100)
        drawCenteredText("3 free forever · 15 illustrated buddies · Offline", centerX: w / 2, y: h - 412, font: sansFont(26, weight: .bold), color: color(0x7d5840))

        let grid: [(Companion, CompanionPose, DuoRoom, String, String)] = [
            (.mochi, .happy, .window, "Mochi", "Quiet desk cat · Free"),
            (.pip, .focus, .study, "Pip", "Study sprout · Free"),
            (.pebble, .happy, .river, "Pebble", "River otter · Free"),
            (.bean, .happy, .cafe, "Bean", "Midnight café cat"),
            (.luna, .focus, .academy, "Luna", "Star-atlas scholar"),
            (.orbit, .focus, .orbit, "Orbit", "Pocket mission bot")
        ]

        let cols = 2
        let marginX: CGFloat = 68
        let gapX: CGFloat = 24
        let gapY: CGFloat = 22
        let cardW = (w - marginX * 2 - gapX) / CGFloat(cols)
        let cardH: CGFloat = 282
        let startTopY: CGFloat = h - 458

        for (i, item) in grid.enumerated() {
            let col = i % cols
            let row = i / cols
            let x = marginX + CGFloat(col) * (cardW + gapX)
            let y = startTopY - CGFloat(row + 1) * cardH - CGFloat(row) * gapY
            let card = CGRect(x: x, y: y, width: cardW, height: cardH)
            drawSoftPill(ctx, rect: card, radius: 28, fillHex: 0xffffff, fillAlpha: 0.98, strokeHex: 0xe9dfd2, strokeAlpha: 0.9, shadowAlpha: 0.10)

            let artBox = CGRect(x: card.minX + 12, y: card.minY + 78, width: card.width - 24, height: card.height - 90)
            drawRoomCrop(ctx, room: item.2, box: artBox, radius: 20, seatRatio: 0.24)
            ctx.saveGState()
            NSBezierPath(roundedRect: artBox, xRadius: 20, yRadius: 20).addClip()
            let seatOff: CGFloat = (item.0 == .pip || item.0 == .luna) ? 56 : 36
            let stg: CGFloat = (item.0 == .pip || item.0 == .luna) ? 168 : 192
            drawSprite(ctx, item.0, pose: item.1, centerX: artBox.midX, seatY: artBox.minY + seatOff, stageH: stg, shadow: false)
            ctx.restoreGState()

            drawCenteredText(item.3, centerX: card.midX, y: card.minY + 50, font: sansFont(26, weight: .bold), color: color(0x1f2d34))
            drawCenteredText(item.4, centerX: card.midX, y: card.minY + 22, font: sansFont(18, weight: .semibold), color: color(0x6d6861))
        }

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0x16433f, textHex: 0xfff4dc, strokeHex: 0xffbf87, strokeAlpha: 0.55)
    }

    // 12. Cutest Free Flip Clock on the App Store (Pebble + iPhone)
    try savePNG("12-apps-cutest-flip-clock.png") { ctx, w, h in
        drawRoomCrop(ctx, room: .river, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.29)
        drawTopGradient(ctx, w: w, h: h, topHex: 0xf4faf7, midHex: 0xe6f3ec)

        drawBrandBadge(ctx, centerX: w / 2, y: h - 82, text: "FREE IPHONE FLIP CLOCK")
        drawCenteredText("The coziest free\nflip clock on the\nApp Store.", centerX: w / 2, y: h - 290, font: serifFont(74, weight: .bold), color: color(0x163b42), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Soft voices · 9 languages · Zero ads", centerX: w / 2, y: h - 472, font: sansFont(28, weight: .bold), color: color(0x3a6e61))

        let shot = loadImage(iphoneShots.appendingPathComponent("03-pebble-focus.png"))
        drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.355), height: h * 0.515)
        drawSprite(ctx, .pebble, pose: .happy, centerX: w * 0.16, seatY: h * 0.225, stageH: h * 0.28)
        drawSprite(ctx, .pip, pose: .focus, centerX: w * 0.84, seatY: h * 0.225, stageH: h * 0.28)

        drawFooterCTA(ctx, w: w, text: "Free on iPhone & iPad · Tick & Kin", fillHex: 0xfffcf5, textHex: 0x163b42)
    }
}

@main
struct RenderPinterestAllDomains {
    static func main() throws {
        try renderAllPins()
        print("ALL 12 PINTEREST PINS RENDERED SUCCESSFULLY.")
    }
}
