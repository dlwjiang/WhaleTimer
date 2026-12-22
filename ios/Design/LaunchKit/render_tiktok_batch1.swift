import AppKit
import CoreGraphics
import CoreText
import Foundation

private let iosRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let catalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")
private let imgDir = iosRoot.appendingPathComponent("Design/LaunchKit/images")
private let vidDir = iosRoot.appendingPathComponent("Design/LaunchKit/videos/tiktok-batch-1")
private let previewDir = vidDir.appendingPathComponent("qa-frames")

// MARK: - Math & Easing

private func clamp01(_ x: CGFloat) -> CGFloat { min(1, max(0, x)) }
private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * clamp01(t) }
private func easeOutCubic(_ x: CGFloat) -> CGFloat { let t = clamp01(x); return 1 - pow(1 - t, 3) }
private func easeInOutCubic(_ x: CGFloat) -> CGFloat {
    let t = clamp01(x)
    return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
}
private func easeOutBack(_ x: CGFloat) -> CGFloat {
    let t = clamp01(x); let c1: CGFloat = 1.70158; let c3 = c1 + 1
    return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
}

/// Convert a SwiftUI top-down rect (y=0 at top) to CoreGraphics bottom-up rect (y=0 at bottom).
private func toCG(_ r: CGRect, in height: CGFloat) -> CGRect {
    CGRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height)
}

// MARK: - Colors & Theme (exact values from Banke/Views/Palette.swift)

private func color(_ hex: Int, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xff) / 255,
        green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255,
        alpha: alpha
    )
}

private func blendColor(_ a: Int, _ b: Int, t: CGFloat, alpha: CGFloat = 1) -> NSColor {
    let k = clamp01(t)
    let r = lerp(CGFloat((a >> 16) & 0xff), CGFloat((b >> 16) & 0xff), k) / 255
    let g = lerp(CGFloat((a >> 8) & 0xff), CGFloat((b >> 8) & 0xff), k) / 255
    let bl = lerp(CGFloat(a & 0xff), CGFloat(b & 0xff), k) / 255
    return NSColor(calibratedRed: r, green: g, blue: bl, alpha: alpha)
}

private struct AppTheme {
    let accent: Int
    let soft: Int
    let topStart: Int
    let topEnd: Int
    let botStart: Int
    let botEnd: Int
    let base: Int
    let seam: Int
    let hinge: Int
    let sep: Int
    let digit: Int
    let lightFace: Bool

    static func forCompanion(_ c: Companion) -> AppTheme {
        switch c {
        case .mochi, .pebble:
            return AppTheme(accent: 0x426bd0, soft: 0xeaf0ff, topStart: 0x34567d, topEnd: 0x233b5d,
                            botStart: 0x294363, botEnd: 0x395d83, base: 0x192e4b, seam: 0x10213a,
                            hinge: 0x8bbcd4, sep: 0x536e91, digit: 0xeef9ff, lightFace: false)
        case .pip:
            return AppTheme(accent: 0xa9502e, soft: 0xfff0e5, topStart: 0x714c38, topEnd: 0x4b3028,
                            botStart: 0x58382c, botEnd: 0x78523d, base: 0x3c251e, seam: 0x342018,
                            hinge: 0xd7a464, sep: 0x946747, digit: 0xfff0d5, lightFace: false)
        case .jun, .bean, .maple:
            return AppTheme(accent: 0x9a583d, soft: 0xffeee0, topStart: 0x604744, topEnd: 0x382e32,
                            botStart: 0x493739, botEnd: 0x68504b, base: 0x30262c, seam: 0x262333,
                            hinge: 0xe4b27d, sep: 0x946b52, digit: 0xffecd0, lightFace: false)
        case .luna, .atlas, .wisp:
            return AppTheme(accent: 0x7a58ae, soft: 0xf2ebfd, topStart: 0xfaf7ff, topEnd: 0xddd2ee,
                            botStart: 0xe8ddf4, botEnd: 0xf8f3ff, base: 0xc7b7dc, seam: 0xbcaaca,
                            hinge: 0xa894bd, sep: 0x806c97, digit: 0x514066, lightFace: true)
        case .nova, .orbit, .comet:
            return AppTheme(accent: 0x286f76, soft: 0xe0f3f2, topStart: 0x2b5966, topEnd: 0x173a49,
                            botStart: 0x204b58, botEnd: 0x326c76, base: 0x142f3d, seam: 0x102d3b,
                            hinge: 0x9cddd4, sep: 0x568c95, digit: 0xecfffa, lightFace: false)
        case .maris, .wick, .cove:
            return AppTheme(accent: 0x186659, soft: 0xffefdf, topStart: 0x29675e, topEnd: 0x16433f,
                            botStart: 0x20524c, botEnd: 0x36796c, base: 0x143b36, seam: 0x103632,
                            hinge: 0xffbf87, sep: 0x457e70, digit: 0xfff4dc, lightFace: false)
        }
    }
}

// MARK: - Asset Cache & Fonts

private var imageCache: [String: CGImage] = [:]
private var spriteCache: [String: CGImage] = [:]

private func loadImage(_ url: URL) -> CGImage {
    if let cached = imageCache[url.path] { return cached }
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Missing image: \(url.path)")
    }
    imageCache[url.path] = img
    return img
}

private func asset(_ set: String, _ file: String) -> CGImage {
    loadImage(catalog.appendingPathComponent("\(set).imageset/\(file).png"))
}

private func roomImage(_ room: DuoRoom) -> CGImage { asset(room.asset, "room") }

private func spritePose(_ companion: Companion, pose: CompanionPose) -> CGImage {
    let key = "\(companion.rawValue)-\(pose.rawValue)"
    if let cached = spriteCache[key] { return cached }
    let sheet = asset(companion.duoSprite, "poses")
    let cw = sheet.width / 2, ch = sheet.height / 2
    let col = pose.frameIndex % 2, row = pose.frameIndex / 2
    let cropped = sheet.cropping(to: CGRect(x: col * cw, y: row * ch, width: cw, height: ch))!
    spriteCache[key] = cropped
    return cropped
}

private func sansFont(_ size: CGFloat, weight: NSFont.Weight = .semibold) -> NSFont {
    if weight == .bold || weight == .heavy, let f = NSFont(name: "Manrope-Bold", size: size) { return f }
    return NSFont.systemFont(ofSize: size, weight: weight)
}

private func roundedFont(_ size: CGFloat, weight: NSFont.Weight = .bold) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if let d = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) { return f }
    return base
}

private func makeContext(width: Int, height: Int) -> CGContext {
    CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

// MARK: - Text & Shape Primitives

private func drawText(
    _ text: String,
    centerX: CGFloat,
    centerY: CGFloat,
    font: NSFont,
    color: NSColor,
    kern: CGFloat = 0,
    maxWidth: CGFloat? = nil,
    align: NSTextAlignment = .center
) {
    let p = NSMutableParagraphStyle()
    p.alignment = align
    p.lineHeightMultiple = 1.08
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern, .paragraphStyle: p]
    let str = NSAttributedString(string: text, attributes: attrs)
    let box = str.boundingRect(
        with: CGSize(width: maxWidth ?? 10_000, height: 10_000),
        options: [.usesLineFragmentOrigin, .usesFontLeading]
    )
    let x = align == .center ? centerX - ceil(box.width) / 2 : centerX
    str.draw(with: CGRect(x: x, y: centerY - ceil(box.height) / 2, width: ceil(box.width) + 4, height: ceil(box.height) + 4),
             options: [.usesLineFragmentOrigin, .usesFontLeading])
}

private func drawLeftText(_ text: String, x: CGFloat, centerY: CGFloat, font: NSFont, color: NSColor, kern: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern]
    let sz = (text as NSString).size(withAttributes: attrs)
    (text as NSString).draw(at: CGPoint(x: x, y: centerY - sz.height / 2), withAttributes: attrs)
}

private func drawRightText(_ text: String, rightX: CGFloat, centerY: CGFloat, font: NSFont, color: NSColor, kern: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern]
    let sz = (text as NSString).size(withAttributes: attrs)
    (text as NSString).draw(at: CGPoint(x: rightX - sz.width, y: centerY - sz.height / 2), withAttributes: attrs)
}

private func drawRoundedBox(
    _ ctx: CGContext,
    rect: CGRect,
    radius: CGFloat,
    fill: NSColor,
    stroke: NSColor? = nil,
    lineWidth: CGFloat = 2,
    shadowColor: NSColor? = nil,
    shadowBlur: CGFloat = 20,
    shadowY: CGFloat = -8
) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    if let sh = shadowColor {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: shadowY), blur: shadowBlur, color: sh.cgColor)
        fill.setFill()
        path.fill()
        ctx.restoreGState()
    } else {
        fill.setFill()
        path.fill()
    }
    if let st = stroke {
        st.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }
}

/// Native TikTok-style clean floating caption pill (concise, high contrast, safe zone compliant).
private func drawTikTokHookPill(_ ctx: CGContext, text: String, centerX: CGFloat, centerY: CGFloat, dark: Bool = false, fontSize: CGFloat = 38, alpha: CGFloat = 1) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let font = sansFont(fontSize, weight: .bold)
    let p = NSMutableParagraphStyle()
    p.alignment = .center
    p.lineHeightMultiple = 1.12
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color(dark ? 0xffffff : 0x13191e), .paragraphStyle: p]
    let str = NSAttributedString(string: text, attributes: attrs)
    let box = str.boundingRect(with: CGSize(width: 820, height: 300), options: [.usesLineFragmentOrigin, .usesFontLeading])
    let padX: CGFloat = 34, padY: CGFloat = 20
    let w = ceil(box.width) + padX * 2
    let h = ceil(box.height) + padY * 2
    let rect = CGRect(x: centerX - w / 2, y: centerY - h / 2, width: w, height: h)
    drawRoundedBox(
        ctx, rect: rect, radius: 22,
        fill: color(dark ? 0x11161c : 0xffffff, alpha: dark ? 0.86 : 0.94),
        stroke: color(dark ? 0xffffff : 0x13191e, alpha: dark ? 0.16 : 0.08),
        lineWidth: 2,
        shadowColor: color(0x000000, alpha: 0.24),
        shadowBlur: 24,
        shadowY: -8
    )
    str.draw(with: CGRect(x: centerX - ceil(box.width) / 2, y: centerY - ceil(box.height) / 2, width: ceil(box.width) + 2, height: ceil(box.height) + 2),
             options: [.usesLineFragmentOrigin, .usesFontLeading])
    ctx.restoreGState()
}

