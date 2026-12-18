#!/usr/bin/env swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
let iosRoot = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let sourceCatalog = iosRoot.appendingPathComponent("Banke/Assets.xcassets")
let targetCatalog = iosRoot.appendingPathComponent("BankeWidgets/WidgetAssets.xcassets")

struct CompanionSpec {
    let name: String
    let seatY: CGFloat // Matches ShelfCharacterMetrics.seatY
}

let companions: [CompanionSpec] = [
    CompanionSpec(name: "mochi",  seatY: 0.7700),
    CompanionSpec(name: "pip",    seatY: 0.6922),
    CompanionSpec(name: "pebble", seatY: 0.7645),
    CompanionSpec(name: "jun",    seatY: 0.6871),
    CompanionSpec(name: "bean",   seatY: 0.8737),
    CompanionSpec(name: "maple",  seatY: 0.7652),
    CompanionSpec(name: "luna",   seatY: 0.7000),
    CompanionSpec(name: "atlas",  seatY: 0.9300),
    CompanionSpec(name: "wisp",   seatY: 0.7133),
    CompanionSpec(name: "nova",   seatY: 0.7192),
    CompanionSpec(name: "orbit",  seatY: 0.7369),
    CompanionSpec(name: "maris",  seatY: 0.7000),
    CompanionSpec(name: "wick",   seatY: 0.7800),
    CompanionSpec(name: "cove",   seatY: 0.7800),
    CompanionSpec(name: "comet",  seatY: 0.7342),
]

