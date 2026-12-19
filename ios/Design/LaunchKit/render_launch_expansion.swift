// Compile & run from ios/ directory:
// swiftc -O -module-cache-path /tmp/swift-modcache Banke/Core/*.swift Design/LaunchKit/render_launch_expansion.swift -o /tmp/render-launch-exp && /tmp/render-launch-exp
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
private let deskPhotoURL = iosRoot.appendingPathComponent("Release/1.0/marketing/duo-desk-morning.png")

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

private func drawLeftText(_ string: String, x: CGFloat, y: CGFloat, font: NSFont, color textColor: NSColor, kern: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor, .kern: kern]
    (string as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
}

private func drawSoftPill(
    _ ctx: CGContext,
    rect: CGRect,
    radius: CGFloat? = nil,
    fillHex: Int,
    fillAlpha: CGFloat = 0.92,
    strokeHex: Int? = 0xffffff,
    strokeAlpha: CGFloat = 0.75,
    shadowAlpha: CGFloat = 0.14
) {
    let r = radius ?? rect.height / 2
    let path = NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r)
    ctx.saveGState()
    if shadowAlpha > 0 {
        ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 24, color: color(0x16323a, alpha: shadowAlpha).cgColor)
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

private func drawCoverImage(_ ctx: CGContext, image: CGImage, box: CGRect, zoom: CGFloat = 1.0, offsetX: CGFloat = 0) {
    let scale = max(box.width / CGFloat(image.width), box.height / CGFloat(image.height)) * zoom
    let drawW = CGFloat(image.width) * scale
    let drawH = CGFloat(image.height) * scale
    let drawX = box.midX - drawW / 2 + offsetX
    let drawY = box.midY - drawH / 2
    ctx.saveGState()
    ctx.clip(to: box)
    ctx.draw(image, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))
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
    let shW = drawW * bounds.width * 0.62, shH = spriteScale * 0.075
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let shGrad = CGGradient(colorsSpace: cs, colors: [color(0x132830, alpha: 0.34).cgColor, color(0x132830, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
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
                color(0xffe68a, alpha: 0.70 * lanternGlow).cgColor,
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
    static let green  = ClockColors(topStart: 0x2a4d3c, topEnd: 0x3f6e54, botStart: 0x335b46, botEnd: 0x4b7d5f, seam: 0x1b3327, hinge: 0xd9c28a, digit: 0xf7f5e8, sep: 0x5d876f)
}

private func drawFlipClock(
    _ ctx: CGContext,
    timeString: String,
    centerX: CGFloat,
    centerY: CGFloat,
    tileW: CGFloat,
    tileH: CGFloat,
    palette: ClockColors,
    flipProgress: CGFloat = 0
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
        NSGradient(starting: color(palette.topStart), ending: color(palette.topEnd))!.draw(in: CGRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2), angle: -90)
        NSGradient(starting: color(palette.botStart), ending: color(palette.botEnd))!.draw(in: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2), angle: -90)

        let f = roundedFont(tileH * 0.68, weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: color(palette.digit)]
        let sz = (s as NSString).size(withAttributes: attrs)
        let flipScaleY: CGFloat = (idx == chars.count - 1 && flipProgress > 0 && flipProgress < 1) ? max(0.25, abs(cos(flipProgress * .pi))) : 1.0
        ctx.saveGState()
        ctx.translateBy(x: r.midX, y: r.midY)
        ctx.scaleBy(x: 1, y: flipScaleY)
        (s as NSString).draw(at: CGPoint(x: -sz.width / 2, y: -sz.height / 2 - tileH * 0.02), withAttributes: attrs)
        ctx.restoreGState()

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

private func drawIPhoneFrame(_ ctx: CGContext, screenshot: CGImage, center: CGPoint, height: CGFloat, alpha: CGFloat = 1.0) {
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
    ctx.setAlpha(alpha)
    ctx.translateBy(x: center.x, y: center.y)

    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -height * 0.025), blur: height * 0.06, color: color(0x102830, alpha: 0.34).cgColor)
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

