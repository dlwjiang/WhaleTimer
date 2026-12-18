// From the repository root, compile with ios/Banke/Core/*.swift and run on macOS.
import AppKit
import CoreText

private let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let release = root.appendingPathComponent("ios/Release/1.2.0")
private let catalog = root.appendingPathComponent("ios/Banke/Assets.xcassets")
private let cream = 0xfff3dc, ink = 0x163b42, rust = 0x9a4629

private func color(_ value: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(value >> 16)/255, green: CGFloat(value >> 8 & 255)/255,
            blue: CGFloat(value & 255)/255, alpha: 1)
}

private func canvas(_ file: String, _ w: Int, _ h: Int, draw: (CGFloat, CGFloat) -> Void) throws {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    ctx.interpolationQuality = .high
    color(cream).setFill()
    CGRect(x: 0, y: 0, width: w, height: h).fill()
    draw(CGFloat(w), CGFloat(h))
    NSGraphicsContext.restoreGraphicsState()
    let url = release.appendingPathComponent(file + ".png")
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let bitmap = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
}

private func label(_ text: String, x: CGFloat, midY: CGFloat, size: CGFloat,
                   serif: Bool = false, tint: Int = ink, centered: Bool = false) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont(name: serif ? "Georgia" : "Manrope-Bold", size: size)!,
        .foregroundColor: color(tint)
    ]
    let bounds = (text as NSString).size(withAttributes: attributes)
    let left = centered ? x - bounds.width / 2 : x
    precondition(left >= 0 && midY >= bounds.height / 2, text)
    (text as NSString).draw(at: CGPoint(x: left, y: midY - bounds.height / 2), withAttributes: attributes)
}

private func asset(_ name: String, _ file: String) -> CGImage {
    NSImage(contentsOf: catalog.appendingPathComponent("\(name).imageset/\(file).png"))!
        .cgImage(forProposedRect: nil, context: nil, hints: nil)!
}

private func brand(_ x: CGFloat, _ midY: CGFloat, _ size: CGFloat) {
    let logoSize = size * 1.9
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.draw(asset("brand-hourglass", "image"), in: CGRect(x: x, y: midY-logoSize/2, width: logoSize, height: logoSize))
    label("TICK & KIN", x: x + logoSize * 1.18, midY: midY, size: size)
}

// Use the same room landmarks, transparent idle cells and cast proportions as the timer.
private func scene(_ pack: CompanionPack, _ box: CGRect, radius: CGFloat = 0) {
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius).addClip()
    let room = pack.companions[0].duoRoom
    let w = box.width, h = box.height
    let seat = box.minY + h * 0.285
    // In wide harbor crops, give the lighthouse space to the left of Maris's hat.
    let paintingHeight = max(w / 1.5, h * 0.715 / room.perchFraction, h * 0.285 / (1-room.perchFraction),
                             pack == .dawnPatrol ? h * 1.205 : 0)
    let centered = box.midX - paintingHeight * 0.75
    let left = pack == .dawnPatrol
        ? max(box.maxX - paintingHeight * 1.5, box.minX + w * 0.09 - paintingHeight * 0.4)
        : centered
    ctx.draw(asset(room.asset,"room"), in: CGRect(x: left,
        y: seat - paintingHeight*(1-room.perchFraction), width: paintingHeight*1.5, height: paintingHeight))
    for (i, companion) in pack.companions.enumerated() {
        let sheet = asset(companion.duoSprite, "poses")
        let idle = sheet.cropping(to: CGRect(x: 0, y: 0, width: sheet.width/2, height: sheet.height/2))!
        let metrics = ShelfCharacterMetrics(companion)
        let bounds = DeviceRoomSprite.unionBounds(companion)
        let scale = min(h*0.80, w*0.49) * metrics.comfortableHeight / 520
        let cx = box.minX + w * [0.205, 0.50, 0.795][i]
        ctx.draw(idle, in: CGRect(x: cx - 1.5*scale*bounds.midX, y: seat - scale*(1-metrics.seatY),
            width: 1.5*scale, height: scale))
    }
    ctx.restoreGState()
}

