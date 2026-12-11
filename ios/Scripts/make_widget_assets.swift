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
    let frameHeight = fullImage.height
    guard let frame0 = fullImage.cropping(to: CGRect(x: 0, y: 0, width: frameWidth, height: frameHeight)),
          let frame1 = fullImage.cropping(to: CGRect(x: frameWidth, y: 0, width: frameWidth, height: frameHeight)),
          let scan0 = scanAlpha(frame0),
          let scan1 = scanAlpha(frame1) else {
        fputs("Failed scanning sprite frames for \(name)\n", stderr)
        exit(1)
    }

    // Union alpha bounding box across idle + happy keeps seat & scale locked between poses.
    let minX = min(scan0.minX, scan1.minX)
    let maxX = max(scan0.maxX, scan1.maxX)
    let minY = min(scan0.minY, scan1.minY)
    let maxY = max(scan0.maxY, scan1.maxY)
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

    // Render full-body seated portraits for both idle (frame 0) and happy (frame 1).
    let poses: [(suffix: String, image: CGImage)] = [("", frame0), ("-happy", frame1)]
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

    // Compute upper-body (head/face) horizontal bounds from frame 0's top 48% so tails/limbs
    // never pull the circular avatar crop off-center.
    let headScanBottom = min(frameHeight - 1, scan0.minY + Int(Double(scan0.maxY - scan0.minY) * 0.48))
    var headMinX = frameWidth, headMaxX = 0
    for y in scan0.minY...headScanBottom {
        let row = y * scan0.width * 4
        for x in scan0.minX...scan0.maxX {
            if scan0.pixels[row + x * 4 + 3] > 24 {
                if x < headMinX { headMinX = x }
                if x > headMaxX { headMaxX = x }
            }
        }
    }
    if headMaxX <= headMinX { headMinX = minX; headMaxX = maxX }
    let headWidth = headMaxX - headMinX + 1
    let headCenterX = CGFloat(headMinX + headMaxX) / 2.0
    // Square bust crop wide enough to include ears/hat/scarf cleanly with slight headroom.
    let bustSide = max(CGFloat(headWidth) * 1.18, CGFloat(rawH) * 0.54)
    let bustTopMargin = bustSide * 0.06
    let bustOriginY = max(0, CGFloat(minY) - bustTopMargin)
    let bustOriginX = max(0, min(CGFloat(frameWidth) - bustSide, headCenterX - bustSide / 2.0))
    let bustRect = CGRect(
        x: bustOriginX.rounded(.down),
        y: bustOriginY.rounded(.down),
        width: min(bustSide, CGFloat(frameWidth) - bustOriginX).rounded(.down),
        height: min(bustSide, CGFloat(frameHeight) - bustOriginY).rounded(.down)
    )

    for pose in poses {
        guard let cropped = pose.image.cropping(to: bustRect),
              let outCtx = CGContext(
                data: nil,
                width: avatarTargetSize,
                height: avatarTargetSize,
                bitsPerComponent: 8,
                bytesPerRow: avatarTargetSize * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { exit(1) }
        outCtx.interpolationQuality = .high
        let avScale = min(CGFloat(avatarTargetSize) / CGFloat(cropped.width), CGFloat(avatarTargetSize) / CGFloat(cropped.height))
        let avW = CGFloat(cropped.width) * avScale
        let avH = CGFloat(cropped.height) * avScale
        let avX = (CGFloat(avatarTargetSize) - avW) / 2.0
        let avY = (CGFloat(avatarTargetSize) - avH) / 2.0
        outCtx.draw(cropped, in: CGRect(x: avX, y: avY, width: avW, height: avH))
        guard let outImage = outCtx.makeImage() else { exit(1) }
        try writeImageset(name: "widget-avatar-\(name)\(pose.suffix)", filename: "avatar.png", image: outImage)
    }
}

print("Generated \(companions.count * 4) widget companion assets in \(targetCatalog.path)")
