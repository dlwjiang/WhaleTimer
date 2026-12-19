// Compile from ios/ directory:
// swiftc -module-cache-path /tmp/swift-modcache Banke/Core/*.swift Design/HeaderAlternatives/render_alternatives.swift -o /tmp/render-header-alternatives
// /tmp/render-header-alternatives
import AppKit
import CoreImage
import CoreText

private let iosRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let outDir = iosRoot.appendingPathComponent("Design/HeaderAlternatives")
private let catalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")
private let shotsDir = iosRoot.appendingPathComponent("Release/1.1.0/screenshots/iphone")

private let W: CGFloat = 3840
private let H: CGFloat = 1646
private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

// MARK: - Palette & Fonts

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

// MARK: - Image Loading & Rendering

private func loadImage(_ url: URL) -> CGImage {
    guard let img = NSImage(contentsOf: url),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fatalError("Missing image: \(url.path)")
    }
    return cg
}

private func asset(_ name: String, _ file: String) -> CGImage {
    loadImage(catalog.appendingPathComponent("\(name).imageset/\(file).png"))
}

private func poseCell(_ companion: Companion, pose: CompanionPose) -> CGImage {
    let sheet = asset(companion.duoSprite, "poses")
    let cw = sheet.width / 2
    let ch = sheet.height / 2
    let col = pose.frameIndex % 2
    let row = pose.frameIndex / 2
    return sheet.cropping(to: CGRect(x: col * cw, y: row * ch, width: cw, height: ch))!
}

private func renderCanvas(_ filename: String, draw: (CGContext, CGFloat, CGFloat) -> Void) throws {
    let width = Int(W), height = Int(H)
    let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    ctx.interpolationQuality = .high
    draw(ctx, W, H)
    NSGraphicsContext.restoreGraphicsState()

    let outURL = outDir.appendingPathComponent(filename)
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: outURL)
    print("Wrote \(outURL.path)")
}

// MARK: - Drawing Helpers

private func drawHarborPanorama(_ ctx: CGContext, blurLeft: Bool = false) {
    let pano = loadImage(outDir.appendingPathComponent("harbor-panorama-16x9.jpg"))
    // Source is 1344 x 756. Crop vertically to 21:9 (1344 x 576), keeping sky above lighthouse + cream apron below ledge.
    // y=106..682 gives lighthouse plenty of sky and ledge top at ~24.5% from bottom, apron ~10% below ledge.
    let cropH = Int(round(CGFloat(pano.width) * H / W))
    let cropY = 104
    let cropped = pano.cropping(to: CGRect(x: 0, y: cropY, width: pano.width, height: cropH))!
    ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: W, height: H))

    if blurLeft {
        // Subtle atmospheric softening on left copy zone only
        let ci = CIImage(cgImage: cropped)
        let blurred = ci
            .clampedToExtent()
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 9.0])
            .cropped(to: ci.extent)
        if let blurCG = ciContext.createCGImage(blurred, from: ci.extent) {
            ctx.saveGState()
            // Draw blurred layer masked with horizontal fade (strong left, gone by x = 48%)
            let maskCtx = CGContext(
                data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: Int(W),
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            )!
            let grad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceGray(),
                colors: [CGColor(gray: 0.72, alpha: 1), CGColor(gray: 0.45, alpha: 1), CGColor(gray: 0.0, alpha: 1)] as CFArray,
                locations: [0.0, 0.28, 0.48]
            )!
            maskCtx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W, y: 0), options: [])
            if let mask = maskCtx.makeImage() {
                ctx.clip(to: CGRect(x: 0, y: 0, width: W, height: H), mask: mask)
                ctx.draw(blurCG, in: CGRect(x: 0, y: 0, width: W, height: H))
            }
            ctx.restoreGState()
        }
    }
}

