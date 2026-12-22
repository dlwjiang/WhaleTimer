import AppKit
import CoreGraphics
import CoreText
import Foundation

// =============================================================================
// VIRAL BATCH B — Videos 15–20
//   15: ADHD Phone Jail / Body Doubling (doomscroll flood -> upright Orbit clock)
//   16: Pause to Pick Your Study Buddy (ALL 15 companions rapid beat-sync!)
//   17: 7:00 AM to Midnight Desk Lighting Time-Lapse (Maris -> Mochi -> Pip -> Luna)
//   18: Indie Dev Obsessed With Details (3 real engineering flexes)
//   19: Bilingual EN / 中文 Voice Toggle (Luna speaks real English & Mandarin!)
//   20: 4-Session Pomodoro Micro-Habit Arc (Pebble: ●○○○ -> ●●●●)
// =============================================================================

private func renderViralBatchB() throws {

    // -------------------------------------------------------------------------
    // VIDEO 15: ADHD Phone Jail / Body Doubling (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "15-phone-jail-body-doubling.mp4",
        qaTimes: [1.4, 3.6, 6.4, 9.0],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-tap-soft.wav", delayMs: 350, gain: 0.7),
            .tmp("tk-tap-soft.wav", delayMs: 900, gain: 0.7),
            .tmp("tk-tap-soft.wav", delayMs: 1450, gain: 0.7),
            .tmp("tk-whoosh.wav", delayMs: 2800, gain: 0.95),
            .app("Banke/Audio/Voices/en/orbit/greeting.m4a", delayMs: 3650, gain: 1.0),
            .tmp("tk-flip-click.wav", delayMs: 4600, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 5600, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 6600, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 7600, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 8600, gain: 0.95)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.orbit)
        let wipeP = easeInOutCubic(CGFloat((t - 2.75) / 0.65))

        drawBackground(ctx, rect: full, top: 0x0e1824, bot: 0x080f18)

        // Layer B: Upright iPhone on desk stand with Orbit + Airplane Mode + live ticking flip clock!
        if wipeP > 0.02 {
            ctx.saveGState()
            let sc = lerp(0.92, 1.0, wipeP)
            ctx.translateBy(x: w / 2, y: h / 2); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -w / 2, y: -h / 2)
            ctx.setAlpha(wipeP)

            let phoneW: CGFloat = 650, phoneH: CGFloat = 1230
            let phoneRect = CGRect(x: (w - phoneW) / 2, y: 390, width: phoneW, height: phoneH)
            drawPhoneShell(ctx, outerRect: phoneRect) { screen in
                let ledgeTD = screen.height * 0.53
                drawRealRoomBackdrop(ctx, room: .orbit, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: screen.midX)
                drawRoomAtmosphere(ctx, room: .orbit, rect: screen, t: t)

                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 18, y: screen.maxY - 122, width: screen.width - 36, height: 58), companionName: "Orbit", theme: theme)

                drawRealAppCompanion(
                    ctx, .orbit, pose: .focus, canvasRect: screen,
                    logicalViewport: CGSize(width: 400, height: 820),
                    logicalStageTop: 100, logicalStageHeight: 410, logicalLedgeY: 434,
                    bobY: CGFloat(sin(t * 2.8)) * 4.5, boostFactor: 0.88
                )

                let secsElapsed = t < 4.6 ? 0 : Int(floor(t - 4.6)) + 1
                let oldS = 1500 - max(0, secsElapsed - 1)
                let newS = 1500 - secsElapsed
                let flipP: CGFloat = t < 4.6 ? 0 : CGFloat((t - floor(t - 4.6) - 4.6) / 0.42)
                let cardR = CGRect(x: screen.minX + 20, y: screen.minY + 36, width: screen.width - 40, height: 390)
                drawRealTimerCard(
                    ctx, rect: cardR, phaseLabel: "PHONE JAIL · FOCUS",
                    oldSeconds: oldS, newSeconds: newS, flipProgress: flipP,
                    progressFraction: CGFloat(min(1, 0.14 + max(0, t - 4.6) / 20.0)),
                    isRunning: true, buttonPressed: false, completedSessions: 1, theme: theme
                )

                if t >= 3.6 && t < 7.2 {
                    drawSpeechPill(ctx, text: "Phone on the stand. Hands on work.", centerX: screen.midX, centerY: screen.maxY - 166, alpha: t > 6.7 ? easeOutCubic(CGFloat((7.2 - t) / 0.5)) : 1.0)
                }
            }
            ctx.restoreGState()

            if t > 3.5 {
                ctx.saveGState(); ctx.setAlpha(easeOutCubic(CGFloat((t - 3.5) / 0.35)))
                drawAirplaneBadge(ctx, text: "Airplane mode ON · Zero distractions", centerX: w / 2, centerY: 1672, dark: true)
                ctx.restoreGState()
            }
        }

        // Layer A: Chaotic doomscroll lock-screen notifications (0..3.4s)
        if wipeP < 0.99 {
            ctx.saveGState()
            let slideY = wipeP * 260
            ctx.translateBy(x: 0, y: slideY)
            ctx.setAlpha(1 - wipeP)

            drawHookPill(ctx, text: "My phone used to wreck my focus.", centerX: w / 2, centerY: 1695, dark: true)
            drawPosturePill(ctx, text: "Now it sits on my desk like this", centerX: w / 2, centerY: 1605, dark: true)

            struct FakeNotif { let app: String; let msg: String; let time: String; let appearAt: Double }
            let notifs: [FakeNotif] = [
                FakeNotif(app: "SOCIAL FEED", msg: "You scrolled 1h 42m today", time: "now", appearAt: 0.25),
                FakeNotif(app: "GROUP CHAT", msg: "23 unread messages · \"wait did you see\"", time: "2m ago", appearAt: 0.78),
                FakeNotif(app: "SHORT VIDEO", msg: "Just one quick video before starting...", time: "5m ago", appearAt: 1.32),
                FakeNotif(app: "CALENDAR", msg: "Deadline in 2 hours (still haven't started)", time: "8m ago", appearAt: 1.85)
            ]

            for (i, n) in notifs.enumerated() {
                let p = easeOutCubic(CGFloat((t - n.appearAt) / 0.32))
                guard p > 0.01 else { continue }
                let nr = CGRect(x: 84, y: 1320 - CGFloat(i) * 188 + lerp(36, 0, p), width: w - 168, height: 152)
                ctx.saveGState()
                ctx.setAlpha(p)
                drawRoundedBox(ctx, rect: nr, radius: 30, fill: color(0x1f2533, alpha: 0.96), stroke: color(0xffffff, alpha: 0.14), lineWidth: 1.6, shadowColor: color(0x000000, alpha: 0.35), shadowBlur: 24, shadowY: -10)
                drawRoundedBox(ctx, rect: CGRect(x: nr.minX + 26, y: nr.maxY - 46, width: 12, height: 12), radius: 6, fill: color(0xff6b6b))
                drawLeftText(n.app, x: nr.minX + 48, centerY: nr.maxY - 40, font: sansFont(20, weight: .heavy), color: color(0x9aa6b8))
                drawRightText(n.time, rightX: nr.maxX - 28, centerY: nr.maxY - 40, font: sansFont(20, weight: .medium), color: color(0x7c8799))
                drawLeftText(n.msg, x: nr.minX + 26, centerY: nr.minY + 56, font: sansFont(29, weight: .bold), color: color(0xf4f7fc))
                ctx.restoreGState()
            }
            ctx.restoreGState()
        }

        if t > 7.4 {
            drawFooterCTA(ctx, title: "Turn your phone into a study clock", subtitle: "Tick & Kin · Free & offline · App Store", y: 288, alpha: easeOutCubic(CGFloat((t - 7.4) / 0.45)), dark: true)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 16: Pause to Pick Your Study Buddy — ALL 15 Companions Beat-Sync! (10.5s)
    // -------------------------------------------------------------------------
    let all15: [Companion] = Companion.allCases // exact 15 companions!
    var cues16: [AudioCue] = [
        .tmp("tk-tap-soft.wav", delayMs: 250, gain: 0.8),
        .app("Banke/Audio/Effects/play.wav", delayMs: 1450, gain: 0.6)
    ]
    for i in 0..<15 {
        cues16.append(.tmp("tk-flip-click.wav", delayMs: 1600 + i * 500, gain: 0.95))
    }
    cues16.append(.app("Banke/Audio/Effects/bell.wav", delayMs: 9200, gain: 0.6))

    try renderVideo(
        filename: "16-15-companions-1-second-beat-drop.mp4",
        qaTimes: [0.9, 2.3, 5.8, 9.6],
        durationSec: 10.5,
        audioCues: cues16
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)

        if t < 1.6 {
            // Fast teaser intro showing "Pause to pick your study buddy"
            let previewIdx = Int(t / 0.35) % 4
            let previewComps: [Companion] = [.mochi, .luna, .nova, .maris]
            let c = previewComps[previewIdx]
            let theme = AppTheme.forCompanion(c)
            drawRealRoomBackdrop(ctx, room: c.duoRoom, canvasRect: full, ledgeTopDownY: h * 0.58, characterCenterX: w / 2)
            drawRoomAtmosphere(ctx, room: c.duoRoom, rect: full, t: t)
            color(0x10141c, alpha: 0.45).setFill(); full.fill()

            let cardR = CGRect(x: 84, y: 760, width: w - 168, height: 420)
            drawRoundedBox(ctx, rect: cardR, radius: 40, fill: color(0xfffdf8, alpha: 0.96), stroke: color(theme.accent, alpha: 0.25), lineWidth: 2.5, shadowColor: color(0x000000, alpha: 0.35), shadowBlur: 44, shadowY: -16)
            drawText("PAUSE TO PICK", centerX: cardR.midX, centerY: cardR.maxY - 96, font: sansFont(30, weight: .heavy), color: color(theme.accent))
            drawText("Your study buddy", centerX: cardR.midX, centerY: cardR.midY + 12, font: sansFont(58, weight: .heavy), color: color(0x18222e))
            drawText("All 15 companions · 7 worlds", centerX: cardR.midX, centerY: cardR.minY + 95, font: sansFont(30, weight: .semibold), color: color(0x5b6673))
        } else if t < 9.1 {
            // 15 crisp 0.50s beat-synced full-screen companion cards!
            let idx = min(14, Int((t - 1.6) / 0.50))
            let segT = (t - 1.6) - Double(idx) * 0.50
            let c = all15[idx]
            let theme = AppTheme.forCompanion(c)

            drawRealRoomBackdrop(ctx, room: c.duoRoom, canvasRect: full, ledgeTopDownY: h * 0.56, characterCenterX: w / 2)
            drawRoomAtmosphere(ctx, room: c.duoRoom, rect: full, t: t)

            if let g = NSGradient(starting: color(0x0f141c, alpha: 0.50), ending: color(0x0f141c, alpha: 0)) {
                g.draw(in: CGRect(x: 0, y: h - 380, width: w, height: 380), angle: -90)
            }
            if let g2 = NSGradient(starting: color(0x0f141c, alpha: 0.72), ending: color(0x0f141c, alpha: 0)) {
                g2.draw(in: CGRect(x: 0, y: 0, width: w, height: 700), angle: 90)
            }

            drawHookPill(ctx, text: "Pause to pick your study buddy", centerX: w / 2, centerY: 1690, dark: true)
            drawPosturePill(ctx, text: "\(idx + 1) of 15 · \(c.pack?.title ?? "Starter Trio")", centerX: w / 2, centerY: 1600, dark: true)

            let popBounce = CGFloat(sin(min(1, segT / 0.28) * .pi)) * 20
            drawRealAppCompanion(
                ctx, c, pose: (idx % 2 == 0) ? .happy : .focus, canvasRect: full,
                logicalViewport: CGSize(width: 540, height: 960),
                logicalStageTop: 150, logicalStageHeight: 500, logicalLedgeY: 538,
                bobY: popBounce, boostFactor: 0.94
            )

            // Bottom identity + matching flip clock card!
            let idCard = CGRect(x: 78, y: 400, width: w - 156, height: 295)
            drawRoundedBox(ctx, rect: idCard, radius: 36, fill: color(0xfffdf8, alpha: 0.96), stroke: color(theme.accent, alpha: 0.25), lineWidth: 2.5, shadowColor: color(0x000000, alpha: 0.32), shadowBlur: 36, shadowY: -12)
            drawLeftText(c.name, x: idCard.minX + 38, centerY: idCard.maxY - 56, font: sansFont(48, weight: .heavy), color: color(0x18222e))
            drawLeftText(c.role, x: idCard.minX + 38, centerY: idCard.maxY - 102, font: sansFont(26, weight: .semibold), color: color(theme.accent))
            drawMacroFlipClock(ctx, centerX: idCard.midX, centerY: idCard.minY + 95, tileW: 112, tileH: 132, oldSeconds: (25 - (idx % 3) * 5) * 60 + 1, newSeconds: (25 - (idx % 3) * 5) * 60, flipProgress: CGFloat(segT / 0.35), theme: theme)
        } else {
            // End card asking who they landed on!
            drawBackground(ctx, rect: full, top: 0x161d29, bot: 0x0e131b)
            drawHookPill(ctx, text: "Who did you land on?", centerX: w / 2, centerY: 1650, dark: true)

            // 5 cute sprites lined up side-by-side!
            let lineup: [Companion] = [.mochi, .maple, .luna, .nova, .maris]
            for (i, c) in lineup.enumerated() {
                let img = spritePose(c, pose: .happy)
                let cx = 156 + CGFloat(i) * 192
                let sz: CGFloat = 230
                let bob = CGFloat(sin(t * 4.0 + Double(i) * 0.9)) * 10
                ctx.draw(img, in: CGRect(x: cx - sz / 2, y: 920 + bob, width: sz, height: sz))
            }
            drawText("Drop their name in the comments", centerX: w / 2, centerY: 790, font: sansFont(42, weight: .heavy), color: color(0xffffff))
            drawFooterCTA(ctx, title: "Tick & Kin · All 15 Desk Buddies", subtitle: "3 free forever · Zero ads · App Store", y: 540, alpha: 1.0, dark: true)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 17: 7:00 AM to Midnight Desk Time-Lapse (4-Phase Ambient Shift) (10.0s)
    // -------------------------------------------------------------------------
    struct TimeStop {
        let comp: Companion
        let clockLabel: String
        let mood: String
        let secs: Int
        let bgTop: UInt32
        let bgBot: UInt32
        let darkUI: Bool
    }
    let dayStops: [TimeStop] = [
        TimeStop(comp: .maris, clockLabel: "7:00 AM",  mood: "Dawn Harbor · Quiet morning start", secs: 25 * 60, bgTop: 0x2f2534, bgBot: 0x1d1724, darkUI: true),
        TimeStop(comp: .mochi, clockLabel: "10:30 AM", mood: "Sunlit Window · Deep work block",   secs: 45 * 60, bgTop: 0xeaf0f6, bgBot: 0xdbe5ef, darkUI: false),
        TimeStop(comp: .pip,   clockLabel: "4:00 PM",  mood: "Botanical Study · Golden hour",     secs: 25 * 60, bgTop: 0xf4e8d8, bgBot: 0xe6d3bc, darkUI: false),
        TimeStop(comp: .luna,  clockLabel: "11:30 PM", mood: "Moonlight Academy · Night owls",    secs: 50 * 60, bgTop: 0x1b152a, bgBot: 0x110d1c, darkUI: true)
    ]

    try renderVideo(
        filename: "17-desk-aesthetic-day-to-night.mp4",
        qaTimes: [1.2, 3.7, 6.2, 8.9],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-flip-click.wav", delayMs: 800, gain: 0.85),
            .tmp("tk-whoosh.wav", delayMs: 2450, gain: 0.75),
            .tmp("tk-flip-click.wav", delayMs: 3300, gain: 0.85),
            .tmp("tk-whoosh.wav", delayMs: 4950, gain: 0.75),
            .tmp("tk-flip-click.wav", delayMs: 5800, gain: 0.85),
            .tmp("tk-whoosh.wav", delayMs: 7450, gain: 0.75),
            .tmp("tk-flip-click.wav", delayMs: 8300, gain: 0.85),
            .app("Banke/Audio/Effects/bell.wav", delayMs: 9100, gain: 0.45)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let idx = min(3, Int(t / 2.5))
        let segT = t - Double(idx) * 2.5
        let stop = dayStops[idx]
        let theme = AppTheme.forCompanion(stop.comp)

        drawBackground(ctx, rect: full, top: stop.bgTop, bot: stop.bgBot)
        drawHookPill(ctx, text: "Same desk clock, 7am to midnight", centerX: w / 2, centerY: 1685, dark: stop.darkUI)

        // Glowing time-of-day badge + timeline dots!
        drawPosturePill(ctx, text: "\(stop.clockLabel) · \(stop.mood)", centerX: w / 2, centerY: 1585, dark: stop.darkUI)

        // Wide Book-Mode / iPad desk display!
        let duoW: CGFloat = 996, duoH: CGFloat = 710
        let duoRect = CGRect(x: (w - duoW) / 2, y: 650, width: duoW, height: duoH)

        drawFoldableDuoShell(ctx, outerRect: duoRect, horizontalHinge: false, hingeFraction: 0.45, creaseIntensity: 0.62, isDarkCrease: stop.darkUI) { screen, spineX in
            let ledgeTD = screen.height * 0.68
            let leftCenterX = screen.minX + (spineX - screen.minX) * 0.5
            drawRealRoomBackdrop(ctx, room: stop.comp.duoRoom, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: leftCenterX, isLandscape: true)
            drawRoomAtmosphere(ctx, room: stop.comp.duoRoom, rect: screen, t: t)

            drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 20, y: screen.maxY - 76, width: (spineX - screen.minX) - 24, height: 56), companionName: stop.comp.name, theme: theme)

            let leftPage = CGRect(x: screen.minX, y: screen.minY, width: spineX - screen.minX, height: screen.height)
            drawRealAppCompanion(
                ctx, stop.comp, pose: .focus, canvasRect: leftPage,
                logicalViewport: CGSize(width: 500, height: 800),
                logicalStageTop: 84, logicalStageHeight: 680, logicalLedgeY: 544,
                bobY: CGFloat(sin(t * 2.6)) * 4, boostFactor: 1.08
            )

            let rightPad: CGFloat = 20
            let cardR = CGRect(x: spineX + rightPad, y: screen.midY - 205, width: (screen.maxX - spineX) - rightPad * 2, height: 400)
            let flipP: CGFloat = segT >= 0.8 ? CGFloat((segT - 0.8) / 0.45) : 0
            let newS = segT >= 0.8 ? stop.secs - 1 : stop.secs
            drawRealTimerCard(
                ctx, rect: cardR, phaseLabel: stop.clockLabel,
                oldSeconds: stop.secs, newSeconds: newS, flipProgress: flipP,
                progressFraction: CGFloat(idx + 1) / 4.0, isRunning: true, buttonPressed: false,
                completedSessions: idx, theme: theme
            )
        }

        // Clean 4-stop time-of-day scrubber bar below device
        let barW: CGFloat = 760, barY: CGFloat = 555
        let barX = (w - barW) / 2
        drawRoundedBox(ctx, rect: CGRect(x: barX, y: barY - 3, width: barW, height: 6), radius: 3, fill: stop.darkUI ? color(0xffffff, alpha: 0.20) : color(0x1f2b38, alpha: 0.16))
        let fillFrac = clamp01(CGFloat(t / 10.0))
        drawRoundedBox(ctx, rect: CGRect(x: barX, y: barY - 3, width: barW * fillFrac, height: 6), radius: 3, fill: color(theme.accent))
        let times = ["7 AM", "10:30 AM", "4 PM", "11:30 PM"]
        for (i, lbl) in times.enumerated() {
            let lx = barX + barW * (CGFloat(i) / 3.0)
            let active = i == idx
            drawRoundedBox(ctx, rect: CGRect(x: lx - (active ? 11 : 7), y: barY - (active ? 11 : 7), width: active ? 22 : 14, height: active ? 22 : 14), radius: active ? 11 : 7, fill: active ? color(theme.accent) : (stop.darkUI ? color(0x6e788a) : color(0xb0b8c2)))
            drawText(lbl, centerX: lx, centerY: barY - 34, font: sansFont(22, weight: active ? .heavy : .medium), color: stop.darkUI ? color(0xf0f4fa, alpha: active ? 1 : 0.55) : color(0x1f2b38, alpha: active ? 1 : 0.5))
        }

        if t > 7.6 {
            drawFooterCTA(ctx, title: "Tick & Kin · 7 Cozy Worlds", subtitle: "iPhone, iPad & Duo · Free on App Store", y: 382, alpha: easeOutCubic(CGFloat((t - 7.6) / 0.5)), dark: stop.darkUI)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 18: Indie Dev Obsessed With Details (3 Craft Breakdowns) (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "18-indie-dev-details-obsessed.mp4",
        qaTimes: [1.7, 5.0, 8.2, 9.4],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-flip-click.wav", delayMs: 1200, gain: 1.0),
            .tmp("tk-flip-click.wav", delayMs: 2200, gain: 1.0),
            .tmp("tk-hinge-click.wav", delayMs: 3500, gain: 1.0),
            .tmp("tk-tap-soft.wav", delayMs: 6850, gain: 0.9),
            .app("Banke/Audio/Effects/bell.wav", delayMs: 8400, gain: 0.55)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        drawBackground(ctx, rect: full, top: 0x121822, bot: 0x0b0f17)
        drawHookPill(ctx, text: "3 tiny details I obsessed over in my app", centerX: w / 2, centerY: 1690, dark: true)

        if t < 3.4 {
            // DETAIL 1: Slow-motion 3D split-flap physics with underside shadow!
            drawPosturePill(ctx, text: "1 / 3 · Real 3D split-flap shadow physics", centerX: w / 2, centerY: 1595, dark: true)
            let theme = AppTheme.forCompanion(.pip)

            let boxR = CGRect(x: 78, y: 560, width: w - 156, height: 920)
            drawRoundedBox(ctx, rect: boxR, radius: 42, fill: color(0xfffdf8, alpha: 0.97), stroke: color(0xffffff, alpha: 0.2), lineWidth: 2, shadowColor: color(0x000000, alpha: 0.4), shadowBlur: 44, shadowY: -16)

            // Slow-mo looping flap (0..1 over 1.6s)
            let slowP = CGFloat((t.truncatingRemainder(dividingBy: 1.6)) / 1.35)
            let oldDigit = t < 1.6 ? "5" : "4"
            let newDigit = t < 1.6 ? "4" : "3"
            drawSplitFlapDigit(ctx, oldDigit: oldDigit, newDigit: newDigit, rect: CGRect(x: w / 2 - 220, y: 780, width: 440, height: 590), theme: theme, flipProgress: slowP)

            // Technical callout line pointing to center hinge & cast shadow
            color(0xd97724, alpha: 0.85).setStroke()
            let callout = NSBezierPath()
            callout.move(to: CGPoint(x: w / 2 + 225, y: 1075))
            callout.line(to: CGPoint(x: boxR.maxX - 38, y: 1075))
            callout.lineWidth = 3; callout.setLineDash([8, 6], count: 2, phase: 0); callout.stroke()

            drawText("Dynamic seam shadow + spring bounce on every second", centerX: w / 2, centerY: 660, font: sansFont(28, weight: .bold), color: color(0x2d3a48))
        } else if t < 6.7 {
            // DETAIL 2: Foldable Tabletop Hinge Alignment!
            let segT = t - 3.4
            drawPosturePill(ctx, text: "2 / 3 · Characters sit right on the fold hinge", centerX: w / 2, centerY: 1595, dark: true)
            let theme = AppTheme.forCompanion(.pip)

            let duoW: CGFloat = 820, duoH: CGFloat = 1010
            let duoRect = CGRect(x: (w - duoW) / 2, y: 495, width: duoW, height: duoH)
            drawFoldableDuoShell(ctx, outerRect: duoRect, horizontalHinge: true, hingeFraction: 0.465, creaseIntensity: 0.92) { screen, hingeCGY in
                drawTabletopRoomBackdrop(ctx, room: .study, screenRect: screen, hingeTopDownY: screen.maxY - hingeCGY)
                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 20, y: screen.maxY - 78, width: screen.width * 0.78, height: 58), companionName: "Pip", theme: theme)
                drawRealAppCompanion(
                    ctx, .pip, pose: .focus, canvasRect: screen,
                    logicalViewport: CGSize(width: 740, height: 940),
                    logicalStageTop: 86, logicalStageHeight: 540, logicalLedgeY: 437,
                    bobY: CGFloat(sin(t * 2.8)) * 4, boostFactor: 0.84
                )
                let cardTop = hingeCGY - 86
                let cardR = CGRect(x: screen.minX + 22, y: screen.minY + 24, width: screen.width - 44, height: max(220, cardTop - (screen.minY + 24)))
                drawRealTimerCard(ctx, rect: cardR, phaseLabel: "TABLETOP · 110°", oldSeconds: 1500, newSeconds: 1499, flipProgress: CGFloat(segT / 0.5), progressFraction: 0.22, isRunning: true, buttonPressed: false, completedSessions: 0, theme: theme)

                // Glowing dashed alignment laser right across the physical hinge crease!
                color(0xffb74d, alpha: 0.92).setStroke()
                let laser = NSBezierPath()
                laser.move(to: CGPoint(x: screen.minX, y: hingeCGY))
                laser.line(to: CGPoint(x: screen.maxX, y: hingeCGY))
                laser.lineWidth = 3.5; laser.setLineDash([12, 8], count: 2, phase: 0); laser.stroke()

                drawRoundedBox(ctx, rect: CGRect(x: screen.maxX - 285, y: hingeCGY + 14, width: 265, height: 42), radius: 21, fill: color(0x161d28, alpha: 0.90), stroke: color(0xffb74d, alpha: 0.75), lineWidth: 1.5)
                drawText("PHYSICAL HINGE", centerX: screen.maxX - 152, centerY: hingeCGY + 35, font: sansFont(19, weight: .heavy), color: color(0xffd28a))
            }
        } else {
            // DETAIL 3: Zero Tracking / 0 KB Sent / Airplane Mode!
            drawPosturePill(ctx, text: "3 / 3 · Zero tracking, 100% offline", centerX: w / 2, centerY: 1595, dark: true)
            let theme = AppTheme.forCompanion(.mochi)

            let panelR = CGRect(x: 84, y: 585, width: w - 168, height: 890)
            drawRoundedBox(ctx, rect: panelR, radius: 40, fill: color(0xfffdf8, alpha: 0.97), stroke: color(0xffffff, alpha: 0.25), lineWidth: 2, shadowColor: color(0x000000, alpha: 0.4), shadowBlur: 44, shadowY: -16)

            // Big Airplane Mode pill inside panel
            drawAirplaneBadge(ctx, text: "Airplane Mode · ON", centerX: panelR.midX, centerY: panelR.maxY - 96, dark: false)

            // Mochi sitting happily in center
            let mImg = spritePose(.mochi, pose: .happy)
            ctx.draw(mImg, in: CGRect(x: panelR.midX - 150, y: panelR.midY - 35, width: 300, height: 300))

            // Clean zero-tracking checklist
            let rows = [
                "0 KB sent to servers",
                "Zero accounts or logins",
                "Zero ads or subscriptions",
                "All audio & art stored on-device"
            ]
            for (i, row) in rows.enumerated() {
                drawCheckRow(ctx, text: row, x: panelR.minX + 78, centerY: panelR.minY + 310 - CGFloat(i) * 66, ok: true)
            }

            if t > 7.9 {
                drawFooterCTA(ctx, title: "Tick & Kin · Indie-crafted for iOS", subtitle: "Free on App Store · Zero catch", y: 390, alpha: easeOutCubic(CGFloat((t - 7.9) / 0.45)), dark: true)
            }
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 19: Bilingual English / 中文 Voice Switch (Luna Real Voices!) (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "19-chinese-english-bilingual-study.mp4",
        qaTimes: [1.6, 4.9, 6.8, 9.1],
        durationSec: 10.0,
        audioCues: [
            .app("Banke/Audio/Voices/en/luna/greeting.m4a", delayMs: 650, gain: 1.05),
            .tmp("tk-flip-click.wav", delayMs: 2800, gain: 0.85),
            .tmp("tk-tap-soft.wav", delayMs: 4850, gain: 1.0),
            .app("Banke/Audio/Voices/zh-Hans/luna/greeting.m4a", delayMs: 5350, gain: 1.1),
            .app("Banke/Audio/Voices/zh-Hans/luna/go.m4a", delayMs: 7900, gain: 1.1),
            .tmp("tk-flip-click.wav", delayMs: 8500, gain: 0.9)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.luna)
        let isZh = t >= 4.9

        drawRealRoomBackdrop(ctx, room: .academy, canvasRect: full, ledgeTopDownY: h * 0.55, characterCenterX: w / 2)
        drawRoomAtmosphere(ctx, room: .academy, rect: full, t: t)

        if let g = NSGradient(starting: color(0x140f24, alpha: 0.54), ending: color(0x140f24, alpha: 0)) {
            g.draw(in: CGRect(x: 0, y: h - 420, width: w, height: 420), angle: -90)
        }
        if let g2 = NSGradient(starting: color(0x140f24, alpha: 0.72), ending: color(0x140f24, alpha: 0)) {
            g2.draw(in: CGRect(x: 0, y: 0, width: w, height: 740), angle: 90)
        }

        drawHookPill(ctx, text: "My study buddy speaks English & 中文", centerX: w / 2, centerY: 1695, dark: true)

        // Interactive live EN | 中文 segmented language toggle pill!
        let togW: CGFloat = 340, togH: CGFloat = 66
        let togR = CGRect(x: (w - togW) / 2, y: 1560, width: togW, height: togH)
        drawRoundedBox(ctx, rect: togR, radius: togH / 2, fill: color(0x1d1633, alpha: 0.92), stroke: color(0xffffff, alpha: 0.24), lineWidth: 2, shadowColor: color(0x000000, alpha: 0.3), shadowBlur: 20, shadowY: -6)
        let slideP = easeInOutCubic(CGFloat((t - 4.82) / 0.28))
        let thumbX = lerp(togR.minX + 6, togR.midX + 2, slideP)
        drawRoundedBox(ctx, rect: CGRect(x: thumbX, y: togR.minY + 6, width: togW / 2 - 8, height: togH - 12), radius: (togH - 12) / 2, fill: color(0xffffff))
        drawText("English", centerX: togR.minX + togW * 0.25, centerY: togR.midY, font: sansFont(26, weight: .bold), color: isZh ? color(0xc9c2e0) : color(0x2c204a))
        drawText("中文", centerX: togR.minX + togW * 0.75, centerY: togR.midY, font: sansFont(26, weight: .bold), color: isZh ? color(0x2c204a) : color(0xc9c2e0))

        // Finger tapping the 中文 side of the toggle!
        if t >= 4.55 && t < 5.25 {
            let fa = min(easeOutCubic(CGFloat((t - 4.55) / 0.16)), easeOutCubic(CGFloat((5.25 - t) / 0.16)))
            drawTouchIndicator(ctx, at: CGPoint(x: togR.minX + togW * 0.75, y: togR.midY), pressed: t >= 4.78 && t < 4.98, pulse: t >= 4.85 ? CGFloat((t - 4.85) / 0.35) : 0, alpha: fa)
        }

        // Full-height Luna reacting to language switch!
        let switchBounce: CGFloat = (t >= 4.9 && t < 5.4) ? CGFloat(sin(((t - 4.9) / 0.5) * .pi)) * 22 : 0
        let pose: CompanionPose = (t >= 7.8 || (t >= 5.2 && t < 7.4)) ? .happy : .focus
        drawRealAppCompanion(
            ctx, .luna, pose: pose, canvasRect: full,
            logicalViewport: CGSize(width: 540, height: 960),
            logicalStageTop: 150, logicalStageHeight: 500, logicalLedgeY: 530,
            bobY: CGFloat(sin(t * 2.8)) * 4 + switchBounce, boostFactor: 0.90
        )

        // Speech pill switching live from English -> 中文!
        if t >= 0.65 && t < 4.4 {
            drawSpeechPill(ctx, text: "The stars are out. Ready when you are.", centerX: w / 2, centerY: 1415, alpha: 1.0)
        } else if t >= 5.3 && t < 7.7 {
            drawSpeechPill(ctx, text: "星光正好，准备好就开始吧。", centerX: w / 2, centerY: 1415, alpha: easeOutCubic(CGFloat((t - 5.3) / 0.22)))
        } else if t >= 7.85 {
            drawSpeechPill(ctx, text: "我们开始专注吧！", centerX: w / 2, centerY: 1415, alpha: easeOutCubic(CGFloat((t - 7.85) / 0.22)))
        }

        // Pearl-lavender flip clock card!
        let cardR = CGRect(x: 64, y: 400, width: w - 128, height: 390)
        let oldS = t < 2.8 ? 1500 : (t < 8.5 ? 1499 : 1498)
        let newS = t < 2.8 ? 1500 : (t < 8.5 ? 1499 : 1497)
        let flipP: CGFloat = (t >= 2.8 && t < 3.4) ? CGFloat((t - 2.8) / 0.45) : ((t >= 8.5) ? CGFloat((t - 8.5) / 0.45) : 0)
        drawRealTimerCard(
            ctx, rect: cardR, phaseLabel: isZh ? "专注中 · 月光书院" : "FOCUS · MOONLIGHT ACADEMY",
            oldSeconds: oldS, newSeconds: newS, flipProgress: flipP,
            progressFraction: isZh ? 0.35 : 0.15, isRunning: true, buttonPressed: false,
            completedSessions: 1, theme: theme
        )

        if t > 7.9 {
            drawFooterCTA(ctx, title: "Tick & Kin · EN & 中文 Voices", subtitle: "Bilingual offline study buddies · App Store", y: 274, alpha: easeOutCubic(CGFloat((t - 7.9) / 0.45)), dark: true)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 20: 4-Session Pomodoro Micro-Habit Arc (Pebble: ●○○○ -> ●●●●) (10.0s)
    // -------------------------------------------------------------------------
    struct HabitBeat {
        let phase: String
        let caption: String
        let pose: CompanionPose
        let secsOld: Int
        let secsNew: Int
        let doneCount: Int
        let prog: CGFloat
    }
    let beats: [HabitBeat] = [
        HabitBeat(phase: "SESSION 1 OF 4", caption: "Session 1: resisted checking my phone", pose: .focus, secsOld: 1500, secsNew: 1499, doneCount: 1, prog: 0.25),
        HabitBeat(phase: "SESSION 2 OF 4", caption: "Session 2: actually got into flow",     pose: .focus, secsOld: 900,  secsNew: 899,  doneCount: 2, prog: 0.55),
        HabitBeat(phase: "5 MIN BREAK",    caption: "Break: 5 minutes, zero guilt",         pose: .rest,  secsOld: 300,  secsNew: 299,  doneCount: 3, prog: 0.78),
        HabitBeat(phase: "4 OF 4 DONE!",   caption: "Session 4: finished 2 hours early.",   pose: .happy, secsOld: 1,    secsNew: 0,    doneCount: 4, prog: 1.0)
    ]

    try renderVideo(
        filename: "20-before-after-pomodoro-streak.mp4",
        qaTimes: [1.2, 3.7, 6.2, 8.9],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-flip-click.wav", delayMs: 650, gain: 0.95),
            .tmp("tk-whoosh.wav", delayMs: 2450, gain: 0.75),
            .tmp("tk-flip-click.wav", delayMs: 3150, gain: 0.95),
            .tmp("tk-whoosh.wav", delayMs: 4950, gain: 0.75),
            .tmp("tk-flip-click.wav", delayMs: 5650, gain: 0.95),
            .tmp("tk-whoosh.wav", delayMs: 7450, gain: 0.75),
            .tmp("tk-quad-clack.wav", delayMs: 7950, gain: 1.05),
            .app("Banke/Audio/Effects/bell.wav", delayMs: 8200, gain: 0.75),
            .app("Banke/Audio/Voices/en/pebble/focusComplete.m4a", delayMs: 8550, gain: 1.05)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.pebble)
        let idx = min(3, Int(t / 2.5))
        let segT = t - Double(idx) * 2.5
        let beat = beats[idx]

        drawRealRoomBackdrop(ctx, room: .river, canvasRect: full, ledgeTopDownY: h * 0.55, characterCenterX: w / 2, panX: lerp(-20, 20, CGFloat(t / 10.0)))
        drawRoomAtmosphere(ctx, room: .river, rect: full, t: t)

        if let g = NSGradient(starting: color(0x101c28, alpha: 0.48), ending: color(0x101c28, alpha: 0)) {
            g.draw(in: CGRect(x: 0, y: h - 420, width: w, height: 420), angle: -90)
        }
        if let g2 = NSGradient(starting: color(0x101c28, alpha: 0.65), ending: color(0x101c28, alpha: 0)) {
            g2.draw(in: CGRect(x: 0, y: 0, width: w, height: 740), angle: 90)
        }

        drawHookPill(ctx, text: "I tried 4 quiet sessions instead of scrolling", centerX: w / 2, centerY: 1690, dark: false)

        // Emotional arc pill!
        drawPosturePill(ctx, text: beat.caption, centerX: w / 2, centerY: 1590, dark: true)

        // Pebble transitioning .focus -> .focus -> .rest -> .happy!
        let celebBounce: CGFloat = (idx == 3 && segT >= 0.45) ? CGFloat(sin(min(1, (segT - 0.45) / 0.45) * .pi)) * 28 : 0
        drawRealAppCompanion(
            ctx, .pebble, pose: beat.pose, canvasRect: full,
            logicalViewport: CGSize(width: 540, height: 960),
            logicalStageTop: 150, logicalStageHeight: 500, logicalLedgeY: 530,
            bobY: CGFloat(sin(t * 2.8)) * 4 + celebBounce, boostFactor: 0.92
        )
        if idx == 3 && segT >= 0.45 && segT < 1.85 {
            drawSparkles(ctx, center: CGPoint(x: w / 2, y: 1000), radius: 195, progress: CGFloat((segT - 0.45) / 1.4), accent: theme.accent)
        }

        // Real Timer Card showing the 4-dot Pomodoro streak filling up (●○○○ -> ●●●●)!
        let flipAt = (idx == 3) ? 0.45 : 0.65
        let flipP: CGFloat = segT >= flipAt ? CGFloat((segT - flipAt) / 0.45) : 0
        let cardR = CGRect(x: 64, y: 400, width: w - 128, height: 390)
        drawRealTimerCard(
            ctx, rect: cardR, phaseLabel: beat.phase,
            oldSeconds: beat.secsOld, newSeconds: beat.secsNew, flipProgress: flipP,
            progressFraction: beat.prog, isRunning: idx < 3, buttonPressed: false,
            completedSessions: beat.doneCount, theme: theme
        )

        if t > 7.9 {
            drawFooterCTA(ctx, title: "Tick & Kin · Simple 4-Session Flow", subtitle: "No streaks to guilt you · Free on App Store", y: 274, alpha: easeOutCubic(CGFloat((t - 7.9) / 0.45)), dark: true)
        }
    }
}

@main
struct ViralBatchBRunner {
    static func main() {
        do {
            try ensureViralSFX()
            try renderViralBatchB()
            print("VIRAL BATCH B (15-20) COMPLETE.")
        } catch {
            fputs("Error: \(error)\n", stderr)
            exit(1)
        }
    }
}
