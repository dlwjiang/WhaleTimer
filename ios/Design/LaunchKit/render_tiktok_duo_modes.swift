import AppKit
import CoreGraphics
import CoreText
import Foundation

// MARK: - Paths & Asset Loading

let iosRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let catalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")
let marketingDir = iosRoot.appendingPathComponent("Release/1.0/marketing")
let vidDir = iosRoot.appendingPathComponent("Design/LaunchKit/videos/tiktok-batch-1")
let previewDir = vidDir.appendingPathComponent("qa-frames")

private var imageCache: [String: CGImage] = [:]

private func loadImage(_ url: URL) -> CGImage {
    if let hit = imageCache[url.path] { return hit }
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Missing image: \(url.path)")
    }
    imageCache[url.path] = img
    return img
}

private func asset(_ name: String, _ suffix: String) -> CGImage {
    let dir = catalog.appendingPathComponent("\(name).imageset")
    for ext in ["png", "jpg"] {
        let u = dir.appendingPathComponent("\(suffix).\(ext)")
        if FileManager.default.fileExists(atPath: u.path) { return loadImage(u) }
    }
    let contents = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
    if let first = contents.first(where: { $0.pathExtension == "png" || $0.pathExtension == "jpg" }) {
        return loadImage(first)
    }
    fatalError("Missing asset \(name)")
}

private var spriteCache: [String: CGImage] = [:]

private func spritePose(_ companion: Companion, pose: CompanionPose) -> CGImage {
    let idx = pose.frameIndex
    let key = "\(companion.duoSprite)-\(idx)"
    if let hit = spriteCache[key] { return hit }
    let sheet = asset(companion.duoSprite, "sheet")
    let w = sheet.width / 2, h = sheet.height / 2
    let col = idx % 2, row = idx / 2
    let cropped = sheet.cropping(to: CGRect(x: col * w, y: row * h, width: w, height: h))!
    spriteCache[key] = cropped
    return cropped
}

private func makeContext(width: Int, height: Int) -> CGContext {
    CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

// MARK: - Math & Easing

private func clamp01(_ x: CGFloat) -> CGFloat { max(0, min(1, x)) }
private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * clamp01(t) }
private func easeOutCubic(_ x: CGFloat) -> CGFloat { let t = clamp01(x); return 1 - pow(1 - t, 3) }
private func easeInOutCubic(_ x: CGFloat) -> CGFloat {
    let t = clamp01(x)
    return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
}

private func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
        green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255,
        alpha: alpha
    )
}

private func roundedFont(_ size: CGFloat, weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let desc = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: desc, size: size) {
        return f
    }
    return base
}

private func sansFont(_ size: CGFloat, weight: NSFont.Weight) -> NSFont {
    if weight == .bold || weight == .heavy, let f = NSFont(name: "Manrope-Bold", size: size) {
        return f
    }
    return NSFont.systemFont(ofSize: size, weight: weight)
}

// MARK: - Authentic App Themes (from Banke/Views/Palette.swift)

private struct AppTheme {
    let topStart: UInt32
    let topEnd: UInt32
    let botStart: UInt32
    let botEnd: UInt32
    let base: UInt32
    let digit: UInt32
    let seam: UInt32
    let hinge: UInt32
    let sep: UInt32
    let accent: UInt32
    let soft: UInt32

    static func forCompanion(_ c: Companion) -> AppTheme {
        switch c {
        case .mochi, .pebble:
            return AppTheme(
                topStart: 0x3b6387, topEnd: 0x305373, botStart: 0x4b7496, botEnd: 0x3c6384,
                base: 0x26415c, digit: 0xffffff, seam: 0x1d344c, hinge: 0x6b92b5,
                sep: 0x8ea7be, accent: 0x3b6ea5, soft: 0xeaf1fa
            )
        case .pip:
            return AppTheme(
                topStart: 0x6c4c37, topEnd: 0x5c3f2c, botStart: 0x7b5842, botEnd: 0x684833,
                base: 0x473020, digit: 0xfff5e4, seam: 0x3a2518, hinge: 0xc29972,
                sep: 0xa68974, accent: 0xa35a2a, soft: 0xf7eee6
            )
        case .jun, .bean, .maple:
            return AppTheme(
                topStart: 0x6c544b, topEnd: 0x59423a, botStart: 0x7a6258, botEnd: 0x664f46,
                base: 0x3f2d27, digit: 0xfff3df, seam: 0x33231d, hinge: 0xdba878,
                sep: 0xb8967c, accent: 0xa35a2a, soft: 0xf7eee6
            )
        case .luna, .atlas, .wisp:
            return AppTheme(
                topStart: 0xfaf7ff, topEnd: 0xede5fb, botStart: 0xf5effc, botEnd: 0xe3d6f6,
                base: 0xcabce0, digit: 0x514066, seam: 0xb9a8d4, hinge: 0xa992c9,
                sep: 0x8f7ba8, accent: 0x7c5ca8, soft: 0xf1ecfa
            )
        case .nova, .orbit, .comet:
            return AppTheme(
                topStart: 0x336578, topEnd: 0x285465, botStart: 0x40788c, botEnd: 0x316274,
                base: 0x1d3d4a, digit: 0xf8fcff, seam: 0x152f3a, hinge: 0x83b8cb,
                sep: 0x8ab0be, accent: 0x227788, soft: 0xe5f4f6
            )
        case .maris, .wick, .cove:
            return AppTheme(
                topStart: 0x2f6865, topEnd: 0x255654, botStart: 0x3c7b77, botEnd: 0x2d6461,
                base: 0x1d4341, digit: 0xfff5e4, seam: 0x173634, hinge: 0xe0a278,
                sep: 0x8ea9a6, accent: 0x1f6e68, soft: 0xf8efe6
            )
        }
    }
}

// MARK: - Drawing Primitives

private func drawRoundedBox(
    _ ctx: CGContext,
    rect: CGRect,
    radius: CGFloat,
    fill: NSColor? = nil,
    stroke: NSColor? = nil,
    lineWidth: CGFloat = 1,
    shadowColor: NSColor? = nil,
    shadowBlur: CGFloat = 0,
    shadowY: CGFloat = 0
) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    ctx.saveGState()
    if let sc = shadowColor {
        ctx.setShadow(offset: CGSize(width: 0, height: shadowY), blur: shadowBlur, color: sc.cgColor)
    }
    if let fill = fill {
        fill.setFill()
        path.fill()
    }
    ctx.restoreGState()
    if let stroke = stroke {
        stroke.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }
}

private func drawText(_ text: String, centerX: CGFloat, centerY: CGFloat, font: NSFont, color: NSColor, kern: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern]
    let sz = (text as NSString).size(withAttributes: attrs)
    (text as NSString).draw(at: CGPoint(x: centerX - sz.width / 2, y: centerY - sz.height / 2), withAttributes: attrs)
}

private func drawLeftText(_ text: String, x: CGFloat, centerY: CGFloat, font: NSFont, color: NSColor, kern: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern]
    let sz = (text as NSString).size(withAttributes: attrs)
    (text as NSString).draw(at: CGPoint(x: x, y: centerY - sz.height / 2), withAttributes: attrs)
}

private func drawTikTokHookPill(_ ctx: CGContext, text: String, centerX: CGFloat, centerY: CGFloat, dark: Bool = false, fontSize: CGFloat = 35, alpha: CGFloat = 1) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let font = sansFont(fontSize, weight: .bold)
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    style.lineHeightMultiple = 1.12
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: dark ? color(0xffffff) : color(0x13191e),
        .paragraphStyle: style
    ]
    let str = NSAttributedString(string: text, attributes: attrs)
    let box = str.boundingRect(with: CGSize(width: 900, height: 180), options: [.usesLineFragmentOrigin, .usesFontLeading])
    let padX: CGFloat = 34, padY: CGFloat = 18
    let rect = CGRect(
        x: centerX - (ceil(box.width) + padX * 2) / 2,
        y: centerY - (ceil(box.height) + padY * 2) / 2,
        width: ceil(box.width) + padX * 2,
        height: ceil(box.height) + padY * 2
    )
    drawRoundedBox(
        ctx, rect: rect, radius: 22,
        fill: color(dark ? 0x11161c : 0xffffff, alpha: dark ? 0.88 : 0.94),
        stroke: color(dark ? 0xffffff : 0x13191e, alpha: dark ? 0.18 : 0.08),
        lineWidth: 2,
        shadowColor: color(0x000000, alpha: 0.24),
        shadowBlur: 24,
        shadowY: -8
    )
    str.draw(with: CGRect(x: centerX - ceil(box.width) / 2, y: centerY - ceil(box.height) / 2, width: ceil(box.width) + 2, height: ceil(box.height) + 2),
             options: [.usesLineFragmentOrigin, .usesFontLeading])
    ctx.restoreGState()
}

private func drawPosturePill(_ ctx: CGContext, text: String, centerX: CGFloat, centerY: CGFloat, dark: Bool = true, alpha: CGFloat = 1) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let font = sansFont(24, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font])
    let w = sz.width + 52, h = sz.height + 24
    let rect = CGRect(x: centerX - w / 2, y: centerY - h / 2, width: w, height: h)
    drawRoundedBox(
        ctx, rect: rect, radius: h / 2,
        fill: color(dark ? 0x151e26 : 0xffffff, alpha: dark ? 0.84 : 0.92),
        stroke: color(dark ? 0xffffff : 0x182530, alpha: dark ? 0.20 : 0.10),
        lineWidth: 1.5,
        shadowColor: color(0x000000, alpha: 0.20),
        shadowBlur: 14,
        shadowY: -4
    )
    drawText(text, centerX: rect.midX, centerY: rect.midY, font: font, color: dark ? color(0xebf4f8) : color(0x1b2b38))
    ctx.restoreGState()
}