/// Soft sunlit cream-peach atmospheric veil on the left so deep harbor-ink type pops effortlessly without any hard box or seam.
private func drawLeftAtmosphericScrim(_ ctx: CGContext, strength: CGFloat = 0.84, reachX: CGFloat = 0.50) {
    ctx.saveGState()
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let colors = [
        color(0xfff5e3, alpha: strength).cgColor,
        color(0xfff2dc, alpha: strength * 0.78).cgColor,
        color(0xffe9cf, alpha: strength * 0.34).cgColor,
        color(0xffe5c8, alpha: 0.0).cgColor
    ] as CFArray
    let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 0.34, 0.68, 1.0])!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: 0, y: H * 0.55),
        end: CGPoint(x: W * reachX, y: H * 0.45),
        options: [.drawsBeforeStartLocation]
    )

    // Warm sunlit radial bloom behind the title for luminous morning air
    let radColors = [
        color(0xfff8eb, alpha: 0.52).cgColor,
        color(0xfff4e0, alpha: 0.18).cgColor,
        color(0xfff4e0, alpha: 0.0).cgColor
    ] as CFArray
    let rad = CGGradient(colorsSpace: cs, colors: radColors, locations: [0.0, 0.55, 1.0])!
    ctx.drawRadialGradient(
        rad,
        startCenter: CGPoint(x: W * 0.17, y: H * 0.56),
        startRadius: 0,
        endCenter: CGPoint(x: W * 0.17, y: H * 0.56),
        endRadius: W * 0.28,
        options: []
    )
    ctx.restoreGState()
}

/// Draws a frosted iOS Liquid Glass pill by sampling & blurring the live canvas behind it.
private func drawGlassPill(_ ctx: CGContext, rect: CGRect, radius: CGFloat? = nil, tintHex: Int = 0xfff8ee, tintAlpha: CGFloat = 0.52) {
    let r = radius ?? rect.height / 2
    ctx.saveGState()
    let path = NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r)

    // Soft outer ambient shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 28, color: color(0x163b42, alpha: 0.14).cgColor)
    color(tintHex, alpha: 0.01).setFill()
    path.fill()
    ctx.restoreGState()

    // Backdrop blur sampled from current canvas
    if let snap = ctx.makeImage() {
        let cropRect = CGRect(
            x: rect.minX,
            y: H - rect.maxY, // CGImage is top-down
            width: rect.width,
            height: rect.height
        ).insetBy(dx: -30, dy: -30).intersection(CGRect(x: 0, y: 0, width: W, height: H))
        if let sub = snap.cropping(to: cropRect) {
            let ci = CIImage(cgImage: sub)
            let blur = ci
                .clampedToExtent()
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 22.0])
                .cropped(to: ci.extent)
            if let blurCG = ciContext.createCGImage(blur, from: ci.extent) {
                ctx.saveGState()
                path.addClip()
                let drawRect = CGRect(
                    x: cropRect.minX,
                    y: H - cropRect.maxY,
                    width: cropRect.width,
                    height: cropRect.height
                )
                ctx.draw(blurCG, in: drawRect)
                ctx.restoreGState()
            }
        }
    }

    // Translucent glass fill + specular top sheen
    ctx.saveGState()
    path.addClip()
    color(tintHex, alpha: tintAlpha).setFill()
    path.fill()
    let sheen = NSGradient(colors: [
        NSColor.white.withAlphaComponent(0.55),
        NSColor.white.withAlphaComponent(0.08),
        color(tintHex, alpha: 0.12)
    ])!
    sheen.draw(in: rect, angle: -90)
    ctx.restoreGState()

    // Crisp Liquid Glass highlight border
    color(0xffffff, alpha: 0.88).setStroke()
    path.lineWidth = 2.5
    path.stroke()
    ctx.restoreGState()
}

private func drawText(
    _ string: String,
    at point: CGPoint,
    font: NSFont,
    color textColor: NSColor,
    kern: CGFloat = 0,
    lineHeightMultiple: CGFloat = 1.0,
    shadowColor: NSColor? = nil,
    shadowBlur: CGFloat = 0,
    shadowOffset: CGSize = .zero
) -> CGSize {
    let para = NSMutableParagraphStyle()
    para.lineHeightMultiple = lineHeightMultiple
    var attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor,
        .kern: kern,
        .paragraphStyle: para
    ]
    if let sc = shadowColor {
        let sh = NSShadow()
        sh.shadowColor = sc
        sh.shadowBlurRadius = shadowBlur
        sh.shadowOffset = shadowOffset
        attrs[.shadow] = sh
    }
    let attrStr = NSAttributedString(string: string, attributes: attrs)
    let size = attrStr.size()
    attrStr.draw(at: point)
    return size
}