private func drawBrandBadge(_ ctx: CGContext, centerX: CGFloat, y: CGFloat, text: String, dark: Bool = false) {
    let font = sansFont(24, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font, .kern: 2.0])
    let iconS: CGFloat = 34
    let pillW = 22 + iconS + 12 + sz.width + 24
    let pillH: CGFloat = 56
    let rect = CGRect(x: centerX - pillW / 2, y: y - pillH / 2, width: pillW, height: pillH)
    drawSoftPill(ctx, rect: rect, fillHex: dark ? 0x16243a : 0xfffaf0, fillAlpha: dark ? 0.86 : 0.88, strokeHex: dark ? 0x8bbcd4 : 0xffffff, strokeAlpha: dark ? 0.45 : 0.75)
    ctx.draw(asset("brand-hourglass", "image"), in: CGRect(x: rect.minX + 18, y: rect.midY - iconS / 2, width: iconS, height: iconS))
    drawLeftText(text, x: rect.minX + 18 + iconS + 12, y: rect.midY - sz.height / 2 - 1, font: font, color: color(dark ? 0xf5f2ea : 0x163b42), kern: 2.0)
}

private func drawSpeechBubble(_ ctx: CGContext, text: String, centerX: CGFloat, bottomY: CGFloat, alpha: CGFloat = 1.0, fontSize: CGFloat = 24) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let font = sansFont(fontSize, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font])
    let w = sz.width + 58, h = sz.height + 34
    let rect = CGRect(x: centerX - w / 2, y: bottomY, width: w, height: h)
    drawSoftPill(ctx, rect: rect, radius: h / 2, fillHex: 0xfffcf5, fillAlpha: 0.95, shadowAlpha: 0.22)
    drawCenteredText(text, centerX: centerX, y: rect.midY, font: font, color: color(0x14383f))
    ctx.restoreGState()
}

private func drawClosingCard(_ ctx: CGContext, w: CGFloat, h: CGFloat, alpha: CGFloat, subtitle: String, detail: String, ctaText: String) {
    color(0xfff5e3, alpha: 0.94 * alpha).setFill()
    CGRect(x: 0, y: 0, width: w, height: h).fill()
    ctx.saveGState(); ctx.setAlpha(alpha)
    drawAppIcon(ctx, rect: CGRect(x: w / 2 - 78, y: h * 0.64, width: 156, height: 156))
    drawCenteredText("Tick & Kin", centerX: w / 2, y: h * 0.56, font: serifFont(76, weight: .bold), color: color(0x14383f), kern: -1.5)
    drawCenteredText(subtitle, centerX: w / 2, y: h * 0.495, font: sansFont(29, weight: .bold), color: color(0x8e3e22), maxWidth: w - 80)
    drawCenteredText(detail, centerX: w / 2, y: h * 0.405, font: sansFont(24, weight: .bold), color: color(0x3a5459), maxWidth: w - 90)
    let cta = CGRect(x: 96, y: h * 0.24, width: w - 192, height: 84)
    drawSoftPill(ctx, rect: cta, fillHex: 0x16433f, fillAlpha: 0.96, strokeHex: 0xffbf87, strokeAlpha: 0.55)
    drawCenteredText(ctaText, centerX: w / 2, y: cta.midY, font: sansFont(27, weight: .bold), color: color(0xfff4dc))
    ctx.restoreGState()
}

// MARK: - 3 New Pinterest Vertical Pins (1000x1500)

