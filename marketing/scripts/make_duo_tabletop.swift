// Run from repository root:
//   swift -module-cache-path /tmp/swift-module-cache marketing/scripts/make_duo_tabletop.swift <input-jpg>
// Extracts a clean, halo-free transparent cutout of the folded iPhone Duo hardware capture
// (preserving 100% unmodified native UI pixels) and composes Tick & Kin marketing assets
// matching the brand's warm-paper editorial system (#f7f3eb, Georgia, Manrope-Bold).

import AppKit
import CoreImage
import CoreText

let args = CommandLine.arguments
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let marketingDir = root.appendingPathComponent("marketing")
let sourceURL: URL = args.count > 1
    ? URL(fileURLWithPath: args[1])
    : marketingDir.appendingPathComponent("duo-tabletop-cutout.png")

CTFontManagerRegisterFontsForURL(
    root.appendingPathComponent("ios/Banke/Fonts/Manrope-Bold.ttf") as CFURL,
    .process,
    nil
)

func ink(_ hex: Int, alpha: CGFloat = 1.0) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255.0,
        green: CGFloat((hex >> 8) & 0xff) / 255.0,
        blue: CGFloat(hex & 0xff) / 255.0,
        alpha: alpha
    )
}

/// Flood-fills exterior near-white background from the image borders and
/// decontaminates 1-2px anti-aliased edge pixels against white so the dark
/// bezel sits cleanly on warm paper with zero white fringe and zero interior edits.
func extractCleanCutout(from url: URL) throws -> (CGImage, CGRect) {
    guard let nsImage = NSImage(contentsOf: url),
          let cg = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fatalError("Could not load source image at \(url.path)")
    }
    let w = cg.width
    let h = cg.height
    var rgba = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: &rgba, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

    // Un-premultiply? Source is opaque JPEG (alpha=255), so rgb values are direct.
    var isExterior = [Bool](repeating: false, count: w * h)
    var queue = [Int]()
    queue.reserveCapacity(w * h / 3)

    @inline(__always)
    func isNearWhite(_ idx: Int) -> Bool {
        let p = idx * 4
        let r = Int(rgba[p]), g = Int(rgba[p + 1]), b = Int(rgba[p + 2])
        return r >= 244 && g >= 244 && b >= 244
    }

    // Seed from all 4 outer edges
    for x in 0..<w {
        for y in [0, h - 1] {
            let idx = y * w + x
            if !isExterior[idx] && isNearWhite(idx) {
                isExterior[idx] = true
                queue.append(idx)
            }
        }
    }
    for y in 0..<h {
        for x in [0, w - 1] {
            let idx = y * w + x
            if !isExterior[idx] && isNearWhite(idx) {
                isExterior[idx] = true
                queue.append(idx)
            }
        }
    }

    // 4-connected BFS flood-fill (cannot cross the closed dark outer bezel)
    var head = 0
    while head < queue.count {
        let cur = queue[head]
        head += 1
        let cx = cur % w
        let cy = cur / w
        if cx > 0 {
            let n = cur - 1
            if !isExterior[n] && isNearWhite(n) { isExterior[n] = true; queue.append(n) }
        }
        if cx + 1 < w {
            let n = cur + 1
            if !isExterior[n] && isNearWhite(n) { isExterior[n] = true; queue.append(n) }
        }
        if cy > 0 {
            let n = cur - w
            if !isExterior[n] && isNearWhite(n) { isExterior[n] = true; queue.append(n) }
        }
        if cy + 1 < h {
            let n = cur + w
            if !isExterior[n] && isNearWhite(n) { isExterior[n] = true; queue.append(n) }
        }
    }

    // Find distance-1 and distance-2 boundary pixels adjacent to exterior
    var borderDist = [UInt8](repeating: 0, count: w * h)
    for y in 1..<(h - 1) {
        for x in 1..<(w - 1) {
            let idx = y * w + x
            if isExterior[idx] { continue }
            if isExterior[idx - 1] || isExterior[idx + 1] || isExterior[idx - w] || isExterior[idx + w] ||
               isExterior[idx - w - 1] || isExterior[idx - w + 1] || isExterior[idx + w - 1] || isExterior[idx + w + 1] {
                borderDist[idx] = 1
            }
        }
    }
    for y in 1..<(h - 1) {
        for x in 1..<(w - 1) {
            let idx = y * w + x
            if isExterior[idx] || borderDist[idx] != 0 { continue }
            if borderDist[idx - 1] == 1 || borderDist[idx + 1] == 1 || borderDist[idx - w] == 1 || borderDist[idx + w] == 1 {
                borderDist[idx] = 2
            }
        }
    }

    // Build straight-alpha then premultiplied-alpha buffer
    var out = [UInt8](repeating: 0, count: w * h * 4)
    var minX = w, maxX = 0, minY = h, maxY = 0

    for y in 0..<h {
        for x in 0..<w {
            let idx = y * w + x
            let p = idx * 4
            if isExterior[idx] {
                out[p] = 0; out[p + 1] = 0; out[p + 2] = 0; out[p + 3] = 0
                continue
            }

            var r = Double(rgba[p])
            var g = Double(rgba[p + 1])
            var b = Double(rgba[p + 2])
            var a = 1.0

            // Decontaminate anti-aliased edge pixels blended with white background
            if borderDist[idx] == 1 || borderDist[idx] == 2 {
                let lum = 0.299 * r + 0.587 * g + 0.114 * b
                let chroma = max(r, max(g, b)) - min(r, min(g, b))
                if lum > 118 && chroma < 24 {
                    // Estimate local solid bezel luminance from nearby interior (non-border, non-exterior) pixels
                    var sumR = 0.0, sumG = 0.0, sumB = 0.0, count = 0.0
                    for dy in -3...3 {
                        let ny = y + dy
                        if ny < 0 || ny >= h { continue }
                        for dx in -3...3 {
                            let nx = x + dx
                            if nx < 0 || nx >= w { continue }
                            let nidx = ny * w + nx
                            if !isExterior[nidx] && borderDist[nidx] == 0 {
                                let np = nidx * 4
                                let nr = Double(rgba[np]), ng = Double(rgba[np + 1]), nb = Double(rgba[np + 2])
                                let nlum = 0.299 * nr + 0.587 * ng + 0.114 * nb
                                if nlum < 140 {
                                    sumR += nr; sumG += ng; sumB += nb; count += 1.0
                                }
                            }
                        }
                    }
                    let baseR = count > 0 ? sumR / count : 45.0
                    let baseG = count > 0 ? sumG / count : 45.0
                    let baseB = count > 0 ? sumB / count : 45.0
                    let baseLum = 0.299 * baseR + 0.587 * baseG + 0.114 * baseB
                    let denom = max(255.0 - baseLum, 40.0)
                    a = max(0.0, min(1.0, (255.0 - lum) / denom))
                    r = baseR
                    g = baseG
                    b = baseB
                }
            }

            if a > 0.02 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }

            // Premultiply RGB by alpha for CGContext (.premultipliedLast)
            out[p] = UInt8(max(0, min(255, Int((r * a).rounded()))))
            out[p + 1] = UInt8(max(0, min(255, Int((g * a).rounded()))))
            out[p + 2] = UInt8(max(0, min(255, Int((b * a).rounded()))))
            out[p + 3] = UInt8(max(0, min(255, Int((a * 255.0).rounded()))))
        }
    }

    let outCtx = CGContext(
        data: &out, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let fullCG = outCtx.makeImage()!

    // Crop cleanly to the tight device bounding box + 12px safety margin
    let pad = 12
    let cropX = max(0, minX - pad)
    let cropY = max(0, minY - pad)
    let cropW = min(w - cropX, (maxX - minX + 1) + pad * 2)
    let cropH = min(h - cropY, (maxY - minY + 1) + pad * 2)
    let cropRect = CGRect(x: cropX, y: cropY, width: cropW, height: cropH)
    let cropped = fullCG.cropping(to: cropRect)!
    return (cropped, cropRect)
}