/// Draws a perched companion sprite with grounded ledge contact shadow and optional lantern glow.
private func drawCompanion(
    _ ctx: CGContext,
    _ companion: Companion,
    pose: CompanionPose,
    centerX: CGFloat,
    seatY: CGFloat,
    scaleHeight: CGFloat,
    addLanternGlow: Bool = false
) {
    let cell = poseCell(companion, pose: pose)
    let metrics = ShelfCharacterMetrics(companion)
    let bounds = DeviceRoomSprite.unionBounds(companion)
    let spriteScale = scaleHeight * metrics.comfortableHeight / 520.0
    let drawW = 1.5 * spriteScale
    let drawH = spriteScale
    let x = centerX - drawW * bounds.midX
    let y = seatY - drawH * (1 - metrics.seatY)

    // Grounded contact shadow on the weathered timber ledge
    ctx.saveGState()
    let shadowW = drawW * bounds.width * 0.66
    let shadowH = spriteScale * 0.085
    let shadowRect = CGRect(x: centerX - shadowW / 2, y: seatY - shadowH * 0.55, width: shadowW, height: shadowH)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let shGrad = CGGradient(
        colorsSpace: cs,
        colors: [color(0x0f2d2c, alpha: 0.42).cgColor, color(0x0f2d2c, alpha: 0.16).cgColor, color(0x0f2d2c, alpha: 0.0).cgColor] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.saveGState()
    ctx.translateBy(x: shadowRect.midX, y: shadowRect.midY)
    ctx.scaleBy(x: 1.0, y: shadowH / shadowW)
    ctx.drawRadialGradient(shGrad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: shadowW / 2, options: [])
    ctx.restoreGState()

    // Warm golden glow behind Maris's raised lantern (happy pose)
    if addLanternGlow {
        let glowCenter = CGPoint(x: x + drawW * 0.655, y: y + drawH * 0.46)
        let glowGrad = CGGradient(
            colorsSpace: cs,
            colors: [
                color(0xffe58c, alpha: 0.72).cgColor,
                color(0xffbe5c, alpha: 0.30).cgColor,
                color(0xffa947, alpha: 0.0).cgColor
            ] as CFArray,
            locations: [0.0, 0.42, 1.0]
        )!
        ctx.drawRadialGradient(glowGrad, startCenter: glowCenter, startRadius: 0, endCenter: glowCenter, endRadius: spriteScale * 0.40, options: [])
    }

    // Crisp sprite draw with subtle ambient separation shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: color(0x102a2e, alpha: 0.22).cgColor)
    ctx.draw(cell, in: CGRect(x: x, y: y, width: drawW, height: drawH))
    ctx.restoreGState()

    // Subtle additive-feel sparkle right on the lantern glass
    if addLanternGlow {
        let glowCenter = CGPoint(x: x + drawW * 0.655, y: y + drawH * 0.46)
        let coreGrad = CGGradient(
            colorsSpace: cs,
            colors: [
                color(0xfff9d6, alpha: 0.55).cgColor,
                color(0xffd26a, alpha: 0.16).cgColor,
                color(0xffb84d, alpha: 0.0).cgColor
            ] as CFArray,
            locations: [0.0, 0.45, 1.0]
        )!
        ctx.drawRadialGradient(coreGrad, startCenter: glowCenter, startRadius: 0, endCenter: glowCenter, endRadius: spriteScale * 0.17, options: [])
    }

    ctx.restoreGState()
}

/// Draws a miniature authentic Dawn Patrol flip-clock badge ("25:00") matching Palette.swift colors.
private func drawMiniFlipClock(_ ctx: CGContext, origin: CGPoint, tileW: CGFloat, tileH: CGFloat) -> CGFloat {
    let digits = ["2", "5", ":", "0", "0"]
    var x = origin.x
    let radius = tileW * 0.16
    let gap = tileW * 0.12

    for d in digits {
        if d == ":" {
            let dotSize = tileW * 0.14
            let cx = x + tileW * 0.12
            color(0x457e70).setFill()
            NSBezierPath(ovalIn: CGRect(x: cx - dotSize / 2, y: origin.y + tileH * 0.60, width: dotSize, height: dotSize)).fill()
            NSBezierPath(ovalIn: CGRect(x: cx - dotSize / 2, y: origin.y + tileH * 0.28, width: dotSize, height: dotSize)).fill()
            x += tileW * 0.26 + gap
            continue
        }

        let r = CGRect(x: x, y: origin.y, width: tileW, height: tileH)
        let path = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -5), blur: 12, color: color(0x143b36, alpha: 0.30).cgColor)
        color(0x143b36).setFill()
        path.fill()
        ctx.restoreGState()

        ctx.saveGState()
        path.addClip()
        // Upper half (darker harbor teal)
        let topRect = CGRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2)
        NSGradient(starting: color(0x16433f), ending: color(0x29675e))!.draw(in: topRect, angle: -90)
        // Lower half (richer sea teal)
        let botRect = CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2)
        NSGradient(starting: color(0x20524c), ending: color(0x36796c))!.draw(in: botRect, angle: -90)
        // Digit
        let f = roundedFont(tileH * 0.66, weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: color(0xfff4dc)]
        let sz = (d as NSString).size(withAttributes: attrs)
        (d as NSString).draw(at: CGPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2 - tileH * 0.02), withAttributes: attrs)
        // Center seam + warm brass hinges
        color(0x103632, alpha: 0.78).setFill()
        CGRect(x: r.minX, y: r.midY - 1.5, width: r.width, height: 3).fill()
        color(0xffbf87).setFill()
        CGRect(x: r.minX + 3, y: r.midY - 6, width: 4, height: 12).fill()
        CGRect(x: r.maxX - 7, y: r.midY - 6, width: 4, height: 12).fill()
        ctx.restoreGState()

        x += tileW + gap
    }
    return x - origin.x - gap
}

