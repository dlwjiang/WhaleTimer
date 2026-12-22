// Compile & run from ios/ directory:
// swiftc -module-cache-path /tmp/swift-modcache Banke/Core/*.swift Scripts/make_121_store_creatives.swift -o /tmp/make-121-creatives
// /tmp/make-121-creatives
import AppKit
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

private let iosRoot = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let outDir = iosRoot.appendingPathComponent("Release/1.2.1/marketing")
private let catalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")
private let shotsDir = iosRoot.appendingPathComponent("Release/1.1.0/screenshots/iphone")
private let harborPanoURL = iosRoot.appendingPathComponent("Design/HeaderAlternatives/harbor-panorama-16x9.jpg")
private let duoMorningURL = iosRoot.appendingPathComponent("Design/LaunchKit/images/duo-desk-morning.png")
private let ciContext = CIContext(options: [.useSoftwareRenderer: true])

private var imageCache: [String: CGImage] = [:]

private func color(_ hex: Int, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 255) / 255,
        green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255,
        alpha: alpha
    )
}

private func loadImage(_ url: URL) -> CGImage {
    if let cached = imageCache[url.path] { return cached }
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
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

private func makeOpaqueContext(width: Int, height: Int) -> CGContext {
    CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
}

private func writeOpaquePNG(_ cgImage: CGImage, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Could not create PNG destination at \(url.path)")
    }
    CGImageDestinationAddImage(dest, cgImage, nil)
    guard CGImageDestinationFinalize(dest) else {
        fatalError("Could not finalize PNG at \(url.path)")
    }
    print("Wrote \(url.path) (\(cgImage.width)x\(cgImage.height), alpha=\(cgImage.alphaInfo.rawValue))")
}

private func drawAspectFill(_ ctx: CGContext, image: CGImage, in rect: CGRect, verticalAnchor: CGFloat = 0.5, horizontalAnchor: CGFloat = 0.5, zoom: CGFloat = 1.0) {
    let imgAspect = CGFloat(image.width) / CGFloat(image.height)
    let boxAspect = rect.width / rect.height
    var drawW: CGFloat
    var drawH: CGFloat
    if imgAspect > boxAspect {
        drawH = rect.height * zoom
        drawW = drawH * imgAspect
    } else {
        drawW = rect.width * zoom
        drawH = drawW / imgAspect
    }
    let x = rect.minX - (drawW - rect.width) * horizontalAnchor
    let y = rect.minY - (drawH - rect.height) * verticalAnchor
    ctx.saveGState()
    ctx.clip(to: rect)
    ctx.draw(image, in: CGRect(x: x, y: y, width: drawW, height: drawH))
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
    // Ground contact shadow on the wooden pier
    let shW = drawW * bounds.width * 0.64
    let shH = spriteScale * 0.08
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let shGrad = CGGradient(
        colorsSpace: cs,
        colors: [color(0x0d2629, alpha: 0.40).cgColor, color(0x0d2629, alpha: 0).cgColor] as CFArray,
        locations: [0, 1]
    )!
    ctx.saveGState()
    ctx.translateBy(x: centerX, y: seatY)
    ctx.scaleBy(x: 1, y: shH / max(1, shW))
    ctx.drawRadialGradient(shGrad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: shW / 2, options: [])
    ctx.restoreGState()

    ctx.draw(cell, in: CGRect(x: x, y: y, width: drawW, height: drawH))
    ctx.restoreGState()
}