func savePNG(_ cgImage: CGImage, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG for \(url.path)")
    }
    try data.write(to: url)
}

/// Draws warm paper background (#f7f3eb) with a very subtle organic tonal gradient
/// matching the Tick & Kin editorial warmth without distracting from the device.
func fillWarmPaper(in rect: NSRect) {
    let gradient = NSGradient(
        colorsAndLocations:
            (ink(0xf9f6ef), 0.0),
            (ink(0xf7f3eb), 0.55),
            (ink(0xf2ece0), 1.0)
    )!
    gradient.draw(in: rect, angle: -90)
}

/// Draws text with explicit tracking and line spacing for editorial typography.
func drawText(
    _ string: String,
    in rect: NSRect,
    size: CGFloat,
    fontName: String,
    color hex: Int,
    kern: CGFloat = 0,
    lineHeightMultiple: CGFloat = 1.08,
    alignment: NSTextAlignment = .left
) {
    let style = NSMutableParagraphStyle()
    style.lineHeightMultiple = lineHeightMultiple
    style.alignment = alignment
    let font = NSFont(name: fontName, size: size) ?? NSFont.systemFont(ofSize: size)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: ink(hex),
        .kern: kern,
        .paragraphStyle: style,
    ]
    NSAttributedString(string: string, attributes: attrs).draw(in: rect)
}