/// Draws a realistic, sleek natural-titanium iPhone frame around a real native iOS capture.
private func drawIPhone(
    _ ctx: CGContext,
    screenshot: CGImage,
    center: CGPoint,
    height: CGFloat,
    angleDegrees: CGFloat = 0,
    shadowAlpha: CGFloat = 0.34,
    showDynamicIsland: Bool = true
) {
    let screenAspect = CGFloat(screenshot.width) / CGFloat(screenshot.height) // 1206/2622 ≈ 0.45995
    let bezel = height * 0.022
    let outerRim = height * 0.0085
    let screenH = height - (bezel + outerRim) * 2
    let screenW = screenH * screenAspect
    let bodyW = screenW + (bezel + outerRim) * 2
    let bodyH = height

    let bodyRect = CGRect(x: -bodyW / 2, y: -bodyH / 2, width: bodyW, height: bodyH)
    let bezelRect = bodyRect.insetBy(dx: outerRim, dy: outerRim)
    let screenRect = bezelRect.insetBy(dx: bezel, dy: bezel)

    let outerR = bodyW * 0.165
    let bezelR = outerR - outerRim * 0.8
    let screenR = bezelR - bezel * 0.75

    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)
    if angleDegrees != 0 {
        ctx.rotate(by: angleDegrees * .pi / 180)
    }

    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: outerR, yRadius: outerR)

    // Layered soft studio shadow (deep ambient + crisp contact)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -height * 0.028), blur: height * 0.065, color: color(0x102830, alpha: shadowAlpha).cgColor)
    color(0x1b2026).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -height * 0.010), blur: height * 0.020, color: color(0x0d1f26, alpha: shadowAlpha * 0.75).cgColor)
    color(0x1b2026).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    // Brushed warm titanium chassis gradient
    ctx.saveGState()
    bodyPath.addClip()
    NSGradient(colors: [
        color(0xe7dfd4),
        color(0xc9bfb2),
        color(0xb3a89a),
        color(0xd8cfc4)
    ])!.draw(in: bodyRect, angle: -35)
    ctx.restoreGState()

    // Outer specular highlight edge
    color(0xffffff, alpha: 0.62).setStroke()
    bodyPath.lineWidth = 2.2
    bodyPath.stroke()

    // Dark obsidian display bezel
    let bezelPath = NSBezierPath(roundedRect: bezelRect, xRadius: bezelR, yRadius: bezelR)
    color(0x14171c).setFill()
    bezelPath.fill()

    // Subtle inner screen rim
    color(0xffffff, alpha: 0.10).setStroke()
    bezelPath.lineWidth = 1.5
    bezelPath.stroke()

    // Real native iOS screenshot
    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: screenR, yRadius: screenR)
    ctx.saveGState()
    screenPath.addClip()
    ctx.draw(screenshot, in: screenRect)

    // Subtle glass reflection streak across top-left of screen
    let gloss = NSGradient(colors: [
        NSColor.white.withAlphaComponent(0.10),
        NSColor.white.withAlphaComponent(0.0)
    ])!
    gloss.draw(in: CGRect(x: screenRect.minX, y: screenRect.midY, width: screenRect.width * 0.65, height: screenRect.height * 0.5), angle: -62)
    ctx.restoreGState()

    // Minimal Dynamic Island pill (positioned inside the top safe area, never covering app UI)
    if showDynamicIsland {
        let diW = screenW * 0.245
        let diH = screenW * 0.062
        let diRect = CGRect(x: -diW / 2, y: screenRect.maxY - diH - screenW * 0.022, width: diW, height: diH)
        let diPath = NSBezierPath(roundedRect: diRect, xRadius: diH / 2, yRadius: diH / 2)
        color(0x0c0e11).setFill()
        diPath.fill()
    }

    ctx.restoreGState()
}