private func drawAppStoreFooterPill(_ ctx: CGContext, title: String, subtitle: String, centerX: CGFloat, bottomY: CGFloat, alpha: CGFloat = 1) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let w: CGFloat = 820, h: CGFloat = 108
    let rect = CGRect(x: centerX - w / 2, y: bottomY, width: w, height: h)
    drawRoundedBox(
        ctx, rect: rect, radius: 28,
        fill: color(0x14262b, alpha: 0.93),
        stroke: color(0xffffff, alpha: 0.22),
        lineWidth: 2,
        shadowColor: color(0x000000, alpha: 0.34),
        shadowBlur: 28,
        shadowY: -10
    )
    let icon = loadImage(catalog.appendingPathComponent("AppIcon.appiconset/icon.png"))
    let iconRect = CGRect(x: rect.minX + 18, y: rect.midY - 36, width: 72, height: 72)
    let iconPath = NSBezierPath(roundedRect: iconRect, xRadius: 16, yRadius: 16)
    ctx.saveGState(); iconPath.addClip(); ctx.draw(icon, in: iconRect); ctx.restoreGState()

    drawLeftText(title, x: iconRect.maxX + 20, centerY: rect.midY + 15, font: sansFont(30, weight: .bold), color: color(0xfff7ea))
    drawLeftText(subtitle, x: iconRect.maxX + 20, centerY: rect.midY - 20, font: sansFont(23, weight: .medium), color: color(0xc5dce0))
    ctx.restoreGState()
}

private func drawTouchIndicator(_ ctx: CGContext, at pt: CGPoint, pressed: Bool, pulse: CGFloat = 0, alpha: CGFloat = 1) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    if pulse > 0 && pulse < 1 {
        let r = lerp(22, 72, easeOutCubic(pulse))
        let ring = NSBezierPath(ovalIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
        color(0xffffff, alpha: (1 - pulse) * 0.72).setStroke()
        ring.lineWidth = 4.5
        ring.stroke()
    }
    let dotR: CGFloat = pressed ? 21 : 26
    let circle = CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 14, color: color(0x000000, alpha: 0.32).cgColor)
    color(0xffffff, alpha: pressed ? 0.88 : 0.72).setFill()
    NSBezierPath(ovalIn: circle).fill()
    ctx.restoreGState()
    color(0x1b2b34, alpha: 0.35).setStroke()
    let border = NSBezierPath(ovalIn: circle)
    border.lineWidth = 2.5
    border.stroke()
    ctx.restoreGState()
}

private func drawSpeechPill(_ ctx: CGContext, text: String, centerX: CGFloat, centerY: CGFloat, alpha: CGFloat = 1.0) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let font = sansFont(28, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font])
    let w = min(840, sz.width + 58), h = sz.height + 32
    let rect = CGRect(x: centerX - w / 2, y: centerY - h / 2, width: w, height: h)
    drawRoundedBox(
        ctx, rect: rect, radius: h / 2,
        fill: color(0xfffcf5, alpha: 0.96),
        stroke: color(0xffffff, alpha: 0.95),
        lineWidth: 2,
        shadowColor: color(0x162438, alpha: 0.24),
        shadowBlur: 18,
        shadowY: -5
    )
    drawText(text, centerX: rect.midX, centerY: rect.midY, font: font, color: color(0x1f303c))
    ctx.restoreGState()
}

// MARK: - Photorealistic Full-Bleed Desk Photo Helper

private func drawAspectFillPhoto(_ ctx: CGContext, image: CGImage, rect: CGRect, focusX: CGFloat, focusY: CGFloat = 0.5, zoom: CGFloat = 1.0, alpha: CGFloat = 1.0) {
    guard alpha > 0.01 else { return }
    let imgW = CGFloat(image.width), imgH = CGFloat(image.height)
    let baseScale = max(rect.width / imgW, rect.height / imgH) * zoom
    let drawW = imgW * baseScale
    let drawH = imgH * baseScale
    let x = rect.midX - drawW * focusX
    let y = rect.midY - drawH * (1 - focusY)
    let clampedX = min(rect.minX, max(rect.maxX - drawW, x))
    let clampedY = min(rect.minY, max(rect.maxY - drawH, y))

    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.clip(to: rect)
    ctx.draw(image, in: CGRect(x: clampedX, y: clampedY, width: drawW, height: drawH))
    ctx.restoreGState()
}

// MARK: - App-Authentic Room Backdrop, Atmosphere & ShelfComposition Characters

private func drawRealRoomBackdrop(
    _ ctx: CGContext,
    room: DuoRoom,
    canvasRect: CGRect,
    ledgeTopDownY: CGFloat,
    characterCenterX: CGFloat,
    isLandscape: Bool = false,
    alpha: CGFloat = 1.0,
    panX: CGFloat = 0
) {
    guard alpha > 0.01 else { return }
    let format: DeviceRoomFormat = isLandscape ? .padLandscape : .phone
    let topDownFrame = format.imageFrame(
        size: canvasRect.size,
        ledgeY: ledgeTopDownY,
        room: room,
        characterX: characterCenterX - canvasRect.minX
    )
    let cgFrame = CGRect(
        x: canvasRect.minX + topDownFrame.minX + panX,
        y: canvasRect.maxY - topDownFrame.maxY,
        width: topDownFrame.width,
        height: topDownFrame.height
    )

    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.clip(to: canvasRect)
    color(0xf7efe1).setFill()
    canvasRect.fill()
    ctx.draw(asset(room.asset, "room"), in: cgFrame)

    // Smooth lower room fade behind timer card (matching StudyView)
    let fadeStartY = canvasRect.maxY - (ledgeTopDownY + canvasRect.height * 0.04)
    let fadeEndY = canvasRect.maxY - (ledgeTopDownY + canvasRect.height * 0.22)
    let lowerRect = CGRect(x: canvasRect.minX, y: canvasRect.minY, width: canvasRect.width, height: max(0, fadeEndY - canvasRect.minY))
    color(0xf7efe1).setFill()
    lowerRect.fill()

    let gradRect = CGRect(x: canvasRect.minX, y: fadeEndY, width: canvasRect.width, height: max(1, fadeStartY - fadeEndY))
    if let grad = NSGradient(starting: color(0xf7efe1, alpha: 0), ending: color(0xf7efe1, alpha: 1)) {
        grad.draw(in: gradRect, angle: -90)
    }
    ctx.restoreGState()
}

private func drawTabletopRoomBackdrop(
    _ ctx: CGContext,
    room: DuoRoom,
    screenRect: CGRect,
    hingeTopDownY: CGFloat,
    alpha: CGFloat = 1.0
) {
    guard alpha > 0.01 else { return }
    // Uses DuoRoom.hingeFrame directly from Banke/Core/InteractionGeometry.swift!
    let topDownFrame = room.hingeFrame(width: screenRect.width, hingeY: hingeTopDownY)
    let cgFrame = CGRect(
        x: screenRect.minX + topDownFrame.minX,
        y: screenRect.maxY - topDownFrame.maxY,
        width: topDownFrame.width,
        height: topDownFrame.height
    )
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.clip(to: screenRect)
    color(0xf6efe2).setFill()
    screenRect.fill()
    ctx.draw(asset(room.asset, "room"), in: cgFrame)

    // Soft warm-paper lower half for the flat tabletop deck
    let hingeCGY = screenRect.maxY - hingeTopDownY
    let fadeH: CGFloat = screenRect.height * 0.14
    let deckTop = hingeCGY - fadeH
    color(0xf6efe2).setFill()
    CGRect(x: screenRect.minX, y: screenRect.minY, width: screenRect.width, height: max(0, deckTop - screenRect.minY)).fill()
    if let grad = NSGradient(starting: color(0xf6efe2, alpha: 0), ending: color(0xf6efe2, alpha: 1)) {
        grad.draw(in: CGRect(x: screenRect.minX, y: deckTop, width: screenRect.width, height: fadeH), angle: -90)
    }
    ctx.restoreGState()
}