private func renderExtraPinterestPins() throws {
    // 1. Midnight Café Pin
    try savePNG("pinterest-pin-cafe.png", width: 1000, height: 1500) { ctx, w, h in
        drawRoomCrop(ctx, room: .cafe, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.34)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff5e4, alpha: 0.96).cgColor, color(0xfcecd6, alpha: 0.80).cgColor, color(0xfcecd6, alpha: 0).cgColor] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.56), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 84, text: "MIDNIGHT CAFÉ TIMER")
        drawCenteredText("Rainy café study\nsessions, minus\nthe loud alarm.", centerX: w / 2, y: h - 305, font: serifFont(76, weight: .bold), color: color(0x2d1e1c), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Flip clock · Soft break chime · No subscription", centerX: w / 2, y: h - 492, font: sansFont(30, weight: .bold), color: color(0x8e3e22))

        drawSprite(ctx, .jun, pose: .idle, centerX: w * 0.21, seatY: h * 0.34, stageH: h * 0.34)
        drawSprite(ctx, .bean, pose: .happy, centerX: w * 0.50, seatY: h * 0.34, stageH: h * 0.34)
        drawSprite(ctx, .maple, pose: .focus, centerX: w * 0.79, seatY: h * 0.34, stageH: h * 0.34)

        let panel = CGRect(x: 100, y: 146, width: w - 200, height: 224)
        drawSoftPill(ctx, rect: panel, radius: 36, fillHex: 0xfffaf0, fillAlpha: 0.95, shadowAlpha: 0.22)
        drawFlipClock(ctx, timeString: "25:00", centerX: w / 2, centerY: panel.midY + 18, tileW: 96, tileH: 122, palette: .cafe)
        drawCenteredText("MIDNIGHT CAFÉ · JUN, BEAN & MAPLE", centerX: w / 2, y: panel.minY + 32, font: sansFont(22, weight: .bold), color: color(0x6e4738), kern: 2.0)

        let foot = CGRect(x: 130, y: 44, width: w - 260, height: 72)
        drawSoftPill(ctx, rect: foot, fillHex: 0x2d1e1c, fillAlpha: 0.95, strokeHex: 0xe4b27d, strokeAlpha: 0.55)
        drawCenteredText("Try free in browser or on iOS", centerX: w / 2, y: foot.midY, font: sansFont(28, weight: .bold), color: color(0xffecd0))
    }

    // 2. Moonlight Academy Pin
    try savePNG("pinterest-pin-academy.png", width: 1000, height: 1500) { ctx, w, h in
        drawRoomCrop(ctx, room: .academy, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.30)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xf7f1fc, alpha: 0.96).cgColor, color(0xf2e8fa, alpha: 0.80).cgColor, color(0xf2e8fa, alpha: 0).cgColor] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.56), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 84, text: "DARK ACADEMIA STUDY CLOCK")
        drawCenteredText("Late-night study\nunder candlelight.", centerX: w / 2, y: h - 265, font: serifFont(76, weight: .bold), color: color(0x2e2144), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Flip clock · Widgets · Live Activities", centerX: w / 2, y: h - 410, font: sansFont(30, weight: .bold), color: color(0x6f4b91))

        let shot = loadImage(shotsDir.appendingPathComponent("06-luna-focus.png"))
        drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.365), height: h * 0.55)
        drawSprite(ctx, .atlas, pose: .focus, centerX: w * 0.16, seatY: h * 0.24, stageH: h * 0.30)
        drawSprite(ctx, .wisp, pose: .happy, centerX: w * 0.84, seatY: h * 0.24, stageH: h * 0.30)

        let foot = CGRect(x: 130, y: 44, width: w - 260, height: 72)
        drawSoftPill(ctx, rect: foot, fillHex: 0xfffaf8, fillAlpha: 0.95)
        drawCenteredText("Try free in browser or on iOS", centerX: w / 2, y: foot.midY, font: sansFont(28, weight: .bold), color: color(0x2e2144))
    }

    // 3. Orbital Night Shift Pin
    try savePNG("pinterest-pin-orbital.png", width: 1000, height: 1500) { ctx, w, h in
        drawRoomCrop(ctx, room: .orbit, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.34)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0x0b1528, alpha: 0.94).cgColor, color(0x0d1b33, alpha: 0.72).cgColor, color(0x0d1b33, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.56), options: [])

        drawBrandBadge(ctx, centerX: w / 2, y: h - 84, text: "DEEP WORK FLIP CLOCK", dark: true)
        drawCenteredText("Deep work on\nthe orbital\nnight shift.", centerX: w / 2, y: h - 305, font: serifFont(78, weight: .bold), color: color(0xfff5e4), kern: -1.5, maxWidth: w - 100)
        drawCenteredText("Dark-mode flip clock · Offline · Zero ads", centerX: w / 2, y: h - 492, font: sansFont(29, weight: .bold), color: color(0x9ed4ef))

        drawSprite(ctx, .nova, pose: .idle, centerX: w * 0.21, seatY: h * 0.34, stageH: h * 0.34)
        drawSprite(ctx, .orbit, pose: .focus, centerX: w * 0.50, seatY: h * 0.34, stageH: h * 0.34)
        drawSprite(ctx, .comet, pose: .happy, centerX: w * 0.79, seatY: h * 0.34, stageH: h * 0.34)

        let panel = CGRect(x: 100, y: 146, width: w - 200, height: 224)
        drawSoftPill(ctx, rect: panel, radius: 36, fillHex: 0x101f36, fillAlpha: 0.92, strokeHex: 0x8bbcd4, strokeAlpha: 0.45, shadowAlpha: 0.35)
        drawFlipClock(ctx, timeString: "45:00", centerX: w / 2, centerY: panel.midY + 18, tileW: 96, tileH: 122, palette: .window)
        drawCenteredText("ORBITAL NIGHT SHIFT · NOVA, ORBIT & COMET", centerX: w / 2, y: panel.minY + 32, font: sansFont(21, weight: .bold), color: color(0x9ed4ef), kern: 1.8)

        let foot = CGRect(x: 130, y: 44, width: w - 260, height: 72)
        drawSoftPill(ctx, rect: foot, fillHex: 0xfffaf0, fillAlpha: 0.95)
        drawCenteredText("Try free in browser or on iOS", centerX: w / 2, y: foot.midY, font: sansFont(28, weight: .bold), color: color(0x10213a))
    }
}