/// Draws the folded Duo cutout with a realistic, layered tabletop shadow:
/// 1) Soft ambient desk shadow behind the upright/folded silhouette
/// 2) Grounded elliptical contact shadow directly beneath the resting base
func drawFoldedDuo(_ cutout: CGImage, in targetRect: NSRect, ctx: CGContext) {
    let nsCutout = NSImage(cgImage: cutout, size: targetRect.size)

    // Layer 1: Wide, soft ambient desk shadow cast slightly below the resting lower half
    let contactCenterX = targetRect.midX
    let contactBaseY = targetRect.minY + targetRect.height * 0.018

    // Soft ambient pool underneath the resting deck
    ctx.saveGState()
    let poolW = targetRect.width * 0.94
    let poolH = targetRect.height * 0.075
    let poolRect = CGRect(
        x: contactCenterX - poolW / 2,
        y: contactBaseY - poolH * 0.42,
        width: poolW,
        height: poolH
    )
    ctx.setFillColor(ink(0x233038, alpha: 0.0).cgColor)
    let poolShadow = NSShadow()
    poolShadow.shadowColor = ink(0x233038, alpha: 0.16)
    poolShadow.shadowBlurRadius = targetRect.width * 0.055
    poolShadow.shadowOffset = NSSize(width: 0, height: -targetRect.height * 0.014)
    poolShadow.set()
    ink(0x233038, alpha: 0.12).setFill()
    NSBezierPath(ovalIn: poolRect).fill()
    ctx.restoreGState()

    // Tighter contact shadow directly hugging the bottom bezel edge
    ctx.saveGState()
    let tightW = targetRect.width * 0.84
    let tightH = targetRect.height * 0.024
    let tightRect = CGRect(
        x: contactCenterX - tightW / 2,
        y: contactBaseY - tightH * 0.30,
        width: tightW,
        height: tightH
    )
    let tightShadow = NSShadow()
    tightShadow.shadowColor = ink(0x1b262c, alpha: 0.24)
    tightShadow.shadowBlurRadius = targetRect.width * 0.018
    tightShadow.shadowOffset = NSSize(width: 0, height: -targetRect.height * 0.004)
    tightShadow.set()
    ink(0x1b262c, alpha: 0.18).setFill()
    NSBezierPath(ovalIn: tightRect).fill()
    ctx.restoreGState()

    // Layer 2: Subtle directional silhouette shadow from the folded chassis
    ctx.saveGState()
    let bodyShadow = NSShadow()
    bodyShadow.shadowColor = ink(0x233038, alpha: 0.15)
    bodyShadow.shadowBlurRadius = targetRect.width * 0.042
    bodyShadow.shadowOffset = NSSize(width: 0, height: -targetRect.height * 0.016)
    bodyShadow.set()
    nsCutout.draw(in: targetRect, from: .zero, operation: .sourceOver, fraction: 1.0)
    ctx.restoreGState()
}

func makeCanvas(_ width: Int, _ height: Int, to path: URL, draw: (CGFloat, CGFloat, CGContext) -> Void) throws {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: width * 4, space: cs,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    ctx.interpolationQuality = .high
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    fillWarmPaper(in: NSRect(x: 0, y: 0, width: width, height: height))
    draw(CGFloat(width), CGFloat(height), ctx)
    NSGraphicsContext.restoreGraphicsState()
    try savePNG(ctx.makeImage()!, to: path)
}

// 1. Extract & save clean transparent cutout
let (cutout, cropRect) = try extractCleanCutout(from: sourceURL)
let cutoutPath = marketingDir.appendingPathComponent("duo-tabletop-cutout.png")
try savePNG(cutout, to: cutoutPath)
let deviceAspect = CGFloat(cutout.width) / CGFloat(cutout.height)
print("Extracted cutout: \(cutout.width)x\(cutout.height) (cropped from \(cropRect)) -> \(cutoutPath.lastPathComponent)")