private func drawRoomAtmosphere(_ ctx: CGContext, room: DuoRoom, rect: CGRect, t: Double, alpha: CGFloat = 1.0) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.clip(to: rect)
    switch room {
    case .cafe:
        color(0xdde8f8, alpha: 0.28).setStroke()
        for i in 0..<24 {
            let seed = Double(i) * 137.5
            let x0 = CGFloat(((seed * 3.1 + t * 52).truncatingRemainder(dividingBy: 120) - 10) / 100.0) * rect.width
            let y0 = CGFloat(1.0 - ((seed * 1.7 + t * 220).truncatingRemainder(dividingBy: 120)) / 100.0) * rect.height
            let drop = NSBezierPath()
            drop.move(to: CGPoint(x: rect.minX + x0, y: rect.minY + y0))
            drop.line(to: CGPoint(x: rect.minX + x0 - 9, y: rect.minY + y0 - 30))
            drop.lineWidth = 1.8
            drop.stroke()
        }
    case .academy, .orbit:
        for i in 0..<26 {
            let seed = Double(i) * 91.3
            let px = rect.minX + CGFloat(((seed * 1.7).truncatingRemainder(dividingBy: 100)) / 100.0) * rect.width
            let py = rect.minY + rect.height * 0.42 + CGFloat(((seed * 2.3).truncatingRemainder(dividingBy: 55)) / 100.0) * rect.height
            let tw = CGFloat(0.25 + 0.75 * abs(sin(t * 2.1 + seed)))
            let r = CGFloat(2.2 + Double(i % 3) * 1.3)
            color(room == .orbit ? 0xb4f3ff : 0xfff0c8, alpha: tw * 0.75).setFill()
            NSBezierPath(ovalIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)).fill()
        }
    case .window, .study, .river, .harbor:
        for i in 0..<16 {
            let seed = Double(i) * 67.1
            let baseX = CGFloat(((seed * 1.9).truncatingRemainder(dividingBy: 90) + 5) / 100.0) * rect.width
            let driftX = CGFloat(sin(t * 0.7 + seed)) * 18
            let baseY = CGFloat(((seed * 1.3 + t * 14).truncatingRemainder(dividingBy: 55) + 40) / 100.0) * rect.height
            let a = CGFloat(0.22 + 0.35 * abs(sin(t * 1.4 + seed)))
            let r = CGFloat(2.8 + Double(i % 3) * 1.6)
            color(0xfff5d6, alpha: a).setFill()
            NSBezierPath(ovalIn: CGRect(x: rect.minX + baseX + driftX, y: rect.minY + baseY, width: r * 2, height: r * 2)).fill()
        }
    }
    ctx.restoreGState()
}

private func drawRealAppCompanion(
    _ ctx: CGContext,
    _ companion: Companion,
    pose: CompanionPose,
    canvasRect: CGRect,
    logicalViewport: CGSize,
    logicalStageTop: CGFloat,
    logicalStageHeight: CGFloat,
    logicalLedgeY: CGFloat,
    centerOffsetX: CGFloat = 0,
    scaleMul: CGFloat = 1.0,
    bobY: CGFloat = 0,
    alpha: CGFloat = 1.0,
    boostFactor: CGFloat = 1.0
) {
    guard alpha > 0.01 else { return }
    let scale = canvasRect.width / logicalViewport.width
    let comp = ShelfComposition(
        viewport: logicalViewport,
        stage: CGSize(width: logicalViewport.width, height: logicalStageHeight),
        shelfY: logicalLedgeY - logicalStageTop,
        minimumY: 0,
        maximumY: logicalStageHeight + 40,
        horizontalInset: 10,
        preferredHorizontalInset: 24
    )
    var f = comp.frame(companion: companion)
    f.origin.y += logicalStageTop
    let seat = ShelfCharacterMetrics(companion).seatY
    let totalScale = scaleMul * boostFactor
    if abs(totalScale - 1.0) > 0.001 {
        let anchorX = f.midX
        let anchorY = f.minY + f.height * seat
        let nw = f.width * totalScale
        let nh = f.height * totalScale
        f = CGRect(x: anchorX - nw / 2, y: anchorY - nh * seat, width: nw, height: nh)
    }

    let pixelRect = CGRect(
        x: canvasRect.minX + f.minX * scale + centerOffsetX,
        y: canvasRect.maxY - f.maxY * scale + bobY,
        width: f.width * scale,
        height: f.height * scale
    )
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.draw(spritePose(companion, pose: pose), in: pixelRect)
    ctx.restoreGState()
}

// MARK: - Authentic 3D Gravity Split-Flap Flip Clock

private func drawDigitFace(_ ctx: CGContext, digit: String, rect: CGRect, theme: AppTheme, topHalf: Bool, shade: CGFloat = 0) {
    let radius = rect.width * 0.13
    let halfRect = topHalf
        ? CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height / 2)
        : CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height / 2)

    ctx.saveGState()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).addClip()
    ctx.clip(to: halfRect)

    let grad = topHalf
        ? NSGradient(starting: color(theme.topStart), ending: color(theme.topEnd))!
        : NSGradient(starting: color(theme.botStart), ending: color(theme.botEnd))!
    grad.draw(in: halfRect, angle: -90)

    let font = roundedFont(rect.height * 0.72, weight: .bold)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color(theme.digit)]
    let sz = (digit as NSString).size(withAttributes: attrs)
    (digit as NSString).draw(
        at: CGPoint(x: rect.midX - sz.width / 2, y: rect.midY - sz.height / 2 - rect.height * 0.025),
        withAttributes: attrs
    )

    if shade > 0.005 {
        color(0x000000, alpha: min(0.55, shade)).setFill()
        halfRect.fill()
    }
    ctx.restoreGState()
}

private func drawSplitFlapDigit(_ ctx: CGContext, oldDigit: String, newDigit: String, rect: CGRect, theme: AppTheme, flipProgress: CGFloat) {
    let p = clamp01(flipProgress)
    let radius = rect.width * 0.13
    let isFlipping = oldDigit != newDigit && p > 0.001 && p < 0.999

    let housing = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -rect.height * 0.045), blur: rect.height * 0.10, color: color(theme.seam, alpha: 0.34).cgColor)
    color(theme.base).setFill()
    housing.fill()
    ctx.restoreGState()

    if !isFlipping {
        let shown = p >= 0.5 ? newDigit : oldDigit
        drawDigitFace(ctx, digit: shown, rect: rect, theme: theme, topHalf: true)
        drawDigitFace(ctx, digit: shown, rect: rect, theme: theme, topHalf: false)
    } else {
        drawDigitFace(ctx, digit: newDigit, rect: rect, theme: theme, topHalf: true, shade: max(0, (0.5 - p) * 0.45))
        let castShadow = p < 0.5 ? p * 0.72 : (1 - p) * 0.55
        drawDigitFace(ctx, digit: oldDigit, rect: rect, theme: theme, topHalf: false, shade: castShadow)

        if p < 0.5 {
            let local = easeInOutCubic(p / 0.5)
            let scaleY = max(0.02, cos(local * .pi / 2))
            ctx.saveGState()
            ctx.translateBy(x: 0, y: rect.midY)
            ctx.scaleBy(x: 1, y: scaleY)
            ctx.translateBy(x: 0, y: -rect.midY)
            drawDigitFace(ctx, digit: oldDigit, rect: rect, theme: theme, topHalf: true, shade: local * 0.34)
            ctx.restoreGState()
        } else {
            let local = easeOutCubic((p - 0.5) / 0.5)
            let scaleY = max(0.02, sin(local * .pi / 2))
            ctx.saveGState()
            ctx.translateBy(x: 0, y: rect.midY)
            ctx.scaleBy(x: 1, y: scaleY)
            ctx.translateBy(x: 0, y: -rect.midY)
            drawDigitFace(ctx, digit: newDigit, rect: rect, theme: theme, topHalf: false, shade: (1 - local) * 0.28)
            ctx.restoreGState()
        }
    }

    color(theme.seam, alpha: 0.88).setFill()
    CGRect(x: rect.minX, y: rect.midY - max(1.2, rect.height * 0.012), width: rect.width, height: max(2.4, rect.height * 0.024)).fill()

    let hw = max(3.5, rect.width * 0.055), hh = max(10, rect.height * 0.115)
    color(theme.hinge).setFill()
    NSBezierPath(roundedRect: CGRect(x: rect.minX - hw * 0.2, y: rect.midY - hh / 2, width: hw, height: hh), xRadius: 2, yRadius: 2).fill()
    NSBezierPath(roundedRect: CGRect(x: rect.maxX - hw * 0.8, y: rect.midY - hh / 2, width: hw, height: hh), xRadius: 2, yRadius: 2).fill()
}

private func formatClock(_ seconds: Int) -> String {
    let s = max(0, seconds)
    return String(format: "%02d:%02d", s / 60, s % 60)
}

private func drawRealFlipClock(_ ctx: CGContext, oldSeconds: Int, newSeconds: Int, flipProgress: CGFloat, centerX: CGFloat, centerY: CGFloat, tileW: CGFloat, tileH: CGFloat, theme: AppTheme) {
    let oldChars = Array(formatClock(oldSeconds))
    let newChars = Array(formatClock(newSeconds))
    let gap = tileW * 0.085
    let colonW = tileW * 0.24
    let totalW = tileW * 4 + colonW + gap * 4
    var x = centerX - totalW / 2
    let y = centerY - tileH / 2

    for i in 0..<5 {
        let ch = newChars[i]
        if ch == ":" {
            let sqW = tileH * 0.068, sqH = tileH * 0.080
            let cx = x + colonW / 2
            color(theme.sep).setFill()
            NSBezierPath(roundedRect: CGRect(x: cx - sqW / 2, y: centerY + tileH * 0.08, width: sqW, height: sqH), xRadius: 3, yRadius: 3).fill()
            NSBezierPath(roundedRect: CGRect(x: cx - sqW / 2, y: centerY - tileH * 0.08 - sqH, width: sqW, height: sqH), xRadius: 3, yRadius: 3).fill()
            x += colonW + gap
        } else {
            let r = CGRect(x: x, y: y, width: tileW, height: tileH)
            drawSplitFlapDigit(ctx, oldDigit: String(oldChars[i]), newDigit: String(ch), rect: r, theme: theme, flipProgress: flipProgress)
            x += tileW + gap
        }
    }
}

// MARK: - App Chrome & Icons