// MARK: - Video Encoder (Swift -> ffmpeg with -nostdin)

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
        "-c:v", "libx264", "-preset", "medium", "-crf", "19", "-pix_fmt", "yuv420p",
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
                pipe.fileHandleForWriting.write(Data(bytes: dataPtr, count: byteCount))
            }
        }
    }
    pipe.fileHandleForWriting.closeFile()
    proc.waitUntilExit()
    guard proc.terminationStatus == 0 else { fatalError("ffmpeg video encode failed for \(filename)") }

    let durStr = String(format: "%.2f", durationSec)
    var args = ["-nostdin", "-y", "-loglevel", "error", "-i", rawVideoURL.path]
    args += ["-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo:d=\(durStr)"]
    var filterParts: [String] = []
    var mixLabels: [String] = ["[1:a]"]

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
    mux.standardInput = FileHandle.nullDevice
    mux.arguments = args
    try mux.run()
    mux.waitUntilExit()
    try? FileManager.default.removeItem(at: rawVideoURL)
    guard mux.terminationStatus == 0 else { fatalError("ffmpeg audio mux failed for \(filename)") }
    print("Wrote video \(finalURL.lastPathComponent) (\(width)x\(height), \(durationSec)s)")
    fflush(stdout)
}

// MARK: - 4 New Verticalized Hook Videos (720x1280)