/// Draws the frosted brand pill: hourglass icon + TICK & KIN + optional badge tag.
private func drawBrandPill(_ ctx: CGContext, x: CGFloat, y: CGFloat, tag: String? = nil) {
    let iconSize: CGFloat = 54
    let titleFont = sansFont(34, weight: .bold)
    let titleStr = "TICK & KIN"
    let titleSize = (titleStr as NSString).size(withAttributes: [.font: titleFont, .kern: 3.5])

    let tagFont = sansFont(26, weight: .bold)
    let tagWidth: CGFloat = tag.map { ($0 as NSString).size(withAttributes: [.font: tagFont, .kern: 1.0]).width + 44 } ?? 0

    let padX: CGFloat = 30
    let pillH: CGFloat = 86
    let pillW = padX + iconSize + 18 + titleSize.width + tagWidth + padX
    let pillRect = CGRect(x: x, y: y, width: pillW, height: pillH)

    drawGlassPill(ctx, rect: pillRect, tintHex: 0xfffaf0, tintAlpha: 0.62)

    let hourglass = asset("brand-hourglass", "image")
    ctx.draw(hourglass, in: CGRect(x: x + padX, y: pillRect.midY - iconSize / 2, width: iconSize, height: iconSize))

    _ = drawText(
        titleStr,
        at: CGPoint(x: x + padX + iconSize + 18, y: pillRect.midY - titleSize.height / 2 - 1),
        font: titleFont,
        color: color(0x163b42),
        kern: 3.5
    )

    if let tag {
        let sepX = x + padX + iconSize + 18 + titleSize.width + 20
        color(0x163b42, alpha: 0.25).setFill()
        CGRect(x: sepX, y: pillRect.midY - 14, width: 2.5, height: 28).fill()
        let tagSz = (tag as NSString).size(withAttributes: [.font: tagFont, .kern: 1.0])
        _ = drawText(
            tag,
            at: CGPoint(x: sepX + 20, y: pillRect.midY - tagSz.height / 2 - 1),
            font: tagFont,
            color: color(0x9a4629),
            kern: 1.0
        )
    }
}

// MARK: - Alternative 1: Full-Bleed Harbor Sunrise Cinema

private func renderOption1() throws {
    try renderCanvas("01-harbor-cinema.png") { ctx, w, h in
        drawHarborPanorama(ctx, blurLeft: false)
        drawLeftAtmosphericScrim(ctx, strength: 0.80, reachX: 0.48)

        // Ledge top in cropped panorama is at y ≈ 0.278 * H from bottom
        let seatY = h * 0.276

        // Right half: Dawn Patrol crew in expressive 1.2 poses!
        drawCompanion(ctx, .maris, pose: .happy, centerX: w * 0.562, seatY: seatY, scaleHeight: h * 0.72, addLanternGlow: true)
        drawCompanion(ctx, .wick,  pose: .focus, centerX: w * 0.718, seatY: seatY, scaleHeight: h * 0.72)
        drawCompanion(ctx, .cove,  pose: .happy, centerX: w * 0.862, seatY: seatY, scaleHeight: h * 0.72)

        // Left editorial typography
        let leftX = w * 0.055
        drawBrandPill(ctx, x: leftX, y: h * 0.815, tag: "iPHONE & iPAD")

        let titleFont = serifFont(206, weight: .bold)
        _ = drawText(
            "Make focus",
            at: CGPoint(x: leftX - 4, y: h * 0.585),
            font: titleFont,
            color: color(0x14383f),
            kern: -3.0,
            shadowColor: color(0xfff7e8, alpha: 0.65),
            shadowBlur: 18,
            shadowOffset: CGSize(width: 0, height: 2)
        )
        _ = drawText(
            "feel gentle.",
            at: CGPoint(x: leftX - 4, y: h * 0.455),
            font: titleFont,
            color: color(0x14383f),
            kern: -3.0,
            shadowColor: color(0xfff7e8, alpha: 0.65),
            shadowBlur: 18,
            shadowOffset: CGSize(width: 0, height: 2)
        )

        let subFont = sansFont(54, weight: .bold)
        _ = drawText(
            "Sunrise focus sessions with Maris, Wick & Cove.",
            at: CGPoint(x: leftX, y: h * 0.372),
            font: subFont,
            color: color(0x8e3e22)
        )

        // Bottom-left tactile glass dock: authentic mini 25:00 Dawn Patrol flip clock + iOS feature note
        let dockRect = CGRect(x: leftX, y: h * 0.135, width: 1120, height: 182)
        drawGlassPill(ctx, rect: dockRect, radius: 42, tintHex: 0xfff8ec, tintAlpha: 0.72)

        let clockW = drawMiniFlipClock(ctx, origin: CGPoint(x: dockRect.minX + 34, y: dockRect.minY + 34), tileW: 82, tileH: 114)
        let infoX = dockRect.minX + 34 + clockW + 44
        _ = drawText(
            "Flip clock · Soft offline voices",
            at: CGPoint(x: infoX, y: dockRect.midY + 6),
            font: sansFont(38, weight: .bold),
            color: color(0x163b42)
        )
        _ = drawText(
            "Free to start  ·  Widgets  ·  Never a subscription",
            at: CGPoint(x: infoX, y: dockRect.midY - 46),
            font: sansFont(29, weight: .semibold),
            color: color(0x4c686b)
        )
    }
}