private func drawSpeakerIcon(_ ctx: CGContext, center: CGPoint, size: CGFloat, tint: NSColor) {
    ctx.saveGState()
    let s = size / 24.0
    ctx.translateBy(x: center.x - size * 0.5, y: center.y - size * 0.5)
    ctx.scaleBy(x: s, y: s)
    tint.setFill()
    tint.setStroke()
    let body = NSBezierPath()
    body.move(to: CGPoint(x: 3, y: 9))
    body.line(to: CGPoint(x: 7.5, y: 9))
    body.line(to: CGPoint(x: 13, y: 4.5))
    body.line(to: CGPoint(x: 13, y: 19.5))
    body.line(to: CGPoint(x: 7.5, y: 15))
    body.line(to: CGPoint(x: 3, y: 15))
    body.close()
    body.fill()
    let arc1 = NSBezierPath()
    arc1.appendArc(withCenter: CGPoint(x: 14.2, y: 12), radius: 3.4, startAngle: -42, endAngle: 42, clockwise: false)
    arc1.lineWidth = 2.0; arc1.lineCapStyle = .round; arc1.stroke()
    let arc2 = NSBezierPath()
    arc2.appendArc(withCenter: CGPoint(x: 14.2, y: 12), radius: 6.4, startAngle: -44, endAngle: 44, clockwise: false)
    arc2.lineWidth = 2.0; arc2.lineCapStyle = .round; arc2.stroke()
    ctx.restoreGState()
}

private func drawAppHeaderBar(_ ctx: CGContext, rect: CGRect, companionName: String, theme: AppTheme) {
    let radius = rect.height / 2
    drawRoundedBox(
        ctx, rect: rect, radius: radius,
        fill: color(0xffffff, alpha: 0.56),
        stroke: color(0xffffff, alpha: 0.88),
        lineWidth: 1.8,
        shadowColor: color(0x162438, alpha: 0.12),
        shadowBlur: 16,
        shadowY: -4
    )
    let padL = rect.height * 0.24
    let iconSize = rect.height * 0.54
    ctx.draw(asset("brand-hourglass", "image"), in: CGRect(x: rect.minX + padL, y: rect.midY - iconSize / 2, width: iconSize, height: iconSize))
    let textX = rect.minX + padL + iconSize + rect.height * 0.15
    drawLeftText("Tick & Kin", x: textX, centerY: rect.midY + rect.height * 0.13, font: sansFont(rect.height * 0.30, weight: .bold), color: color(0x253451))
    drawLeftText("\(companionName) ⌄", x: textX, centerY: rect.midY - rect.height * 0.18, font: sansFont(rect.height * 0.21, weight: .semibold), color: color(0x52607c))

    let btnD = rect.height * 0.72
    let gearRect = CGRect(x: rect.maxX - rect.height * 0.15 - btnD, y: rect.midY - btnD / 2, width: btnD, height: btnD)
    let soundRect = CGRect(x: gearRect.minX - rect.height * 0.12 - btnD, y: rect.midY - btnD / 2, width: btnD, height: btnD)

    drawRoundedBox(ctx, rect: soundRect, radius: btnD / 2, fill: color(0xffffff, alpha: 0.45), stroke: color(0xffffff, alpha: 0.85), lineWidth: 1.5)
    drawSpeakerIcon(ctx, center: CGPoint(x: soundRect.midX, y: soundRect.midY), size: btnD * 0.46, tint: color(theme.accent))

    drawRoundedBox(ctx, rect: gearRect, radius: btnD / 2, fill: color(0xffffff, alpha: 0.45), stroke: color(0xffffff, alpha: 0.85), lineWidth: 1.5)
    drawText("⚙", centerX: gearRect.midX, centerY: gearRect.midY, font: sansFont(btnD * 0.44, weight: .medium), color: color(theme.accent))
}

private func drawRealTimerCard(
    _ ctx: CGContext,
    rect: CGRect,
    phaseLabel: String,
    oldSeconds: Int,
    newSeconds: Int,
    flipProgress: CGFloat,
    progressFraction: CGFloat,
    isRunning: Bool,
    buttonPressed: Bool,
    completedSessions: Int,
    theme: AppTheme
) {
    let u = min(rect.width / 992.0, rect.height / 392.0)
    let cornerR = max(22, 42 * u)
    drawRoundedBox(
        ctx, rect: rect, radius: cornerR,
        fill: color(0xfcf7eb, alpha: 0.94),
        stroke: color(0xffffff, alpha: 0.92),
        lineWidth: max(1.5, 2.5 * u),
        shadowColor: color(0x1f2836, alpha: 0.16),
        shadowBlur: 28 * u,
        shadowY: -10 * u
    )
    let padX = max(18, 42 * u)
    let topRowY = rect.maxY - max(24, 42 * u)
    drawLeftText(phaseLabel, x: rect.minX + padX, centerY: topRowY, font: sansFont(max(13, 23 * u), weight: .bold), color: color(theme.accent), kern: max(1.1, 2.2 * u))
    let dotStep = max(13, 24 * u)
    let dotR = max(3.8, 6.2 * u)
    for i in 0..<4 {
        let dotX = rect.maxX - padX - CGFloat(3 - i) * dotStep
        color(i < completedSessions ? theme.accent : 0xcbc6bc, alpha: i < completedSessions ? 0.92 : 0.72).setFill()
        NSBezierPath(ovalIn: CGRect(x: dotX - dotR, y: topRowY - dotR, width: dotR * 2, height: dotR * 2)).fill()
    }

    let btnH = max(44, 82 * u)
    let btnY = rect.minY + max(14, 26 * u)
    let barH = max(4.5, 8 * u)
    let barY = btnY + btnH + max(10, 18 * u)

    let barRect = CGRect(x: rect.minX + padX, y: barY, width: rect.width - padX * 2, height: barH)
    drawRoundedBox(ctx, rect: barRect, radius: barH / 2, fill: color(0xdcd6cb, alpha: 0.85))
    if progressFraction > 0.005 {
        let fillW = max(barH * 1.4, barRect.width * clamp01(progressFraction))
        drawRoundedBox(ctx, rect: CGRect(x: barRect.minX, y: barRect.minY, width: fillW, height: barRect.height), radius: barH / 2, fill: color(theme.accent))
    }

    let clockBot = barRect.maxY + max(8, 14 * u)
    let clockTop = topRowY - max(16, 26 * u)
    let availH = max(38, clockTop - clockBot)
    let availW = rect.width - padX * 2
    let tileW = min(availH * 76.0 / 96.0, availW / 4.62)
    let tileH = tileW * 96.0 / 76.0
    drawRealFlipClock(
        ctx, oldSeconds: oldSeconds, newSeconds: newSeconds, flipProgress: flipProgress,
        centerX: rect.midX, centerY: (clockBot + clockTop) * 0.5,
        tileW: tileW, tileH: tileH, theme: theme
    )

    let btnRadius = max(13, 22 * u)
    if !isRunning {
        let scale: CGFloat = buttonPressed ? 0.965 : 1.0
        let bw = (rect.width - padX * 2) * scale
        let bh = btnH * scale
        let br = CGRect(x: rect.midX - bw / 2, y: btnY + (btnH - bh) / 2, width: bw, height: bh)
        drawRoundedBox(
            ctx, rect: br, radius: btnRadius,
            fill: color(theme.soft, alpha: buttonPressed ? 1.0 : 0.92),
            stroke: color(theme.accent, alpha: buttonPressed ? 0.35 : 0.16),
            lineWidth: max(1.2, 2 * u),
            shadowColor: color(0x162438, alpha: 0.09),
            shadowBlur: 12 * u,
            shadowY: -3 * u
        )
        drawText("▶   Start focusing", centerX: br.midX, centerY: br.midY, font: sansFont(max(16, 29 * u), weight: .bold), color: color(theme.accent))
    } else {
        let fullW = rect.width - padX * 2
        let gap = max(8, 16 * u)
        let pauseW = fullW * 0.44
        let resetW = fullW - pauseW - gap
        let pauseRect = CGRect(x: rect.minX + padX, y: btnY, width: pauseW, height: btnH)
        let resetRect = CGRect(x: pauseRect.maxX + gap, y: btnY, width: resetW, height: btnH)

        drawRoundedBox(ctx, rect: pauseRect, radius: btnRadius, fill: color(theme.soft, alpha: 0.94), stroke: color(theme.accent, alpha: 0.18), lineWidth: max(1.2, 2 * u))
        drawText("⏸  Pause", centerX: pauseRect.midX, centerY: pauseRect.midY, font: sansFont(max(15, 27 * u), weight: .bold), color: color(theme.accent))

        drawRoundedBox(ctx, rect: resetRect, radius: btnRadius, fill: color(0xf3eee4, alpha: 0.92), stroke: color(0xd8d0c2, alpha: 0.8), lineWidth: max(1.2, 2 * u))
        let knobR = btnH * 0.34
        let knob = CGRect(x: resetRect.minX + max(7, 12 * u), y: resetRect.midY - knobR, width: knobR * 2, height: knobR * 2)
        drawRoundedBox(ctx, rect: knob, radius: knobR, fill: color(0xffffff), stroke: color(0xdfd8cc), lineWidth: 1.5, shadowColor: color(0x000000, alpha: 0.12), shadowBlur: 6 * u, shadowY: -2)
        drawText("→", centerX: knob.midX, centerY: knob.midY + 1, font: sansFont(max(14, 25 * u), weight: .bold), color: color(theme.accent))
        drawLeftText("Slide to reset", x: knob.maxX + max(7, 14 * u), centerY: resetRect.midY, font: sansFont(max(13, 23 * u), weight: .semibold), color: color(0x7c766c))
    }
}