/// Subtle bottom floating App Store badge (kept safely above y = 365 for TikTok UI).
private func drawAppStoreFooterPill(_ ctx: CGContext, title: String, subtitle: String, centerX: CGFloat, bottomY: CGFloat, alpha: CGFloat = 1) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let w: CGFloat = 820, h: CGFloat = 112
    let rect = CGRect(x: centerX - w / 2, y: bottomY, width: w, height: h)
    drawRoundedBox(
        ctx, rect: rect, radius: 28,
        fill: color(0x14262b, alpha: 0.92),
        stroke: color(0xffffff, alpha: 0.22),
        lineWidth: 2,
        shadowColor: color(0x000000, alpha: 0.34),
        shadowBlur: 28,
        shadowY: -10
    )
    let icon = loadImage(catalog.appendingPathComponent("AppIcon.appiconset/icon.png"))
    let iconRect = CGRect(x: rect.minX + 18, y: rect.midY - 38, width: 76, height: 76)
    let iconPath = NSBezierPath(roundedRect: iconRect, xRadius: 17, yRadius: 17)
    ctx.saveGState(); iconPath.addClip(); ctx.draw(icon, in: iconRect); ctx.restoreGState()

    drawLeftText(title, x: iconRect.maxX + 20, centerY: rect.midY + 15, font: sansFont(31, weight: .bold), color: color(0xfff7ea))
    drawLeftText(subtitle, x: iconRect.maxX + 20, centerY: rect.midY - 21, font: sansFont(24, weight: .medium), color: color(0xc5dce0))
    ctx.restoreGState()
}

/// Visible touch tap / drag ripple so viewers immediately feel the real UI interaction.
private func drawTouchIndicator(_ ctx: CGContext, at pt: CGPoint, pressed: Bool, pulse: CGFloat = 0, alpha: CGFloat = 1) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    if pulse > 0 && pulse < 1 {
        let r = lerp(24, 78, easeOutCubic(pulse))
        let ring = NSBezierPath(ovalIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
        color(0xffffff, alpha: (1 - pulse) * 0.72).setStroke()
        ring.lineWidth = 5
        ring.stroke()
    }
    let dotR: CGFloat = pressed ? 24 : 29
    let circle = CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 14, color: color(0x000000, alpha: 0.32).cgColor)
    color(0xffffff, alpha: pressed ? 0.88 : 0.72).setFill()
    NSBezierPath(ovalIn: circle).fill()
    ctx.restoreGState()
    color(0x1b2b34, alpha: 0.35).setStroke()
    let border = NSBezierPath(ovalIn: circle)
    border.lineWidth = 3
    border.stroke()
    ctx.restoreGState()
}

// MARK: - App-Authentic Room Backdrop, Atmosphere & ShelfComposition Characters

/// Draw the real app room backdrop matching DeviceRoomFormat.imageFrame (from InteractionGeometry.swift).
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
    let img = roomImage(room)
    let cgFrame = CGRect(
        x: canvasRect.minX + topDownFrame.minX + panX,
        y: canvasRect.maxY - topDownFrame.maxY,
        width: topDownFrame.width,
        height: topDownFrame.height
    )
    ctx.saveGState()
    ctx.clip(to: canvasRect)
    ctx.setAlpha(alpha)
    // Fill soft warm cream below the painting if the room stops above bottom
    color(0xf4e8d6).setFill()
    canvasRect.fill()
    ctx.draw(img, in: cgFrame)
    // Soft bottom fade into paper tone below the shelf (just like StudyView)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ledgeCGY = canvasRect.maxY - ledgeTopDownY
    let grad = CGGradient(
        colorsSpace: cs,
        colors: [color(0xf5eadb, alpha: 0).cgColor, color(0xf5eadb, alpha: 0.94).cgColor] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: 0, y: ledgeCGY - canvasRect.height * 0.06),
        end: CGPoint(x: 0, y: ledgeCGY - canvasRect.height * 0.24),
        options: [.drawsAfterEndLocation]
    )
    ctx.restoreGState()
}

/// Subtle painted-room ambient motion (raindrops in cafe, stars in academy/orbit, sunlit motes in study/window, lantern glow in harbor).
private func drawRoomAtmosphere(_ ctx: CGContext, room: DuoRoom, rect: CGRect, t: Double, alpha: CGFloat = 1.0) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.clip(to: rect)
    ctx.setAlpha(alpha)
    switch room {
    case .cafe:
        // Soft diagonal warm rain streaks
        color(0xffe7c2, alpha: 0.28).setStroke()
        for i in 0..<26 {
            let seed = Double(i) * 137.5
            let px = rect.minX + CGFloat((seed.truncatingRemainder(dividingBy: 100)) / 100.0) * rect.width
            let speed = 380.0 + Double(i % 5) * 75.0
            let py = rect.maxY - CGFloat(((t * speed + seed * 9).truncatingRemainder(dividingBy: Double(rect.height * 0.65))))
            let p = NSBezierPath()
            p.move(to: CGPoint(x: px, y: py))
            p.line(to: CGPoint(x: px - 14, y: py - 46))
            p.lineWidth = 2.0
            p.stroke()
        }
    case .academy, .orbit:
        // Twinkling stardust motes
        for i in 0..<28 {
            let seed = Double(i) * 91.3
            let px = rect.minX + CGFloat(((seed * 1.7).truncatingRemainder(dividingBy: 100)) / 100.0) * rect.width
            let py = rect.minY + rect.height * 0.45 + CGFloat(((seed * 2.3).truncatingRemainder(dividingBy: 52)) / 100.0) * rect.height
            let tw = CGFloat(0.25 + 0.75 * abs(sin(t * 2.1 + seed)))
            let r = CGFloat(2.5 + Double(i % 3) * 1.5)
            color(room == .orbit ? 0xb4f3ff : 0xfff0c8, alpha: tw * 0.75).setFill()
            NSBezierPath(ovalIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)).fill()
        }
    case .window, .study, .river, .harbor:
        // Gentle drifting warm dust motes
        for i in 0..<18 {
            let seed = Double(i) * 67.1
            let baseX = CGFloat(((seed * 1.9).truncatingRemainder(dividingBy: 90) + 5) / 100.0) * rect.width
            let driftX = CGFloat(sin(t * 0.7 + seed)) * 22
            let baseY = CGFloat(((seed * 1.3 + t * 14).truncatingRemainder(dividingBy: 55) + 40) / 100.0) * rect.height
            let a = CGFloat(0.22 + 0.35 * abs(sin(t * 1.4 + seed)))
            let r = CGFloat(3.0 + Double(i % 3) * 1.8)
            color(0xfff5d6, alpha: a).setFill()
            NSBezierPath(ovalIn: CGRect(x: rect.minX + baseX + driftX, y: rect.minY + baseY, width: r * 2, height: r * 2)).fill()
        }
    }
    ctx.restoreGState()
}

/// Draw a companion using the EXACT real-app ShelfComposition geometry from Banke/Core/InteractionGeometry.swift!
/// This guarantees humans (Pip, Jun, Luna, Nova, Maris) are full human height and animals keep their authentic proportions.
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
        preferredHorizontalInset: 28
    )
    var f = comp.frame(companion: companion)
    // Shift from stage-local top-down coordinates into viewport top-down coordinates
    f.origin.y += logicalStageTop
    // Apply optional uniform scale around seat anchor so feet stay locked on the ledge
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

// MARK: - Authentic 3D Gravity Split-Flap Flip Clock (matching Banke/Views/FlipClock.swift)

