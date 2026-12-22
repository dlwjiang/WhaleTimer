import AppKit
import CoreGraphics
import CoreText
import Foundation

// =============================================================================
// VIRAL BATCH A — Videos 09–14
//   09: Personality Quiz ("Pick your desk buddy" — comment bait)
//   10: Subscription Fatigue ("$9.99/wk paywall" -> swipe away -> Tick & Kin $0 offline)
//   11: Poke 5 Desk Buddies ASMR Chain (tactile finger taps + voice reactions)
//   12: 2:14 AM Rain-Streaked Midnight Café POV (aesthetic late-night study)
//   13: Parent Homework Hack on iPad (15:00 slider -> 3-2-1 -> gentle finish)
//   14: Extreme Macro 4-Flap Drop (10:00 -> 09:59 all 4 digits drop at once!)
// =============================================================================

private func renderViralBatchA() throws {

    // -------------------------------------------------------------------------
    // VIDEO 09: Personality Quiz — "Pick your desk buddy" (10.5s)
    // -------------------------------------------------------------------------
    struct QuizCard {
        let comp: Companion
        let label: String
        let line1: String
        let line2: String
        let badge: String
        let darkBg: Bool
    }
    let quizCards: [QuizCard] = [
        QuizCard(comp: .mochi, label: "MOCHI", line1: "47 tabs open.", line2: "Somehow still finishes on time.", badge: "1 of 4 · Desk Cat", darkBg: false),
        QuizCard(comp: .maple, label: "MAPLE", line1: "Needs a snack first.", line2: "Then locks in for 45 minutes.", badge: "2 of 4 · Café Baker", darkBg: true),
        QuizCard(comp: .orbit, label: "ORBIT", line1: "Airplane mode on.", line2: "Vanishes from the group chat.", badge: "3 of 4 · Mission Bot", darkBg: true),
        QuizCard(comp: .wick,  label: "WICK",  line1: "Up at 6:00 AM.", line2: "Scares everyone in the group chat.", badge: "4 of 4 · Dawn Patrol", darkBg: false),
    ]

    try renderVideo(
        filename: "09-personality-pick-your-character.mp4",
        qaTimes: [0.9, 2.7, 4.8, 9.4],
        durationSec: 10.5,
        audioCues: [
            .app("Banke/Audio/Effects/play.wav", delayMs: 220, gain: 0.55),
            .app("Banke/Audio/Effects/play.wav", delayMs: 1740, gain: 0.62),
            .app("Banke/Audio/Voices/en/mochi/poke.m4a", delayMs: 1880, gain: 1.0),
            .app("Banke/Audio/Effects/play.wav", delayMs: 3840, gain: 0.62),
            .app("Banke/Audio/Voices/en/maple/poke.m4a", delayMs: 3980, gain: 1.0),
            .app("Banke/Audio/Effects/play.wav", delayMs: 5940, gain: 0.62),
            .app("Banke/Audio/Voices/en/orbit/poke.m4a", delayMs: 6080, gain: 1.0),
            .app("Banke/Audio/Effects/play.wav", delayMs: 8040, gain: 0.62),
            .app("Banke/Audio/Voices/en/atlas/poke.m4a", delayMs: 8180, gain: 1.0),
            .app("Banke/Audio/Effects/bell.wav", delayMs: 9300, gain: 0.45)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)

        if t < 1.75 {
            // Opening 2x2 live character grid!
            drawBackground(ctx, rect: full, top: 0x161a24, bot: 0x0e1118)
            let gridW: CGFloat = 956, gridH: CGFloat = 956, gap: CGFloat = 20
            let cellW = (gridW - gap) / 2, cellH = (gridH - gap) / 2
            let gx = (w - gridW) / 2, gy: CGFloat = 460

            for (i, card) in quizCards.enumerated() {
                let col = i % 2, row = 1 - (i / 2)
                let cr = CGRect(x: gx + CGFloat(col) * (cellW + gap), y: gy + CGFloat(row) * (cellH + gap), width: cellW, height: cellH)
                let popP = easeOutCubic(CGFloat((t - Double(i) * 0.12) / 0.35))
                ctx.saveGState()
                let cx = cr.midX, cy = cr.midY
                let sc = lerp(0.86, 1.0, popP)
                ctx.translateBy(x: cx, y: cy); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -cx, y: -cy)
                ctx.setAlpha(popP)
                let p = NSBezierPath(roundedRect: cr, xRadius: 34, yRadius: 34)
                p.addClip()
                drawRealRoomBackdrop(ctx, room: card.comp.duoRoom, canvasRect: cr, ledgeTopDownY: cr.height * 0.72, characterCenterX: cr.midX)
                drawRealAppCompanion(
                    ctx, card.comp, pose: .idle, canvasRect: cr,
                    logicalViewport: CGSize(width: 460, height: 460),
                    logicalStageTop: 30, logicalStageHeight: 410, logicalLedgeY: 332,
                    bobY: CGFloat(sin(t * 3.0 + Double(i))) * 4, boostFactor: 0.94
                )
                // Clean name pill inside bottom of cell
                drawRoundedBox(ctx, rect: CGRect(x: cr.minX + 18, y: cr.minY + 18, width: 170, height: 44), radius: 22, fill: color(0x11151d, alpha: 0.78))
                drawText(card.label, centerX: cr.minX + 103, centerY: cr.minY + 40, font: sansFont(22, weight: .heavy), color: color(0xffffff))
                ctx.restoreGState()
                color(0xffffff, alpha: 0.18).setStroke()
                let border = NSBezierPath(roundedRect: cr, xRadius: 34, yRadius: 34)
                border.lineWidth = 2; border.stroke()
            }

            drawHookPill(ctx, text: "Pick your study buddy", centerX: w / 2, centerY: 1680, dark: true)
            drawPosturePill(ctx, text: "I'll tell you how you actually work", centerX: w / 2, centerY: 1585, dark: true)
        } else {
            // 4 sequential full-bleed character spotlight cards (2.1s each)
            let localT = t - 1.75
            let idx = min(3, Int(localT / 2.1))
            let segT = localT - Double(idx) * 2.1
            let card = quizCards[idx]
            let theme = AppTheme.forCompanion(card.comp)
            let enterP = easeOutCubic(CGFloat(segT / 0.28))

            // Full-bleed painted world backdrop
            drawRealRoomBackdrop(ctx, room: card.comp.duoRoom, canvasRect: full, ledgeTopDownY: h * 0.56, characterCenterX: w / 2, panX: lerp(24, -18, CGFloat(segT / 2.1)))
            drawRoomAtmosphere(ctx, room: card.comp.duoRoom, rect: full, t: t)

            // Soft vignette for crisp readability top & bottom
            if let topScrim = NSGradient(starting: color(0x10141c, alpha: 0.52), ending: color(0x10141c, alpha: 0)) {
                topScrim.draw(in: CGRect(x: 0, y: h - 420, width: w, height: 420), angle: -90)
            }
            if let botScrim = NSGradient(starting: color(0x10141c, alpha: 0.72), ending: color(0x10141c, alpha: 0)) {
                botScrim.draw(in: CGRect(x: 0, y: 0, width: w, height: 760), angle: 90)
            }

            // Full-height character popping in with happy bounce!
            let bounce = CGFloat(sin(min(1, segT / 0.42) * .pi)) * 22 + CGFloat(sin(t * 3.0)) * 5
            let pose: CompanionPose = segT > 0.25 ? .happy : .idle
            drawRealAppCompanion(
                ctx, card.comp, pose: pose, canvasRect: full,
                logicalViewport: CGSize(width: 540, height: 960),
                logicalStageTop: 150, logicalStageHeight: 500, logicalLedgeY: 538,
                bobY: bounce, boostFactor: 0.90
            )
            if segT > 0.20 && segT < 0.95 {
                drawSparkles(ctx, center: CGPoint(x: w / 2, y: 980), radius: 170, progress: CGFloat((segT - 0.20) / 0.75), accent: theme.accent)
            }

            // Top badge & hook safely inside top safe zone
            drawHookPill(ctx, text: "Pick your study buddy", centerX: w / 2, centerY: 1695, dark: card.darkBg)
            drawPosturePill(ctx, text: card.badge, centerX: w / 2, centerY: 1605, dark: true)

            // Personality verdict card cleanly above bottom safe zone (y = 490..750)
            let cardY = lerp(455, 515, enterP)
            let verdictR = CGRect(x: 78, y: cardY, width: w - 156, height: 230)
            ctx.saveGState()
            ctx.setAlpha(enterP)
            drawRoundedBox(
                ctx, rect: verdictR, radius: 34,
                fill: color(0xfffdf8, alpha: 0.96),
                stroke: color(theme.accent, alpha: 0.25),
                lineWidth: 2.5,
                shadowColor: color(0x0b1018, alpha: 0.28),
                shadowBlur: 32, shadowY: -12
            )
            // Tiny solid color dot + name tag (no colored left border!)
            drawRoundedBox(ctx, rect: CGRect(x: verdictR.minX + 34, y: verdictR.maxY - 58, width: 16, height: 16), radius: 8, fill: color(theme.accent))
            drawLeftText(card.label, x: verdictR.minX + 62, centerY: verdictR.maxY - 50, font: sansFont(26, weight: .heavy), color: color(theme.accent))
            drawLeftText(card.line1, x: verdictR.minX + 34, centerY: verdictR.midY + 6, font: sansFont(38, weight: .bold), color: color(0x18222e))
            drawLeftText(card.line2, x: verdictR.minX + 34, centerY: verdictR.minY + 52, font: sansFont(30, weight: .medium), color: color(0x4c5866))
            ctx.restoreGState()

            if t > 8.6 {
                let ctaA = easeOutCubic(CGFloat((t - 8.6) / 0.45))
                drawFooterCTA(ctx, title: "Which one are you? Comment below", subtitle: "Tick & Kin · Free on App Store", y: 375, alpha: ctaA, dark: true)
            }
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 10: Subscription Fatigue — "$9.99/wk Paywall" -> Swipe Away -> Tick & Kin (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "10-subscription-fatigue-receipt.mp4",
        qaTimes: [0.3, 1.4, 3.1, 6.2],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-buzz-error.wav", delayMs: 680, gain: 0.78),
            .tmp("tk-whoosh.wav", delayMs: 2780, gain: 0.75),
            .app("Banke/Audio/Effects/play.wav", delayMs: 4250, gain: 0.75),
            .app("Banke/Audio/Voices/en/pip/greeting.m4a", delayMs: 4550, gain: 1.0),
            .tmp("tk-flip-click.wav", delayMs: 5600, gain: 0.90),
            .tmp("tk-flip-click.wav", delayMs: 6600, gain: 0.90),
            .tmp("tk-flip-click.wav", delayMs: 7600, gain: 0.90),
            .tmp("tk-flip-click.wav", delayMs: 8600, gain: 0.90)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.pip)
        let swipeP = easeInOutCubic(CGFloat((t - 2.75) / 0.65))

        // Background smoothly warms from cold paywall charcoal -> cozy warm cream
        if swipeP < 0.5 {
            drawBackground(ctx, rect: full, top: 0x1a1c22, bot: 0x111318)
        } else {
            let p = (swipeP - 0.5) * 2
            drawBackground(ctx, rect: full, top: 0xf4ebe0, bot: 0xe9ddce)
            color(0x15171d, alpha: 1 - p).setFill(); full.fill()
        }

        // Layer B: Real Tick & Kin inside iPhone opening directly into live 25:00 clock!
        if swipeP > 0.05 {
            ctx.saveGState()
            let scale = lerp(0.90, 1.0, swipeP)
            ctx.translateBy(x: w / 2, y: h / 2); ctx.scaleBy(x: scale, y: scale); ctx.translateBy(x: -w / 2, y: -h / 2)
            ctx.setAlpha(swipeP)

            let phoneW: CGFloat = 650, phoneH: CGFloat = 1230
            let phoneRect = CGRect(x: (w - phoneW) / 2, y: 390, width: phoneW, height: phoneH)
            drawPhoneShell(ctx, outerRect: phoneRect) { screen in
                let ledgeTD = screen.height * 0.53
                drawRealRoomBackdrop(ctx, room: .study, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: screen.midX)
                drawRoomAtmosphere(ctx, room: .study, rect: screen, t: t)

                drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 18, y: screen.maxY - 122, width: screen.width - 36, height: 58), companionName: "Pip", theme: theme)

                let isRunning = t >= 4.3
                let pose: CompanionPose = t >= 5.6 ? .focus : (t >= 4.5 ? .happy : .idle)
                drawRealAppCompanion(
                    ctx, .pip, pose: pose, canvasRect: screen,
                    logicalViewport: CGSize(width: 400, height: 820),
                    logicalStageTop: 100, logicalStageHeight: 410, logicalLedgeY: 434,
                    bobY: CGFloat(sin(t * 2.8)) * 4, boostFactor: 0.86
                )

                let cardR = CGRect(x: screen.minX + 20, y: screen.minY + 36, width: screen.width - 40, height: 390)
                let secsElapsed = t < 5.6 ? 0 : Int(floor(t - 5.6)) + 1
                let oldS = 1500 - max(0, secsElapsed - 1)
                let newS = 1500 - secsElapsed
                let flipP: CGFloat = t < 5.6 ? 0 : CGFloat((t - floor(t - 5.6) - 5.6) / 0.42)
                drawRealTimerCard(
                    ctx, rect: cardR, phaseLabel: "FOCUS · OFFLINE",
                    oldSeconds: oldS, newSeconds: newS, flipProgress: flipP,
                    progressFraction: t < 5.6 ? 0 : CGFloat(min(1, (t - 5.6) / 14.0)),
                    isRunning: isRunning, buttonPressed: t >= 4.18 && t < 4.38,
                    completedSessions: 0, theme: theme
                )
                if t >= 3.95 && t < 4.55 {
                    let fa = min(easeOutCubic(CGFloat((t - 3.95) / 0.18)), easeOutCubic(CGFloat((4.55 - t) / 0.18)))
                    drawTouchIndicator(ctx, at: CGPoint(x: cardR.midX, y: cardR.minY + 56), pressed: t >= 4.18 && t < 4.38, pulse: t >= 4.22 ? CGFloat((t - 4.22) / 0.32) : 0, alpha: fa)
                }
                if t >= 4.55 && t < 7.2 {
                    drawSpeechPill(ctx, text: "No login needed. Let's focus.", centerX: screen.midX, centerY: screen.maxY - 166, alpha: t > 6.7 ? easeOutCubic(CGFloat((7.2 - t) / 0.5)) : 1.0)
                }
            }
            ctx.restoreGState()

            if t > 3.5 {
                let badgeA = easeOutCubic(CGFloat((t - 3.5) / 0.35))
                ctx.saveGState(); ctx.setAlpha(badgeA)
                drawAirplaneBadge(ctx, text: "Tick & Kin · $0 · Offline · No login", centerX: w / 2, centerY: 1665, dark: false)
                ctx.restoreGState()
            }
        }

        // Layer A: Parody annoying subscription paywall (slashed with a GIANT RED X, then swiped off-left!)
        if swipeP < 0.99 {
            ctx.saveGState()
            let slideX = -swipeP * (w + 180)
            let rot = -swipeP * 0.18
            ctx.translateBy(x: w / 2 + slideX, y: h / 2)
            ctx.rotate(by: rot)
            ctx.translateBy(x: -w / 2, y: -h / 2)
            ctx.setAlpha(1 - swipeP * 0.85)

            let cardR = CGRect(x: 92, y: 450, width: w - 184, height: 960)
            drawRoundedBox(ctx, rect: cardR, radius: 42, fill: color(0x232630), stroke: color(0xff3b47, alpha: 0.55), lineWidth: 3.0, shadowColor: color(0x000000, alpha: 0.45), shadowBlur: 44, shadowY: -16)

            // Fake annoying "OTHER TIMER APPS" badge
            drawRoundedBox(ctx, rect: CGRect(x: cardR.midX - 205, y: cardR.maxY - 96, width: 410, height: 48), radius: 24, fill: color(0xff3b47, alpha: 0.22))
            drawText("OTHER TIMER APPS · PRO AI+", centerX: cardR.midX, centerY: cardR.maxY - 72, font: sansFont(21, weight: .heavy), color: color(0xff8086))

            drawText("Unlock your timer", centerX: cardR.midX, centerY: cardR.maxY - 165, font: sansFont(48, weight: .heavy), color: color(0xffffff))
            drawText("$9.99 / week", centerX: cardR.midX, centerY: cardR.maxY - 245, font: roundedFont(64, weight: .heavy), color: color(0xffd166))
            drawText("Then $519.48/year · Auto-renews", centerX: cardR.midX, centerY: cardR.maxY - 302, font: sansFont(24, weight: .medium), color: color(0x9ea5b4))

            let redItems = [
                "Create account with email & phone",
                "Allow notifications & tracking",
                "Watch 30s ad to start 25:00",
                "Cancel 24h before trial ends"
            ]
            for (i, item) in redItems.enumerated() {
                let ry = cardR.maxY - 400 - CGFloat(i) * 80
                drawRoundedBox(ctx, rect: CGRect(x: cardR.minX + 42, y: ry - 26, width: cardR.width - 84, height: 56), radius: 16, fill: color(0x2d313e))
                drawLeftText("✕   \(item)", x: cardR.minX + 66, centerY: ry + 2, font: sansFont(25, weight: .semibold), color: color(0xe4e8f0))
            }

            // Giant fake guilt-trip CTA button
            drawRoundedBox(ctx, rect: CGRect(x: cardR.minX + 44, y: cardR.minY + 106, width: cardR.width - 88, height: 82), radius: 22, fill: color(0xff5a5f))
            drawText("Start 3-Day Free Trial", centerX: cardR.midX, centerY: cardR.minY + 147, font: sansFont(30, weight: .heavy), color: color(0xffffff))
            drawText("No thanks, I hate being productive", centerX: cardR.midX, centerY: cardR.minY + 56, font: sansFont(20, weight: .medium), color: color(0x707787))

            // GIANT BOLD RED X slashing corner-to-corner over the fake paywall (slams in at t = 0.65s!)
            if t >= 0.62 {
                let rawX = clamp01(CGFloat((t - 0.62) / 0.18))
                let xAlpha = easeOutCubic(rawX)
                let xScale = lerp(1.36, 1.0, easeOutCubic(rawX))

                // Subtle dark crimson cancellation scrim over the paywall card
                let cardClip = NSBezierPath(roundedRect: cardR, xRadius: 42, yRadius: 42)
                ctx.saveGState()
                cardClip.addClip()
                color(0x24060a, alpha: 0.42 * xAlpha).setFill()
                cardR.fill()
                ctx.restoreGState()

                ctx.saveGState()
                ctx.setAlpha(xAlpha)
                ctx.translateBy(x: cardR.midX, y: cardR.midY)
                ctx.scaleBy(x: xScale, y: xScale)
                ctx.translateBy(x: -cardR.midX, y: -cardR.midY)

                let padX: CGFloat = 56, padY: CGFloat = 86
                let xPath = NSBezierPath()
                xPath.move(to: CGPoint(x: cardR.minX + padX, y: cardR.maxY - padY))
                xPath.line(to: CGPoint(x: cardR.maxX - padX, y: cardR.minY + padY))
                xPath.move(to: CGPoint(x: cardR.maxX - padX, y: cardR.maxY - padY))
                xPath.line(to: CGPoint(x: cardR.minX + padX, y: cardR.minY + padY))
                xPath.lineCapStyle = .round

                // Deep dark outline behind the red X for maximum contrast
                ctx.saveGState()
                ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 36, color: color(0x000000, alpha: 0.72).cgColor)
                color(0x3a050b, alpha: 0.92).setStroke()
                xPath.lineWidth = 64
                xPath.stroke()
                ctx.restoreGState()

                // Vivid glowing crimson X stroke
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: 24, color: color(0xff2333, alpha: 0.65).cgColor)
                color(0xff2a38).setStroke()
                xPath.lineWidth = 44
                xPath.stroke()
                ctx.restoreGState()

                // Crisp angled "NOT US." / "NOPE." stamp right at center of X
                ctx.saveGState()
                ctx.translateBy(x: cardR.midX, y: cardR.midY)
                ctx.rotate(by: -0.11)
                let stampR = CGRect(x: -165, y: -48, width: 330, height: 96)
                drawRoundedBox(
                    ctx, rect: stampR, radius: 22,
                    fill: color(0xd91c28),
                    stroke: color(0xffffff, alpha: 0.95),
                    lineWidth: 5,
                    shadowColor: color(0x000000, alpha: 0.55),
                    shadowBlur: 24, shadowY: -8
                )
                drawText("NOPE.", centerX: 0, centerY: 0, font: roundedFont(52, weight: .heavy), color: color(0xffffff), kern: 3.0)
                ctx.restoreGState()

                ctx.restoreGState()
            }

            ctx.restoreGState()
            let hookA = clamp01(1 - swipeP * 2.4)
            if hookA > 0.01 {
                drawHookPill(ctx, text: "Why are timer apps $9.99/week now?", centerX: w / 2, centerY: 1695, dark: true, alpha: hookA)
                ctx.saveGState()
                ctx.setAlpha(hookA)
                let otherR = CGRect(x: w / 2 - 170, y: 1555, width: 340, height: 50)
                drawRoundedBox(ctx, rect: otherR, radius: 25, fill: color(0x3a1218, alpha: 0.92), stroke: color(0xff4757, alpha: 0.65), lineWidth: 2)
                drawText("✕  OTHER TIMER APPS", centerX: otherR.midX, centerY: otherR.midY, font: sansFont(22, weight: .heavy), color: color(0xff8e96))
                ctx.restoreGState()
            }
        }

        if t > 7.4 {
            let ctaA = easeOutCubic(CGFloat((t - 7.4) / 0.45))
            drawFooterCTA(ctx, title: "Tick & Kin · Free, offline, no login", subtitle: "Just open and hit start · App Store", y: 292, alpha: ctaA, dark: false)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 11: Poke 5 Desk Buddies Reaction Chain (ASMR Cute Dopamine) (10.0s)
    // -------------------------------------------------------------------------
    struct PokeStop {
        let comp: Companion
        let line: String
        let voicePath: String
    }
    let pokes: [PokeStop] = [
        PokeStop(comp: .mochi,  line: "Mrrp! Back to work?", voicePath: "Banke/Audio/Voices/en/mochi/poke.m4a"),
        PokeStop(comp: .pebble, line: "Hehe, that tickles!", voicePath: "Banke/Audio/Voices/en/pebble/poke.m4a"),
        PokeStop(comp: .bean,   line: "One espresso coming up.", voicePath: "Banke/Audio/Voices/en/bean/poke.m4a"),
        PokeStop(comp: .atlas,  line: "Hoo! Eyes on the page.", voicePath: "Banke/Audio/Voices/en/atlas/poke.m4a"),
        PokeStop(comp: .cove,   line: "Arf! You got this!", voicePath: "Banke/Audio/Voices/en/pebble/greeting.m4a")
    ]

    try renderVideo(
        filename: "11-poke-all-5-reaction-chain.mp4",
        qaTimes: [1.1, 3.1, 5.1, 9.1],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-pop-cute.wav", delayMs: 650, gain: 0.9),
            .app(pokes[0].voicePath, delayMs: 760, gain: 1.05),
            .tmp("tk-pop-cute.wav", delayMs: 2650, gain: 0.9),
            .app(pokes[1].voicePath, delayMs: 2760, gain: 1.05),
            .tmp("tk-pop-cute.wav", delayMs: 4650, gain: 0.9),
            .app(pokes[2].voicePath, delayMs: 4760, gain: 1.05),
            .tmp("tk-pop-cute.wav", delayMs: 6650, gain: 0.9),
            .app(pokes[3].voicePath, delayMs: 6760, gain: 1.05),
            .tmp("tk-pop-cute.wav", delayMs: 8450, gain: 0.9),
            .app(pokes[4].voicePath, delayMs: 8560, gain: 1.05)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let idx = min(4, Int(t / 2.0))
        let segT = t - Double(idx) * 2.0
        let stop = pokes[idx]
        let theme = AppTheme.forCompanion(stop.comp)
        let pokeAt: Double = (idx == 4) ? 0.45 : 0.65
        let isPoked = segT >= pokeAt

        drawRealRoomBackdrop(ctx, room: stop.comp.duoRoom, canvasRect: full, ledgeTopDownY: h * 0.60, characterCenterX: w / 2)
        drawRoomAtmosphere(ctx, room: stop.comp.duoRoom, rect: full, t: t)

        // Subtle top/bottom gradient for legibility
        if let g = NSGradient(starting: color(0x11151d, alpha: 0.42), ending: color(0x11151d, alpha: 0)) {
            g.draw(in: CGRect(x: 0, y: h - 380, width: w, height: 380), angle: -90)
        }

        // Real App Header bar at top (below TikTok safe zone)
        drawAppHeaderBar(ctx, rect: CGRect(x: 68, y: 1525, width: w - 136, height: 74), companionName: stop.comp.name, theme: theme)
        drawHookPill(ctx, text: "Poking 5 desk buddies instead of studying", centerX: w / 2, centerY: 1685, dark: true)

        // Squish + bounce jump on poke!
        let dt = max(0, segT - pokeAt)
        let jumpY: CGFloat = isPoked ? CGFloat(sin(min(1, dt / 0.36) * .pi)) * 42 : CGFloat(sin(t * 3.0)) * 5
        let pose: CompanionPose = isPoked ? .happy : .idle

        drawRealAppCompanion(
            ctx, stop.comp, pose: pose, canvasRect: full,
            logicalViewport: CGSize(width: 520, height: 940),
            logicalStageTop: 180, logicalStageHeight: 500, logicalLedgeY: 564,
            bobY: jumpY, boostFactor: 0.96
        )

        if isPoked && dt < 0.78 {
            drawSparkles(ctx, center: CGPoint(x: w / 2, y: 980), radius: 195, progress: CGFloat(dt / 0.78), accent: theme.accent)
        }

        // Finger poke right onto companion
        if segT >= pokeAt - 0.32 && segT < pokeAt + 0.36 {
            let fa = min(easeOutCubic(CGFloat((segT - (pokeAt - 0.32)) / 0.16)), easeOutCubic(CGFloat((pokeAt + 0.36 - segT) / 0.18)))
            let pulse: CGFloat = segT >= pokeAt ? CGFloat((segT - pokeAt) / 0.36) : 0
            drawTouchIndicator(ctx, at: CGPoint(x: w / 2 + 28, y: 930), pressed: segT >= pokeAt - 0.04 && segT < pokeAt + 0.14, pulse: pulse, alpha: fa)
        }

        // Speech pill popping cleanly above companion!
        if isPoked {
            let popA = easeOutCubic(CGFloat(dt / 0.18))
            drawSpeechPill(ctx, text: stop.line, centerX: w / 2, centerY: 1385, alpha: popA)
        }

        // Bottom mini progress counter + compact real flip clock
        let miniCard = CGRect(x: 92, y: 400, width: w - 184, height: 225)
        drawRoundedBox(ctx, rect: miniCard, radius: 32, fill: color(0xfffdf8, alpha: 0.93), stroke: color(0xffffff, alpha: 0.8), lineWidth: 2, shadowColor: color(0x0b1018, alpha: 0.24), shadowBlur: 28, shadowY: -10)
        drawLeftText("POKE \(idx + 1) OF 5 · \(stop.comp.name.uppercased())", x: miniCard.minX + 34, centerY: miniCard.maxY - 38, font: sansFont(22, weight: .heavy), color: color(theme.accent))
        drawMacroFlipClock(ctx, centerX: miniCard.midX, centerY: miniCard.minY + 95, tileW: 112, tileH: 130, oldSeconds: 1500, newSeconds: 1500, flipProgress: 0, theme: theme)

        if t > 8.2 {
            drawFooterCTA(ctx, title: "Tick & Kin · 15 cozy desk buddies", subtitle: "Tap them anytime · Free on App Store", y: 270, alpha: easeOutCubic(CGFloat((t - 8.2) / 0.45)), dark: true)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 12: 2:14 AM Rain-Streaked Cram Session POV (Midnight Café) (10.5s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "12-2am-cram-session-pov.mp4",
        qaTimes: [1.5, 4.5, 7.5, 9.6],
        durationSec: 10.5,
        audioCues: [
            .app("Banke/Audio/Voices/en/jun/greeting.m4a", delayMs: 900, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 2000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 3000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 4000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 5000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 6000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 7000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 8000, gain: 0.85),
            .tmp("tk-flip-click.wav", delayMs: 9000, gain: 0.85),
            .app("Banke/Audio/Effects/bell.wav", delayMs: 9400, gain: 0.35)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.jun)

        // Full-bleed Midnight Café backdrop with slow cozy drift + animated rain streaks!
        let pan = lerp(-18, 22, CGFloat(t / 10.5))
        drawRealRoomBackdrop(ctx, room: .cafe, canvasRect: full, ledgeTopDownY: h * 0.56, characterCenterX: w / 2, panX: pan)
        drawRainStreaks(ctx, rect: full, t: t, alpha: 0.65)
        drawRoomAtmosphere(ctx, room: .cafe, rect: full, t: t, alpha: 0.9)

        // Warm atmospheric espresso shadow vignette
        if let g = NSGradient(starting: color(0x160f0b, alpha: 0.58), ending: color(0x160f0b, alpha: 0)) {
            g.draw(in: CGRect(x: 0, y: h - 420, width: w, height: 420), angle: -90)
        }
        if let g2 = NSGradient(starting: color(0x160f0b, alpha: 0.76), ending: color(0x160f0b, alpha: 0)) {
            g2.draw(in: CGRect(x: 0, y: 0, width: w, height: 760), angle: 90)
        }

        // Timestamp + POV caption pill
        drawHookPill(ctx, text: "POV: 2:14 AM and you finally locked in", centerX: w / 2, centerY: 1690, dark: true)
        drawPosturePill(ctx, text: "Midnight Café · Rain outside · Essay due at 9", centerX: w / 2, centerY: 1600, dark: true)

        // Full-height Jun writing at the counter!
        drawRealAppCompanion(
            ctx, .jun, pose: .focus, canvasRect: full,
            logicalViewport: CGSize(width: 540, height: 960),
            logicalStageTop: 150, logicalStageHeight: 500, logicalLedgeY: 538,
            bobY: CGFloat(sin(t * 2.2)) * 3.5, boostFactor: 0.90
        )

        if t >= 0.85 && t < 4.4 {
            let sa = min(easeOutCubic(CGFloat((t - 0.85) / 0.3)), easeOutCubic(CGFloat((4.4 - t) / 0.45)))
            drawSpeechPill(ctx, text: "Quiet night. Let's finish a few pages.", centerX: w / 2, centerY: 1415, alpha: sa)
        }

        // Authentic warm frosted Timer Card ticking live!
        let secsElapsed = t < 2.0 ? 0 : Int(floor(t - 2.0)) + 1
        let oldS = 2700 - max(0, secsElapsed - 1)
        let newS = 2700 - secsElapsed
        let flipP: CGFloat = t < 2.0 ? 0 : CGFloat((t - floor(t - 2.0) - 2.0) / 0.44)
        let cardR = CGRect(x: 64, y: 400, width: w - 128, height: 390)
        drawRealTimerCard(
            ctx, rect: cardR, phaseLabel: "LATE NIGHT FOCUS · 45 MIN",
            oldSeconds: oldS, newSeconds: newS, flipProgress: flipP,
            progressFraction: CGFloat(min(1, 0.28 + t / 40.0)),
            isRunning: true, buttonPressed: false, completedSessions: 2, theme: theme
        )

        if t > 7.8 {
            drawFooterCTA(ctx, title: "Tick & Kin · Midnight Café", subtitle: "Cozy offline desk clock · Free on App Store", y: 274, alpha: easeOutCubic(CGFloat((t - 7.8) / 0.5)), dark: true)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 13: Parent Homework Hack on iPad (15:00 reading timer) (10.5s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "13-parent-homework-hack.mp4",
        qaTimes: [1.5, 4.3, 6.6, 9.2],
        durationSec: 10.5,
        audioCues: [
            .tmp("tk-tap-soft.wav", delayMs: 2100, gain: 0.85),
            .tmp("tk-tap-soft.wav", delayMs: 3650, gain: 0.9),
            .app("Banke/Audio/Voices/en/pip/3.m4a", delayMs: 3900, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/2.m4a", delayMs: 4500, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/1.m4a", delayMs: 5100, gain: 1.05),
            .app("Banke/Audio/Voices/en/pip/go.m4a", delayMs: 5700, gain: 1.05),
            .tmp("tk-flip-click.wav", delayMs: 6350, gain: 0.95),
            .tmp("tk-flip-click.wav", delayMs: 7350, gain: 0.95),
            .app("Banke/Audio/Effects/bell.wav", delayMs: 8250, gain: 0.72),
            .app("Banke/Audio/Voices/en/pip/focusComplete.m4a", delayMs: 8550, gain: 1.05)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.pip)
        drawBackground(ctx, rect: full, top: 0xf7efe4, bot: 0xecdfce)

        drawHookPill(ctx, text: "How we stopped arguing over 15 mins of reading", centerX: w / 2, centerY: 1685, dark: false)

        // Step badge directly under hook
        let stepTxt: String
        if t < 3.5 { stepTxt = "Step 1 · Kid picks 15 minutes on the iPad" }
        else if t < 8.1 { stepTxt = "Step 2 · Pip counts down · zero ads, offline safe" }
        else { stepTxt = "Step 3 · Soft chime when reading time is done!" }
        drawPosturePill(ctx, text: stepTxt, centerX: w / 2, centerY: 1585, dark: false)

        // Landscape iPad centered cleanly (w=996, h=710)
        let padW: CGFloat = 996, padH: CGFloat = 710
        let padRect = CGRect(x: (w - padW) / 2, y: 660, width: padW, height: padH)

        drawIPadShell(ctx, outerRect: padRect) { screen in
            let ledgeTD = screen.height * 0.69
            let leftCenterX = screen.minX + screen.width * 0.24
            drawRealRoomBackdrop(ctx, room: .study, canvasRect: screen, ledgeTopDownY: ledgeTD, characterCenterX: leftCenterX, isLandscape: true)
            drawRoomAtmosphere(ctx, room: .study, rect: screen, t: t)

            drawAppHeaderBar(ctx, rect: CGRect(x: screen.minX + 20, y: screen.maxY - 76, width: screen.width * 0.43, height: 56), companionName: "Pip", theme: theme)

            let isDone = t >= 8.2
            let isRunning = t >= 3.7
            let pose: CompanionPose = isDone ? .happy : (t >= 5.7 ? .focus : .idle)
            let leftArea = CGRect(x: screen.minX, y: screen.minY, width: screen.width * 0.45, height: screen.height)
            let bounce: CGFloat = isDone ? CGFloat(sin(min(1, (t - 8.2) / 0.45) * .pi)) * 22 : 0
            drawRealAppCompanion(
                ctx, .pip, pose: pose, canvasRect: leftArea,
                logicalViewport: CGSize(width: 500, height: 800),
                logicalStageTop: 84, logicalStageHeight: 680, logicalLedgeY: 552,
                bobY: CGFloat(sin(t * 2.8)) * 4 + bounce, boostFactor: 1.06
            )
            if isDone && t < 9.4 {
                drawSparkles(ctx, center: CGPoint(x: leftArea.midX, y: leftArea.midY + 45), radius: 145, progress: CGFloat((t - 8.2) / 1.2), accent: theme.accent)
            }

            // Right side: Timer Card + interactive duration slider during setup!
            let cardR = CGRect(x: screen.minX + screen.width * 0.455, y: screen.midY - 220, width: screen.width * 0.52, height: 430)

            let mins: Int
            if t < 1.1 { mins = 25 }
            else if t < 2.6 { mins = Int(round(lerp(25, 15, easeInOutCubic(CGFloat((t - 1.1) / 1.4))))) }
            else { mins = 15 }

            let oldS: Int, newS: Int
            let flipP: CGFloat
            let prog: CGFloat
            if t < 6.35 {
                oldS = mins * 60; newS = mins * 60; flipP = 0; prog = 0
            } else if t < 7.35 {
                oldS = 900; newS = 899; flipP = CGFloat((t - 6.35) / 0.42); prog = 0.08
            } else if t < 8.15 {
                oldS = 899; newS = 898; flipP = CGFloat((t - 7.35) / 0.42); prog = 0.16
            } else {
                oldS = 1; newS = 0; flipP = CGFloat((t - 8.15) / 0.45); prog = 1.0
            }

            drawRealTimerCard(
                ctx, rect: cardR, phaseLabel: isDone ? "DONE · GREAT JOB!" : "READING TIME",
                oldSeconds: oldS, newSeconds: newS, flipProgress: flipP,
                progressFraction: prog, isRunning: isRunning && !isDone,
                buttonPressed: t >= 3.55 && t < 3.78,
                completedSessions: isDone ? 1 : 0, theme: theme
            )

            // Slider overlay during setup (t = 0.6..3.3)
            if t < 3.35 {
                let sa = t > 2.95 ? easeOutCubic(CGFloat((3.35 - t) / 0.4)) : 1.0
                ctx.saveGState(); ctx.setAlpha(sa)
                let slBox = CGRect(x: cardR.minX + 24, y: cardR.minY + 88, width: cardR.width - 48, height: 44)
                drawRoundedBox(ctx, rect: slBox, radius: 14, fill: color(0xfffaf2, alpha: 0.96), stroke: color(theme.accent, alpha: 0.25), lineWidth: 1.5)
                drawDurationSlider(ctx, rect: slBox, minutes: mins, minM: 5, maxM: 45, accent: theme.accent, highlighted: t >= 1.0 && t <= 2.65)
                if t >= 0.9 && t < 2.75 {
                    let frac = CGFloat(mins - 5) / 40.0
                    let kx = slBox.minX + 16 + (slBox.width - 32) * frac
                    drawTouchIndicator(ctx, at: CGPoint(x: kx, y: slBox.midY), pressed: t >= 1.1 && t <= 2.55, pulse: 0, alpha: 0.92)
                }
                ctx.restoreGState()
            }

            // Finger tapping Start focusing (t = 3.4..3.9)
            if t >= 3.35 && t < 3.95 {
                let fa = min(easeOutCubic(CGFloat((t - 3.35) / 0.16)), easeOutCubic(CGFloat((3.95 - t) / 0.16)))
                drawTouchIndicator(ctx, at: CGPoint(x: cardR.midX, y: cardR.minY + 52), pressed: t >= 3.55 && t < 3.78, pulse: t >= 3.62 ? CGFloat((t - 3.62) / 0.3) : 0, alpha: fa)
            }

            // Speech bubble for Pip
            if t >= 3.85 && t < 6.4 {
                let txt = t < 4.45 ? "Three..." : (t < 5.05 ? "Two..." : (t < 5.65 ? "One..." : "Let's read!"))
                drawSpeechPill(ctx, text: txt, centerX: leftArea.midX, centerY: screen.maxY - 122, alpha: 1.0)
            } else if isDone {
                drawSpeechPill(ctx, text: "Time's up! Amazing job!", centerX: leftArea.midX, centerY: screen.maxY - 122, alpha: easeOutCubic(CGFloat((t - 8.2) / 0.25)))
            }
        }

        // Clean parent trust pills below iPad (above bottom safe zone)
        let pillsY: CGFloat = 560
        let tags = ["No ads", "Works offline", "Kid-safe voices"]
        for (i, tag) in tags.enumerated() {
            let cx = 210 + CGFloat(i) * 330
            drawRoundedBox(ctx, rect: CGRect(x: cx - 142, y: pillsY - 28, width: 284, height: 56), radius: 28, fill: color(0xffffff, alpha: 0.92), stroke: color(theme.accent, alpha: 0.18), lineWidth: 1.6, shadowColor: color(0x000000, alpha: 0.08), shadowBlur: 14, shadowY: -4)
            drawText("✓  \(tag)", centerX: cx, centerY: pillsY, font: sansFont(24, weight: .bold), color: color(0x283644))
        }

        if t > 7.8 {
            drawFooterCTA(ctx, title: "Tick & Kin · iPad & iPhone", subtitle: "Free offline study timer for kids · App Store", y: 388, alpha: easeOutCubic(CGFloat((t - 7.8) / 0.5)), dark: false)
        }
    }

    // -------------------------------------------------------------------------
    // VIDEO 14: Extreme Macro 4-Flap Drop (Oddly Satisfying 10:00 -> 09:59 -> 00:00) (10.0s)
    // -------------------------------------------------------------------------
    try renderVideo(
        filename: "14-wait-for-the-flip-00-00.mp4",
        qaTimes: [1.5, 4.2, 7.2, 9.2],
        durationSec: 10.0,
        audioCues: [
            .tmp("tk-flip-click.wav", delayMs: 1000, gain: 1.0),
            .tmp("tk-flip-click.wav", delayMs: 2200, gain: 1.0),
            .tmp("tk-quad-clack.wav", delayMs: 3600, gain: 1.15),
            .tmp("tk-whoosh.wav", delayMs: 5350, gain: 0.7),
            .tmp("tk-flip-click.wav", delayMs: 6000, gain: 1.0),
            .tmp("tk-flip-click.wav", delayMs: 7000, gain: 1.0),
            .tmp("tk-quad-clack.wav", delayMs: 8000, gain: 1.15),
            .app("Banke/Audio/Effects/bell.wav", delayMs: 8250, gain: 0.78),
            .app("Banke/Audio/Voices/en/mochi/focusComplete.m4a", delayMs: 8600, gain: 1.0)
        ]
    ) { ctx, w, h, t in
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let theme = AppTheme.forCompanion(.mochi)
        drawBackground(ctx, rect: full, top: 0x182534, bot: 0x0e1722)

        // Soft warm desk spotlight glow behind the giant macro clock
        let space = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(colorsSpace: space, colors: [color(0x5284b5, alpha: 0.28).cgColor, color(0x0e1722, alpha: 0).cgColor] as CFArray, locations: [0, 1]) {
            ctx.drawRadialGradient(grad, startCenter: CGPoint(x: w / 2, y: 980), startRadius: 0, endCenter: CGPoint(x: w / 2, y: 980), endRadius: 560, options: [])
        }

        drawHookPill(ctx, text: "Wait for all 4 flaps to drop at once", centerX: w / 2, centerY: 1680, dark: true)

        // Subtle phase tag
        let subTag = t < 3.6 ? "10:02 → 09:59 · Sound on" : (t < 5.5 ? "All four flaps dropped together" : (t < 8.0 ? "Now wait for 00:00..." : "Session complete!"))
        drawPosturePill(ctx, text: subTag, centerX: w / 2, centerY: 1580, dark: true)

        // Mochi peeking from above the giant clock card, jumping up happily at 00:00!
        let celebrateP = t >= 8.15 ? easeOutCubic(CGFloat((t - 8.15) / 0.45)) : 0
        let mochiY: CGFloat = lerp(1110, 1185, celebrateP) + CGFloat(sin(t * 3.0)) * 5
        let mochiImg = spritePose(.mochi, pose: t >= 8.15 ? .happy : (t >= 3.6 && t < 5.2 ? .happy : .focus))
        let mSize: CGFloat = 380
        ctx.draw(mochiImg, in: CGRect(x: w / 2 - mSize / 2, y: mochiY - 60, width: mSize, height: mSize))
        if t >= 8.15 && t < 9.5 {
            drawSparkles(ctx, center: CGPoint(x: w / 2, y: 1320), radius: 210, progress: CGFloat((t - 8.15) / 1.35), accent: 0x76b8f5)
        }

        // Giant frosted tray behind the extreme macro flip clock
        let trayR = CGRect(x: 40, y: 620, width: w - 80, height: 520)
        drawRoundedBox(
            ctx, rect: trayR, radius: 44,
            fill: color(0xfffdf8, alpha: 0.96),
            stroke: color(0xffffff, alpha: 0.85),
            lineWidth: 3,
            shadowColor: color(0x000000, alpha: 0.48),
            shadowBlur: 52, shadowY: -18
        )

        // Compute exact macro countdown beats
        let oldS: Int, newS: Int
        let flipP: CGFloat
        if t < 1.0 {
            oldS = 602; newS = 602; flipP = 0
        } else if t < 2.2 {
            oldS = 602; newS = 601; flipP = CGFloat((t - 1.0) / 0.46)
        } else if t < 3.6 {
            oldS = 601; newS = 600; flipP = CGFloat((t - 2.2) / 0.46)
        } else if t < 5.5 {
            // THE BIG 4-FLAP DROP: 10:00 -> 09:59 (slow-mo crisp 0.65s drop!)
            oldS = 600; newS = 599; flipP = CGFloat((t - 3.6) / 0.68)
        } else if t < 6.0 {
            oldS = 3; newS = 3; flipP = 0
        } else if t < 7.0 {
            oldS = 3; newS = 2; flipP = CGFloat((t - 6.0) / 0.46)
        } else if t < 8.0 {
            oldS = 2; newS = 1; flipP = CGFloat((t - 7.0) / 0.46)
        } else {
            oldS = 1; newS = 0; flipP = CGFloat((t - 8.0) / 0.56)
        }

        drawLeftText(t >= 8.0 ? "COMPLETE" : "FOCUS · REAL 3D FLAP PHYSICS", x: trayR.minX + 42, centerY: trayR.maxY - 46, font: sansFont(24, weight: .heavy), color: color(theme.accent))
        // EXTREME MACRO FLIP CLOCK (204 x 285 tiles!)
        drawMacroFlipClock(ctx, centerX: w / 2, centerY: trayR.midY - 12, tileW: 202, tileH: 286, oldSeconds: oldS, newSeconds: newS, flipProgress: flipP, theme: theme)

        // Crisp progress bar at bottom of tray
        let barR = CGRect(x: trayR.minX + 44, y: trayR.minY + 46, width: trayR.width - 88, height: 12)
        drawRoundedBox(ctx, rect: barR, radius: 6, fill: color(0xe4ddd2))
        let frac: CGFloat = t < 5.5 ? lerp(0.58, 0.62, CGFloat(t / 5.5)) : lerp(0.94, 1.0, CGFloat((t - 5.5) / 2.8))
        drawRoundedBox(ctx, rect: CGRect(x: barR.minX, y: barR.minY, width: barR.width * clamp01(frac), height: barR.height), radius: 6, fill: color(theme.accent))

        if t > 8.15 {
            drawFooterCTA(ctx, title: "Tick & Kin · Tactile Flip Clock", subtitle: "Real sound · Zero ads · Free on App Store", y: 380, alpha: easeOutCubic(CGFloat((t - 8.15) / 0.45)), dark: true)
        }
    }
}

@main
struct ViralBatchARunner {
    static func main() {
        do {
            try ensureViralSFX()
            try renderViralBatchA()
            print("VIRAL BATCH A (09-14) COMPLETE.")
        } catch {
            fputs("Error: \(error)\n", stderr)
            exit(1)
        }
    }
}