let fm = FileManager.default
try fm.createDirectory(at: targetCatalog, withIntermediateDirectories: true)
try "{\n  \"info\" : {\n    \"author\" : \"xcode\",\n    \"version\" : 1\n  }\n}\n"
    .write(to: targetCatalog.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

let colorSpace = CGColorSpaceCreateDeviceRGB()

struct AlphaScan {
    let minX: Int
    let maxX: Int
    let minY: Int
    let maxY: Int
    let pixels: [UInt8]
    let width: Int
    let height: Int
}

func scanAlpha(_ image: CGImage) -> AlphaScan? {
    let w = image.width
    let h = image.height
    let bytesPerRow = w * 4
    var pixels = [UInt8](repeating: 0, count: bytesPerRow * h)
    guard let ctx = CGContext(
        data: &pixels,
        width: w,
        height: h,
        bitsPerComponent: 8,
        bytesPerRow: bytesPerRow,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

    var minX = w, maxX = 0, minY = h, maxY = 0
    for y in 0..<h {
        let row = y * bytesPerRow
        for x in 0..<w {
            if pixels[row + x * 4 + 3] > 18 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
    }
    guard maxX > minX, maxY > minY else { return nil }
    return AlphaScan(minX: minX, maxX: maxX, minY: minY, maxY: maxY, pixels: pixels, width: w, height: h)
}

func writeImageset(name: String, filename: String, image: CGImage) throws {
    let imageset = targetCatalog.appendingPathComponent("\(name).imageset")
    try fm.createDirectory(at: imageset, withIntermediateDirectories: true)
    let pngURL = imageset.appendingPathComponent(filename)
    guard let dest = CGImageDestinationCreateWithURL(pngURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        exit(1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { exit(1) }

    let contents = """
    {
      "images" : [
        {
          "filename" : "\(filename)",
          "idiom" : "universal"
        }
      ],
      "info" : {
        "author" : "xcode",
        "version" : 1
      }
    }
    """
    try contents.write(to: imageset.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
}

let portraitTargetSize = 240
let avatarTargetSize = 128

print("// Calibrated widgetSeatFromBottom values:")
for spec in companions {
    let name = spec.name
    let sourceURL = sourceCatalog
        .appendingPathComponent("duo-sprite-\(name).imageset")
        .appendingPathComponent("poses.png")
    guard let src = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
          let fullImage = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fputs("Missing source image: \(sourceURL.path)\n", stderr)
        exit(1)
    }

    let frameWidth = fullImage.width / 2
    let frameHeight = fullImage.height / 2
    let suffixes = ["", "-focus", "-rest", "-happy"]
    let poses = suffixes.enumerated().map { index, suffix in
        let cell = CGRect(x: index % 2 * frameWidth, y: index / 2 * frameHeight,
                          width: frameWidth, height: frameHeight)
        guard let image = fullImage.cropping(to: cell), let scan = scanAlpha(image) else {
            fatalError("Empty sprite: \(name)\(suffix)")
        }
        return (suffix: suffix, image: image, scan: scan)
    }
    // One shared crop keeps the seat and scale fixed through every transition.
    let minX = poses.map { $0.scan.minX }.min()!
    let maxX = poses.map { $0.scan.maxX }.max()!
    let minY = poses.map { $0.scan.minY }.min()!
    let maxY = poses.map { $0.scan.maxY }.max()!
    let rawW = maxX - minX + 1
    let rawH = maxY - minY + 1

    let pad = max(4, Int(Double(max(rawW, rawH)) * 0.03))
    let cropX = max(0, minX - pad)
    let cropY = max(0, minY - pad)
    let cropW = min(frameWidth - cropX, rawW + pad * 2)
    let cropH = min(frameHeight - cropY, rawH + pad * 2)

    let inset: CGFloat = 8
    let avail = CGFloat(portraitTargetSize) - inset * 2
    let scale = min(avail / CGFloat(cropW), avail / CGFloat(cropH))
    let drawW = CGFloat(cropW) * scale
    let drawH = CGFloat(cropH) * scale
    let drawX = (CGFloat(portraitTargetSize) - drawW) / 2.0
    let drawY: CGFloat = inset * 0.5

    // Exact seat Y from bottom of the 240x240 portrait (in 0...1 fraction).
    let seatPxInFrame = spec.seatY * CGFloat(frameHeight)
    let seatDistFromCropBottom = CGFloat(cropY + cropH) - seatPxInFrame
    let seatYFromOutBottom = drawY + seatDistFromCropBottom * scale
    let seatFraction = max(0.02, min(0.5, seatYFromOutBottom / CGFloat(portraitTargetSize)))
    print(String(format: "case .%@: %.4f", name, seatFraction))

    for pose in poses {
        guard let cropped = pose.image.cropping(to: CGRect(x: cropX, y: cropY, width: cropW, height: cropH)),
              let outCtx = CGContext(
                data: nil,
                width: portraitTargetSize,
                height: portraitTargetSize,
                bitsPerComponent: 8,
                bytesPerRow: portraitTargetSize * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { exit(1) }
        outCtx.interpolationQuality = .high
        outCtx.draw(cropped, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))
        guard let outImage = outCtx.makeImage() else { exit(1) }
        try writeImageset(name: "widget-\(name)\(pose.suffix)", filename: "portrait.png", image: outImage)
    }

    // Fit the upper silhouette of every pose inside the circular widget mask.
    // Center on the head rather than the full silhouette (which includes tails).
    let headBottom = minY + Int(Double(rawH) * 0.44)
    var headMinX = frameWidth, headMaxX = 0
    for pose in poses {
        for y in minY...headBottom {
            for x in minX...maxX where pose.scan.pixels[(y * frameWidth + x) * 4 + 3] > 24 {
                headMinX = min(headMinX, x)
                headMaxX = max(headMaxX, x)
            }
        }
    }
    let centerX = CGFloat(headMinX + headMaxX + 1) / 2
    let centerY = CGFloat(minY) + CGFloat(rawH) * 0.32
    var radius: CGFloat = 1
    for pose in poses {
        for y in minY...headBottom {
            for x in headMinX...headMaxX where pose.scan.pixels[(y * frameWidth + x) * 4 + 3] > 24 {
                radius = max(radius, hypot(CGFloat(x) + 0.5 - centerX, CGFloat(y) + 0.5 - centerY))
            }
        }
    }
    let half = CGFloat(avatarTargetSize) / 2
    let avatarScale = (half - 4) / radius
    let avatarFrame = CGRect(x: half - centerX * avatarScale,
                             y: half - (CGFloat(frameHeight) - centerY) * avatarScale,
                             width: CGFloat(frameWidth) * avatarScale,
                             height: CGFloat(frameHeight) * avatarScale)
    for pose in poses {
        guard let outCtx = CGContext(data: nil, width: avatarTargetSize, height: avatarTargetSize,
            bitsPerComponent: 8, bytesPerRow: avatarTargetSize * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }
        outCtx.interpolationQuality = .high
        outCtx.draw(pose.image, in: avatarFrame)
        guard let outImage = outCtx.makeImage() else { exit(1) }
        try writeImageset(name: "widget-avatar-\(name)\(pose.suffix)", filename: "avatar.png", image: outImage)
    }
}

print("Generated \(companions.count * 8) widget companion assets in \(targetCatalog.path)")