private func drawIPhoneFrame(
    _ ctx: CGContext,
    screenshot: CGImage,
    center: CGPoint,
    height: CGFloat,
    angleDeg: CGFloat = 0,
    shadowAlpha: CGFloat = 0.42
) {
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

    // Ambient drop shadow
    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: oR, yRadius: oR)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -height * 0.026),
        blur: height * 0.062,
        color: color(0x0e222b, alpha: shadowAlpha).cgColor
    )
    color(0x1b2026).setFill()
    bodyPath.fill()
    ctx.restoreGState()

    // Warm titanium outer frame
    ctx.saveGState()
    bodyPath.addClip()
    NSGradient(colors: [
        color(0xeee7dd),
        color(0xd2c8ba),
        color(0xb7aca0),
        color(0xe1d8cd)
    ])!.draw(in: bodyRect, angle: -35)
    ctx.restoreGState()
    color(0xffffff, alpha: 0.65).setStroke()
    bodyPath.lineWidth = 2.2
    bodyPath.stroke()

    // Inner dark bezel
    let bezelPath = NSBezierPath(roundedRect: bezelRect, xRadius: bR, yRadius: bR)
    color(0x13161b).setFill()
    bezelPath.fill()

    // Screen content
    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: sR, yRadius: sR)
    ctx.saveGState()
    screenPath.addClip()
    ctx.draw(screenshot, in: screenRect)
    ctx.restoreGState()

    // Dynamic Island pill
    let diW = sw * 0.245, diH = sw * 0.062
    let diRect = CGRect(x: -diW / 2, y: screenRect.maxY - diH - sw * 0.022, width: diW, height: diH)
    color(0x0b0d10).setFill()
    NSBezierPath(roundedRect: diRect, xRadius: diH / 2, yRadius: diH / 2).fill()

    ctx.restoreGState()
}

private func renderHeader(debugOverlay: Bool = false) throws -> CGImage {
    let w = 3840, h = 1646
    let W = CGFloat(w), H = CGFloat(h)
    let ctx = makeOpaqueContext(width: w, height: h)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    ctx.interpolationQuality = .high

    // 1. Full-bleed sunrise harbor panorama (21:9 aspect-fill, pier cleanly grounded across lower quarter)
    let pano = loadImage(harborPanoURL)
    drawAspectFill(ctx, image: pano, in: CGRect(x: 0, y: 0, width: W, height: H), verticalAnchor: 0.16, horizontalAnchor: 0.50, zoom: 1.0)

    // 2. Subtle atmospheric lift behind center trio so devices pop with gallery depth
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let glowGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            color(0xfff5e2, alpha: 0.28).cgColor,
            color(0xffdcb3, alpha: 0.10).cgColor,
            color(0xffdcb3, alpha: 0.0).cgColor
        ] as CFArray,
        locations: [0, 0.48, 1]
    )!
    ctx.drawRadialGradient(
        glowGrad,
        startCenter: CGPoint(x: W * 0.50, y: H * 0.48),
        startRadius: 80,
        endCenter: CGPoint(x: W * 0.50, y: H * 0.48),
        endRadius: 1220,
        options: []
    )

    // 3. Soft warm-to-clear grounding vignette along very bottom edge so bottom crop meets light & dark mode cleanly
    NSGradient(
        colors: [color(0x132b34, alpha: 0.18), color(0x132b34, alpha: 0.0)],
        atLocations: [0.0, 1.0],
        colorSpace: .sRGB
    )!.draw(in: CGRect(x: 0, y: 0, width: W, height: 220), angle: 90)

    // 4. Side harbor companions perched on the wooden pier (framing the trio on wide/iPad & peeking warmly on iPhone)
    // Drawn BEFORE side phones or AFTER? Let's put Wick & Cove slightly forward on the pier flanking the outer edge of the trio!
    let shotMochi = loadImage(shotsDir.appendingPathComponent("01-mochi-focus.png"))
    let shotMaris = loadImage(shotsDir.appendingPathComponent("07-dawn-patrol.png"))
    let shotLuna  = loadImage(shotsDir.appendingPathComponent("06-luna-focus.png"))

    // 5. Center 3-iPhone hero fan — centered horizontally around x=1920, breathing room below Dynamic Island & full 25:00 inside safe zone
    // Left phone: Mochi (sunlit daylight window)
    drawIPhoneFrame(ctx, screenshot: shotMochi, center: CGPoint(x: 1410, y: 725), height: 1105, angleDeg: 6.5, shadowAlpha: 0.34)
    // Right phone: Luna (starry Moonlight Academy)
    drawIPhoneFrame(ctx, screenshot: shotLuna, center: CGPoint(x: 2430, y: 725), height: 1105, angleDeg: -6.5, shadowAlpha: 0.34)
    // Center hero phone: Maris (Dawn Patrol sunrise harbor)
    drawIPhoneFrame(ctx, screenshot: shotMaris, center: CGPoint(x: 1920, y: 780), height: 1235, angleDeg: 0, shadowAlpha: 0.44)

    // 6. Pier companions perched naturally on the wooden harbor beam flanking the 3-phone showcase
    drawSprite(ctx, .wick, pose: .focus, centerX: 870, seatY: 292, stageH: 620, scaleMul: 1.04)
    drawSprite(ctx, .cove, pose: .happy, centerX: 2970, seatY: 288, stageH: 620, scaleMul: 1.06)

    if debugOverlay {
        // Apple Official Header Art Safe Area: 1646 x 661 at top-left (1097, 493) -> CG bottom-left y = 1646 - 493 - 661 = 492
        let safeRect = CGRect(x: 1097, y: 492, width: 1646, height: 661)
        color(0x00ff88, alpha: 0.95).setStroke()
        let p = NSBezierPath(rect: safeRect)
        p.lineWidth = 6
        p.stroke()
        // Approximate iPhone Portrait crop (~76% centered)
        let ipRect = CGRect(x: 460, y: 0, width: 2920, height: 1646)
        color(0xffcc00, alpha: 0.85).setStroke()
        let p2 = NSBezierPath(rect: ipRect)
        p2.lineWidth = 5
        p2.stroke()
    }

    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()!
}