private func drawDigitFace(
    _ ctx: CGContext,
    digit: String,
    rect: CGRect,
    theme: AppTheme,
    topHalf: Bool,
    shade: CGFloat = 0
) {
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

/// True two-half split-flap digit:
/// - Static top shows `newDigit`, static bottom shows `oldDigit` (with cast shadow during flip).
/// - `0.0 ..< 0.5`: `oldDigit` top flap rotates down toward the hinge.
/// - `0.5 ... 1.0`: `newDigit` bottom flap unfolds down from the hinge with slight bounce.
private func drawSplitFlapDigit(
    _ ctx: CGContext,
    oldDigit: String,
    newDigit: String,
    rect: CGRect,
    theme: AppTheme,
    flipProgress: CGFloat
) {
    let p = clamp01(flipProgress)
    let radius = rect.width * 0.13
    let isFlipping = oldDigit != newDigit && p > 0.001 && p < 0.999

    // Fixed housing shadow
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
        // Static top (new digit revealed behind falling flap)
        drawDigitFace(ctx, digit: newDigit, rect: rect, theme: theme, topHalf: true, shade: max(0, (0.5 - p) * 0.45))
        // Static bottom (old digit receiving cast shadow from falling top flap)
        let castShadow = p < 0.5 ? p * 0.72 : (1 - p) * 0.55
        drawDigitFace(ctx, digit: oldDigit, rect: rect, theme: theme, topHalf: false, shade: castShadow)

        if p < 0.5 {
            // Top half of oldDigit folding down toward midY
            let local = easeInOutCubic(p / 0.5)
            let scaleY = max(0.02, cos(local * .pi / 2))
            ctx.saveGState()
            ctx.translateBy(x: 0, y: rect.midY)
            ctx.scaleBy(x: 1, y: scaleY)
            ctx.translateBy(x: 0, y: -rect.midY)
            drawDigitFace(ctx, digit: oldDigit, rect: rect, theme: theme, topHalf: true, shade: local * 0.34)
            ctx.restoreGState()
        } else {
            // Bottom half of newDigit unfolding down from midY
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

    // Center seam + metallic hinge pins (always above moving flaps)
    color(theme.seam, alpha: 0.88).setFill()
    CGRect(x: rect.minX, y: rect.midY - max(1.5, rect.height * 0.012), width: rect.width, height: max(3, rect.height * 0.024)).fill()

    let hw = max(4, rect.width * 0.055), hh = max(12, rect.height * 0.115)
    color(theme.hinge).setFill()
    NSBezierPath(roundedRect: CGRect(x: rect.minX - hw * 0.2, y: rect.midY - hh / 2, width: hw, height: hh), xRadius: 2, yRadius: 2).fill()
    NSBezierPath(roundedRect: CGRect(x: rect.maxX - hw * 0.8, y: rect.midY - hh / 2, width: hw, height: hh), xRadius: 2, yRadius: 2).fill()
}

private func formatClock(_ seconds: Int) -> String {
    let s = max(0, seconds)
    return String(format: "%02d:%02d", s / 60, s % 60)
}

private func drawRealFlipClock(
    _ ctx: CGContext,
    oldSeconds: Int,
    newSeconds: Int,
    flipProgress: CGFloat,
    centerX: CGFloat,
    centerY: CGFloat,
    tileW: CGFloat,
    tileH: CGFloat,
    theme: AppTheme
) {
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

// MARK: - Authentic iOS App Chrome (Header Bar, Carousel Arrows, Timer Panel, Speech Pill)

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
    arc1.lineWidth = 2.0
    arc1.lineCapStyle = .round
    arc1.stroke()

    let arc2 = NSBezierPath()
    arc2.appendArc(withCenter: CGPoint(x: 14.2, y: 12), radius: 6.4, startAngle: -44, endAngle: 44, clockwise: false)
    arc2.lineWidth = 2.0
    arc2.lineCapStyle = .round
    arc2.stroke()
    ctx.restoreGState()
}

private func drawBellIcon(_ ctx: CGContext, center: CGPoint, size: CGFloat, tint: NSColor) {
    ctx.saveGState()
    let s = size / 24.0
    ctx.translateBy(x: center.x - size * 0.5, y: center.y - size * 0.5)
    ctx.scaleBy(x: s, y: s)
    tint.setFill()
    tint.setStroke()

    // Bell dome
    let dome = NSBezierPath()
    dome.move(to: CGPoint(x: 4.5, y: 7))
    dome.curve(to: CGPoint(x: 6.5, y: 12.5), controlPoint1: CGPoint(x: 5.8, y: 8.4), controlPoint2: CGPoint(x: 6.5, y: 10.2))
    dome.curve(to: CGPoint(x: 12, y: 19), controlPoint1: CGPoint(x: 6.5, y: 16.2), controlPoint2: CGPoint(x: 8.8, y: 19))
    dome.curve(to: CGPoint(x: 17.5, y: 12.5), controlPoint1: CGPoint(x: 15.2, y: 19), controlPoint2: CGPoint(x: 17.5, y: 16.2))
    dome.curve(to: CGPoint(x: 19.5, y: 7), controlPoint1: CGPoint(x: 17.5, y: 10.2), controlPoint2: CGPoint(x: 18.2, y: 8.4))
    dome.close()
    dome.fill()

    // Top ring + clapper
    NSBezierPath(ovalIn: CGRect(x: 10.5, y: 18.5, width: 3, height: 3)).fill()
    NSBezierPath(ovalIn: CGRect(x: 9.6, y: 3.3, width: 4.8, height: 3.4)).fill()
    ctx.restoreGState()
}

private func drawAppHeaderBar(_ ctx: CGContext, rect: CGRect, companionName: String, theme: AppTheme, gearPressed: Bool = false) {
    let radius = rect.height / 2
    drawRoundedBox(
        ctx, rect: rect, radius: radius,
        fill: color(0xffffff, alpha: 0.56),
        stroke: color(0xffffff, alpha: 0.88),
        lineWidth: 2,
        shadowColor: color(0x162438, alpha: 0.12),
        shadowBlur: 18,
        shadowY: -5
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

    drawRoundedBox(ctx, rect: soundRect, radius: btnD / 2, fill: color(0xffffff, alpha: 0.45), stroke: color(0xffffff, alpha: 0.85), lineWidth: 2)
    drawSpeakerIcon(ctx, center: CGPoint(x: soundRect.midX, y: soundRect.midY), size: btnD * 0.46, tint: color(theme.accent))

    drawRoundedBox(
        ctx, rect: gearRect, radius: btnD / 2,
        fill: gearPressed ? color(theme.accent, alpha: 0.20) : color(0xffffff, alpha: 0.45),
        stroke: color(0xffffff, alpha: 0.85), lineWidth: 2
    )
    drawText("⚙", centerX: gearRect.midX, centerY: gearRect.midY, font: sansFont(btnD * 0.44, weight: .medium), color: color(theme.accent))
}

private func drawCarouselArrows(_ ctx: CGContext, leftX: CGFloat, rightX: CGFloat, y: CGFloat, size: CGFloat, theme: AppTheme, rightPressed: Bool = false) {
    let lr = CGRect(x: leftX - size / 2, y: y - size / 2, width: size, height: size)
    let rr = CGRect(x: rightX - size / 2, y: y - size / 2, width: size, height: size)
    drawRoundedBox(ctx, rect: lr, radius: size / 2, fill: color(0xffffff, alpha: 0.42), stroke: color(0xffffff, alpha: 0.82), lineWidth: 2)
    drawText("‹", centerX: lr.midX - 1, centerY: lr.midY + 3, font: sansFont(size * 0.56, weight: .medium), color: color(theme.accent))

    drawRoundedBox(ctx, rect: rr, radius: size / 2, fill: color(rightPressed ? theme.soft : 0xffffff, alpha: rightPressed ? 0.85 : 0.42), stroke: color(0xffffff, alpha: 0.82), lineWidth: 2)
    drawText("›", centerX: rr.midX + 1, centerY: rr.midY + 3, font: sansFont(size * 0.56, weight: .medium), color: color(theme.accent))
}

private func drawPageDots(_ ctx: CGContext, count: Int, active: Int, centerX: CGFloat, y: CGFloat, theme: AppTheme) {
    let gap: CGFloat = 22
    let totalW = CGFloat(count - 1) * gap
    for i in 0..<count {
        let cx = centerX - totalW / 2 + CGFloat(i) * gap
        let r: CGFloat = i == active ? 6.5 : 4.5
        color(i == active ? theme.accent : 0x9aa4b4, alpha: i == active ? 0.95 : 0.55).setFill()
        NSBezierPath(ovalIn: CGRect(x: cx - r, y: y - r, width: r * 2, height: r * 2)).fill()
    }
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
    let cornerR = max(24, 42 * u)
    drawRoundedBox(
        ctx, rect: rect, radius: cornerR,
        fill: color(0xfcf7eb, alpha: 0.94),
        stroke: color(0xffffff, alpha: 0.92),
        lineWidth: max(1.5, 2.5 * u),
        shadowColor: color(0x1f2836, alpha: 0.16),
        shadowBlur: 30 * u,
        shadowY: -10 * u
    )
    let padX = max(20, 42 * u)
    // Top row: FOCUS label + 4 session dots
    let topRowY = rect.maxY - max(26, 42 * u)
    drawLeftText(phaseLabel, x: rect.minX + padX, centerY: topRowY, font: sansFont(max(14, 23 * u), weight: .bold), color: color(theme.accent), kern: max(1.2, 2.2 * u))
    let dotStep = max(14, 24 * u)
    let dotR = max(4.0, 6.2 * u)
    for i in 0..<4 {
        let dotX = rect.maxX - padX - CGFloat(3 - i) * dotStep
        color(i < completedSessions ? theme.accent : 0xcbc6bc, alpha: i < completedSessions ? 0.92 : 0.72).setFill()
        NSBezierPath(ovalIn: CGRect(x: dotX - dotR, y: topRowY - dotR, width: dotR * 2, height: dotR * 2)).fill()
    }

    // Bottom button(s) + progress bar (computed from bottom up so clock strictly fits between topRow & bar!)
    let btnH = max(48, 82 * u)
    let btnY = rect.minY + max(16, 26 * u)
    let barH = max(5, 8 * u)
    let barY = btnY + btnH + max(12, 18 * u)

    let barRect = CGRect(x: rect.minX + padX, y: barY, width: rect.width - padX * 2, height: barH)
    drawRoundedBox(ctx, rect: barRect, radius: barH / 2, fill: color(0xdcd6cb, alpha: 0.85))
    if progressFraction > 0.005 {
        let fillW = max(barH * 1.4, barRect.width * clamp01(progressFraction))
        drawRoundedBox(ctx, rect: CGRect(x: barRect.minX, y: barRect.minY, width: fillW, height: barRect.height), radius: barH / 2, fill: color(theme.accent))
    }

    // Center: real 3D split-flap clock guaranteed to fit BOTH width & height!
    let clockBot = barRect.maxY + max(10, 14 * u)
    let clockTop = topRowY - max(18, 26 * u)
    let availH = max(40, clockTop - clockBot)
    let availW = rect.width - padX * 2
    let tileW = min(availH * 76.0 / 96.0, availW / 4.62)
    let tileH = tileW * 96.0 / 76.0
    drawRealFlipClock(
        ctx, oldSeconds: oldSeconds, newSeconds: newSeconds, flipProgress: flipProgress,
        centerX: rect.midX, centerY: (clockBot + clockTop) * 0.5,
        tileW: tileW, tileH: tileH, theme: theme
    )

    // Tactile bottom button(s)
    let btnRadius = max(14, 22 * u)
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
        drawText("▶   Start focusing", centerX: br.midX, centerY: br.midY, font: sansFont(max(17, 29 * u), weight: .bold), color: color(theme.accent))
    } else {
        let fullW = rect.width - padX * 2
        let gap = max(10, 16 * u)
        let pauseW = fullW * 0.44
        let resetW = fullW - pauseW - gap
        let pauseRect = CGRect(x: rect.minX + padX, y: btnY, width: pauseW, height: btnH)
        let resetRect = CGRect(x: pauseRect.maxX + gap, y: btnY, width: resetW, height: btnH)

        drawRoundedBox(ctx, rect: pauseRect, radius: btnRadius, fill: color(theme.soft, alpha: 0.94), stroke: color(theme.accent, alpha: 0.18), lineWidth: max(1.2, 2 * u))
        drawText("⏸  Pause", centerX: pauseRect.midX, centerY: pauseRect.midY, font: sansFont(max(16, 27 * u), weight: .bold), color: color(theme.accent))

        drawRoundedBox(ctx, rect: resetRect, radius: btnRadius, fill: color(0xf3eee4, alpha: 0.92), stroke: color(0xd8d0c2, alpha: 0.8), lineWidth: max(1.2, 2 * u))
        let knobR = btnH * 0.34
        let knob = CGRect(x: resetRect.minX + max(8, 12 * u), y: resetRect.midY - knobR, width: knobR * 2, height: knobR * 2)
        drawRoundedBox(ctx, rect: knob, radius: knobR, fill: color(0xffffff), stroke: color(0xdfd8cc), lineWidth: 1.5, shadowColor: color(0x000000, alpha: 0.12), shadowBlur: 6 * u, shadowY: -2)
        drawText("→", centerX: knob.midX, centerY: knob.midY + 1, font: sansFont(max(15, 25 * u), weight: .bold), color: color(theme.accent))
        drawLeftText("Slide to reset", x: knob.maxX + max(8, 14 * u), centerY: resetRect.midY, font: sansFont(max(14, 23 * u), weight: .semibold), color: color(0x7c766c))
    }
}

private func drawSpeechPill(_ ctx: CGContext, text: String, centerX: CGFloat, centerY: CGFloat, alpha: CGFloat = 1.0) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let font = sansFont(30, weight: .bold)
    let sz = (text as NSString).size(withAttributes: [.font: font])
    let w = min(840, sz.width + 64), h = sz.height + 36
    let rect = CGRect(x: centerX - w / 2, y: centerY - h / 2, width: w, height: h)
    drawRoundedBox(
        ctx, rect: rect, radius: h / 2,
        fill: color(0xfffcf5, alpha: 0.95),
        stroke: color(0xffffff, alpha: 0.95),
        lineWidth: 2,
        shadowColor: color(0x162438, alpha: 0.22),
        shadowBlur: 20,
        shadowY: -6
    )
    drawText(text, centerX: rect.midX, centerY: rect.midY, font: font, color: color(0x1f303c))
    ctx.restoreGState()
}

// MARK: - Realistic Device Frames (iPhone & Landscape iPad)

private func drawIPhoneShell(_ ctx: CGContext, outerRect: CGRect, drawScreen: (CGRect) -> Void) {
    let rim: CGFloat = 12, bezel: CGFloat = 18
    let bezelRect = outerRect.insetBy(dx: rim, dy: rim)
    let screenRect = bezelRect.insetBy(dx: bezel, dy: bezel)
    let oR: CGFloat = 88, bR: CGFloat = 76, sR: CGFloat = 60

    let bodyPath = NSBezierPath(roundedRect: outerRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -26), blur: 56, color: color(0x10202a, alpha: 0.34).cgColor)
    color(0x22262c).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    ctx.saveGState()
    bodyPath.addClip()
    NSGradient(colors: [color(0xe5ddd2), color(0xc5bbb0), color(0xada296), color(0xd8cfc4)])!.draw(in: outerRect, angle: -35)
    ctx.restoreGState()
    color(0xffffff, alpha: 0.55).setStroke(); bodyPath.lineWidth = 2.5; bodyPath.stroke()

    color(0x121519).setFill()
    NSBezierPath(roundedRect: bezelRect, xRadius: bR, yRadius: bR).fill()

    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: sR, yRadius: sR)
    ctx.saveGState()
    screenPath.addClip()
    drawScreen(screenRect)
    // Dynamic Island
    let diW = screenRect.width * 0.27, diH = screenRect.width * 0.072
    let diRect = CGRect(x: screenRect.midX - diW / 2, y: screenRect.maxY - diH - 18, width: diW, height: diH)
    color(0x0b0d10).setFill()
    NSBezierPath(roundedRect: diRect, xRadius: diH / 2, yRadius: diH / 2).fill()
    ctx.restoreGState()
}