@main struct RefreshMarketing {
    static func main() throws {
        CTFontManagerRegisterFontsForURL(root.appendingPathComponent("ios/Banke/Fonts/Manrope-Bold.ttf") as CFURL, .process, nil)
        for (name, w, h) in [("social-preview",1200,630),("launch-header",2400,1200),
                             ("app-store-header",3840,1646),("app-store-search",3840,2560)] {
            try canvas("marketing/" + name, w, h) { width, height in
                let x = width * 0.05
                let unit = min(width * 0.054, height * 0.11)
                scene(.dawnPatrol, CGRect(x: width*0.43, y: 0, width: width*0.57, height: height))
                brand(x, height*0.83, unit*0.32)
                label("Meet", x: x, midY: height*0.62, size: unit, serif: true)
                label("Dawn Patrol", x: x, midY: height*0.62-unit*1.08, size: unit, serif: true)
                label("A new companion pack", x: x, midY: height*0.235, size: unit*0.39, tint: rust)
                label("for your focus timer.", x: x, midY: height*0.235-unit*0.56, size: unit*0.39, tint: rust)
            }
        }
        try canvas("marketing/launch-square",1080,1080) { w, h in
            scene(.dawnPatrol, CGRect(x: 0, y: h*0.32, width: w, height: h*0.68))
            brand(68, 268, 28)
            label("Meet Dawn Patrol", x: 68, midY: 167, size: 100, serif: true)
            label("Maris, Wick and Cove  ·  Optional companion pack", x: 70, midY: 66, size: 36, tint: rust)
        }
        try canvas("marketing/four-pack-collection",1080,1350) { w, h in
            brand(45, 1273, 27)
            label("Four-Pack Collection", x: 43, midY: 1173, size: 87, serif: true)
            for (i, pack) in CompanionPack.collectionPacks.enumerated() {
                let x = CGFloat(i%2)*506+44, y = 699-CGFloat(i/2)*460
                scene(pack, CGRect(x: x, y: y, width: 486, height: 355), radius: 26)
                label(pack.title, x: x+243, midY: y-42, size: 33, centered: true)
            }
            label("12 companions   ·   One-time purchase", x: w/2, midY: 79, size: 39, tint: rust, centered: true)
        }
        let cards = [
            ("01-mochi-focus","Make room for focus.", "Start with a free timer and three companions.", 0xffefd7),
            ("02-pip-focus","Study with Pip.", "A little company for your next chapter.", 0xfce2bd),
            ("04-your-rhythm","Find your rhythm.", "Try a one-minute session or set your own pace.", 0xeff0dc),
            ("06-luna-focus","Study under the stars.", "Luna is part of the optional Moonlight Academy pack.", 0xf1e6fa),
            ("07-dawn-patrol","Meet Dawn Patrol.", "Join Maris by the harbor in this optional pack.", 0xffe1cc)
        ]
        for (file, title, detail, paper) in cards {
            let source = root.appendingPathComponent("ios/Release/1.1.0/screenshots/iphone/\(file).png")
            let shot = NSImage(contentsOf: source)!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
            try canvas("store-upload/en/iphone/\(file)", shot.width, shot.height) { w, h in
                let ctx = NSGraphicsContext.current!.cgContext
                NSGradient(starting: color(paper), ending: color(cream))!.draw(in: CGRect(x: 0, y: 0, width: w, height: h), angle: 90)
                label(title, x: w/2, midY: h-145, size: 95, serif: true, centered: true)
                label(detail, x: w/2, midY: h-269, size: 38, centered: true)
                let r = CGRect(x: w*0.09, y: 90, width: w*0.82, height: h*0.82)
                let path = NSBezierPath(roundedRect: r, xRadius: 60, yRadius: 60)
                ctx.saveGState()
                ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 42, color: color(ink).withAlphaComponent(0.22).cgColor)
                color(cream).setFill()
                path.fill()
                ctx.restoreGState()
                path.addClip()
                ctx.draw(shot, in: r)
            }
        }
    }
}