private func renderSearchResults(debugOverlay: Bool = false) throws -> CGImage {
    // Full-res 3840x2560 (3:2) matching ASC's primary Search Results specification.
    let w = 3840, h = 2560
    let W = CGFloat(w), H = CGFloat(h)
    let srcCG = loadImage(duoMorningURL)

    let ctx = makeOpaqueContext(width: w, height: h)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    ctx.interpolationQuality = .high

    // Subtle 1.05x zoom anchored slightly right/up so the folded iPhone Duo (Mochi + 25:00 flip clock) sits even better centered inside Apple's Search Safe Area while keeping the warm sunlit matcha cup + wooden notebook!
    drawAspectFill(ctx, image: srcCG, in: CGRect(x: 0, y: 0, width: W, height: H), verticalAnchor: 0.44, horizontalAnchor: 0.85, zoom: 1.05)

    if debugOverlay {
        // Apple Search Results Art Safe Area at 3840x2560: 2168x1030 at top-left (836, 765) -> CG y = 2560 - 765 - 1030 = 765
        let safeRect = CGRect(x: 836, y: 765, width: 2168, height: 1030)
        color(0x00ff88, alpha: 0.95).setStroke()
        let p = NSBezierPath(rect: safeRect)
        p.lineWidth = 8
        p.stroke()
    }

    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()!
}

@main
enum Make121StoreCreatives {
    static func main() throws {
        try writeOpaquePNG(try renderHeader(debugOverlay: false), to: outDir.appendingPathComponent("app-store-header.png"))
        try writeOpaquePNG(try renderSearchResults(debugOverlay: false), to: outDir.appendingPathComponent("app-store-search.png"))

        // Debug safe-area previews in /tmp for visual inspection
        try writeOpaquePNG(try renderHeader(debugOverlay: true), to: URL(fileURLWithPath: "/tmp/debug-121-header-safe.png"))
        try writeOpaquePNG(try renderSearchResults(debugOverlay: true), to: URL(fileURLWithPath: "/tmp/debug-121-search-safe.png"))
    }
}