private func renderVerticalHookVideos() throws {
    // Video 4: ADHD / Guilt-Free Vertical Hook (10.5s)
    try renderVideo(
        filename: "video-04-hook-adhd-guiltfree.mp4",
        width: 720, height: 1280, fps: 30, durationSec: 10.5,
        audioCues: [
            AudioCue(relativePath: "Banke/Audio/Voices/en/pip/greeting.m4a", delayMs: 3250, gain: 1.08),
            AudioCue(relativePath: "Banke/Audio/Voices/en/pip/go.m4a", delayMs: 6000, gain: 1.0),
            AudioCue(relativePath: "Banke/completion.wav", delayMs: 8400, gain: 0.72)
        ]
    ) { ctx, w, h, t in
        let bob = CGFloat(sin(t * 3.4)) * 4.5
        if t < 3.1 {
            NSGradient(starting: color(0xfff5e3), ending: color(0xf7e6d4))!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)
            drawBrandBadge(ctx, centerX: w / 2, y: h * 0.86, text: "NO GUILT · NO SUBSCRIPTION")
            drawCenteredText("Downloaded 4 focus apps\nthis year and quit when\na virtual tree died?", centerX: w / 2, y: h * 0.65, font: serifFont(52, weight: .bold), color: color(0x14383f), kern: -1.1, maxWidth: w - 84)
            let a = easeOutCubic(CGFloat((t - 0.8) / 0.45))
            ctx.saveGState(); ctx.setAlpha(a)
            drawCenteredText("There’s a gentler way to focus.", centerX: w / 2, y: h * 0.47, font: sansFont(30, weight: .bold), color: color(0x9a4629))
            ctx.restoreGState()
            drawSprite(ctx, .pip, pose: .idle, centerX: w * 0.50, seatY: h * 0.16, stageH: h * 0.34, bobY: bob)
        } else if t < 8.4 {
            let localT = t - 3.1
            drawRoomCrop(ctx, room: .study, box: CGRect(x: 0, y: 0, width: w, height: h), panX: CGFloat(sin(localT * 0.5)) * 16, seatRatio: 0.35)
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff6e7, alpha: 0.94).cgColor, color(0xfff3de, alpha: 0.64).cgColor, color(0xfff3de, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
            ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.58), options: [])

            drawBrandBadge(ctx, centerX: w / 2, y: h - 76, text: "ZERO GUILT · ZERO STREAKS")
            drawCenteredText("Zero streaks. Zero guilt.\nJust calm company.", centerX: w / 2, y: h - 196, font: serifFont(52, weight: .bold), color: color(0x14383f), kern: -1.0, maxWidth: w - 80)

            let p1 = easeOutBack(CGFloat(localT / 0.45))
            let p2 = easeOutBack(CGFloat((localT - 0.15) / 0.45))
            let p3 = easeOutBack(CGFloat((localT - 0.30) / 0.45))
            drawSprite(ctx, .mochi, pose: .happy, centerX: w * 0.22, seatY: h * 0.35, stageH: h * 0.38, scaleMul: 0.8 + 0.2 * p1, bobY: bob)
            drawSprite(ctx, .pip, pose: t < 6.0 ? .focus : .happy, centerX: w * 0.50, seatY: h * 0.35, stageH: h * 0.40, scaleMul: 0.8 + 0.2 * p2, bobY: -bob * 0.8)
            drawSprite(ctx, .pebble, pose: .happy, centerX: w * 0.78, seatY: h * 0.35, stageH: h * 0.38, scaleMul: 0.8 + 0.2 * p3, bobY: bob * 0.9)

            if t >= 3.3 && t < 5.9 {
                let a = min(easeOutCubic(CGFloat((t - 3.3) / 0.25)), easeOutCubic(CGFloat((5.9 - t) / 0.25)))
                drawSpeechBubble(ctx, text: "“One page, one little spell at a time.”", centerX: w / 2, bottomY: h * 0.67, alpha: a, fontSize: 23)
            } else if t >= 6.0 && t < 8.1 {
                drawSpeechBubble(ctx, text: "“Let’s begin!”", centerX: w / 2, bottomY: h * 0.67, alpha: 1.0, fontSize: 27)
            }

            let card = CGRect(x: 56, y: 68, width: w - 112, height: 214)
            drawSoftPill(ctx, rect: card, radius: 34, fillHex: 0xfffaf0, fillAlpha: 0.95, shadowAlpha: 0.20)
            let timeStr = t < 6.0 ? "25:00" : (t < 7.1 ? "24:59" : "24:58")
            let flipP: CGFloat = t < 6.0 ? 0 : (t < 7.1 ? CGFloat((t - 6.0) / 0.22) : CGFloat((t - 7.1) / 0.22))
            drawFlipClock(ctx, timeString: timeStr, centerX: w / 2, centerY: card.midY + 18, tileW: 84, tileH: 108, palette: .green, flipProgress: min(1, max(0, flipP)))
            drawCenteredText("MOCHI · PIP · PEBBLE", centerX: w / 2, y: card.minY + 34, font: sansFont(19, weight: .bold), color: color(0x2a4d3c), kern: 2.0)
        } else {
            drawRoomCrop(ctx, room: .study, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.35)
            drawClosingCard(ctx, w: w, h: h, alpha: easeOutCubic(CGFloat((t - 8.4) / 0.4)),
                            subtitle: "Gentle focus without the guilt",
                            detail: "Free to start · 100% offline\nNo ads · No account · No subscription",
                            ctaText: "Search \"Tick & Kin\" on iOS")
        }
    }

    // Video 5: Foldable Tabletop Clock Hardware Bait (10.5s)
    try renderVideo(
        filename: "video-05-hook-iphone-duo.mp4",
        width: 720, height: 1280, fps: 30, durationSec: 10.5,
        audioCues: [
            AudioCue(relativePath: "Banke/Audio/Voices/en/mochi/greeting.m4a", delayMs: 350, gain: 1.05),
            AudioCue(relativePath: "Banke/Audio/Voices/en/mochi/go.m4a", delayMs: 4200, gain: 1.0),
            AudioCue(relativePath: "Banke/completion.wav", delayMs: 8400, gain: 0.72)
        ]
    ) { ctx, w, h, t in
        if t < 3.5 {
            let desk = loadImage(deskPhotoURL)
            let zoom = 1.04 + CGFloat(t) * 0.025
            drawCoverImage(ctx, image: desk, box: CGRect(x: 0, y: 0, width: w, height: h), zoom: zoom)
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff6e7, alpha: 0.96).cgColor, color(0xfff3de, alpha: 0.80).cgColor, color(0xfff3de, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
            ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.56), options: [])

            drawBrandBadge(ctx, centerX: w / 2, y: h - 78, text: "FOLDABLE DESK CLOCK")
            drawCenteredText("Fold your phone into\na cozy flip clock\nbeside your laptop", centerX: w / 2, y: h - 230, font: serifFont(52, weight: .bold), color: color(0x14383f), kern: -1.1, maxWidth: w - 80)

            let pill = CGRect(x: 78, y: 74, width: w - 156, height: 84)
            drawSoftPill(ctx, rect: pill, fillHex: 0xfffaf0, fillAlpha: 0.94, shadowAlpha: 0.24)
            drawCenteredText("“A little company. A little progress.”", centerX: w / 2, y: pill.midY, font: sansFont(24, weight: .bold), color: color(0x14383f))
        } else if t < 8.4 {
            let isSecond = t >= 5.95
            let localT = isSecond ? (t - 5.95) : (t - 3.5)
            drawRoomCrop(ctx, room: isSecond ? .harbor : .window, box: CGRect(x: 0, y: 0, width: w, height: h), panX: CGFloat(localT) * 14 - 12, seatRatio: 0.30)
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff6e7, alpha: 0.95).cgColor, color(0xfff3de, alpha: 0.72).cgColor, color(0xfff3de, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
            ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.60), options: [])

            let a = easeOutCubic(CGFloat(localT / 0.30))
            ctx.saveGState(); ctx.setAlpha(a)
            drawBrandBadge(ctx, centerX: w / 2, y: h - 76, text: isSecond ? "WIDGETS & LIVE ACTIVITIES" : "FREE TO START")
            drawCenteredText(isSecond ? "Lock Screen timer +\nseven painted worlds" : "Tactile flip clock +\n3 free companions", centerX: w / 2, y: h - 196, font: serifFont(52, weight: .bold), color: color(0x14383f), kern: -1.1, maxWidth: w - 80)
            ctx.restoreGState()

            let shot = loadImage(shotsDir.appendingPathComponent(isSecond ? "07-dawn-patrol.png" : "01-mochi-focus.png"))
            let scale = 0.92 + 0.08 * easeOutCubic(CGFloat(localT / 0.35))
            drawIPhoneFrame(ctx, screenshot: shot, center: CGPoint(x: w * 0.50, y: h * 0.39), height: h * 0.58 * scale, alpha: a)

            let foot = CGRect(x: 92, y: 44, width: w - 184, height: 66)
            drawSoftPill(ctx, rect: foot, fillHex: 0x16433f, fillAlpha: 0.95, strokeHex: 0xffbf87, strokeAlpha: 0.55)
            drawCenteredText("No ads · No account · Zero subscriptions", centerX: w / 2, y: foot.midY, font: sansFont(22, weight: .bold), color: color(0xfff4dc))
        } else {
            drawRoomCrop(ctx, room: .harbor, box: CGRect(x: 0, y: 0, width: w, height: h), seatRatio: 0.32)
            drawClosingCard(ctx, w: w, h: h, alpha: easeOutCubic(CGFloat((t - 8.4) / 0.4)),
                            subtitle: "Your calm desk clock on iPhone & iPad",
                            detail: "15 companions · 7 painted rooms\n100% offline · Never a subscription",
                            ctaText: "Search \"Tick & Kin\" on iOS")
        }
    }

    // Video 6: Late-Night Finals / Midnight Café Vertical Hook (10.5s)
    try renderVideo(
        filename: "video-06-hook-midnight-cafe.mp4",
        width: 720, height: 1280, fps: 30, durationSec: 10.5,
        audioCues: [
            AudioCue(relativePath: "Banke/Audio/Voices/en/jun/greeting.m4a", delayMs: 350, gain: 1.08),
            AudioCue(relativePath: "Banke/Audio/Voices/en/jun/3.m4a", delayMs: 2800, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/jun/2.m4a", delayMs: 3500, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/jun/1.m4a", delayMs: 4200, gain: 1.0),
            AudioCue(relativePath: "Banke/Audio/Voices/en/jun/go.m4a", delayMs: 4950, gain: 1.05),
            AudioCue(relativePath: "Banke/completion.wav", delayMs: 8350, gain: 0.72)
        ]
    ) { ctx, w, h, t in
        let pan = CGFloat(sin(t * 0.45)) * 18
        drawRoomCrop(ctx, room: .cafe, box: CGRect(x: 0, y: 0, width: w, height: h), panX: pan, seatRatio: 0.36)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xfff5e4, alpha: 0.94).cgColor, color(0xfcecd6, alpha: 0.64).cgColor, color(0xfcecd6, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.58), options: [])

        let bob = CGFloat(sin(t * 3.1)) * 4.5
        if t < 8.35 {
            drawBrandBadge(ctx, centerX: w / 2, y: h - 78, text: "MIDNIGHT CAFÉ")
            if t < 5.6 {
                drawCenteredText("Studying past midnight\nwithout a blaring\nalarm clock", centerX: w / 2, y: h - 220, font: serifFont(50, weight: .bold), color: color(0x2d1e1c), kern: -1.0, maxWidth: w - 80)
            } else {
                let a = easeOutCubic(CGFloat((t - 5.6) / 0.4))
                ctx.saveGState(); ctx.setAlpha(a)
                drawCenteredText("Midnight Café\nJun, Bean & Maple", centerX: w / 2, y: h - 206, font: serifFont(54, weight: .bold), color: color(0x2d1e1c), kern: -1.0, maxWidth: w - 80)
                ctx.restoreGState()
            }

            let junX: CGFloat = t < 5.6 ? w * 0.50 : w * (0.50 - 0.28 * easeOutCubic(CGFloat((t - 5.6) / 0.5)))
            drawSprite(ctx, .jun, pose: t < 4.95 ? .idle : .focus, centerX: junX, seatY: h * 0.36, stageH: h * 0.42, bobY: bob)

            if t >= 5.65 {
                let p1 = easeOutBack(CGFloat((t - 5.65) / 0.5))
                let a1 = easeOutCubic(CGFloat((t - 5.65) / 0.3))
                drawSprite(ctx, .bean, pose: .happy, centerX: w * 0.50, seatY: h * 0.36, stageH: h * 0.39, scaleMul: 0.78 + 0.22 * p1, bobY: -bob * 0.8, alpha: a1)
                let p2 = easeOutBack(CGFloat((t - 5.85) / 0.5))
                let a2 = easeOutCubic(CGFloat((t - 5.85) / 0.3))
                drawSprite(ctx, .maple, pose: .focus, centerX: w * 0.79, seatY: h * 0.36, stageH: h * 0.39, scaleMul: 0.78 + 0.22 * p2, bobY: bob * 0.9, alpha: a2)
            }

            if t >= 0.35 && t < 2.6 {
                let a = min(easeOutCubic(CGFloat((t - 0.35) / 0.25)), easeOutCubic(CGFloat((2.6 - t) / 0.25)))
                drawSpeechBubble(ctx, text: "“The café is open. Take your time.”", centerX: w / 2, bottomY: h * 0.655, alpha: a, fontSize: 23)
            } else if t >= 2.8 && t < 5.55 {
                let txt = t < 3.5 ? "Three..." : (t < 4.2 ? "Two..." : (t < 4.95 ? "One..." : "Let’s begin!"))
                drawSpeechBubble(ctx, text: txt, centerX: w / 2, bottomY: h * 0.655, alpha: 1.0, fontSize: 27)
            }

            let card = CGRect(x: 56, y: 68, width: w - 112, height: 214)
            drawSoftPill(ctx, rect: card, radius: 34, fillHex: 0xfffaf0, fillAlpha: 0.95, shadowAlpha: 0.22)
            let timeStr = t < 5.0 ? "25:00" : (t < 6.0 ? "24:59" : (t < 7.0 ? "24:58" : "24:57"))
            let flipP: CGFloat = t < 5.0 ? 0 : CGFloat((t - floor(t)) / 0.22)
            drawFlipClock(ctx, timeString: timeStr, centerX: w / 2, centerY: card.midY + 18, tileW: 84, tileH: 108, palette: .cafe, flipProgress: min(1, max(0, flipP)))
            drawCenteredText(t < 5.0 ? "LATE-NIGHT STUDY SESSION" : "FOCUSING · MIDNIGHT CAFÉ", centerX: w / 2, y: card.minY + 34, font: sansFont(19, weight: .bold), color: color(0x6e4738), kern: 2.0)
        } else {
            drawClosingCard(ctx, w: w, h: h, alpha: easeOutCubic(CGFloat((t - 8.35) / 0.4)),
                            subtitle: "Your cozy late-night study café",
                            detail: "Free to start · 100% offline\nNo ads · No account · No subscription",
                            ctaText: "Search \"Tick & Kin\" on iOS")
        }
    }

    // Video 7: Parent / Kid iPad Homework Hook (10.5s)
    try renderVideo(
        filename: "video-07-hook-parent-ipad.mp4",
        width: 720, height: 1280, fps: 30, durationSec: 10.5,
        audioCues: [
            AudioCue(relativePath: "Banke/Audio/Voices/en/pebble/greeting.m4a", delayMs: 350, gain: 1.08),
            AudioCue(relativePath: "Banke/completion.wav", delayMs: 4200, gain: 0.80),
            AudioCue(relativePath: "Banke/Audio/Voices/en/pebble/focusComplete.m4a", delayMs: 4950, gain: 1.08)
        ]
    ) { ctx, w, h, t in
        let pan = CGFloat(sin(t * 0.4)) * 14
        drawRoomCrop(ctx, room: .river, box: CGRect(x: 0, y: 0, width: w, height: h), panX: pan, seatRatio: 0.36)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let topGrad = CGGradient(colorsSpace: cs, colors: [color(0xf4f9fc, alpha: 0.96).cgColor, color(0xf0f7fb, alpha: 0.72).cgColor, color(0xf0f7fb, alpha: 0).cgColor] as CFArray, locations: [0, 0.48, 1])!
        ctx.drawLinearGradient(topGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.56), options: [])

        let bob = CGFloat(sin(t * 3.4)) * 4.5
        let finished = t >= 4.2

        if t < 8.35 {
            drawBrandBadge(ctx, centerX: w / 2, y: h - 78, text: finished ? "OFFLINE · ZERO ADS" : "iPAD HOMEWORK TIMER")
            drawCenteredText(
                finished ? "Gentle spoken breaks\ninstead of harsh\nkitchen buzzers" : "The offline iPad\nhomework timer that\ndoesn’t make you nag",
                centerX: w / 2, y: h - 222, font: serifFont(50, weight: .bold), color: color(0x14383f), kern: -1.0, maxWidth: w - 80
            )

            let pebbleX: CGFloat = finished ? w * (0.50 + 0.0 * easeOutCubic(CGFloat((t - 4.2) / 0.4))) : w * 0.50
            drawSprite(ctx, .pebble, pose: finished ? .happy : .focus, centerX: pebbleX, seatY: h * 0.36, stageH: h * 0.42, bobY: bob)

            if finished {
                let p1 = easeOutBack(CGFloat((t - 4.35) / 0.5))
                let a1 = easeOutCubic(CGFloat((t - 4.35) / 0.3))
                drawSprite(ctx, .mochi, pose: .happy, centerX: w * 0.21, seatY: h * 0.36, stageH: h * 0.38, scaleMul: 0.78 + 0.22 * p1, bobY: -bob * 0.8, alpha: a1)
                let p2 = easeOutBack(CGFloat((t - 4.55) / 0.5))
                let a2 = easeOutCubic(CGFloat((t - 4.55) / 0.3))
                drawSprite(ctx, .pip, pose: .happy, centerX: w * 0.79, seatY: h * 0.36, stageH: h * 0.38, scaleMul: 0.78 + 0.22 * p2, bobY: bob * 0.9, alpha: a2)
            }

            if t >= 0.35 && t < 3.6 {
                let a = min(easeOutCubic(CGFloat((t - 0.35) / 0.25)), easeOutCubic(CGFloat((3.6 - t) / 0.25)))
                drawSpeechBubble(ctx, text: "“One little ripple at a time.”", centerX: w / 2, bottomY: h * 0.65, alpha: a, fontSize: 25)
            } else if t >= 4.95 && t < 8.0 {
                let a = min(easeOutCubic(CGFloat((t - 4.95) / 0.25)), easeOutCubic(CGFloat((8.0 - t) / 0.25)))
                drawSpeechBubble(ctx, text: "“Well done! Time for a little break.”", centerX: w / 2, bottomY: h * 0.65, alpha: a, fontSize: 23)
            }

            let card = CGRect(x: 56, y: 68, width: w - 112, height: 214)
            drawSoftPill(ctx, rect: card, radius: 34, fillHex: 0xfffaf0, fillAlpha: 0.95, shadowAlpha: 0.20)
            let timeStr = t < 2.2 ? "00:02" : (t < 4.2 ? "00:01" : "00:00")
            let flipP: CGFloat = t < 2.2 ? 0 : (t < 4.2 ? CGFloat((t - 2.2) / 0.22) : CGFloat((t - 4.2) / 0.22))
            drawFlipClock(ctx, timeString: timeStr, centerX: w / 2, centerY: card.midY + 18, tileW: 84, tileH: 108, palette: .window, flipProgress: min(1, max(0, flipP)))
            drawCenteredText(finished ? "BREAK TIME · PEBBLE" : "10-MIN HOMEWORK BLOCK", centerX: w / 2, y: card.minY + 34, font: sansFont(19, weight: .bold), color: color(finished ? 0x9a4629 : 0x233b5d), kern: 1.8)
        } else {
            drawClosingCard(ctx, w: w, h: h, alpha: easeOutCubic(CGFloat((t - 8.35) / 0.4)),
                            subtitle: "Safe, calm focus for iPad & iPhone",
                            detail: "1-min quick blocks to full sessions\n100% offline · Zero ads · No account",
                            ctaText: "Search \"Tick & Kin\" on iOS")
        }
    }
}

@main
struct RenderLaunchExpansion {
    static func main() throws {
        CTFontManagerRegisterFontsForURL(iosRoot.appendingPathComponent("Banke/Fonts/Manrope-Bold.ttf") as CFURL, .process, nil)
        try renderExtraPinterestPins()
        try renderVerticalHookVideos()
    }
}
