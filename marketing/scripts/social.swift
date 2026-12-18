// Run from marketing/: swift scripts/social.swift
// Composes the 1200x630 Open Graph / Twitter social card from the bundled studio header WebP.
import AppKit

let width = 1200
let height = 630

guard let sourceImage = NSImage(contentsOfFile: "public/art/studio-header.webp"),
      let sourceCG = sourceImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("Missing public/art/studio-header.webp")
}

let srcW = sourceCG.width
let srcH = sourceCG.height
let drawnH = Int((Double(width) * Double(srcH) / Double(srcW)).rounded()) // 515
let padBottom = (height - drawnH) / 2
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

let ctx = CGContext(
    data: nil,
    width: width,
    height: height,
    bitsPerComponent: 8,
    bytesPerRow: width * 4,
    space: srgb,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!
ctx.interpolationQuality = .high

// Sample top and bottom edge strips down to a smooth horizontal gradient (eliminates paper-grain streaking).
func smoothEdgeBand(y: Int, bandHeight: Int) -> CGImage {
    let strip = sourceCG.cropping(to: CGRect(x: 0, y: y, width: srcW, height: bandHeight))!
    let smoothW = 48
    let smoothCtx = CGContext(
        data: nil,
        width: smoothW,
        height: 1,
        bitsPerComponent: 8,
        bytesPerRow: smoothW * 4,
        space: srgb,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    smoothCtx.interpolationQuality = .high
    smoothCtx.draw(strip, in: CGRect(x: 0, y: 0, width: smoothW, height: 1))
    return smoothCtx.makeImage()!
}

// CGImage cropping uses top-left origin; CGContext drawing uses bottom-left origin.
// Fill full top and bottom halves so feathered edges always blend over solid matching tones.
let topBand = smoothEdgeBand(y: 0, bandHeight: 12)
let bottomBand = smoothEdgeBand(y: srcH - 12, bandHeight: 12)

ctx.draw(bottomBand, in: CGRect(x: 0, y: 0, width: width, height: height / 2))
ctx.draw(topBand, in: CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))

// Feather the top and bottom 24px of the studio header with an explicit alpha mask.
let maskCtx = CGContext(
    data: nil,
    width: width,
    height: drawnH,
    bitsPerComponent: 8,
    bytesPerRow: width,
    space: CGColorSpaceCreateDeviceGray(),
    bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
)!
let fade = 24.0 / Double(drawnH)
let maskGrad = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [
        CGColor(red: 0, green: 0, blue: 0, alpha: 0.0),
        CGColor(red: 0, green: 0, blue: 0, alpha: 1.0),
        CGColor(red: 0, green: 0, blue: 0, alpha: 1.0),
        CGColor(red: 0, green: 0, blue: 0, alpha: 0.0),
    ] as CFArray,
    locations: [0.0, fade, 1.0 - fade, 1.0]
)!
maskCtx.drawLinearGradient(
    maskGrad,
    start: CGPoint(x: 0, y: 0),
    end: CGPoint(x: 0, y: drawnH),
    options: []
)
let featherMask = maskCtx.makeImage()!

let targetRect = CGRect(x: 0, y: padBottom, width: width, height: drawnH)
ctx.saveGState()
ctx.clip(to: targetRect, mask: featherMask)
ctx.draw(sourceCG, in: targetRect)
ctx.restoreGState()

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "public/social.png"))