private func drawLandscapeIPadShell(_ ctx: CGContext, outerRect: CGRect, drawScreen: (CGRect) -> Void) {
    let rim: CGFloat = 10, bezel: CGFloat = 26
    let bezelRect = outerRect.insetBy(dx: rim, dy: rim)
    let screenRect = bezelRect.insetBy(dx: bezel, dy: bezel)
    let oR: CGFloat = 46, bR: CGFloat = 38, sR: CGFloat = 22

    let bodyPath = NSBezierPath(roundedRect: outerRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 52, color: color(0x16120e, alpha: 0.42).cgColor)
    color(0x22262c).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    ctx.saveGState()
    bodyPath.addClip()
    NSGradient(colors: [color(0xded6cc), color(0xbfb5aa), color(0x9f958a), color(0xd2c9bf)])!.draw(in: outerRect, angle: -25)
    ctx.restoreGState()

    color(0x13161a).setFill()
    NSBezierPath(roundedRect: bezelRect, xRadius: bR, yRadius: bR).fill()

    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: sR, yRadius: sR)
    ctx.saveGState()
    screenPath.addClip()
    drawScreen(screenRect)
    ctx.restoreGState()
}

// MARK: - Synthesized Tactile Micro-SFX (16-bit PCM WAVs in /tmp)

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
    appendU32(16) // PCM
    appendU16(1)  // linear PCM
    appendU16(1)  // mono
    appendU32(UInt32(sampleRate))
    appendU32(UInt32(sampleRate * 2))
    appendU16(2)
    appendU16(16)
    data.append("data".data(using: .ascii)!)
    appendU32(dataSize)
    samples.withUnsafeBufferPointer { buf in
        data.append(UnsafeBufferPointer(start: UnsafeRawPointer(buf.baseAddress!).assumingMemoryBound(to: UInt8.self), count: samples.count * 2))
    }
    try data.write(to: url)
}

private func generateTactileSFX() throws {
    let sr = 44100
    // 1. Crisp mechanical split-flap click (32ms damped wooden/plastic snap)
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
        let val = max(-0.95, min(0.95, (body + snap) * 0.65))
        flipSamples.append(Int16(val * 32767))
    }
    try writeWav(to: URL(fileURLWithPath: "/tmp/tk-flip-click.wav"), samples: flipSamples)

    // 2. Soft UI tap pop (22ms)
    var tapSamples: [Int16] = []
    let tapN = Int(Double(sr) * 0.024)
    for i in 0..<tapN {
        let t = Double(i) / Double(sr)
        let env = exp(-t * 240.0)
        let val = sin(2 * .pi * (680 - 240 * t * 40) * t) * env * 0.50
        tapSamples.append(Int16(max(-0.95, min(0.95, val)) * 32767))
    }
    try writeWav(to: URL(fileURLWithPath: "/tmp/tk-tap-soft.wav"), samples: tapSamples)

    // 3. Harsh classic phone alarm beep (2 short sharp bursts, 0.55s total)
    var alarmSamples: [Int16] = []
    let alarmN = Int(Double(sr) * 0.58)
    for i in 0..<alarmN {
        let t = Double(i) / Double(sr)
        let on = (t < 0.16) || (t >= 0.24 && t < 0.42)
        let wave = sin(2 * .pi * 1760 * t) * 0.5 + sin(2 * .pi * 2349 * t) * 0.35
        let val = on ? wave * 0.38 : 0.0
        alarmSamples.append(Int16(max(-0.95, min(0.95, val)) * 32767))
    }
    try writeWav(to: URL(fileURLWithPath: "/tmp/tk-harsh-alarm.wav"), samples: alarmSamples)
}

// MARK: - Video Encoder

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

// MARK: - 5 Distinct UI-Driven TikTok Videos (App-Authentic Proportions + Real UI Motion)