// MARK: - Realistic Foldable iPhone Duo Shells (Tabletop Horizontal Hinge & Book Vertical Spine)

/// Multi-stop physical fold-crease shadow matching Banke/Views/RoomAtmosphere.swift HingeCreaseShadow!
private func drawHingeCreaseShadow(_ ctx: CGContext, screenRect: CGRect, horizontal: Bool, position: CGFloat, intensity: CGFloat, isDark: Bool = false) {
    let i = clamp01(intensity)
    guard i > 0.01 else { return }
    let span: CGFloat = horizontal ? 44 : 40
    let maxA = (isDark ? 0.42 : 0.24) * i
    let grad = NSGradient(colorsAndLocations:
        (color(0x000000, alpha: 0), 0.0),
        (color(0x000000, alpha: maxA * 0.45), 0.34),
        (color(0x000000, alpha: maxA), 0.50),
        (color(0x000000, alpha: maxA * 0.45), 0.66),
        (color(0x000000, alpha: 0), 1.0)
    )!
    ctx.saveGState()
    if horizontal {
        let r = CGRect(x: screenRect.minX, y: position - span / 2, width: screenRect.width, height: span)
        grad.draw(in: r, angle: -90)
        // Hairline specular highlight on the lower lip of the physical fold
        color(0xffffff, alpha: 0.24 * i).setFill()
        CGRect(x: screenRect.minX, y: position - 2, width: screenRect.width, height: 1.5).fill()
    } else {
        let r = CGRect(x: position - span / 2, y: screenRect.minY, width: span, height: screenRect.height)
        grad.draw(in: r, angle: 0)
        color(0xffffff, alpha: 0.18 * i).setFill()
        CGRect(x: position + 1, y: screenRect.minY, width: 1.5, height: screenRect.height).fill()
    }
    ctx.restoreGState()
}

private func drawFoldableDuoShell(
    _ ctx: CGContext,
    outerRect: CGRect,
    horizontalHinge: Bool,
    hingeFraction: CGFloat = 0.49,
    creaseIntensity: CGFloat = 0.85,
    isDarkCrease: Bool = false,
    drawScreen: (CGRect, CGFloat) -> Void
) {
    let rim: CGFloat = 10, bezel: CGFloat = 18
    let bezelRect = outerRect.insetBy(dx: rim, dy: rim)
    let screenRect = bezelRect.insetBy(dx: bezel, dy: bezel)
    let oR: CGFloat = 56, bR: CGFloat = 46, sR: CGFloat = 32

    // Outer metallic titanium chassis with cast desk shadow
    let bodyPath = NSBezierPath(roundedRect: outerRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 52, color: color(0x0e141a, alpha: 0.38).cgColor)
    color(0x23272c).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    ctx.saveGState()
    bodyPath.addClip()
    NSGradient(colors: [color(0xe6dfd6), color(0xc9c0b5), color(0xb0a79c), color(0xdad2c8)])!.draw(in: outerRect, angle: -25)
    ctx.restoreGState()
    color(0xffffff, alpha: 0.58).setStroke(); bodyPath.lineWidth = 2; bodyPath.stroke()

    // Physical brushed metal hinge caps on outer rails
    if horizontalHinge {
        let hy = screenRect.maxY - screenRect.height * hingeFraction
        let capH: CGFloat = 30, capW: CGFloat = 14
        drawRoundedBox(ctx, rect: CGRect(x: outerRect.minX - 2, y: hy - capH / 2, width: capW, height: capH), radius: 5, fill: color(0x8e867c), stroke: color(0xffffff, alpha: 0.4), lineWidth: 1)
        drawRoundedBox(ctx, rect: CGRect(x: outerRect.maxX - capW + 2, y: hy - capH / 2, width: capW, height: capH), radius: 5, fill: color(0x8e867c), stroke: color(0xffffff, alpha: 0.4), lineWidth: 1)
    } else {
        let hx = screenRect.minX + screenRect.width * hingeFraction
        let capW: CGFloat = 30, capH: CGFloat = 14
        drawRoundedBox(ctx, rect: CGRect(x: hx - capW / 2, y: outerRect.maxY - capH + 2, width: capW, height: capH), radius: 5, fill: color(0x8e867c), stroke: color(0xffffff, alpha: 0.4), lineWidth: 1)
        drawRoundedBox(ctx, rect: CGRect(x: hx - capW / 2, y: outerRect.minY - 2, width: capW, height: capH), radius: 5, fill: color(0x8e867c), stroke: color(0xffffff, alpha: 0.4), lineWidth: 1)
    }

    // Glossy black inner bezel
    color(0x111418).setFill()
    NSBezierPath(roundedRect: bezelRect, xRadius: bR, yRadius: bR).fill()

    // Inner display + authentic fold crease shadow overlaid across the physical hinge
    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: sR, yRadius: sR)
    ctx.saveGState()
    screenPath.addClip()
    let hingePos = horizontalHinge
        ? (screenRect.maxY - screenRect.height * hingeFraction)
        : (screenRect.minX + screenRect.width * hingeFraction)
    drawScreen(screenRect, hingePos)
    drawHingeCreaseShadow(ctx, screenRect: screenRect, horizontal: horizontalHinge, position: hingePos, intensity: creaseIntensity, isDark: isDarkCrease)
    ctx.restoreGState()
}

// MARK: - Tactile SFX & Encoder

private func writeWav(to url: URL, samples: [Int16], sampleRate: Int = 44100) throws {
    var data = Data()
    let dataSize = UInt32(samples.count * 2)
    let chunkSize = UInt32(36 + dataSize)
    func appendU32(_ v: UInt32) { var le = v.littleEndian; data.append(Data(bytes: &le, count: 4)) }
    func appendU16(_ v: UInt16) { var le = v.littleEndian; data.append(Data(bytes: &le, count: 2)) }
    data.append("RIFF".data(using: .ascii)!)
    appendU32(chunkSize)
    data.append("WAVE".data(using: .ascii)!)
    data.append("fmt ".data(using: .ascii)!)
    appendU32(16); appendU16(1); appendU16(1)
    appendU32(UInt32(sampleRate)); appendU32(UInt32(sampleRate * 2))
    appendU16(2); appendU16(16)
    data.append("data".data(using: .ascii)!)
    appendU32(dataSize)
    samples.withUnsafeBufferPointer { buf in
        data.append(UnsafeBufferPointer(start: UnsafeRawPointer(buf.baseAddress!).assumingMemoryBound(to: UInt8.self), count: samples.count * 2))
    }
    try data.write(to: url)
}

private func ensureTactileSFX() throws {
    let sr = 44100
    // Crisp split-flap click
    var flipSamples: [Int16] = []
    let flipN = Int(Double(sr) * 0.036)
    var rng: UInt64 = 0x9e3779b97f4a7c15
    for i in 0..<flipN {
        let t = Double(i) / Double(sr)
        rng = rng &* 6364136223846793005 &+ 1442695040888963407
        let noise = Double(Int64(bitPattern: rng) >> 33) / Double(Int64(1) << 30)
        let env1 = exp(-t * 210.0)
        let env2 = exp(-max(0, t - 0.008) * 160.0) * (t > 0.008 ? 1.0 : 0.0)
        let body = sin(2 * .pi * 920 * t) * env1 * 0.55 + sin(2 * .pi * 420 * t) * env2 * 0.45
        let snap = noise * exp(-t * 360.0) * 0.35
        flipSamples.append(Int16(max(-0.95, min(0.95, (body + snap) * 0.65)) * 32767))
    }
    try writeWav(to: URL(fileURLWithPath: "/tmp/tk-flip-click.wav"), samples: flipSamples)

    // Soft UI tap pop
    var tapSamples: [Int16] = []
    let tapN = Int(Double(sr) * 0.024)
    for i in 0..<tapN {
        let t = Double(i) / Double(sr)
        let env = exp(-t * 240.0)
        let val = sin(2 * .pi * (680 - 240 * t * 40) * t) * env * 0.50
        tapSamples.append(Int16(max(-0.95, min(0.95, val)) * 32767))
    }
    try writeWav(to: URL(fileURLWithPath: "/tmp/tk-tap-soft.wav"), samples: tapSamples)

    // Soft tactile magnetic hinge click (warm low-mid thud, 48ms)
    var hingeSamples: [Int16] = []
    let hingeN = Int(Double(sr) * 0.052)
    for i in 0..<hingeN {
        let t = Double(i) / Double(sr)
        let env = exp(-t * 115.0)
        let thud = sin(2 * .pi * (260 - 120 * t * 14) * t) * env * 0.65
        let click = sin(2 * .pi * 1100 * t) * exp(-t * 320.0) * 0.25
        hingeSamples.append(Int16(max(-0.95, min(0.95, thud + click)) * 32767))
    }
    try writeWav(to: URL(fileURLWithPath: "/tmp/tk-hinge-click.wav"), samples: hingeSamples)
}

private struct AudioCue {
    let path: String
    let delayMs: Int
    let gain: Double
    static func app(_ rel: String, delayMs: Int, gain: Double = 1.0) -> AudioCue {
        AudioCue(path: iosRoot.appendingPathComponent(rel).path, delayMs: delayMs, gain: gain)
    }
    static func tmp(_ file: String, delayMs: Int, gain: Double = 1.0) -> AudioCue {
        AudioCue(path: "/tmp/\(file)", delayMs: delayMs, gain: gain)
    }
}

