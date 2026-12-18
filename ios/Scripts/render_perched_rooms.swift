import AppKit

@main struct Review {
    static func main() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let output = root.appendingPathComponent("ios/Verification/PerchedRooms")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let formats: [(String, CGSize, CGFloat)] = [("phone", CGSize(width: 393, height: 852), 120),
            ("phone-landscape", CGSize(width: 852, height: 393), 90),
            ("ipad-portrait", CGSize(width: 1024, height: 1366), 110),
            ("ipad-landscape", CGSize(width: 1366, height: 1024), 110)]
        let representatives: [Companion] = [.mochi, .pip, .pebble, .jun, .luna, .nova, .maris]
        for (name, size, top) in formats {
            let scale = 320 / size.width
            let tileH = Int(size.height * scale)
            let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 320 * representatives.count, pixelsHigh: tileH,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            let ctx = NSGraphicsContext.current!.cgContext
            ctx.translateBy(x: 0, y: CGFloat(tileH)); ctx.scaleBy(x: scale, y: -scale)
            for (i, companion) in representatives.enumerated() {
                ctx.saveGState(); ctx.translateBy(x: CGFloat(i) * size.width, y: 0)
                ctx.clip(to: CGRect(origin: .zero, size: size))
                let format = DeviceRoomFormat.resolve(size: size, isPad: name.hasPrefix("ipad"))
                let ledge = max(top + 72, size.height * (format.isLandscape ? 0.65 : 0.46))
                let center = size.width * (format.isLandscape ? 0.23 : 0.5)
                let room = companion.duoRoom
                let frame = format.imageFrame(size: size, ledgeY: ledge, room: room, characterX: center)
                let source = NSImage(contentsOf: root.appendingPathComponent("ios/Banke/Assets.xcassets/\(room.asset).imageset/room.png"))!
                var rect = CGRect(origin: .zero, size: source.size)
                let cg = source.cgImage(forProposedRect: &rect, context: nil, hints: nil)!
                func draw(_ image: CGImage, _ rect: CGRect) {
                    ctx.saveGState(); ctx.translateBy(x: rect.minX, y: rect.maxY); ctx.scaleBy(x: 1, y: -1)
                    ctx.draw(image, in: CGRect(origin: .zero, size: rect.size)); ctx.restoreGState()
                }
                let colors: [DuoRoom: Int] = [.window: 0xfaecda, .study: 0xffe3b9,
                    .river: 0xfce8d2, .cafe: 0xffe0bc, .academy: 0xf6e0dc, .orbit: 0xfce5c6, .harbor: 0xffe6ca]
                let color = colors[room]!
                ctx.setFillColor(NSColor(srgbRed: CGFloat((color >> 16) & 255) / 255,
                    green: CGFloat((color >> 8) & 255) / 255, blue: CGFloat(color & 255) / 255, alpha: 1).cgColor)
                ctx.fill(CGRect(origin: .zero, size: size))
                let paper = NSImage(contentsOf: root.appendingPathComponent("ios/Banke/Assets.xcassets/paper-texture.imageset/image.png"))!
                var paperRect = CGRect(origin: .zero, size: paper.size)
                let paperCG = paper.cgImage(forProposedRect: &paperRect, context: nil, hints: nil)!
                let paperScale = max(size.width / paper.size.width, size.height / paper.size.height)
                let paperSize = CGSize(width: paper.size.width * paperScale, height: paper.size.height * paperScale)
                ctx.saveGState(); ctx.setBlendMode(.luminosity); ctx.setAlpha(0.18)
                draw(paperCG, CGRect(x: (size.width - paperSize.width) / 2,
                    y: (size.height - paperSize.height) / 2, width: paperSize.width, height: paperSize.height))
                ctx.restoreGState()
                // Same source/frame as runtime; show the lower transition with 40 alpha bands.
                let solidHeight = CGFloat(cg.height) * 0.9
                draw(cg.cropping(to: CGRect(x: 0, y: 0, width: CGFloat(cg.width), height: solidHeight))!,
                     CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height * 0.9))
                for band in 0..<40 {
                    let y = 0.9 + CGFloat(band) / 400
                    ctx.setAlpha(1 - CGFloat(band) / 40)
                    let slice = cg.cropping(to: CGRect(x: 0, y: CGFloat(cg.height) * y, width: CGFloat(cg.width), height: CGFloat(cg.height) / 400 + 1))!
                    draw(slice, CGRect(x: frame.minX, y: frame.minY + frame.height * y, width: frame.width, height: frame.height / 400 + 1))
                }
                ctx.setAlpha(1)
                let feet = max(top + 100, size.height * (format.isLandscape ? 0.77 : 0.54)) + min(20, size.height * 0.025)
                let width = format.isLandscape ? size.width * 0.46 : min(760, size.width)
                let height = format.isLandscape ? size.height - 24 - top : feet - top + 12
                var spriteFrame = CompanionArtworkLayout.perched(y: ledge - top)
                    .frame(companion: companion, width: width, height: height, viewport: size)
                spriteFrame.origin.x += center - width / 2; spriteFrame.origin.y += top
                let sprite = NSImage(contentsOf: root.appendingPathComponent("ios/Banke/Assets.xcassets/\(companion.duoSprite).imageset/poses.png"))!
                var spriteRect = CGRect(origin: .zero, size: sprite.size)
                let sheet = sprite.cgImage(forProposedRect: &spriteRect, context: nil, hints: nil)!
                draw(sheet.cropping(to: CGRect(x: 0, y: 0, width: sheet.width / 2, height: sheet.height / 2))!, spriteFrame)
                ctx.restoreGState()
            }
            NSGraphicsContext.restoreGraphicsState()
            try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent("\(name).png"))
        }
        try renderPoses(root: root, output: output)
        try renderHinge(root: root, output: output)
    }

    static func renderHinge(root: URL, output: URL) throws {
        let size = CGSize(width: 669, height: 951)
        let layout = TabletopSceneLayout(size: size, division: CGRect(x: 0, y: 471.5, width: 669, height: 8))
        let rows = (Companion.allCases.count + 2) / 3
        let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2007, pixelsHigh: rows * 600,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: canvas)!.cgContext
        ctx.interpolationQuality = .high
        for (i, companion) in Companion.allCases.enumerated() {
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(i % 3) * size.width, y: CGFloat(rows - i / 3 - 1) * 600)
            ctx.clip(to: CGRect(x: 0, y: 0, width: size.width, height: 600))
            let frame = CompanionArtworkLayout.seated(hingeY: layout.hingeY)
                .frame(companion: companion, width: size.width, height: layout.sceneHeight, viewport: size, minimumY: 120)
            let room = companion.duoRoom.hingeFrame(width: size.width, hingeY: layout.hingeY)
            func draw(_ asset: String, file: String, in rect: CGRect, idle: Bool = false) throws {
                let url = root.appendingPathComponent("ios/Banke/Assets.xcassets/\(asset).imageset/\(file).png")
                guard let image = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
                else { throw CocoaError(.fileReadCorruptFile) }
                let cell = CGRect(x: 0, y: 0, width: image.width / 2, height: image.height / 2)
                ctx.draw(idle ? image.cropping(to: cell)! : image,
                         in: CGRect(x: rect.minX, y: 600 - rect.maxY, width: rect.width, height: rect.height))
            }
            try draw(companion.duoRoom.asset, file: "room", in: room)
            try draw(companion.duoSprite, file: "poses", in: frame, idle: true)
            ctx.setStrokeColor(NSColor.systemPink.cgColor)
            ctx.setLineWidth(3)
            ctx.setLineDash(phase: 0, lengths: [12, 9])
            ctx.move(to: CGPoint(x: 0, y: 600 - layout.hingeY))
            ctx.addLine(to: CGPoint(x: size.width, y: 600 - layout.hingeY))
            ctx.strokePath()
            ctx.restoreGState()
        }
        try canvas.representation(using: .jpeg, properties: [.compressionFactor: 0.93])!
            .write(to: output.appendingPathComponent("duo-hinge.jpg"))
    }

    static func renderPoses(root: URL, output: URL) throws {
        let size = CGSize(width: 264, height: 240)
        let poses = CompanionPose.allCases
        let cast = Companion.allCases
        let width = Int(size.width) * poses.count
        let height = Int(size.height) * cast.count
        let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: canvas)!.cgContext
        ctx.interpolationQuality = .high
        let shelfY = size.height * 0.70
        func load(_ asset: String, _ file: String) throws -> CGImage {
            let url = root.appendingPathComponent("ios/Banke/Assets.xcassets/\(asset).imageset/\(file).png")
            guard let image = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
            else { throw CocoaError(.fileReadCorruptFile) }
            return image
        }
        for (index, companion) in cast.enumerated() {
            let room = companion.duoRoom
            let backdrop = try load(room.asset, "room")
            let sheet = try load(companion.duoSprite, "poses")
            let painting = DeviceRoomFormat.resolve(size: size, isPad: false)
                .imageFrame(size: size, ledgeY: shelfY, room: room, characterX: size.width / 2)
            let frame = DeviceRoomSprite.perchedFrame(companion: companion, width: size.width,
                height: size.height, ledgeY: shelfY, horizontalInset: 12, topInset: 8, bottomInset: 4)
            for pose in poses {
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(pose.frameIndex) * size.width,
                                y: CGFloat(cast.count - index - 1) * size.height)
                ctx.clip(to: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1))
                func draw(_ image: CGImage, in rect: CGRect) {
                    ctx.draw(image, in: CGRect(x: rect.minX, y: size.height - rect.maxY,
                                              width: rect.width, height: rect.height))
                }
                draw(backdrop, in: painting)
                let cell = CGRect(x: pose.frameIndex % 2 * sheet.width / 2,
                                  y: pose.frameIndex / 2 * sheet.height / 2,
                                  width: sheet.width / 2, height: sheet.height / 2)
                draw(sheet.cropping(to: cell)!, in: frame)
                ctx.restoreGState()
            }
        }
        try canvas.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent("poses.png"))
        let dawnHeight = Int(size.height) * CompanionPack.dawnPatrol.companions.count
        let dawn = canvas.cgImage!.cropping(to: CGRect(x: 0, y: height - dawnHeight, width: width, height: dawnHeight))!
        try NSBitmapImageRep(cgImage: dawn).representation(using: .png, properties: [:])!
            .write(to: output.appendingPathComponent("dawn-patrol.png"))
    }
}