// 2. Portrait / Store-card style (2007x2853 — matches ios/Release/1.0/store-upload/en/duo-tabletop/01-mochi-focus.png)
try makeCanvas(2007, 2853, to: marketingDir.appendingPathComponent("duo-tabletop-card.png")) { w, h, ctx in
    let margin = w * 0.058
    let headerH = h * 0.175
    let copyW = w - margin * 2

    drawText(
        "TICK & KIN",
        in: NSRect(x: margin, y: h - headerH * 0.27, width: copyW, height: headerH * 0.16),
        size: headerH * 0.082,
        fontName: "Manrope-Bold",
        color: 0x293e4a,
        kern: 2.8
    )
    drawText(
        "A new angle on focus.",
        in: NSRect(x: margin, y: h - headerH * 0.69, width: copyW, height: headerH * 0.42),
        size: min(w * 0.056, headerH * 0.275),
        fontName: "Georgia",
        color: 0x293e4a
    )
    drawText(
        "Fold iPhone Duo into a desk companion. Mochi sits right above the hinge.",
        in: NSRect(x: margin, y: h - headerH * 0.91, width: copyW, height: headerH * 0.22),
        size: min(w * 0.0235, headerH * 0.115),
        fontName: "Manrope-Bold",
        color: 0x52676b
    )

    let maxDeviceW = w - margin * 2.1
    let maxDeviceH = h - headerH - margin * 1.35
    let drawW = min(maxDeviceW, maxDeviceH * deviceAspect)
    let drawH = drawW / deviceAspect
    let deviceRect = NSRect(
        x: (w - drawW) / 2,
        y: margin * 0.85 + (maxDeviceH - drawH) * 0.45,
        width: drawW,
        height: drawH
    )
    drawFoldedDuo(cutout, in: deviceRect, ctx: ctx)
}

// 3. Wide launch / feature banner (2400x1200) & OpenGraph social preview (1200x630)
for (name, cw, ch) in [("duo-tabletop-header", 2400, 1200), ("duo-tabletop-social", 1200, 630)] {
    try makeCanvas(cw, ch, to: marketingDir.appendingPathComponent("\(name).png")) { w, h, ctx in
        let margin = w * 0.058
        let copyW = w * 0.50
        let top = h - margin * 0.90

        drawText(
            "TICK & KIN",
            in: NSRect(x: margin, y: top - h * 0.055, width: copyW, height: h * 0.05),
            size: h * 0.030,
            fontName: "Manrope-Bold",
            color: 0x293e4a,
            kern: h * 0.0025
        )
        drawText(
            "A new angle\non focus.",
            in: NSRect(x: margin, y: top - h * 0.415, width: copyW, height: h * 0.34),
            size: h * 0.112,
            fontName: "Georgia",
            color: 0x293e4a,
            lineHeightMultiple: 1.04
        )
        drawText(
            "Fold iPhone Duo into a cozy desk companion.",
            in: NSRect(x: margin, y: top - h * 0.50, width: copyW, height: h * 0.065),
            size: h * 0.032,
            fontName: "Manrope-Bold",
            color: 0x52676b
        )
        drawText(
            "Companion above the hinge. Flip clock below.\nFree timer + three companions. No subscription.",
            in: NSRect(x: margin, y: h * 0.125, width: copyW, height: h * 0.12),
            size: h * 0.0255,
            fontName: "Manrope-Bold",
            color: 0x52676b,
            lineHeightMultiple: 1.38
        )

        let drawH = h * 0.865
        let drawW = drawH * deviceAspect
        let rightColumnCenter = w * 0.745
        let deviceRect = NSRect(
            x: rightColumnCenter - drawW / 2,
            y: h * 0.072,
            width: drawW,
            height: drawH
        )
        drawFoldedDuo(cutout, in: deviceRect, ctx: ctx)
    }
}

// 4. Square social card (1080x1080 — matches ios/Release/1.0/marketing/launch-square.png)
try makeCanvas(1080, 1080, to: marketingDir.appendingPathComponent("duo-tabletop-square.png")) { w, h, ctx in
    let margin = w * 0.062
    let copyW = w - margin * 2
    let top = h - margin * 0.86

    drawText(
        "TICK & KIN",
        in: NSRect(x: margin, y: top - h * 0.045, width: copyW, height: h * 0.04),
        size: h * 0.024,
        fontName: "Manrope-Bold",
        color: 0x293e4a,
        kern: 2.2
    )
    drawText(
        "A new angle on focus.",
        in: NSRect(x: margin, y: top - h * 0.172, width: copyW, height: h * 0.12),
        size: h * 0.072,
        fontName: "Georgia",
        color: 0x293e4a
    )
    drawText(
        "Fold iPhone Duo into a cozy desk companion.",
        in: NSRect(x: margin, y: top - h * 0.232, width: copyW, height: h * 0.05),
        size: h * 0.025,
        fontName: "Manrope-Bold",
        color: 0x52676b
    )

    let drawH = h * 0.635
    let drawW = drawH * deviceAspect
    let deviceRect = NSRect(
        x: (w - drawW) / 2,
        y: h * 0.056,
        width: drawW,
        height: drawH
    )
    drawFoldedDuo(cutout, in: deviceRect, ctx: ctx)
}

print("Generated duo-tabletop-card.png, duo-tabletop-header.png, duo-tabletop-social.png, duo-tabletop-square.png, and duo-tabletop-cutout.png in marketing/.")