private func renderVideo(
    filename: String,
    qaTimes: [Double],
    durationSec: Double,
    audioCues: [AudioCue],
    drawFrame: (CGContext, CGFloat, CGFloat, Double) -> Void
) throws {
    try FileManager.default.createDirectory(at: vidDir, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: previewDir, withIntermediateDirectories: true)

    let width = 1080, height = 1920, fps = 30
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
    let qaFrameIndices = Set(qaTimes.map { Int(round($0 * Double(fps))) })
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
            if qaFrameIndices.contains(frame), let img = ctx.makeImage() {
                let stem = (filename as NSString).deletingPathExtension
                let rep = NSBitmapImageRep(cgImage: img)
                let out = previewDir.appendingPathComponent("\(stem)-t\(Int(round(t * 10))).png")
                try? rep.representation(using: .png, properties: [:])?.write(to: out)
            }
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
        args += ["-i", cue.path]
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

// MARK: - 3 New Duo Tabletop & Book Mode Videos

private func renderDuoVideos() throws {
    let morningDesk = loadImage(marketingDir.appendingPathComponent("duo-desk-morning.png"))
    let eveningDesk = loadImage(marketingDir.appendingPathComponent("duo-desk-evening.png"))

    // -------------------------------------------------------------------------
    // VIDEO 6: Duo Tabletop Mode — Real Desk Photo Opening -> Live Folded Hinge Tabletop UI (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "06-duo-tabletop-fold-hinge.mp4",
        qaTimes: [1.2, 4.2, 6.8, 9.0],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-hinge-click.wav", delayMs: 2800, gain: 0.95),
            .tmp("tk-tap-soft.wav", delayMs: 4300, gain: 0.9),
            .app("Banke/Audio/Voices/en/pip/3.m4a", delayMs: 4550, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/2.m4a", delayMs: 5150, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/1.m4a", delayMs: 5750, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/go.m4a", delayMs: 6350, gain: 1.12),
            .tmp("tk-flip-click.wav", delayMs: 6800, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 7800, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 8800, gain: 0.85)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.pip)

        // Transition from real morning desk photo (0..2.7s) to live interactive Duo Tabletop frame (3.2..10.0s)
        let transP = easeInOutCubic(CGFloat((t - 2.65) / 0.65))

        // Layer B: Warm sunlit wooden studio desk backdrop for interactive Tabletop Duo
        if transP > 0.005 {
            NSGradient(colors: [color(0xe7d9c6), color(0xf3eadc), color(0xdfd0bc)])!.draw(in: full, angle: -90)
            // Soft diagonal window-sunbeam sheen
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let sun = CGGradient(colorsSpace: cs, colors: [color(0xfff7e6, alpha: 0.50).cgColor, color(0xfff7e6, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(sun, startCenter: CGPoint(x: w * 0.20, y: h * 0.86), startRadius: 0, endCenter: CGPoint(x: w * 0.20, y: h * 0.86), endRadius: 960, options: [])

            ctx.saveGState()
            ctx.setAlpha(transP)

            // Posture indicator cleanly above foldable shell
            let foldP = easeInOutCubic(CGFloat((t - 3.1) / 0.7))
            let deg = Int(round(lerp(180, 110, foldP)))
            drawPosturePill(ctx, text: "Tabletop mode · \(deg)° hinge", centerX: w / 2, centerY: 1624, dark: false)

            // Centered 3:4 foldable Duo shell (y = 500 .. 1574)
            let duoW: CGFloat = 860, duoH: CGFloat = 1070
            let duoRect = CGRect(x: (w - duoW) / 2, y: 500, width: duoW, height: duoH)
            let creaseInt = lerp(0.18, 0.92, foldP)

            drawFoldableDuoShell(ctx, outerRect: duoRect, horizontalHinge: true, hingeFraction: 0.465, creaseIntensity: creaseInt) { screen, hingeCGY in
                let hingeTopDown = screen.maxY - hingeCGY
                drawTabletopRoomBackdrop(ctx, room: .study, screenRect: screen, hingeTopDownY: hingeTopDown)
                drawRoomAtmosphere(ctx, room: .study, rect: screen, t: t)

                // Top header pill (matching duo-tabletop screenshot!)
                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 20, y: screen.maxY - 82, width: screen.width * 0.78, height: 62), companionName: "Pip", theme: theme)

                // Full-height Pip seated RIGHT ON THE PHYSICAL HINGE CREASE!
                let isRunning = t >= 4.4
                let bob = CGFloat(sin(t * 2.8)) * 4
                let pose: CompanionPose = t >= 6.35 ? .focus : .idle
                drawRealAppCompanion(
                    ctx, .pip, pose: pose,
                    canvasRect: screen,
                    logicalViewport: CGSize(width: 740, height: 940),
                    logicalStageTop: 86,
                    logicalStageHeight: 540,
                    logicalLedgeY: 437,
                    bobY: bob, boostFactor: 0.84
                )

                // Bottom flat deck: oversized split-flap Tabletop Timer Card (cleanly clearing boots!)
                let cardMargin: CGFloat = 24
                let cardTop = hingeCGY - 88
                let cardRect = CGRect(x: screen.minX + cardMargin, y: screen.minY + 26, width: screen.width - cardMargin * 2, height: max(220, cardTop - (screen.minY + 26)))

                let secsElapsed = t < 6.8 ? 0 : Int(floor(t - 6.8)) + 1
                let oldSec = 1500 - max(0, secsElapsed - 1)
                let newSec = 1500 - secsElapsed
                let flipP: CGFloat = t < 6.8 ? 0 : CGFloat((t - floor(t - 6.8) - 6.8) / 0.42)

                drawRealTimerCard(
                    ctx, rect: cardRect, phaseLabel: "FOCUS",
                    oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP,
                    progressFraction: t < 6.8 ? 0 : CGFloat(min(1, (t - 6.8) / 14.0)),
                    isRunning: isRunning,
                    buttonPressed: t >= 4.22 && t < 4.45,
                    completedSessions: 0,
                    theme: theme
                )

                // Finger tapping Start focusing on the bottom deck (t = 4.0..4.6)
                if t >= 3.95 && t < 4.65 {
                    let fa = min(easeOutCubic(CGFloat((t - 3.95) / 0.2)), easeOutCubic(CGFloat((4.65 - t) / 0.2)))
                    let tapPt = CGPoint(x: cardRect.midX, y: cardRect.minY + 58)
                    let pulse: CGFloat = t >= 4.28 ? CGFloat((t - 4.28) / 0.35) : 0
                    drawTouchIndicator(ctx, at: tapPt, pressed: t >= 4.22 && t < 4.42, pulse: pulse, alpha: fa)
                }

                // Live countdown speech pill right below App Header
                if t >= 4.55 && t < 7.1 {
                    let txt = t < 5.15 ? "Three..." : (t < 5.75 ? "Two..." : (t < 6.35 ? "One..." : "Let's begin!"))
                    let sa = t > 6.7 ? easeOutCubic(CGFloat((7.1 - t) / 0.4)) : 1.0
                    drawSpeechPill(ctx, text: txt, centerX: screen.midX, centerY: screen.maxY - 122, alpha: sa)
                }
            }
            ctx.restoreGState()
        }

        // Layer A: Real photorealistic morning desk photo (0..3.3s, smooth Ken Burns zoom onto folded Mochi Duo!)
        if transP < 0.995 {
            let zoom = lerp(1.02, 1.14, CGFloat(t / 3.2))
            let focusX = lerp(0.64, 0.67, CGFloat(t / 3.2))
            drawAspectFillPhoto(ctx, image: morningDesk, rect: full, focusX: focusX, focusY: 0.48, zoom: zoom, alpha: 1 - transP)
            // Subtle sunlit dust motes over the desk photo
            drawRoomAtmosphere(ctx, room: .window, rect: full, t: t, alpha: (1 - transP) * 0.8)
            // Subtle top scrim for hook readability over bright desk window
            if let scrim = NSGradient(starting: color(0x16120c, alpha: 0.32 * (1 - transP)), ending: color(0x16120c, alpha: 0)) {
                scrim.draw(in: CGRect(x: 0, y: h - 380, width: w, height: 380), angle: -90)
            }
        }

        // Top TikTok hook pill (safely below TikTok top nav)
        drawTikTokHookPill(ctx, text: "Fold your phone halfway into a cozy desk clock", centerX: w / 2, centerY: h - 200, fontSize: 33)

        // Bottom App Store CTA pill (cleanly below Duo shell & above TikTok 360px safe zone)
        if t >= 7.2 {
            let a = easeOutCubic(CGFloat((t - 7.2) / 0.38))
            drawAppStoreFooterPill(ctx, title: "Tick & Kin · Tabletop Mode", subtitle: "Companion sits right on the hinge · Free on App Store", centerX: w / 2, bottomY: 368, alpha: a)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 7: Duo Book Mode — Evening Lamp Desk -> Wide Open Book Mode Swiping Rooms (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "07-duo-book-mode-desk.mp4",
        qaTimes: [1.0, 3.6, 6.2, 8.8],
        durationSec: 10.0,
        audioCues: [
            .app("Banke/Audio/Voices/en/luna/greeting.m4a", delayMs: 2800, gain: 1.08),
            .tmp("tk-tap-soft.wav", delayMs: 5300, gain: 0.8),
            .app("Banke/Audio/Voices/en/jun/greeting.m4a", delayMs: 5750, gain: 1.08),
            .tmp("tk-tap-soft.wav", delayMs: 7550, gain: 0.8),
            .tmp("tk-flip-click.wav", delayMs: 8100, gain: 0.88),
            .app("Banke/completion.wav", delayMs: 8550, gain: 0.82)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)

        struct BookStop { let comp: Companion; let pose: CompanionPose; let roomLabel: String; let secs: Int }
        let stops: [BookStop] = [
            BookStop(comp: .luna,  pose: .happy, roomLabel: "MOONLIGHT ACADEMY", secs: 45 * 60),
            BookStop(comp: .jun,   pose: .focus, roomLabel: "MIDNIGHT CAFÉ",     secs: 25 * 60),
            BookStop(comp: .maris, pose: .idle,  roomLabel: "DAWN HARBOR",       secs: 50 * 60)
        ]

        let transP = easeInOutCubic(CGFloat((t - 2.35) / 0.65))

        // Layer B: Cozy evening walnut desk backdrop for wide-open Book Mode foldable
        if transP > 0.005 {
            NSGradient(colors: [color(0x171422), color(0x281e2c), color(0x1a1520)])!.draw(in: full, angle: -90)
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let warmLamp = CGGradient(colorsSpace: cs, colors: [color(0xffc784, alpha: 0.26).cgColor, color(0xffc784, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(warmLamp, startCenter: CGPoint(x: w * 0.18, y: h * 0.80), startRadius: 0, endCenter: CGPoint(x: w * 0.18, y: h * 0.80), endRadius: 920, options: [])

            ctx.saveGState()
            ctx.setAlpha(transP)

            // Determine active Book Mode stop + swipe transition
            // Stop 0 (Luna): 2.3..5.3 | Swipe 0->1: 5.3..5.85 | Stop 1 (Jun): 5.85..7.55 | Swipe 1->2: 7.55..8.10 | Stop 2 (Maris): 8.10..10.0
            let curIdx: Int
            let nxtIdx: Int
            let swipeP: CGFloat
            if t < 5.3 {
                curIdx = 0; nxtIdx = 0; swipeP = 0
            } else if t < 5.85 {
                curIdx = 0; nxtIdx = 1; swipeP = easeInOutCubic(CGFloat((t - 5.3) / 0.55))
            } else if t < 7.55 {
                curIdx = 1; nxtIdx = 1; swipeP = 0
            } else if t < 8.10 {
                curIdx = 1; nxtIdx = 2; swipeP = easeInOutCubic(CGFloat((t - 7.55) / 0.55))
            } else {
                curIdx = 2; nxtIdx = 2; swipeP = 0
            }

            let cur = stops[curIdx]
            let nxt = stops[nxtIdx]
            let active = swipeP > 0.5 ? nxt : cur
            let theme = AppTheme.forCompanion(active.comp)

            // Book Mode posture pill above device
            drawPosturePill(ctx, text: "Book mode · Companion left · Clock right", centerX: w / 2, centerY: 1384, dark: true)

            // Wide landscape open-book foldable shell (y = 605 .. 1315)
            let bookW: CGFloat = 996, bookH: CGFloat = 710
            let bookRect = CGRect(x: (w - bookW) / 2, y: 605, width: bookW, height: bookH)

            drawFoldableDuoShell(ctx, outerRect: bookRect, horizontalHinge: false, hingeFraction: 0.45, creaseIntensity: 0.72, isDarkCrease: true) { screen, spineX in
                let ledgeTD = screen.height * 0.68
                let leftCenterX = screen.minX + (spineX - screen.minX) * 0.5

                // Full panoramic painted room spanning BOTH book pages seamlessly!
                drawRealRoomBackdrop(ctx, room: cur.comp.duoRoom, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: leftCenterX, isLandscape: true)
                if swipeP > 0.005 {
                    drawRealRoomBackdrop(ctx, room: nxt.comp.duoRoom, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: leftCenterX, isLandscape: true, alpha: swipeP)
                }
                drawRoomAtmosphere(ctx, room: cur.comp.duoRoom, rect: screen, t: t, alpha: 1 - swipeP)
                if swipeP > 0.005 {
                    drawRoomAtmosphere(ctx, room: nxt.comp.duoRoom, rect: screen, t: t, alpha: swipeP)
                }

                // Authentic Book Mode compact top-left App Header (matching duo-inner/02-pip-focus.png!)
                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 20, y: screen.maxY - 76, width: (spineX - screen.minX) - 24, height: 56), companionName: active.comp.name, theme: theme)

                // Left Page (45%): Full-height companion via ShelfComposition + 3D carousel swipe!
                let leftPage = CGRect(x: screen.minX, y: screen.minY, width: spineX - screen.minX, height: screen.height)
                let bob = CGFloat(sin(t * 2.8)) * 4
                let outFrame = CarouselFrame(offset: -Double(swipeP))
                drawRealAppCompanion(
                    ctx, cur.comp, pose: cur.pose,
                    canvasRect: leftPage,
                    logicalViewport: CGSize(width: 500, height: 800),
                    logicalStageTop: 84, logicalStageHeight: 680, logicalLedgeY: 544,
                    centerOffsetX: CGFloat(outFrame.x) * leftPage.width * 0.85,
                    scaleMul: CGFloat(outFrame.scale),
                    bobY: bob, alpha: CGFloat(outFrame.opacity), boostFactor: 1.12
                )
                if swipeP > 0.005 {
                    let inFrame = CarouselFrame(offset: 1.0 - Double(swipeP))
                    drawRealAppCompanion(
                        ctx, nxt.comp, pose: nxt.pose,
                        canvasRect: leftPage,
                        logicalViewport: CGSize(width: 500, height: 800),
                        logicalStageTop: 84, logicalStageHeight: 680, logicalLedgeY: 544,
                        centerOffsetX: CGFloat(inFrame.x) * leftPage.width * 0.85,
                        scaleMul: CGFloat(inFrame.scale),
                        bobY: -bob, alpha: CGFloat(inFrame.opacity), boostFactor: 1.12
                    )
                }

                // Right Page (55%): Frosted Timer Card matching Book Mode side-by-side layout!
                let rightPad: CGFloat = 20
                let cardRect = CGRect(
                    x: spineX + rightPad,
                    y: screen.midY - 210,
                    width: (screen.maxX - spineX) - rightPad * 2,
                    height: 410
                )
                let liveRunning = (curIdx == 2 && t >= 8.1)
                let oldS = liveRunning ? 3000 : cur.secs
                let newS = liveRunning ? 2999 : nxt.secs
                let fP: CGFloat = liveRunning ? CGFloat((t - 8.1) / 0.45) : swipeP

                drawRealTimerCard(
                    ctx, rect: cardRect, phaseLabel: active.roomLabel,
                    oldSeconds: oldS, newSeconds: newS, flipProgress: fP,
                    progressFraction: liveRunning ? CGFloat((t - 8.1) / 10.0) : 0,
                    isRunning: liveRunning, buttonPressed: false,
                    completedSessions: curIdx + 1, theme: theme
                )

                // Visible finger swipe on the left page during room switches
                if swipeP > 0.01 && swipeP < 0.99 {
                    let sx = lerp(leftPage.maxX - 40, leftPage.minX + 50, swipeP)
                    let sy = screen.midY - 20
                    let sa = min(easeOutCubic(swipeP * 4), easeOutCubic((1 - swipeP) * 4))
                    drawTouchIndicator(ctx, at: CGPoint(x: sx, y: sy), pressed: true, alpha: sa)
                }
            }

            // Room indicator dots right beneath Book Mode device
            let activeDot = t < 5.55 ? 0 : (t < 7.8 ? 1 : 2)
            let dotNames = ["1 · Moonlight Academy", "2 · Midnight Café", "3 · Dawn Harbor"]
            drawPosturePill(ctx, text: dotNames[activeDot], centerX: w / 2, centerY: 544, dark: true, alpha: 0.92)
            ctx.restoreGState()
        }

        // Layer A: Real photorealistic evening lamp desk photo (0..3.0s)
        if transP < 0.995 {
            let zoom = lerp(1.02, 1.15, CGFloat(t / 2.9))
            let focusX = lerp(0.41, 0.39, CGFloat(t / 2.9))
            drawAspectFillPhoto(ctx, image: eveningDesk, rect: full, focusX: focusX, focusY: 0.48, zoom: zoom, alpha: 1 - transP)
            drawRoomAtmosphere(ctx, room: .academy, rect: full, t: t, alpha: (1 - transP) * 0.75)
        }

        drawTikTokHookPill(ctx, text: "Book mode on a foldable hits different at night", centerX: w / 2, centerY: h - 200, dark: true, fontSize: 33)

        if t >= 7.0 {
            let a = easeOutCubic(CGFloat((t - 7.0) / 0.38))
            drawAppStoreFooterPill(ctx, title: "Tick & Kin · Book Mode", subtitle: "Wide rooms · Soft voices · Free on App Store", centerX: w / 2, bottomY: 368, alpha: a)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 8: Live Posture Morph — Book Mode -> Tabletop Mode MID-TIMER (Never Resets!) (10.5s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "08-fold-live-never-resets.mp4",
        qaTimes: [1.5, 4.5, 6.8, 9.2],
        durationSec: 10.5,
        audioCues: [
            .tmp("tk-flip-click.wav", delayMs: 1000, gain: 0.78),
            .tmp("tk-flip-click.wav", delayMs: 2000, gain: 0.78),
            .tmp("tk-flip-click.wav", delayMs: 3000, gain: 0.78),
            .tmp("tk-hinge-click.wav", delayMs: 3950, gain: 1.0),
            .tmp("tk-flip-click.wav", delayMs: 4000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 5000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 6000, gain: 0.82),
            .tmp("tk-tap-soft.wav", delayMs: 6850, gain: 0.88),
            .app("Banke/Audio/Voices/en/nova/greeting.m4a", delayMs: 7050, gain: 1.12),
            .tmp("tk-flip-click.wav", delayMs: 7000, gain: 0.72),
            .tmp("tk-flip-click.wav", delayMs: 8000, gain: 0.72),
            .tmp("tk-flip-click.wav", delayMs: 9000, gain: 0.72)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.nova)

        // Clean cool orbital slate-silver studio backdrop (completely distinct from Videos 6 & 7!)
        NSGradient(colors: [color(0x101c26), color(0x1b2e3d), color(0x111e29)])!.draw(in: full, angle: -90)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let glow = CGGradient(colorsSpace: cs, colors: [color(0x52b6d1, alpha: 0.22).cgColor, color(0x52b6d1, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: w * 0.5, y: h * 0.54), startRadius: 0, endCenter: CGPoint(x: w * 0.5, y: h * 0.54), endRadius: 820, options: [])

        // Continuous running timer across the ENTIRE video (NEVER pauses or resets through the fold!)
        let secsElapsed = Int(floor(t))
        let oldSec = 1500 - max(0, secsElapsed - 1)
        let newSec = 1500 - secsElapsed
        let flipP: CGFloat = t < 1.0 ? 0 : CGFloat((t - floor(t)) / 0.40)
        let progFrac = CGFloat(min(1.0, (t + 2.0) / 28.0))

        // Live posture morph: 0.0 = Book Mode (0..3.8s), morphing 3.8..5.1s, 1.0 = Tabletop Mode (5.1..10.5s)
        let morphP = easeInOutCubic(CGFloat((t - 3.8) / 1.3))

        // Live posture badge right above device
        let deg = Int(round(lerp(180, 110, morphP)))
        let badgeText = morphP < 0.5 ? "Book mode · \(deg)° · Timer running" : "Tabletop mode · \(deg)° · Never resets"
        let badgeY = lerp(1396, 1618, morphP)
        drawPosturePill(ctx, text: badgeText, centerX: w / 2, centerY: badgeY, dark: true)

        // Interpolated outer device shell smoothly morphing from Wide Book (996x700) -> Tall Tabletop (840x1040)!
        let shellW = lerp(996, 840, morphP)
        let shellH = lerp(700, 1040, morphP)
        let shellCenterY = lerp(970, 1040, morphP)
        let shellRect = CGRect(x: (w - shellW) / 2, y: shellCenterY - shellH / 2, width: shellW, height: shellH)

        let isPoked = t >= 6.95 && t < 9.6
        let pokeBounce: CGFloat = isPoked ? CGFloat(sin(min(1, (t - 6.95) / 0.35) * .pi)) * 18 : 0
        let bob = CGFloat(sin(t * 2.8)) * 4 + pokeBounce
        let novaPose: CompanionPose = isPoked ? .happy : .focus

        // Subtle mid-morph scale-dip & crossfade between Book layout and Tabletop layout inside the continuously morphing shell
        let horizontalHinge = morphP >= 0.56
        let creaseInt = horizontalHinge ? lerp(0.35, 0.92, (morphP - 0.56) / 0.44) : lerp(0.68, 0.35, morphP / 0.56)

        drawFoldableDuoShell(
            ctx, outerRect: shellRect,
            horizontalHinge: horizontalHinge,
            hingeFraction: horizontalHinge ? 0.465 : 0.45,
            creaseIntensity: creaseInt,
            isDarkCrease: true
        ) { screen, hingePos in
            if morphP < 0.56 {
                // BOOK MODE LAYOUT (side-by-side: Nova left, live flip clock right)
                let alpha = 1.0 - easeInOutCubic(CGFloat(max(0, (morphP - 0.36) / 0.20)))
                let spineX = hingePos
                let ledgeTD = screen.height * 0.68
                let leftCenterX = screen.minX + (spineX - screen.minX) * 0.5

                drawRealRoomBackdrop(ctx, room: .orbit, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: leftCenterX, isLandscape: true)
                drawRoomAtmosphere(ctx, room: .orbit, rect: screen, t: t)

                ctx.saveGState()
                ctx.setAlpha(alpha)
                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 20, y: screen.maxY - 76, width: (spineX - screen.minX) - 24, height: 56), companionName: "Nova", theme: theme)

                let leftPage = CGRect(x: screen.minX, y: screen.minY, width: spineX - screen.minX, height: screen.height)
                drawRealAppCompanion(
                    ctx, .nova, pose: novaPose,
                    canvasRect: leftPage,
                    logicalViewport: CGSize(width: 500, height: 800),
                    logicalStageTop: 84, logicalStageHeight: 680, logicalLedgeY: 544,
                    bobY: bob, boostFactor: 1.10
                )

                let rightPad: CGFloat = 20
                let cardRect = CGRect(x: spineX + rightPad, y: screen.midY - 205, width: (screen.maxX - spineX) - rightPad * 2, height: 400)
                drawRealTimerCard(
                    ctx, rect: cardRect, phaseLabel: "FOCUS · LIVE",
                    oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP,
                    progressFraction: progFrac, isRunning: true, buttonPressed: false,
                    completedSessions: 1, theme: theme
                )
                ctx.restoreGState()
            } else {
                // TABLETOP MODE LAYOUT (horizontal hinge: Nova seated on fold above, oversized live flip clock below)
                let alpha = easeOutCubic(CGFloat((morphP - 0.56) / 0.22))
                let hingeTopDown = screen.maxY - hingePos

                drawTabletopRoomBackdrop(ctx, room: .orbit, screenRect: screen, hingeTopDownY: hingeTopDown)
                drawRoomAtmosphere(ctx, room: .orbit, rect: screen, t: t)

                ctx.saveGState()
                ctx.setAlpha(alpha)
                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 20, y: screen.maxY - 80, width: screen.width * 0.78, height: 60), companionName: "Nova", theme: theme)

                drawRealAppCompanion(
                    ctx, .nova, pose: novaPose,
                    canvasRect: screen,
                    logicalViewport: CGSize(width: 740, height: 940),
                    logicalStageTop: 86, logicalStageHeight: 540, logicalLedgeY: 437,
                    bobY: bob, boostFactor: 0.80
                )

                let cardMargin: CGFloat = 22
                let cardTop = hingePos - 88
                let cardRect = CGRect(x: screen.minX + cardMargin, y: screen.minY + 24, width: screen.width - cardMargin * 2, height: max(220, cardTop - (screen.minY + 24)))
                drawRealTimerCard(
                    ctx, rect: cardRect, phaseLabel: "FOCUS · LIVE",
                    oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP,
                    progressFraction: progFrac, isRunning: true, buttonPressed: false,
                    completedSessions: 1, theme: theme
                )

                // Finger poke on Nova in Tabletop mode (t = 6.65..7.3)
                if t >= 6.65 && t < 7.3 {
                    let fa = min(easeOutCubic(CGFloat((t - 6.65) / 0.2)), easeOutCubic(CGFloat((7.3 - t) / 0.25)))
                    let tapPt = CGPoint(x: screen.midX, y: hingePos + 135)
                    let pulse: CGFloat = t >= 6.85 ? CGFloat((t - 6.85) / 0.4) : 0
                    drawTouchIndicator(ctx, at: tapPt, pressed: t >= 6.82 && t < 7.02, pulse: pulse, alpha: fa)
                }

                // Nova speech pill when poked
                if t >= 7.05 && t < 9.7 {
                    let sa = min(easeOutCubic(CGFloat((t - 7.05) / 0.2)), easeOutCubic(CGFloat((9.7 - t) / 0.3)))
                    drawSpeechPill(ctx, text: "\"Systems steady. Stay in orbit.\"", centerX: screen.midX, centerY: screen.maxY - 122, alpha: sa)
                }
                ctx.restoreGState()
            }
        }

        // Top TikTok hook pill
        drawTikTokHookPill(ctx, text: "Folding changes the layout, never the timer", centerX: w / 2, centerY: h - 200, dark: true, fontSize: 33)

        // Bottom App Store CTA pill (cleanly below shell & above TikTok 360px safe zone)
        if t >= 7.5 {
            let a = easeOutCubic(CGFloat((t - 7.5) / 0.38))
            drawAppStoreFooterPill(ctx, title: "Tick & Kin · iPhone, iPad & Duo", subtitle: "Book mode + Tabletop mode · Free on App Store", centerX: w / 2, bottomY: 368, alpha: a)
        }
    }
}

@main
struct RenderTikTokDuoModes {
    static func main() throws {
        let fontURL = iosRoot.appendingPathComponent("Banke/Fonts/Manrope-Bold.ttf")
        if FileManager.default.fileExists(atPath: fontURL.path) {
            CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
        }
        try ensureTactileSFX()
        try renderDuoVideos()
        print("TIKTOK DUO TABLETOP & BOOK MODE VIDEOS COMPLETE.")
    }
}