private func renderAllVideos() throws {
    // Clean old QA frames first
    try? FileManager.default.removeItem(at: previewDir)
    try FileManager.default.createDirectory(at: previewDir, withIntermediateDirectories: true)

    // Standard iPhone logical layout constants (matching StudyView.deviceCanvas on 430x764 -> 1080x1920)
    // Ledge at 46.8% down from top -> full-size humans clear BOTH the App Header above AND Timer Card below!
    let phoneViewport = CGSize(width: 430, height: 764)
    let phoneStageTop: CGFloat = 128
    let phoneLedgeY: CGFloat = 358
    let phoneStageH: CGFloat = 328

    // -------------------------------------------------------------------------
    // VIDEO 1: Full-Screen Live iPhone App Demo (Tap Start -> Real 3D Flip -> Poke Pip) (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "01-live-app-start.mp4",
        qaTimes: [1.4, 4.1, 7.2, 9.2],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-tap-soft.wav", delayMs: 1450, gain: 0.9),
            .app("Banke/Audio/Voices/en/pip/3.m4a", delayMs: 1700, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/2.m4a", delayMs: 2350, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/1.m4a", delayMs: 3000, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/go.m4a", delayMs: 3650, gain: 1.1),
            .tmp("tk-flip-click.wav", delayMs: 4000, gain: 0.78),
            .tmp("tk-flip-click.wav", delayMs: 5000, gain: 0.78),
            .tmp("tk-flip-click.wav", delayMs: 6000, gain: 0.78),
            .tmp("tk-tap-soft.wav", delayMs: 6750, gain: 0.85),
            .app("Banke/Audio/Voices/en/pip/greeting.m4a", delayMs: 6900, gain: 1.1)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.pip)
        let scale = w / phoneViewport.width
        let ledgePixelTopDown = phoneLedgeY * scale

        drawRealRoomBackdrop(ctx, room: .study, canvasRect: full, ledgeTopDownY: ledgePixelTopDown, characterCenterX: w / 2, panX: CGFloat(sin(t * 0.35)) * 12)
        drawRoomAtmosphere(ctx, room: .study, rect: full, t: t)

        // Authentic frosted iOS app header (cleanly below Hook / CTA pill)
        drawAppHeaderBar(ctx, rect: CGRect(x: 42, y: h - 358, width: w - 84, height: 88), companionName: "Pip", theme: theme)

        // Real-scale FULL HUMAN Pip (using ShelfComposition!)
        let isRunning = t >= 1.55
        let isPoked = t >= 6.8 && t < 9.5
        let pokeBounce: CGFloat = isPoked ? CGFloat(sin(min(1, (t - 6.8) / 0.35) * .pi)) * 18 : 0
        let bob = CGFloat(sin(t * 2.8)) * 4 + pokeBounce
        let pose: CompanionPose = isPoked ? .happy : (t >= 3.65 ? .focus : .idle)

        drawRealAppCompanion(
            ctx, .pip, pose: pose,
            canvasRect: full, logicalViewport: phoneViewport,
            logicalStageTop: phoneStageTop, logicalStageHeight: phoneStageH, logicalLedgeY: phoneLedgeY,
            bobY: bob, boostFactor: 0.88
        )
        drawCarouselArrows(ctx, leftX: 82, rightX: w - 82, y: h - ledgePixelTopDown + 95, size: 74, theme: theme)
        drawPageDots(ctx, count: 3, active: 1, centerX: w / 2, y: 780, theme: theme)

        // Real Timer Card (sits comfortably above TikTok's 360px bottom caption zone!)
        let cardRect = CGRect(x: 44, y: 365, width: w - 88, height: 392)
        // Compute live second flips at t = 4.0, 5.0, 6.0, 7.0, 8.0, 9.0
        let secsElapsed = t < 4.0 ? 0 : Int(floor(t - 4.0)) + 1
        let oldSec = 1500 - max(0, secsElapsed - 1)
        let newSec = 1500 - secsElapsed
        let flipP: CGFloat = t < 4.0 ? 0 : CGFloat((t - floor(t)) / 0.42)

        drawRealTimerCard(
            ctx, rect: cardRect, phaseLabel: "FOCUS",
            oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP,
            progressFraction: t < 4.0 ? 0 : CGFloat(min(1, (t - 4.0) / 18.0)),
            isRunning: isRunning,
            buttonPressed: t >= 1.38 && t < 1.62,
            completedSessions: 0,
            theme: theme
        )

        // Subtle live character caption pill cleanly between App Header and Pip's hat
        if t >= 1.7 && t < 3.65 {
            let txt = t < 2.35 ? "Three..." : (t < 3.0 ? "Two..." : "One...")
            drawSpeechPill(ctx, text: txt, centerX: w / 2, centerY: h - 418, alpha: 1)
        } else if t >= 3.65 && t < 4.65 {
            drawSpeechPill(ctx, text: "Let's begin!", centerX: w / 2, centerY: h - 418, alpha: easeOutCubic(CGFloat((4.65 - t) / 0.3)))
        } else if t >= 6.9 && t < 9.3 {
            drawSpeechPill(ctx, text: "\"One page, one little spell at a time.\"", centerX: w / 2, centerY: h - 418, alpha: easeOutCubic(CGFloat((t - 6.9) / 0.2)))
        }

        // Visible touch tap on Start focusing button (t = 1.2..1.75)
        if t >= 1.15 && t < 1.85 {
            let enter = easeOutCubic(CGFloat((t - 1.15) / 0.25))
            let exit = easeOutCubic(CGFloat((1.85 - t) / 0.25))
            let tapPt = CGPoint(x: cardRect.midX, y: cardRect.minY + 67)
            let pulse: CGFloat = t >= 1.42 ? CGFloat((t - 1.42) / 0.38) : 0
            drawTouchIndicator(ctx, at: tapPt, pressed: t >= 1.38 && t < 1.58, pulse: pulse, alpha: min(enter, exit))
        }
        // Visible touch poke on Pip herself (t = 6.55..7.2)
        if t >= 6.55 && t < 7.2 {
            let enter = easeOutCubic(CGFloat((t - 6.55) / 0.2))
            let exit = easeOutCubic(CGFloat((7.2 - t) / 0.25))
            let tapPt = CGPoint(x: w * 0.52, y: h - ledgePixelTopDown + 150)
            let pulse: CGFloat = t >= 6.75 ? CGFloat((t - 6.75) / 0.4) : 0
            drawTouchIndicator(ctx, at: tapPt, pressed: t >= 6.72 && t < 6.92, pulse: pulse, alpha: min(enter, exit))
        }

        // Clean top hook pill (safely below TikTok top nav) -> swaps cleanly to App Store CTA pill in same slot
        if t < 8.2 {
            let a = t < 7.8 ? 1.0 : easeOutCubic(CGFloat((8.2 - t) / 0.4))
            drawTikTokHookPill(ctx, text: "Found a focus timer that doesn't charge $60/yr", centerX: w / 2, centerY: h - 204, fontSize: 32, alpha: a)
        } else {
            let a = easeOutCubic(CGFloat((t - 8.2) / 0.35))
            drawAppStoreFooterPill(ctx, title: "Tick & Kin · Free on App Store", subtitle: "3 free companions · Offline · Zero ads, no sub", centerX: w / 2, bottomY: h - 258, alpha: a)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 2: Live Interactive 3D Carousel Swipe Through 5 Rooms (10.5s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "02-carousel-swipe-rooms.mp4",
        qaTimes: [0.8, 2.8, 4.8, 6.8, 9.2],
        durationSec: 10.5,
        audioCues: [
            .app("Banke/Audio/Voices/en/mochi/greeting.m4a", delayMs: 250, gain: 1.05),
            .tmp("tk-tap-soft.wav", delayMs: 1750, gain: 0.7),
            .app("Banke/Audio/Voices/en/jun/greeting.m4a", delayMs: 2250, gain: 1.08),
            .tmp("tk-tap-soft.wav", delayMs: 3750, gain: 0.7),
            .app("Banke/Audio/Voices/en/luna/greeting.m4a", delayMs: 4250, gain: 1.08),
            .tmp("tk-tap-soft.wav", delayMs: 5750, gain: 0.7),
            .app("Banke/Audio/Voices/en/nova/greeting.m4a", delayMs: 6250, gain: 1.05),
            .tmp("tk-tap-soft.wav", delayMs: 7750, gain: 0.7),
            .app("Banke/completion.wav", delayMs: 8300, gain: 0.8)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let scale = w / phoneViewport.width
        let ledgePixelTopDown = phoneLedgeY * scale

        struct Stop { let comp: Companion; let pose: CompanionPose; let label: String; let secs: Int }
        let stops: [Stop] = [
            Stop(comp: .mochi, pose: .happy, label: "1/5 · Sunny Window", secs: 25 * 60),
            Stop(comp: .jun,   pose: .idle,  label: "2/5 · Midnight Café", secs: 25 * 60),
            Stop(comp: .luna,  pose: .happy, label: "3/5 · Moonlight Academy", secs: 45 * 60),
            Stop(comp: .nova,  pose: .focus, label: "4/5 · Orbital Night Shift", secs: 45 * 60),
            Stop(comp: .maris, pose: .idle,  label: "5/5 · Dawn Harbor", secs: 50 * 60)
        ]

        // Each room holds for 1.55s then swipes cleanly for 0.45s (2.0s per step, last holds to 10.5s)
        let stepDur = 2.0
        let rawIdx = min(4, Int(t / stepDur))
        let localT = t - Double(rawIdx) * stepDur
        let swipeStart = 1.50
        let swipeDur = 0.50
        let swiping = rawIdx < 4 && localT >= swipeStart
        let swipeP: CGFloat = swiping ? easeInOutCubic(CGFloat((localT - swipeStart) / swipeDur)) : 0
        let nextIdx = min(4, rawIdx + 1)

        let cur = stops[rawIdx]
        let nxt = stops[nextIdx]

        // Crossfading real painted rooms (matching CrossfadingDeviceRoomBackdrop!)
        drawRealRoomBackdrop(ctx, room: cur.comp.duoRoom, canvasRect: full, ledgeTopDownY: ledgePixelTopDown, characterCenterX: w / 2)
        if swipeP > 0.005 {
            drawRealRoomBackdrop(ctx, room: nxt.comp.duoRoom, canvasRect: full, ledgeTopDownY: ledgePixelTopDown, characterCenterX: w / 2, alpha: swipeP)
        }
        drawRoomAtmosphere(ctx, room: cur.comp.duoRoom, rect: full, t: t, alpha: 1 - swipeP)
        if swipeP > 0.005 {
            drawRoomAtmosphere(ctx, room: nxt.comp.duoRoom, rect: full, t: t, alpha: swipeP)
        }

        // Real CarouselFrame 3D horizontal arc from Banke/Core/InteractionGeometry.swift!
        let bob = CGFloat(sin(t * 3.0)) * 4
        let outFrame = CarouselFrame(offset: -Double(swipeP))
        drawRealAppCompanion(
            ctx, cur.comp, pose: cur.pose,
            canvasRect: full, logicalViewport: phoneViewport,
            logicalStageTop: phoneStageTop, logicalStageHeight: phoneStageH, logicalLedgeY: phoneLedgeY,
            centerOffsetX: CGFloat(outFrame.x) * w * 1.15,
            scaleMul: CGFloat(outFrame.scale),
            bobY: bob, alpha: CGFloat(outFrame.opacity), boostFactor: 0.88
        )
        if swipeP > 0.005 {
            let inFrame = CarouselFrame(offset: 1.0 - Double(swipeP))
            drawRealAppCompanion(
                ctx, nxt.comp, pose: nxt.pose,
                canvasRect: full, logicalViewport: phoneViewport,
                logicalStageTop: phoneStageTop, logicalStageHeight: phoneStageH, logicalLedgeY: phoneLedgeY,
                centerOffsetX: CGFloat(inFrame.x) * w * 1.15,
                scaleMul: CGFloat(inFrame.scale),
                bobY: -bob, alpha: CGFloat(inFrame.opacity), boostFactor: 0.88
            )
        }

        let activeStop = swipeP > 0.5 ? nxt : cur
        let activeIdx = swipeP > 0.5 ? nextIdx : rawIdx
        let theme = AppTheme.forCompanion(activeStop.comp)

        drawAppHeaderBar(ctx, rect: CGRect(x: 42, y: h - 358, width: w - 84, height: 88), companionName: activeStop.comp.name, theme: theme)
        drawCarouselArrows(ctx, leftX: 82, rightX: w - 82, y: h - ledgePixelTopDown + 95, size: 74, theme: theme, rightPressed: swiping && swipeP < 0.35)
        drawPageDots(ctx, count: 5, active: activeIdx, centerX: w / 2, y: 780, theme: theme)

        // Real Timer Card morphing clock theme & duration across every world!
        let cardRect = CGRect(x: 44, y: 365, width: w - 88, height: 392)
        drawRealTimerCard(
            ctx, rect: cardRect, phaseLabel: activeStop.label.uppercased(),
            oldSeconds: cur.secs, newSeconds: nxt.secs, flipProgress: swiping ? swipeP : 0,
            progressFraction: 0, isRunning: false, buttonPressed: false, completedSessions: activeIdx, theme: theme
        )

        // Visible swipe finger gliding right -> left during each transition
        if swiping {
            let sx = lerp(w * 0.78, w * 0.24, swipeP)
            let sy = h - ledgePixelTopDown + 75
            let sa = min(easeOutCubic(swipeP * 4), easeOutCubic((1 - swipeP) * 4))
            drawTouchIndicator(ctx, at: CGPoint(x: sx, y: sy), pressed: true, alpha: sa)
        }

        // Top TikTok hook / comment prompt (cleanly above App Header Bar, zero overlap!)
        if t < 8.4 {
            drawTikTokHookPill(ctx, text: "Pick your study room (1–5)", centerX: w / 2, centerY: h - 204, fontSize: 36)
        } else {
            let a = easeOutCubic(CGFloat((t - 8.4) / 0.35))
            drawAppStoreFooterPill(ctx, title: "Comment 1–5 · App: Tick & Kin", subtitle: "7 painted rooms · Offline · Free on App Store", centerX: w / 2, bottomY: h - 258, alpha: a)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 3: Macro 3D Flip-Clock Close-Up -> Pull-Back into Landscape iPad Desk Setup (9.5s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "03-flip-clock-asmr-desk.mp4",
        qaTimes: [1.3, 3.3, 5.8, 8.6],
        durationSec: 9.5,
        audioCues: [
            .tmp("tk-flip-click.wav", delayMs: 800, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 1800, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 2800, gain: 0.95),
            .app("Banke/completion.wav", delayMs: 3250, gain: 0.85),
            .app("Banke/Audio/Voices/en/jun/focusComplete.m4a", delayMs: 4100, gain: 1.12),
            .tmp("tk-flip-click.wav", delayMs: 6300, gain: 0.8)
        ]
    ) { ctx, w, h, t in
        let cafeTheme = AppTheme.forCompanion(.jun)
        // Warm cozy wooden desk tabletop background
        NSGradient(colors: [color(0x231a17), color(0x3a2a23), color(0x281e1a)])!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)
        // Subtle warm desk lamp vignette from top-right (startRadius 0 so no hole!)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let lamp = CGGradient(colorsSpace: cs, colors: [color(0xffcb8c, alpha: 0.24).cgColor, color(0xffcb8c, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(lamp, startCenter: CGPoint(x: w * 0.82, y: h * 0.82), startRadius: 0, endCenter: CGPoint(x: w * 0.82, y: h * 0.82), endRadius: 900, options: [])

        // Camera zoom-out transition from macro flip clock (t < 3.4) to full landscape iPad desk (t >= 4.4)
        let zoomOut = easeInOutCubic(CGFloat((t - 3.35) / 1.05))

        // Clock seconds state:
        // 0.0-0.8: 00:03 | 0.8-1.8: 00:03->00:02 | 1.8-2.8: 00:02->00:01 | 2.8-3.8: 00:01->00:00 | 6.3+: 00:00->05:00 (Short Break)
        let oldSec: Int
        let newSec: Int
        let flipP: CGFloat
        if t < 0.8 {
            oldSec = 3; newSec = 3; flipP = 0
        } else if t < 1.8 {
            oldSec = 3; newSec = 2; flipP = CGFloat((t - 0.8) / 0.45)
        } else if t < 2.8 {
            oldSec = 2; newSec = 1; flipP = CGFloat((t - 1.8) / 0.45)
        } else if t < 6.3 {
            oldSec = 1; newSec = 0; flipP = CGFloat((t - 2.8) / 0.45)
        } else {
            oldSec = 0; newSec = 300; flipP = CGFloat((t - 6.3) / 0.48)
        }

        if zoomOut < 0.99 {
            // Macro dramatic flip-clock close-up filling screen width!
            ctx.saveGState()
            let macroScale = lerp(1.0, 0.56, zoomOut)
            let macroAlpha = 1.0 - easeOutCubic(zoomOut * 1.15)
            ctx.setAlpha(macroAlpha)
            ctx.translateBy(x: w / 2, y: h * 0.52)
            ctx.scaleBy(x: macroScale, y: macroScale)
            ctx.translateBy(x: -w / 2, y: -h * 0.52)

            let housing = CGRect(x: 42, y: h * 0.52 - 220, width: w - 84, height: 440)
            drawRoundedBox(ctx, rect: housing, radius: 52, fill: color(0xfbf3e4, alpha: 0.97), stroke: color(0xffffff, alpha: 0.9), lineWidth: 3, shadowColor: color(0x000000, alpha: 0.45), shadowBlur: 44, shadowY: -18)
            drawLeftText("MIDNIGHT CAFÉ · FOCUS", x: housing.minX + 46, centerY: housing.maxY - 48, font: sansFont(24, weight: .bold), color: color(cafeTheme.accent), kern: 2.6)
            drawRealFlipClock(ctx, oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP, centerX: housing.midX, centerY: housing.midY - 12, tileW: 196, tileH: 256, theme: cafeTheme)
            ctx.restoreGState()
        }

        if zoomOut > 0.05 {
            // Landscape iPad Desk Setup revealing FULL-HEIGHT Jun on the left + Flip Clock on the right!
            let ipadAlpha = easeOutCubic(CGFloat((zoomOut - 0.05) / 0.65))
            let ipadScale = lerp(1.22, 1.0, zoomOut)
            ctx.saveGState()
            ctx.setAlpha(ipadAlpha)
            ctx.translateBy(x: w / 2, y: h * 0.50)
            ctx.scaleBy(x: ipadScale, y: ipadScale)
            ctx.translateBy(x: -w / 2, y: -h * 0.50)

            let padW: CGFloat = 968, padH: CGFloat = 682
            let padRect = CGRect(x: (w - padW) / 2, y: h * 0.50 - padH / 2, width: padW, height: padH)
            drawLandscapeIPadShell(ctx, outerRect: padRect) { screen in
                let padLedgeTopDown: CGFloat = screen.height * 0.68
                // Real painted cafe backdrop across landscape iPad
                drawRealRoomBackdrop(ctx, room: .cafe, canvasRect: screen, ledgeTopDownY: padLedgeTopDown, characterCenterX: screen.minX + screen.width * 0.23, isLandscape: true)
                drawRoomAtmosphere(ctx, room: .cafe, rect: screen, t: t)

                // Authentic landscape header
                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 24, y: screen.maxY - 82, width: screen.width - 48, height: 60), companionName: "Jun", theme: cafeTheme)

                // FULL-HEIGHT Jun on the left 42% of the landscape iPad (using ShelfComposition!)
                let leftStage = CGRect(x: screen.minX, y: screen.minY, width: screen.width * 0.42, height: screen.height)
                let bob = CGFloat(sin(t * 2.9)) * 4
                let junPose: CompanionPose = t >= 3.3 ? .happy : .focus
                drawRealAppCompanion(
                    ctx, .jun, pose: junPose,
                    canvasRect: leftStage,
                    logicalViewport: CGSize(width: 500, height: 834),
                    logicalStageTop: 82,
                    logicalStageHeight: 710,
                    logicalLedgeY: 565,
                    bobY: bob, boostFactor: 1.18
                )

                // Right 54%: Real landscape Timer Card (flip clock now auto-fits inside card!)
                let rightCard = CGRect(x: screen.minX + screen.width * 0.43, y: screen.minY + 95, width: screen.width * 0.54, height: screen.height - 205)
                let isBreak = t >= 6.3
                drawRealTimerCard(
                    ctx, rect: rightCard,
                    phaseLabel: isBreak ? "SHORT BREAK" : "SESSION COMPLETE",
                    oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP,
                    progressFraction: isBreak ? 0 : 1.0,
                    isRunning: false, buttonPressed: false, completedSessions: 1, theme: cafeTheme
                )
            }
            ctx.restoreGState()

            // Speech bubble floating cleanly above the iPad when Jun speaks!
            if t >= 4.1 && t < 7.6 {
                let sa = min(easeOutCubic(CGFloat((t - 4.1) / 0.25)), easeOutCubic(CGFloat((7.6 - t) / 0.3)))
                drawSpeechPill(ctx, text: "\"Well done! Time for a little break.\"", centerX: w / 2, centerY: h * 0.50 + 395, alpha: sa)
            }
        }

        // Minimal clean top hook + bottom App Store pill
        drawTikTokHookPill(ctx, text: "Turn your iPad into an offline desk clock", centerX: w / 2, centerY: h - 165, dark: true, fontSize: 34)
        if t >= 6.2 {
            let a = easeOutCubic(CGFloat((t - 6.2) / 0.4))
            drawAppStoreFooterPill(ctx, title: "Tick & Kin · iPhone & iPad", subtitle: "Works in Airplane Mode · Zero ads · No sub", centerX: w / 2, bottomY: 385, alpha: a)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 4: Real "Your rhythm" Settings Sheet & Live Slider (25 min -> 5 min ADHD Quick-Start) (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "04-adhd-rhythm-slider.mp4",
        qaTimes: [0.9, 3.0, 5.2, 8.2],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-tap-soft.wav", delayMs: 950, gain: 0.9),
            .tmp("tk-tap-soft.wav", delayMs: 4450, gain: 0.9),
            .tmp("tk-flip-click.wav", delayMs: 5000, gain: 0.92),
            .tmp("tk-tap-soft.wav", delayMs: 6050, gain: 0.9),
            .app("Banke/Audio/Voices/en/pebble/greeting.m4a", delayMs: 6350, gain: 1.12),
            .tmp("tk-flip-click.wav", delayMs: 7300, gain: 0.8),
            .tmp("tk-flip-click.wav", delayMs: 8300, gain: 0.8)
        ]
    ) { ctx, w, h, t in
        // Calm warm studio paper backdrop (completely distinct from Videos 1, 2, 3!)
        NSGradient(colors: [color(0xeef5f4), color(0xf8f3ea)])!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: -90)
        let theme = AppTheme.forCompanion(.pebble)

        drawTikTokHookPill(ctx, text: "When 25 minutes feels impossible, do this", centerX: w / 2, centerY: h - 180, fontSize: 33)

        // Centered realistic iPhone frame cleanly between top hook pill & bottom App Store CTA (above TikTok 360px safe zone)
        let phoneW: CGFloat = 610, phoneH: CGFloat = 1170
        let phoneRect = CGRect(x: (w - phoneW) / 2, y: 496, width: phoneW, height: phoneH)

        drawIPhoneShell(ctx, outerRect: phoneRect) { screen in
            let sScale = screen.width / phoneViewport.width
            let ledgeTD = screen.height * 0.48
            drawRealRoomBackdrop(ctx, room: .river, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: screen.midX)
            drawRoomAtmosphere(ctx, room: .river, rect: screen, t: t)

            // Header inside iPhone
            let headerRect = CGRect(x: screen.minX + 20, y: screen.maxY - 148, width: screen.width - 40, height: 68)
            drawAppHeaderBar(ctx, rect: headerRect, companionName: "Pebble", theme: theme, gearPressed: t >= 0.9 && t < 1.15)

            // Real-scale Pebble seated on river pier
            let bob = CGFloat(sin(t * 3.1)) * 4
            let isRunning = t >= 6.15
            drawRealAppCompanion(
                ctx, .pebble, pose: isRunning ? .focus : .idle,
                canvasRect: screen,
                logicalViewport: CGSize(width: 430, height: 840),
                logicalStageTop: 105,
                logicalStageHeight: 360,
                logicalLedgeY: 405,
                bobY: bob, boostFactor: 1.05
            )

            // Timer card inside iPhone
            let cardRect = CGRect(x: screen.minX + 22, y: screen.minY + 110, width: screen.width - 44, height: 315)
            let oldSec: Int
            let newSec: Int
            let flipP: CGFloat
            if t < 5.0 {
                oldSec = 1500; newSec = 1500; flipP = 0
            } else if t < 7.3 {
                oldSec = 1500; newSec = 300; flipP = CGFloat((t - 5.0) / 0.45)
            } else if t < 8.3 {
                oldSec = 300; newSec = 299; flipP = CGFloat((t - 7.3) / 0.42)
            } else {
                oldSec = 299; newSec = 298; flipP = CGFloat((t - 8.3) / 0.42)
            }
            drawRealTimerCard(
                ctx, rect: cardRect, phaseLabel: "FOCUS",
                oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP,
                progressFraction: t < 7.3 ? 0 : CGFloat((t - 7.3) / 14.0),
                isRunning: isRunning, buttonPressed: t >= 5.95 && t < 6.2,
                completedSessions: 0, theme: theme
            )

            // Real "Your rhythm" iOS Settings Sheet sliding up (t = 1.05 .. 4.9)
            let sheetOpen: CGFloat
            if t < 1.05 { sheetOpen = 0 }
            else if t < 1.50 { sheetOpen = easeOutCubic(CGFloat((t - 1.05) / 0.45)) }
            else if t < 4.50 { sheetOpen = 1 }
            else if t < 4.90 { sheetOpen = 1 - easeInOutCubic(CGFloat((t - 4.50) / 0.40)) }
            else { sheetOpen = 0 }

            if sheetOpen > 0.005 {
                color(0x000000, alpha: 0.25 * sheetOpen).setFill()
                screen.fill()

                let sheetH = screen.height * 0.88
                let sheetY = lerp(screen.minY - sheetH, screen.minY, sheetOpen)
                let sheetRect = CGRect(x: screen.minX, y: sheetY, width: screen.width, height: sheetH)
                drawRoundedBox(ctx, rect: sheetRect, radius: 40, fill: color(0xf3f4f7))

                // Sheet top: Done button + "Your rhythm" title
                let doneRect = CGRect(x: sheetRect.maxX - 118, y: sheetRect.maxY - 78, width: 92, height: 50)
                let donePressed = t >= 4.38 && t < 4.55
                drawRoundedBox(ctx, rect: doneRect, radius: 25, fill: color(donePressed ? 0xdde5f8 : 0xffffff), stroke: color(0xe0e4ec), lineWidth: 1.5)
                drawText("Done", centerX: doneRect.midX, centerY: doneRect.midY, font: sansFont(22, weight: .bold), color: color(0x182230))
                drawLeftText("Your rhythm", x: sheetRect.minX + 26, centerY: sheetRect.maxY - 122, font: sansFont(40, weight: .bold), color: color(0x111824))

                // Dragging Focus slider smoothly from 25 min -> 5 min (t = 1.95 .. 3.75)
                let dragP = easeInOutCubic(CGFloat((t - 1.95) / 1.75))
                let focusMins = Int(round(lerp(25, 5, dragP)))
                let cycleTotal = focusMins * 4 + 3 * 5 + 15
                let cycleStr = cycleTotal >= 60 ? "\(cycleTotal / 60)h \(cycleTotal % 60)m" : "\(cycleTotal)m"

                // 4 Preset pills (Gentle / Classic / Deep / Quick)
                let presets = [("Gentle", "15 / 3"), ("Classic", "25 / 5"), ("Deep", "50 / 10"), ("Quick", "1 / 1")]
                let pillGap: CGFloat = 10
                let pillW = (sheetRect.width - 52 - pillGap * 3) / 4
                let pillY = sheetRect.maxY - 246
                for (i, pr) in presets.enumerated() {
                    let px = sheetRect.minX + 26 + CGFloat(i) * (pillW + pillGap)
                    let prRect = CGRect(x: px, y: pillY, width: pillW, height: 84)
                    let selected = (i == 1 && focusMins == 25)
                    drawRoundedBox(ctx, rect: prRect, radius: 20, fill: color(selected ? 0xe5edff : 0xffffff), stroke: color(selected ? theme.accent : 0xe4e7ef), lineWidth: selected ? 2.5 : 1.5)
                    drawText(pr.0, centerX: prRect.midX, centerY: prRect.midY + 14, font: sansFont(20, weight: .bold), color: color(selected ? theme.accent : 0x1a2230))
                    drawText(pr.1, centerX: prRect.midX, centerY: prRect.midY - 16, font: sansFont(18, weight: .medium), color: color(selected ? theme.accent : 0x7a8292))
                }

                // 4-session cycle live card
                let cycRect = CGRect(x: sheetRect.minX + 26, y: pillY - 142, width: sheetRect.width - 52, height: 122)
                drawRoundedBox(ctx, rect: cycRect, radius: 24, fill: color(0xffffff))
                drawLeftText("4-session cycle", x: cycRect.minX + 22, centerY: cycRect.maxY - 32, font: sansFont(22, weight: .bold), color: color(0x161f2d))
                drawRightText(cycleStr, rightX: cycRect.maxX - 22, centerY: cycRect.maxY - 32, font: sansFont(22, weight: .semibold), color: color(0x6d7585))
                // Live proportion bar
                let barX = cycRect.minX + 22, barW = cycRect.width - 44, barY = cycRect.midY - 8
                let focusUnit = CGFloat(focusMins) / CGFloat(cycleTotal)
                let brkUnit = 5.0 / CGFloat(cycleTotal)
                var bx = barX
                for k in 0..<4 {
                    let fw = max(14, barW * focusUnit - 6)
                    drawRoundedBox(ctx, rect: CGRect(x: bx, y: barY, width: fw, height: 14), radius: 7, fill: color(theme.accent))
                    bx += fw + 6
                    if k < 3 {
                        let bw = max(10, barW * brkUnit - 6)
                        drawRoundedBox(ctx, rect: CGRect(x: bx, y: barY, width: bw, height: 14), radius: 7, fill: color(0xb76f2a))
                        bx += bw + 6
                    }
                }
                let lw = max(18, barX + barW - bx)
                drawRoundedBox(ctx, rect: CGRect(x: bx, y: barY, width: lw, height: 14), radius: 7, fill: color(0x3a6f63))
                drawLeftText("● 4× Focus · \(focusMins) min   ● Short · 5 min   ● Long · 15 min", x: cycRect.minX + 22, centerY: cycRect.minY + 26, font: sansFont(16, weight: .medium), color: color(0x697282))

                // Interactive Focus Slider Card!
                let slRect = CGRect(x: sheetRect.minX + 26, y: cycRect.minY - 216, width: sheetRect.width - 52, height: 196)
                drawRoundedBox(ctx, rect: slRect, radius: 24, fill: color(0xffffff))
                drawLeftText("Focus", x: slRect.minX + 22, centerY: slRect.maxY - 40, font: sansFont(24, weight: .bold), color: color(0x161f2d))

                let badgeRect = CGRect(x: slRect.maxX - 166, y: slRect.maxY - 64, width: 142, height: 48)
                drawRoundedBox(ctx, rect: badgeRect, radius: 14, fill: color(focusMins == 5 ? 0xe5edff : 0xf2f3f6))
                drawText("\(focusMins) min", centerX: badgeRect.midX, centerY: badgeRect.midY, font: sansFont(24, weight: .bold), color: color(focusMins == 5 ? theme.accent : 0x161f2d))

                // Slider track + animated thumb
                let trackX = slRect.minX + 28, trackW = slRect.width - 56, trackY = slRect.minY + 74
                let thumbFrac = lerp(0.36, 0.08, dragP) // 25 -> 5 on non-linear scale
                let thumbX = trackX + trackW * thumbFrac
                drawRoundedBox(ctx, rect: CGRect(x: trackX, y: trackY - 4, width: trackW, height: 8), radius: 4, fill: color(0xe2e5ec))
                drawRoundedBox(ctx, rect: CGRect(x: trackX, y: trackY - 4, width: max(12, thumbX - trackX), height: 8), radius: 4, fill: color(theme.accent))
                drawRoundedBox(ctx, rect: CGRect(x: thumbX - 22, y: trackY - 22, width: 44, height: 44), radius: 22, fill: color(0xffffff), stroke: color(0xd8dde8), lineWidth: 2, shadowColor: color(0x000000, alpha: 0.22), shadowBlur: 10, shadowY: -3)

                let ticks = [("1", 0.0), ("5", 0.08), ("15", 0.22), ("25", 0.36), ("45", 0.54), ("60", 0.68), ("90", 0.84), ("180", 1.0)]
                for (lbl, frac) in ticks {
                    let isHi = (lbl == "5" && focusMins == 5) || (lbl == "25" && focusMins == 25)
                    drawText(lbl, centerX: trackX + trackW * CGFloat(frac), centerY: slRect.minY + 26, font: sansFont(16, weight: isHi ? .bold : .medium), color: color(isHi ? theme.accent : 0x858d9d))
                }

                // Short breaks card teaser below
                let sbRect = CGRect(x: sheetRect.minX + 26, y: slRect.minY - 146, width: sheetRect.width - 52, height: 126)
                drawRoundedBox(ctx, rect: sbRect, radius: 24, fill: color(0xffffff))
                drawLeftText("Short breaks", x: sbRect.minX + 22, centerY: sbRect.maxY - 40, font: sansFont(22, weight: .bold), color: color(0x161f2d))
                drawLeftText("Between focus sessions", x: sbRect.minX + 22, centerY: sbRect.maxY - 72, font: sansFont(17, weight: .medium), color: color(0x7c8494))
                let togRect = CGRect(x: sbRect.maxX - 92, y: sbRect.maxY - 58, width: 68, height: 38)
                drawRoundedBox(ctx, rect: togRect, radius: 19, fill: color(0xb76f2a))
                drawRoundedBox(ctx, rect: CGRect(x: togRect.maxX - 35, y: togRect.minY + 3, width: 32, height: 32), radius: 16, fill: color(0xffffff))

                // Finger dragging slider (t = 1.75 .. 3.95)
                if t >= 1.75 && t < 4.05 {
                    let fa = min(easeOutCubic(CGFloat((t - 1.75) / 0.2)), easeOutCubic(CGFloat((4.05 - t) / 0.25)))
                    drawTouchIndicator(ctx, at: CGPoint(x: thumbX, y: trackY), pressed: t >= 1.9 && t < 3.8, alpha: fa)
                }
                // Finger tapping Done (t = 4.2 .. 4.65)
                if t >= 4.2 && t < 4.65 {
                    let fa = min(easeOutCubic(CGFloat((t - 4.2) / 0.15)), easeOutCubic(CGFloat((4.65 - t) / 0.15)))
                    drawTouchIndicator(ctx, at: CGPoint(x: doneRect.midX, y: doneRect.midY), pressed: donePressed, pulse: t >= 4.4 ? CGFloat((t - 4.4) / 0.25) : 0, alpha: fa)
                }
            }

            // Finger tapping gear icon (t = 0.7..1.15)
            if t >= 0.7 && t < 1.15 {
                let gPt = CGPoint(x: headerRect.maxX - 36, y: headerRect.midY)
                drawTouchIndicator(ctx, at: gPt, pressed: t >= 0.9, pulse: t >= 0.92 ? CGFloat((t - 0.92) / 0.22) : 0, alpha: 0.95)
            }
            // Finger tapping Start focusing (t = 5.75..6.35)
            if t >= 5.75 && t < 6.35 {
                let sPt = CGPoint(x: cardRect.midX, y: cardRect.minY + 68)
                let fa = min(easeOutCubic(CGFloat((t - 5.75) / 0.2)), easeOutCubic(CGFloat((6.35 - t) / 0.2)))
                drawTouchIndicator(ctx, at: sPt, pressed: t >= 5.95 && t < 6.18, pulse: t >= 6.0 ? CGFloat((t - 6.0) / 0.3) : 0, alpha: fa)
            }
            // Pebble speech pill once running
            if t >= 6.4 {
                drawSpeechPill(ctx, text: "\"One little ripple at a time.\"", centerX: screen.midX, centerY: screen.maxY - 210, alpha: easeOutCubic(CGFloat((t - 6.4) / 0.25)))
            }
            _ = sScale
        }

        if t >= 7.6 {
            let a = easeOutCubic(CGFloat((t - 7.6) / 0.35))
            drawAppStoreFooterPill(ctx, title: "Tick & Kin · 1 to 180 min blocks", subtitle: "Free on iPhone & iPad · Calm voice, no loud alarm", centerX: w / 2, bottomY: 368, alpha: a)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 5: Before vs After Wipe (Harsh Dark iPhone Timer vs Warm Dawn Harbor Maris) (9.5s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "05-harsh-alarm-vs-cozy.mp4",
        qaTimes: [2.2, 3.6, 5.2, 8.4],
        durationSec: 9.5,
        audioCues: [
            .tmp("tk-harsh-alarm.wav", delayMs: 2050, gain: 0.72),
            .tmp("tk-flip-click.wav", delayMs: 4750, gain: 0.9),
            .app("Banke/completion.wav", delayMs: 5150, gain: 0.85),
            .app("Banke/Audio/Voices/en/wisp/focusComplete.m4a", delayMs: 5850, gain: 1.12),
            .tmp("tk-flip-click.wav", delayMs: 7600, gain: 0.82)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.maris)
        let scale = w / phoneViewport.width
        let ledgePixelTopDown = phoneLedgeY * scale

        // Wipe progress: 0.0 -> 1.0 between t = 3.25 and 3.85
        let wipeP = easeInOutCubic(CGFloat((t - 3.25) / 0.60))

        // LAYER 1 (Revealed Warm Tick & Kin Dawn Harbor with FULL-SIZE Maris!)
        if wipeP > 0.005 {
            drawRealRoomBackdrop(ctx, room: .harbor, canvasRect: full, ledgeTopDownY: ledgePixelTopDown, characterCenterX: w / 2, panX: CGFloat(sin(t * 0.32)) * 12)
            drawRoomAtmosphere(ctx, room: .harbor, rect: full, t: t)
            drawAppHeaderBar(ctx, rect: CGRect(x: 42, y: h - 358, width: w - 84, height: 88), companionName: "Maris", theme: theme)

            let finished = t >= 4.95
            let bob = CGFloat(sin(t * 2.8)) * 4
            drawRealAppCompanion(
                ctx, .maris, pose: finished ? .happy : .focus,
                canvasRect: full, logicalViewport: phoneViewport,
                logicalStageTop: phoneStageTop, logicalStageHeight: phoneStageH, logicalLedgeY: phoneLedgeY,
                bobY: bob, boostFactor: 0.88
            )
            drawCarouselArrows(ctx, leftX: 82, rightX: w - 82, y: h - ledgePixelTopDown + 95, size: 74, theme: theme)
            drawPageDots(ctx, count: 3, active: 0, centerX: w / 2, y: 780, theme: theme)

            let cardRect = CGRect(x: 44, y: 365, width: w - 88, height: 392)
            let oldSec: Int
            let newSec: Int
            let flipP: CGFloat
            if t < 4.75 {
                oldSec = 1; newSec = 1; flipP = 0
            } else if t < 7.6 {
                oldSec = 1; newSec = 0; flipP = CGFloat((t - 4.75) / 0.45)
            } else {
                oldSec = 0; newSec = 300; flipP = CGFloat((t - 7.6) / 0.48)
            }
            let isBreak = t >= 7.6
            drawRealTimerCard(
                ctx, rect: cardRect,
                phaseLabel: isBreak ? "SHORT BREAK" : (finished ? "SESSION COMPLETE" : "FOCUS"),
                oldSeconds: oldSec, newSeconds: newSec, flipProgress: flipP,
                progressFraction: isBreak ? 0 : (finished ? 1.0 : 0.96),
                isRunning: !finished, buttonPressed: false,
                completedSessions: finished ? 1 : 0, theme: theme
            )

            if t >= 5.85 && t < 8.6 {
                let sa = min(easeOutCubic(CGFloat((t - 5.85) / 0.25)), easeOutCubic(CGFloat((8.6 - t) / 0.3)))
                drawSpeechPill(ctx, text: "\"Well done! Time for a little break.\"", centerX: w / 2, centerY: h - 418, alpha: sa)
            }

            if t < 7.9 {
                drawTikTokHookPill(ctx, text: "vs. ending with a calm offline desk buddy", centerX: w / 2, centerY: h - 204, fontSize: 33)
            } else {
                let a = easeOutCubic(CGFloat((t - 7.9) / 0.35))
                drawAppStoreFooterPill(ctx, title: "Tick & Kin · Free on App Store", subtitle: "Soft voices · Works offline · Zero ads", centerX: w / 2, bottomY: h - 258, alpha: a)
            }
        }

        // LAYER 2 (Harsh Cold Black iOS Clock App — slides cleanly up & away during wipe!)
        if wipeP < 0.995 {
            ctx.saveGState()
            let slideY = wipeP * h * 1.04
            ctx.translateBy(x: 0, y: slideY)
            // Shake aggressively when alarm fires at t = 2.0 .. 2.85!
            if t >= 2.0 && t < 2.9 {
                let amp = CGFloat(max(0, 1 - (t - 2.0) / 0.9)) * 26
                ctx.translateBy(x: CGFloat(sin(t * 78)) * amp, y: CGFloat(cos(t * 64)) * amp * 0.4)
            }

            color(0x050608).setFill()
            full.fill()

            // Cold sterile orange circular ring + thin mono timer digits
            let ringCenter = CGPoint(x: w / 2, y: h * 0.50)
            let ringR: CGFloat = 320
            let ringBg = NSBezierPath(ovalIn: CGRect(x: ringCenter.x - ringR, y: ringCenter.y - ringR, width: ringR * 2, height: ringR * 2))
            color(0x232428).setStroke(); ringBg.lineWidth = 14; ringBg.stroke()

            let remFrac: CGFloat = t < 2.0 ? max(0, CGFloat((2.0 - t) / 2.0) * 0.14) : 0
            if remFrac > 0.002 {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: ringCenter, radius: ringR, startAngle: 90, endAngle: 90 - 360 * remFrac, clockwise: true)
                color(0xff9f0a).setStroke(); arc.lineWidth = 14; arc.lineCapStyle = .round; arc.stroke()
            }

            let darkText = t < 1.0 ? "00:02" : (t < 2.0 ? "00:01" : "00:00")
            drawText(darkText, centerX: ringCenter.x, centerY: ringCenter.y + 8, font: NSFont.monospacedDigitSystemFont(ofSize: 148, weight: .thin), color: color(t >= 2.0 ? 0xff453a : 0xffffff))

            // Harsh red "Timer Done" flashing banner at t >= 2.0 (crisp vector bell icon)
            if t >= 2.0 {
                let flash = CGFloat(0.72 + 0.28 * abs(sin(t * 20)))
                let alertRect = CGRect(x: 110, y: h * 0.50 + 380, width: w - 220, height: 118)
                drawRoundedBox(ctx, rect: alertRect, radius: 28, fill: color(0xff3b30, alpha: flash), shadowColor: color(0xff3b30, alpha: 0.5), shadowBlur: 32, shadowY: 0)
                drawBellIcon(ctx, center: CGPoint(x: alertRect.midX - 154, y: alertRect.midY), size: 42, tint: color(0xffffff))
                drawText("TIMER DONE", centerX: alertRect.midX + 26, centerY: alertRect.midY, font: sansFont(40, weight: .heavy), color: color(0xffffff))
            }

            // Sterile Stop / Repeat circles below
            let stopBtn = CGRect(x: w / 2 - 220, y: 460, width: 150, height: 150)
            let repBtn = CGRect(x: w / 2 + 70, y: 460, width: 150, height: 150)
            drawRoundedBox(ctx, rect: stopBtn, radius: 75, fill: color(0x2c2c2e))
            drawText("Cancel", centerX: stopBtn.midX, centerY: stopBtn.midY, font: sansFont(28, weight: .medium), color: color(0x98989f))
            drawRoundedBox(ctx, rect: repBtn, radius: 75, fill: color(0xff9f0a, alpha: 0.22))
            drawText("Stop", centerX: repBtn.midX, centerY: repBtn.midY, font: sansFont(28, weight: .semibold), color: color(0xff9f0a))

            drawTikTokHookPill(ctx, text: "How normal phone timers end your study session...", centerX: w / 2, centerY: h - 165, dark: true, fontSize: 33)
            ctx.restoreGState()
        }
    }
}

@main
struct RenderTikTokBatch1 {
    static func main() throws {
        let fontURL = iosRoot.appendingPathComponent("Banke/Fonts/Manrope-Bold.ttf")
        if FileManager.default.fileExists(atPath: fontURL.path) {
            CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
        }
        try generateTactileSFX()
        try renderAllVideos()
        print("TIKTOK BATCH 1 V2 (5 DISTINCT UI-DRIVEN VIDEOS) COMPLETE.")
    }
}