// MARK: - Alternative 2: Harbor Sunrise + Floating iPhone Hero

private func renderOption2() throws {
    let dawnShot = loadImage(shotsDir.appendingPathComponent("07-dawn-patrol.png"))

    try renderCanvas("02-harbor-iphone-hero.png") { ctx, w, h in
        drawHarborPanorama(ctx, blurLeft: true)
        drawLeftAtmosphericScrim(ctx, strength: 0.82, reachX: 0.46)

        let seatY = h * 0.276

        // Left copy
        let leftX = w * 0.055
        drawBrandPill(ctx, x: leftX, y: h * 0.815, tag: "iPHONE & iPAD")

        let titleFont = serifFont(196, weight: .bold)
        _ = drawText(
            "Focus without",
            at: CGPoint(x: leftX - 4, y: h * 0.585),
            font: titleFont,
            color: color(0x14383f),
            kern: -3.0,
            shadowColor: color(0xfff7e8, alpha: 0.60),
            shadowBlur: 18
        )
        _ = drawText(
            "the guilt.",
            at: CGPoint(x: leftX - 4, y: h * 0.455),
            font: titleFont,
            color: color(0x14383f),
            kern: -3.0,
            shadowColor: color(0xfff7e8, alpha: 0.60),
            shadowBlur: 18
        )

        _ = drawText(
            "A tactile flip-clock timer with painted rooms,",
            at: CGPoint(x: leftX, y: h * 0.358),
            font: sansFont(50, weight: .bold),
            color: color(0x8e3e22)
        )
        _ = drawText(
            "gentle voices, and Lock Screen Live Activities.",
            at: CGPoint(x: leftX, y: h * 0.301),
            font: sansFont(50, weight: .bold),
            color: color(0x8e3e22)
        )

        // Quiet frosted feature pill on bottom-left
        let pillRect = CGRect(x: leftX, y: h * 0.145, width: 860, height: 90)
        drawGlassPill(ctx, rect: pillRect, tintHex: 0xfff8ec, tintAlpha: 0.68)
        let metaText = "Free to start  ·  100% offline  ·  Never a subscription"
        let metaFont = sansFont(31, weight: .bold)
        let metaSz = (metaText as NSString).size(withAttributes: [.font: metaFont])
        _ = drawText(
            metaText,
            at: CGPoint(x: pillRect.midX - metaSz.width / 2, y: pillRect.midY - metaSz.height / 2 - 1),
            font: metaFont,
            color: color(0x163b42)
        )

        // Hero iPhone showing real 07-dawn-patrol.png (Maris + 25:00 teal flip clock)
        // Positioned at x=0.642 so the golden rising sun (x≈0.76) glows cleanly beside the phone!
        drawIPhone(
            ctx,
            screenshot: dawnShot,
            center: CGPoint(x: w * 0.642, y: h * 0.505),
            height: h * 0.875,
            angleDegrees: 0,
            shadowAlpha: 0.40
        )

        // Wick perched on the harbor ledge just beside the iPhone's left bezel (keeping FOCUS label unobstructed)
        drawCompanion(ctx, .wick, pose: .focus, centerX: w * 0.478, seatY: seatY, scaleHeight: h * 0.64)

        // Cove perched on the harbor ledge to the right of the phone under the rising sun!
        drawCompanion(ctx, .cove, pose: .happy, centerX: w * 0.848, seatY: seatY, scaleHeight: h * 0.65)
    }
}

// MARK: - Alternative 3: Three Worlds iOS Studio Fan

private func renderOption3() throws {
    let dawnShot = loadImage(shotsDir.appendingPathComponent("07-dawn-patrol.png"))
    let mochiShot = loadImage(shotsDir.appendingPathComponent("01-mochi-focus.png"))
    let lunaShot = loadImage(shotsDir.appendingPathComponent("06-luna-focus.png"))
    let paper = asset("paper-texture", "image")
    let appIcon = loadImage(catalog.appendingPathComponent("AppIcon.appiconset/icon.png"))

    try renderCanvas("03-worlds-trio-studio.png") { ctx, w, h in
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!

        // Rich warm sunrise-to-dusk editorial studio gradient (NOT flat cream!)
        let baseGrad = CGGradient(
            colorsSpace: cs,
            colors: [
                color(0xfff3de).cgColor,
                color(0xfde6cb).cgColor,
                color(0xf4dcd4).cgColor,
                color(0xe2dff0).cgColor
            ] as CFArray,
            locations: [0.0, 0.42, 0.72, 1.0]
        )!
        ctx.drawLinearGradient(baseGrad, start: CGPoint(x: 0, y: h), end: CGPoint(x: w, y: 0), options: [])

        // Layered atmospheric light pools behind the three phones (golden sun + academy lavender + harbor teal mist)
        let sunPool = CGGradient(
            colorsSpace: cs,
            colors: [color(0xffcb8c, alpha: 0.48).cgColor, color(0xffd7a3, alpha: 0.14).cgColor, color(0xffd7a3, alpha: 0.0).cgColor] as CFArray,
            locations: [0.0, 0.52, 1.0]
        )!
        ctx.drawRadialGradient(sunPool, startCenter: CGPoint(x: w * 0.67, y: h * 0.62), startRadius: 0, endCenter: CGPoint(x: w * 0.67, y: h * 0.62), endRadius: w * 0.34, options: [])

        let lavenderPool = CGGradient(
            colorsSpace: cs,
            colors: [color(0x9b89d4, alpha: 0.30).cgColor, color(0xb7a6e8, alpha: 0.08).cgColor, color(0xb7a6e8, alpha: 0.0).cgColor] as CFArray,
            locations: [0.0, 0.55, 1.0]
        )!
        ctx.drawRadialGradient(lavenderPool, startCenter: CGPoint(x: w * 0.89, y: h * 0.36), startRadius: 0, endCenter: CGPoint(x: w * 0.89, y: h * 0.36), endRadius: w * 0.25, options: [])

        let tealPool = CGGradient(
            colorsSpace: cs,
            colors: [color(0x6db9b0, alpha: 0.22).cgColor, color(0x6db9b0, alpha: 0.0).cgColor] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawRadialGradient(tealPool, startCenter: CGPoint(x: w * 0.52, y: h * 0.22), startRadius: 0, endCenter: CGPoint(x: w * 0.52, y: h * 0.22), endRadius: w * 0.22, options: [])

        // Subtle tiled paper texture across canvas for handcrafted warmth
        ctx.saveGState()
        ctx.setAlpha(0.18)
        let tile: CGFloat = 256
        var ty: CGFloat = 0
        while ty < h {
            var tx: CGFloat = 0
            while tx < w {
                ctx.draw(paper, in: CGRect(x: tx, y: ty, width: tile, height: tile))
                tx += tile
            }
            ty += tile
        }
        ctx.restoreGState()

        // Subtle curved horizon floor wash under the phone fan to ground the trio
        ctx.saveGState()
        let floorGrad = CGGradient(
            colorsSpace: cs,
            colors: [color(0x163b42, alpha: 0.08).cgColor, color(0x163b42, alpha: 0.0).cgColor] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawLinearGradient(floorGrad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: h * 0.24), options: [])
        ctx.restoreGState()

        // Right half: Dynamic fanned trio of real iOS screens!
        // Back-left: Mochi (free sunlit window)
        drawIPhone(
            ctx,
            screenshot: mochiShot,
            center: CGPoint(x: w * 0.548, y: h * 0.455),
            height: h * 0.78,
            angleDegrees: 9.5,
            shadowAlpha: 0.24
        )
        // Back-right: Luna (Moonlight Academy)
        drawIPhone(
            ctx,
            screenshot: lunaShot,
            center: CGPoint(x: w * 0.852, y: h * 0.455),
            height: h * 0.78,
            angleDegrees: -9.5,
            shadowAlpha: 0.24
        )
        // Front-center Hero: Maris (Dawn Patrol 1.2!)
        drawIPhone(
            ctx,
            screenshot: dawnShot,
            center: CGPoint(x: w * 0.700, y: h * 0.495),
            height: h * 0.89,
            angleDegrees: 0,
            shadowAlpha: 0.38
        )

        // Playful mascot pop-out: Cove (balancing shell!) perched cleanly on the lower-right foreground
        drawCompanion(ctx, .cove, pose: .happy, centerX: w * 0.922, seatY: h * 0.145, scaleHeight: h * 0.43)

        // Left side: Genuine iOS App Icon squircle + crisp brand identity
        let leftX = w * 0.055
        let iconSize: CGFloat = 128
        let iconRect = CGRect(x: leftX, y: h * 0.795, width: iconSize, height: iconSize)
        let iconPath = NSBezierPath(roundedRect: iconRect, xRadius: iconSize * 0.225, yRadius: iconSize * 0.225)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 26, color: color(0x163b42, alpha: 0.18).cgColor)
        color(0xffffff).setFill()
        iconPath.fill()
        ctx.restoreGState()
        ctx.saveGState()
        iconPath.addClip()
        ctx.draw(appIcon, in: iconRect)
        ctx.restoreGState()
        color(0xffffff, alpha: 0.85).setStroke()
        iconPath.lineWidth = 2.5
        iconPath.stroke()

        _ = drawText(
            "TICK & KIN",
            at: CGPoint(x: iconRect.maxX + 34, y: iconRect.midY + 6),
            font: sansFont(42, weight: .bold),
            color: color(0x163b42),
            kern: 4.5
        )
        _ = drawText(
            "COZY FLIP-CLOCK FOCUS TIMER",
            at: CGPoint(x: iconRect.maxX + 34, y: iconRect.midY - 38),
            font: sansFont(27, weight: .bold),
            color: color(0x9a4629),
            kern: 1.8
        )

        let titleFont = serifFont(188, weight: .bold)
        _ = drawText(
            "Make room",
            at: CGPoint(x: leftX - 4, y: h * 0.558),
            font: titleFont,
            color: color(0x14383f),
            kern: -3.0
        )
        _ = drawText(
            "for focus.",
            at: CGPoint(x: leftX - 4, y: h * 0.432),
            font: titleFont,
            color: color(0x14383f),
            kern: -3.0
        )

        _ = drawText(
            "Fifteen illustrated companions across seven rooms,",
            at: CGPoint(x: leftX, y: h * 0.335),
            font: sansFont(48, weight: .bold),
            color: color(0x3a5459)
        )
        _ = drawText(
            "with gentle voices, Widgets & Live Activities.",
            at: CGPoint(x: leftX, y: h * 0.280),
            font: sansFont(48, weight: .bold),
            color: color(0x3a5459)
        )

        // Subtle glass feature chips along bottom-left
        let chips = ["Free to Start", "100% Offline", "No Subscription"]
        var chipX = leftX
        let chipY = h * 0.145
        let chipFont = sansFont(28, weight: .bold)
        for chip in chips {
            let sz = (chip as NSString).size(withAttributes: [.font: chipFont])
            let rect = CGRect(x: chipX, y: chipY, width: sz.width + 52, height: 74)
            drawGlassPill(ctx, rect: rect, tintHex: 0xffffff, tintAlpha: 0.55)
            _ = drawText(
                chip,
                at: CGPoint(x: rect.minX + 26, y: rect.midY - sz.height / 2 - 1),
                font: chipFont,
                color: color(0x163b42)
            )
            chipX += rect.width + 20
        }
    }
}

@main
struct HeaderAlternatives {
    static func main() throws {
        CTFontManagerRegisterFontsForURL(iosRoot.appendingPathComponent("Banke/Fonts/Manrope-Bold.ttf") as CFURL, .process, nil)
        try renderOption1()
        try renderOption2()
        try renderOption3()
    }
}
