#!/usr/bin/env python3
"""
Builds a 100% self-contained Design/LaunchKit/launch-hub.html with all images
and MP4 videos embedded as base64 data URIs, zero external refs, interactive
localStorage checklists, live placeholder substitution, and 1-click copy buttons.
"""
import base64
import html
import json
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path("/Users/davidjiang/Documents/GitHub/whaleTimer/ios/Design/LaunchKit")
IMG_DIR = ROOT / "images"
VID_DIR = ROOT / "videos"
OUT_HTML = ROOT / "launch-hub.html"


def img_to_data_uri(path: Path, max_dim: int = 1280) -> tuple[str, str]:
    size_mb = path.stat().st_size / (1024 * 1024)
    with tempfile.NamedTemporaryFile(suffix=".jpg", delete=False) as tf:
        tmp_path = Path(tf.name)
    try:
        subprocess.run(
            [
                "sips",
                "-s", "format", "jpeg",
                "-s", "formatOptions", "86",
                "-Z", str(max_dim),
                str(path),
                "--out", str(tmp_path),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        raw = tmp_path.read_bytes()
    finally:
        tmp_path.unlink(missing_ok=True)
    b64 = base64.b64encode(raw).decode("ascii")
    return f"data:image/jpeg;base64,{b64}", f"{size_mb:.1f} MB PNG"


def vid_to_data_uri(path: Path) -> tuple[str, str]:
    raw = path.read_bytes()
    size_mb = len(raw) / (1024 * 1024)
    b64 = base64.b64encode(raw).decode("ascii")
    return f"data:video/mp4;base64,{b64}", f"{size_mb:.2f} MB MP4"


def main():
    # Encode videos
    video_specs = [
        (
            "video-01-tiktok-dawn-patrol.mp4",
            "TikTok / Reels / Shorts #1 — Dawn Patrol 6 AM POV",
            "720×1280 (9:16) · 11.0s · Maris voice + 3-2-1-Go + chime",
            "TikTok, Instagram Reels, YouTube Shorts (Day 2)",
        ),
        (
            "video-02-world-switcher-reel.mp4",
            "TikTok / Reels / Shorts #2 — 4 Worlds Showcase",
            "720×1280 (9:16) · 10.5s · Mochi voice + 4 painted worlds",
            "TikTok, Instagram Reels, YouTube Shorts (Day 6)",
        ),
        (
            "video-03-landscape-demo-x-reddit.mp4",
            "Landscape Demo — Live Countdown & Break Celebration",
            "1280×720 (16:9) · 10.0s · 00:03→00:00 + completion chime + happy Maris",
            "Product Hunt Gallery #1, X/Twitter, Reddit Video, Bluesky (Day 1–2)",
        ),
        (
            "video-04-hook-adhd-guiltfree.mp4",
            "Vertical Hook #4 — ADHD / Anti-Guilt (No Dead Trees)",
            "720×1280 (9:16) · 10.5s · Pip voice + chime · 'Quit when a virtual tree died?'",
            "TikTok, IG Reels, YT Shorts — ADHD / Gentle Productivity (Day 4)",
        ),
        (
            "video-05-hook-iphone-duo.mp4",
            "Vertical Hook #5 — Foldable Tabletop Desk Clock",
            "720×1280 (9:16) · 10.5s · Mochi voice + chime · Fold your phone into a cozy flip clock",
            "TikTok, IG Reels, YT Shorts — Desk Setup / Hardware Aesthetic (Day 6)",
        ),
        (
            "video-06-hook-midnight-cafe.mp4",
            "Vertical Hook #6 — Midnight Café Late-Night Finals",
            "720×1280 (9:16) · 10.5s · Jun voice + 3-2-1-Go + chime · Finals past midnight",
            "TikTok, IG Reels, YT Shorts — Late-Night StudyTok / Finals (Day 10)",
        ),
        (
            "video-07-hook-parent-ipad.mp4",
            "Vertical Hook #7 — Parent / Kid Offline iPad Homework",
            "720×1280 (9:16) · 10.5s · Pebble voice + 00:00 chime · Zero ads, zero nagging",
            "TikTok, IG Reels, YT Shorts — Parenting / ADHD Homework (Day 12)",
        ),
    ]
    videos_data = []
    for fname, title, meta, where in video_specs:
        p = VID_DIR / fname
        uri, sz = vid_to_data_uri(p)
        videos_data.append(
            {"file": f"videos/{fname}", "title": title, "meta": f"{meta} · {sz}", "where": where, "uri": uri}
        )

    # Encode images
    image_specs = [
        ("card-no-sub-hero.png", "Reddit / PH / X Hero Card", "1600×900 (16:9)", "Reddit image posts, PH Gallery #2, X, Press"),
        ("02-harbor-iphone-hero.png", "Editorial Banner — Harbor iPhone Hero", "3840×1646", "App Store / Web Hero, PH, 9to5Mac & MacStories"),
        ("03-worlds-trio-studio.png", "Editorial Banner — 3 Worlds Studio", "3840×1646", "PH Gallery #3, AlternativeTo, Press"),
        ("01-harbor-cinema.png", "Editorial Banner — Dawn Patrol Cinema", "3840×1646", "X Header, Blog / Newsletter Banner"),
        ("duo-desk-morning.png", "Foldable Phone Tabletop Desk Photo", "Folded desk framing", "X / DeskTok, PH Gallery #4 (note: foldable phone, not iPad)"),
        ("pinterest-pin-dawn.png", "Pinterest Pin #1 — Dawn Patrol Sunrise Harbor", "1000×1500 (2:3)", "Pinterest → tick-and-kin.theory-a.com/timer (Day 3)"),
        ("pinterest-pin-cafe.png", "Pinterest Pin #2 — Midnight Café Cozy Desk", "1000×1500 (2:3)", "Pinterest → tick-and-kin.theory-a.com/timer (Day 5)"),
        ("pinterest-pin-academy.png", "Pinterest Pin #3 — Moonlight Academy Dark Academia", "1000×1500 (2:3)", "Pinterest → tick-and-kin.theory-a.com/timer (Day 8)"),
        ("pinterest-pin-orbital.png", "Pinterest Pin #4 — Orbital Night Shift Deep Work", "1000×1500 (2:3)", "Pinterest → tick-and-kin.theory-a.com/timer (Day 12)"),
        ("carousel-01-hook.png", "Carousel Slide 1 — The Hook", "1080×1350 (4:5)", "TikTok Photo Mode & IG Carousel (1/4)"),
        ("carousel-02-free.png", "Carousel Slide 2 — Free Starter Trio", "1080×1350 (4:5)", "TikTok Photo Mode & IG Carousel (2/4)"),
        ("carousel-03-worlds.png", "Carousel Slide 3 — 4 Optional Worlds", "1080×1350 (4:5)", "TikTok Photo Mode & IG Carousel (3/4)"),
        ("carousel-04-dawn.png", "Carousel Slide 4 — Meet Dawn Patrol CTA", "1080×1350 (4:5)", "TikTok Photo Mode & IG Carousel (4/4)"),
    ]
    images_data = []
    for fname, title, dims, where in image_specs:
        p = IMG_DIR / fname
        uri, sz = img_to_data_uri(p, max_dim=1100)
        images_data.append(
            {"file": f"images/{fname}", "title": title, "meta": f"{dims} · {sz}", "where": where, "uri": uri}
        )

    prep_items = [
        ("prep-url", "Paste your exact App Store URL in the Live Link Bar above (auto-fills every post & email)."),
        ("prep-codes", "Generate 40–50 App Store Promo Codes in App Store Connect (Dawn Patrol or Four-Pack Collection)."),
        ("prep-promies", "Upload 30 promo codes to Promies.net and paste your Promies link in the bar above (required for r/AppHookup)."),
        ("prep-reddit", "Confirm you are using an aged Reddit account with real karma (do NOT launch from a fresh 0-karma alt)."),
        ("prep-dirs", "Log into Product Hunt, AlternativeTo, Uneed, MicroLaunch, Peerlist & IndieHackers (we can pre-fill with ego-lite)."),
        ("prep-wedge", "Upload Design/LaunchKit/web-timer-wedge.html to tick-and-kin.theory-a.com/timer so Pinterest & bio traffic can try the flip clock in-browser."),
        ("prep-raw", "Optional high-ROI bonus: film one 10–12s raw clip of your iPhone/iPad on a real desk + snap a real iPad photo for r/ipad."),
    ]

    schedule_items = [
        ("day-1", "Day 1 (Tue)", "Submit AlternativeTo + Uneed + MicroLaunch + Peerlist + IndieAppCircle; post X/Bluesky (video-03) + r/SideProject."),
        ("day-2", "Day 2 (Wed)", "Launch Product Hunt (12:01 AM PT); email 9to5Mac, MacStories & AppAdvice; post Short-Form #1 (video-01 Dawn Patrol)."),
        ("day-3", "Day 3 (Thu)", "Post r/iosapps (or monthly App Shelf if <30 days live); send Creator Batch 1 (#1–5); pin Pinterest #1 (Dawn Patrol → /timer)."),
        ("day-4", "Day 4 (Fri)", "Post Show HN (~9 AM ET); post 4-slide Carousel on TikTok Photo Mode & IG; post Vertical Hook #4 (video-04 ADHD anti-guilt)."),
        ("day-5", "Day 5 (Sat)", "Post r/iOSProgramming (Saturdays only!); send Creator Batch 2 (#6–10); pin Pinterest #2 (Midnight Café → /timer)."),
        ("day-6", "Day 6–7", "Post Video #5 (foldable desk clock) & Video #2 (4 worlds); reply to every comment on PH, Reddit, and HN."),
        ("day-8", "Day 8 (Tue)", "Modmail r/AppHookup 24h prior, then post Promies giveaway; post r/indiehackers; pin Pinterest #3 (Moonlight Academy → /timer)."),
        ("day-10", "Day 10 (Thu)", "Post r/ipad (real iPad desk photo or card-no-sub-hero.png); send Creator Batch 3 (#11–14); post Video #6 (Midnight Café finals)."),
        ("day-12", "Day 12 (Sat)", "Post Vertical Hook #7 (video-07 Parent/Kid iPad Homework); pin Pinterest #4 (Orbital Night Shift → /timer)."),
        ("day-ongoing", "Day 14+", "Audit Saves+Comments across all 7 videos to double down on winning hook + run Tier A Intent-Listening Radar (/schedule)."),
    ]

    posts = [
        {
            "id": "post-sideproject",
            "category": "Reddit",
            "channel": "r/SideProject",
            "timing": "Day 1",
            "asset": "videos/video-03-landscape-demo-x-reddit.mp4 (or images/card-no-sub-hero.png)",
            "rules": "Show & Tell story-first. Disclose indie dev. Never duplicate verbatim across subs.",
            "title": "I built a flip-clock Pomodoro timer with illustrated companions because I got tired of $8/mo focus subscriptions",
            "body": """Every focus timer I liked either moved behind an $8/mo paywall, asked for an account just to count down 25 minutes, or killed a virtual tree when I answered a text.

So I built Tick & Kin for iPhone and iPad — a tactile flip clock paired with illustrated companions sitting in painted rooms.

- Gentle spoken voices: Soft greetings, 3-2-1 starts, and break chimes — all bundled on-device, zero network calls.
- Native Apple desk feel: Home Screen & Lock Screen Widgets, Dynamic Island Live Activities, and iPad support.
- No subscriptions, ever: The timer and 3 companions (Mochi, Pip, Pebble) are free with no ads or account. Extra companion worlds are optional one-time packs ($3.99 each, or $8.99 once for all 12).

Try the flip clock in your browser: https://tick-and-kin.theory-a.com/timer
App Store: [APP_STORE_URL]

Curious what world you'd want to focus in next — rainy train car, greenhouse at night, or something else?""",
        },
        {
            "id": "post-iosapps",
            "category": "Reddit",
            "channel": "r/iosapps",
            "timing": "Day 3",
            "asset": "images/card-no-sub-hero.png + images/02-harbor-iphone-hero.png",
            "rules": "1 post / 30 days. Requires local karma + explicit dev disclosure + 30+ days live (else use monthly App Shelf thread).",
            "title": "[iOS / iPadOS] [Free + Optional One-Time IAP] Tick & Kin — Offline flip-clock Pomodoro companion with Widgets & Live Activities (No ads, no subscription)",
            "body": """I'm the indie developer behind Tick & Kin — a calm flip-clock focus timer for iPhone and iPad.

Why I built it: Most focus apps on iOS now push $5–$10/mo subscriptions, require sign-up, or rely on guilt streaks. I wanted an offline desk clock I could leave beside my laptop that feels warm and tactile without nagging.

What makes it different:
- Tactile flip clock with room-matched color palettes across 7 painted spaces and 15 illustrated companions.
- Soft spoken start and break prompts bundled locally (9 languages, zero cloud calls).
- Home Screen & Lock Screen Widgets, Dynamic Island Live Activities, and short focus blocks down to 1 minute.

Pricing (transparent):
- Free forever: Full focus timer, flip clock, Widgets/Live Activities, and 3 companions (Mochi, Pip, Pebble). Zero ads, zero accounts.
- Optional one-time IAP: $3.99 per 3-companion world (Midnight Café, Moonlight Academy, Orbital Night Shift, Dawn Patrol), or $8.99 once for all 12 extra companions. No subscriptions.

App Store: [APP_STORE_URL]
Interactive web preview: https://tick-and-kin.theory-a.com/timer

I have a handful of promo codes for the Dawn Patrol harbor pack if anyone wants to try it — drop a comment and I'll send one over.""",
        },
        {
            "id": "post-iosprog",
            "category": "Reddit",
            "channel": "r/iOSProgramming",
            "timing": "Day 5 (SATURDAY ONLY)",
            "asset": "videos/video-03-landscape-demo-x-reddit.mp4",
            "rules": "STRICTLY Saturdays only! 1 app promo/year. Keep it technical & craft-focused.",
            "title": "[Saturday] Tick & Kin 1.2 — SwiftUI flip-clock focus companion with Live Activities, bundled offline audio & StoreKit 2 one-time packs",
            "body": """Sharing Tick & Kin 1.2 (iPhone & iPad) and a few engineering trade-offs from shipping an offline-first focus timer.

Under the hood:
- Palette-driven flip clock: Each painted room defines a coordinated top/bottom tile gradient, seam, hinge highlight, and digit ink so contrast holds across dark orbital decks, warm cafés, and pastel harbors.
- Zero-backend audio & state: All voice lines (9 languages), pose sheets, and timers live on-device — no auth, no analytics SDKs, no remote config.
- WidgetKit + ActivityKit: Just shipped Lock Screen / Dynamic Island Live Activities and Home Screen Widgets in 1.2 so the active companion and countdown stay visible when you lock the phone.
- StoreKit 2 non-consumables over subscriptions: Full timer + 3 companions free; optional $3.99 themed packs / $8.99 bundle.

App Store: [APP_STORE_URL] · Site: https://tick-and-kin.theory-a.com/

Happy to dig into the flip-tile animation, ActivityKit timer sync, or StoreKit 2 bundle setup if anyone's building something similar.""",
        },
        {
            "id": "post-apphookup",
            "category": "Reddit",
            "channel": "r/AppHookup",
            "timing": "Day 8 (Modmail 24h prior!)",
            "asset": "Link post or text with Promies.net link",
            "rules": "STRICT bracketed title. NO launch sales. Use Promies.net (never raw codes). Modmail approval required for IAP promo codes!",
            "title": "[iOS] [Tick & Kin — Dawn Patrol Pack IAP] [$3.99 -> Free (30 Promo Codes)] [Offline flip-clock Pomodoro companion with Widgets & Live Activities, no ads/subs]",
            "body": """Giving away 30 promo codes for the Dawn Patrol harbor pack ($3.99 one-time IAP) in Tick & Kin.

Claim a code: [PROMIES_NET_LINK]
App Store (free timer + 3 companions): [APP_STORE_URL]

Offline flip-clock focus timer for iPhone & iPad with gentle spoken voice cues, Widgets, Live Activities, no ads, no accounts, and no subscriptions.

(Comment if you claim one so folks know when they're gone.)""",
        },
        {
            "id": "post-indiehackers-sub",
            "category": "Reddit",
            "channel": "r/indiehackers",
            "timing": "Day 8",
            "asset": "images/card-no-sub-hero.png",
            "rules": "Use 'Self Promotion' flair. 1 post per product. Frame around pricing/feedback.",
            "title": "Skipping subscriptions on a consumer iOS focus app ($3.99 packs / $8.99 bundle) — how do you balance free-tier generosity vs. conversion?",
            "body": """Most iOS Pomodoro apps charge $5–$10/mo. With Tick & Kin (an offline flip-clock focus companion for iPhone & iPad), I'm testing the opposite:

- Free forever: Full timer, Widgets, Live Activities, and 3 companions — zero ads, zero account.
- Paid: Optional one-time cosmetic worlds ($3.99 per 3-companion pack, or $8.99 once for all 12 extra companions).

Site: https://tick-and-kin.theory-a.com/ · Playable web timer: https://tick-and-kin.theory-a.com/timer · App Store: [APP_STORE_URL]

For anyone who's monetized consumer iOS apps with one-time cosmetic packs instead of subscriptions: did a generous free tier help word-of-mouth enough to offset lower paywall pressure, or did you end up adjusting bundle pricing?""",
        },
        {
            "id": "post-ipad",
            "category": "Reddit",
            "channel": "r/ipad",
            "timing": "Day 10",
            "asset": "Real photo of your iPad on your desk (or images/card-no-sub-hero.png — do NOT attach duo-desk-morning.png, that's a foldable phone!)",
            "rules": "Keep it authentic to iPad desk setups — not hard ad copy.",
            "title": "Turned my iPad into a quiet desk flip clock while working (made an offline companion timer with no subscription)",
            "body": """I like keeping my iPad propped beside my laptop as a dedicated clock while studying, so I built Tick & Kin — a tactile flip clock with illustrated companions and soft spoken break chimes instead of harsh buzzers.

The full timer and 3 companions (Mochi, Pip, Pebble) are free with no ads, account, or subscription. If you want to try the flip clock before downloading, there's a browser version too: https://tick-and-kin.theory-a.com/timer (App Store: [APP_STORE_URL])""",
        },
        {
            "id": "post-adhd-reply",
            "category": "Parenting / ADHD",
            "channel": "r/ADHDparenting · r/homeschooling · r/ADHD (Replies Only)",
            "timing": "Ongoing (when asked!)",
            "asset": "No forced image — keep helpful & human",
            "rules": "NEVER cold-pitch ads here. Only reply when someone asks for a gentle visual/homework timer or Forest alternative. Always disclose you built it.",
            "title": "Helpful Reply Template (customize to their exact question!)",
            "body": """Pairing a big visual countdown with a calm, neutral spoken cue ("Time for a little break") works much better for transitions than loud kitchen buzzers — or apps that punish kids by killing a virtual tree if they glance away.

Full disclosure: I built Tick & Kin for iPhone/iPad, and it covers that exact gap — tactile flip clock, soft spoken start/break prompts, quick 1-to-25 minute blocks, and 100% offline with zero ads and zero accounts, so it's safe to leave open on a kid's iPad. The timer and 3 companions are free (no subscription). Happy to DM a code for extra worlds if your kid enjoys it: [APP_STORE_URL]""",
        },
        {
            "id": "post-hn",
            "category": "Hacker News",
            "channel": "Show HN (news.ycombinator.com/submit)",
            "timing": "Day 4 (~9:00 AM ET)",
            "asset": "URL: https://tick-and-kin.theory-a.com/",
            "rules": "Zero marketing hype. Calm engineering + anti-subscription craft. Post the maker comment immediately after submitting.",
            "title": "Show HN: Tick & Kin – Offline flip-clock Pomodoro companion for iOS and iPadOS",
            "body": """Hi HN — I built Tick & Kin, an offline flip-clock Pomodoro timer for iPhone and iPad.

Most iOS focus timers I tried either pushed $5–$10/mo subscriptions, required an account just to start a 25-minute countdown, or relied on streak-punishment mechanics. I wanted a calm desk clock I could prop beside my laptop without network calls or nags.

Design & technical choices:
- 100% on-device: no accounts, no analytics SDKs, no ads; all voice prompts (9 languages) are bundled locally.
- Tactile flip clock with room-coordinated palettes across 7 painted spaces and 15 illustrated companions.
- Native SwiftUI with Home Screen & Lock Screen Widgets and Dynamic Island Live Activities (just shipped in v1.2).
- Pricing: full timer + 3 companions are free forever; optional themed packs are $3.99 one-time (or $8.99 once for all 12 extra companions). Zero subscriptions.

There's also a standalone browser preview if you want to hear the voices without installing: https://tick-and-kin.theory-a.com/timer
App Store: [APP_STORE_URL]

Would appreciate feedback on the UI, accessibility, or one-time pack pricing.""",
        },
        {
            "id": "post-ph",
            "category": "Directories",
            "channel": "Product Hunt (Launch + Maker Comment)",
            "timing": "Day 2 (12:01 AM PT)",
            "asset": "Gallery: video-03 → card-no-sub-hero → 02-harbor-iphone-hero → 03-worlds-trio-studio → duo-desk-morning",
            "rules": "Tagline: 'Cozy flip-clock focus companion for iOS. Zero subscriptions.' Topics: Productivity, iOS, Design Tools.",
            "title": "Tagline: Cozy flip-clock focus companion for iOS. Zero subscriptions.",
            "body": """Hey Product Hunt — I built Tick & Kin for anyone who wants a warm desk timer without paying $8/month, creating another account, or feeling guilty when life interrupts a 25-minute block.

- Tactile flip clock + illustrated worlds: From a sunlit desk and rainy Midnight Café to a sunrise harbor (Dawn Patrol) and Orbital Night Shift.
- Soft offline voices: Gentle spoken greetings, 3-2-1 starts, and break chimes — zero cloud calls.
- Built for iOS & iPadOS: Lock Screen Live Activities, Home Screen Widgets, and short focus presets down to 1 minute.
- Forever free core: Full timer + 3 companions (Mochi, Pip, Pebble). Optional one-time packs are $3.99 each, or $8.99 once for all 12 extra companions.

You can test the flip clock and voices right in your browser: https://tick-and-kin.theory-a.com/timer
Drop a comment with your favorite world — I'll send promo codes to the first 10 folks who want to unlock a pack.

App Store: [APP_STORE_URL]""",
        },
        {
            "id": "post-alt",
            "category": "Directories",
            "channel": "AlternativeTo + Uneed + MicroLaunch + Peerlist + IndieAppCircle",
            "timing": "Day 1",
            "asset": "images/card-no-sub-hero.png + images/03-worlds-trio-studio.png",
            "rules": "On AlternativeTo, tag as alternative to: Forest, Focus Friend, Flora, Flocus, Session, Be Focused.",
            "title": "Directory Listing Description (Evergreen SEO)",
            "body": """Tick & Kin is an offline iOS and iPadOS flip-clock Pomodoro timer with illustrated companions, painted rooms, gentle spoken voice prompts, Widgets, and Live Activities. Free core timer with 3 companions, zero ads, zero accounts, and optional one-time packs ($3.99 each or $8.99 bundle) instead of subscriptions.

Website: https://tick-and-kin.theory-a.com/
Browser Preview: https://tick-and-kin.theory-a.com/timer
App Store: [APP_STORE_URL]""",
        },
        {
            "id": "post-press-9to5",
            "category": "Apple Press",
            "channel": "9to5Mac Indie App Spotlight (tips@9to5mac.com)",
            "timing": "Day 2",
            "asset": "Attach images/card-no-sub-hero.png + link to images/02-harbor-iphone-hero.png",
            "rules": "Address to Ryan Christoffel. Send individually with a unique promo code.",
            "title": "Subject: Indie App Spotlight: Tick & Kin — offline flip-clock focus companion (zero subscriptions)",
            "body": """Hi Ryan,

Sharing Tick & Kin for Indie App Spotlight — a tactile flip-clock Pomodoro companion for iPhone and iPad built as an offline, no-subscription alternative to Forest and Focus Friend.

Instead of harsh alarms or streak guilt, it pairs a custom flip clock with 15 illustrated companions across 7 painted rooms and soft, bundled offline voice cues. The latest release adds Home Screen & Lock Screen Widgets, Dynamic Island Live Activities, and a sunrise harbor pack (Dawn Patrol).

The full timer and 3 companions are free forever with zero ads or accounts; optional themed packs are a one-time $3.99 (or $8.99 once for all 12 extra companions).

App Store: [APP_STORE_URL] · Web demo: https://tick-and-kin.theory-a.com/timer
Full Four-Pack Collection promo code if you'd like to test: [PROMO_CODE_1]

Thanks,
[YOUR_NAME]""",
        },
        {
            "id": "post-press-macstories",
            "category": "Apple Press",
            "channel": "MacStories (Federico Viticci / John Voorhees) & AppAdvice",
            "timing": "Day 2",
            "asset": "Attach images/card-no-sub-hero.png",
            "rules": "Personalize greeting; include a fresh Four-Pack Collection promo code.",
            "title": "Subject: Tick & Kin: tactile flip-clock focus companion for iPhone & iPad (Widgets, Live Activities, no sub)",
            "body": """Hi Federico / John,

Sharing Tick & Kin for a possible App Debuts / Weekly mention — an offline flip-clock Pomodoro companion for iPhone and iPad with Lock Screen Live Activities, Home Screen Widgets, and soft bundled voice prompts.

It's built for people burnt out on $8/mo focus subscriptions: the full timer and 3 companions are free with zero ads or accounts, and extra illustrated worlds (Midnight Café, Moonlight Academy, Orbital Night Shift, Dawn Patrol) are optional one-time purchases ($3.99 each or $8.99 once for all 12).

App Store: [APP_STORE_URL] · Playable browser preview: https://tick-and-kin.theory-a.com/timer
Promo code for all four packs: [PROMO_CODE_2]

Best,
[YOUR_NAME]""",
        },
        {
            "id": "post-tiktok-1",
            "category": "Short-Form & Social",
            "channel": "TikTok / IG Reels / YT Shorts #1 (Dawn Patrol POV)",
            "timing": "Day 2",
            "asset": "videos/video-01-tiktok-dawn-patrol.mp4",
            "rules": "Sound ON (real Maris voice + 3-2-1-Go + chime). Pin a comment with your App Store / web timer link.",
            "title": "Caption for Video #1 (Dawn Patrol 6 AM POV)",
            "body": """6 AM study block with a tiny lighthouse keeper instead of a blaring phone alarm 🌅⏳ Free flip clock + gentle offline voices on iPhone & iPad — zero ads, zero subscription. Search "Tick & Kin" on the App Store (or try it in your browser via bio).

#studytok #cozydesk #ipadstudy #pomodorotimer #indieapp #focusapp #desksetup""",
        },
        {
            "id": "post-tiktok-2",
            "category": "Short-Form & Social",
            "channel": "TikTok / IG Reels / YT Shorts #2 (4 Worlds Switcher)",
            "timing": "Day 6",
            "asset": "videos/video-02-world-switcher-reel.mp4",
            "rules": "Sound ON (real Mochi voice + chime). Ask viewers which room they pick to boost comments.",
            "title": "Caption for Video #2 (Which Room Tonight?)",
            "body": """Café ☕, Academy 🌙, Space Station 🚀, or Sunrise Harbor 🌅 — which room are you locking in tonight? Search "Tick & Kin" on the App Store (free to start, never a subscription).

#cozydesk #studywithme #pomodoro #iosapp #ipadapps #aestheticdesk""",
        },
        {
            "id": "post-tiktok-4",
            "category": "Short-Form & Social",
            "channel": "Vertical Hook #4 — ADHD / Anti-Guilt (TikTok · Reels · Shorts)",
            "timing": "Day 4",
            "asset": "videos/video-04-hook-adhd-guiltfree.mp4",
            "rules": "Sound ON (Pip voice + chime). High-empathy hook for Forest/streak churners.",
            "title": "Caption for Video #4 (ADHD / Anti-Guilt Hook)",
            "body": """Ever rage-quit a focus app because it killed your virtual tree? 🌿⏳ Meet Tick & Kin — a calm flip clock with soft offline voices and zero guilt streaks. Free on iPhone & iPad, or test the browser clock in bio → [APP_STORE_URL]

#adhdproductivity #adhdstudy #adhdtok #pomodorotimer #focusapp #indieapp""",
        },
        {
            "id": "post-tiktok-5",
            "category": "Short-Form & Social",
            "channel": "Vertical Hook #5 — Foldable Tabletop Desk Clock (TikTok · Reels · Shorts)",
            "timing": "Day 6",
            "asset": "videos/video-05-hook-iphone-duo.mp4",
            "rules": "Sound ON (Mochi voice + chime). Matches the folded phone tabletop desk visual cleanly.",
            "title": "Caption for Video #5 (Foldable Desk Clock Hook)",
            "body": """Fold your phone into a cozy flip clock beside your laptop — or prop up your iPad 🖥️⏳ Illustrated companions, Lock Screen Live Activities, zero monthly subscription. Search "Tick & Kin" on the App Store (web clock in bio) → [APP_STORE_URL]

#desksetup #cozydesk #iphonesetup #ipadsetup #flipclock #aestheticdesk""",
        },
        {
            "id": "post-tiktok-6",
            "category": "Short-Form & Social",
            "channel": "Vertical Hook #6 — Midnight Café Finals (TikTok · Reels · Shorts)",
            "timing": "Day 10",
            "asset": "videos/video-06-hook-midnight-cafe.mp4",
            "rules": "Sound ON (Jun voice + 3-2-1-Go + chime). Post late evening (8–11 PM local).",
            "title": "Caption for Video #6 (Midnight Café Late-Night Finals)",
            "body": """Studying past midnight for finals without an alarm that wrecks your nervous system ☕🌙 Soft spoken 3-2-1 start + gentle break chime in Tick & Kin (free on iPhone & iPad, 100% offline, no sub) → [APP_STORE_URL]

#finalsweek #latenightstudy #studytok #studywithme #cozydesk #pomodoro #ipadstudy""",
        },
        {
            "id": "post-tiktok-7",
            "category": "Short-Form & Social",
            "channel": "Vertical Hook #7 — Parent / Kid Offline iPad Homework (TikTok · Reels · Shorts)",
            "timing": "Day 12",
            "asset": "videos/video-07-hook-parent-ipad.mp4",
            "rules": "Sound ON (Pebble voice + 00:00 chime + 'Well done! Time for a little break.').",
            "title": "Caption for Video #7 (Offline iPad Homework Timer)",
            "body": """The offline iPad homework timer that stops you from having to nag 🦦⏳ Gentle spoken break prompts ("Well done! Time for a little break."), zero ads, zero accounts, 100% offline. Free on the App Store: Tick & Kin → [APP_STORE_URL]

#adhdparenting #homeworkhelp #homeschooling #ipadforkids #visualtimer""",
        },
        {
            "id": "post-carousel",
            "category": "Short-Form & Social",
            "channel": "TikTok Photo Mode / Instagram Carousel (4 Slides)",
            "timing": "Day 4",
            "asset": "images/carousel-01-hook.png → 04-dawn.png",
            "rules": "Upload all 4 carousel slides in order.",
            "title": "Caption for 4-Slide Photo Carousel",
            "body": """Cozy focus timers shouldn't cost $8/month or punish you with dead trees ⏳✨ Meet Tick & Kin — tactile flip clock, soft offline voices, Widgets & Live Activities on iPhone and iPad. Free with 3 companions → [APP_STORE_URL]

#studytok #focusapp #cozyproductivity #ipadproductivity #indieapp""",
        },
        {
            "id": "post-pinterest-4",
            "category": "Short-Form & Social",
            "channel": "4 Evergreen Pinterest Vertical Pins (→ Browser Web Wedge)",
            "timing": "Days 3, 5, 8, 12",
            "asset": "images/pinterest-pin-dawn.png · cafe.png · academy.png · orbital.png",
            "rules": "Space 1 pin every 2–4 days. Link ALL 4 pins to https://tick-and-kin.theory-a.com/timer so desktop & mobile pinners can try the flip clock instantly!",
            "title": "4 SEO Pin Titles + Descriptions (Link → tick-and-kin.theory-a.com/timer)",
            "body": """DESTINATION URL FOR ALL 4 PINS: https://tick-and-kin.theory-a.com/timer

[Pin 1 — pinterest-pin-dawn.png]
Title: Cozy Sunrise Flip-Clock Study Timer (Free Online + iOS)
Description: Stop studying with an ugly phone timer. Run a calm sunrise flip clock right in your browser or on iPhone & iPad — illustrated companions, soft offline voices, Widgets & Live Activities. Zero ads, zero subscriptions.

[Pin 2 — pinterest-pin-cafe.png]
Title: Midnight Café Aesthetic Pomodoro Flip Clock (Free)
Description: Late-night finals and quiet writing sessions in a warm painted café. Soft break chimes, tactile flip clock, and cozy companions on web, iPhone & iPad. Zero subscriptions.

[Pin 3 — pinterest-pin-academy.png]
Title: Dark Academia Study Timer & Cozy iPad Desk Clock (Free)
Description: Turn your iPad or browser into a candlelit study clock with illustrated companions and offline voices. Free with 3 companions, zero ads.

[Pin 4 — pinterest-pin-orbital.png]
Title: Lo-Fi Space Desk Flip-Clock Timer for Deep Work (Free)
Description: Calm dark-mode Pomodoro flip clock for deep coding and late-night sessions. Try free in browser or on iPhone & iPad — zero ads, zero subscriptions.""",
        },
        {
            "id": "post-x-launch",
            "category": "Short-Form & Social",
            "channel": "X (Twitter) / Bluesky / Threads Launch Post",
            "timing": "Day 1",
            "asset": "videos/video-03-landscape-demo-x-reddit.mp4",
            "rules": "Put the links in the immediate reply (X throttles main posts with external links).",
            "title": "Main Post + Self-Reply Link",
            "body": """Focus timers shouldn't cost $8/month or kill a virtual tree when life interrupts ⏳🌅

I built Tick & Kin for iPhone & iPad:
• Tactile flip clock + 15 illustrated companions
• Soft offline voices (no blaring alarms)
• Lock Screen Live Activities & Widgets
• Free to start · Zero ads · Zero subscriptions

Sound on for the break chime ↓

[Post this in reply:]
Try the flip clock in your browser: https://tick-and-kin.theory-a.com/timer
App Store (free): [APP_STORE_URL]""",
        },
    ]

    creators = [
        ("cr-1", "Liz", "TikTok @studywithlizzz", "Late-night clean tech study setups", "Midnight Café / Moonlight Academy", "Warm night desk lamps match Jun & Luna"),
        ("cr-2", "Dr. Kat", "TikTok @medical_kat", "Med school early-morning desk routines", "Dawn Patrol", "6 AM early shift fits Maris lighthouse keeper"),
        ("cr-3", "Shrisha", "TikTok @studyingwithshrisha", "Structured study motivation & timers", "Moonlight Academy", "Visual Pomodoro routines for exam blocks"),
        ("cr-4", "Zahra Nuryasa", "TikTok @zahranuryasa", "Cinematic cozy desk vlogs", "Midnight Café", "Warm wooden desk + cozy café ambiance"),
        ("cr-5", "Elesha Jacobs", "TikTok @eleshanaomi · YT @eleshajacobs", "Apple & iPad aesthetic workflows", "Dawn Patrol + iPad mode", "Showcases clean, indie Apple-native apps"),
        ("cr-6", "Brian Lesniak", "TikTok @brianlesniaktech · YT @briannlesniak", "Practical iPadOS tips & hidden gems", "Orbital Night Shift + Widgets", "Great fit for underrated no-sub iPad app roundups"),
        ("cr-7", "Paperless Lab", "YouTube @PaperlessLab", "iPad study apps & GoodNotes setups", "Moonlight Academy", "Students needing side-by-side iPad study timers"),
        ("cr-8", "Kayla Le Roux", "TikTok / YT @kaylaleroux02", "Cozy desk makeovers & ambient setups", "Midnight Café", "Tactile flip clock looks killer in desk-tour B-roll"),
        ("cr-9", "Marisa (Mesh Times)", "TikTok / YT @meshtimes", "UX designer cozy desk aesthetics", "Dawn Patrol", "Designer eye appreciates custom flip-tile palettes"),
        ("cr-10", "Jayce Journal", "TikTok @jayce.journal · YT @jaycejournal", "Warm ambient small-desk routines", "Dawn Patrol / Mochi", "Warm cream & sunlit window palette match"),
        ("cr-11", "Kirstin (KDigitalStudio)", "TikTok @kdigitalstudio · YT KDigitalStudio", "iPad digital planning & cozy tech", "Moonlight Academy", "Core audience = cozy iPad planners"),
        ("cr-12", "AshLee Digital", "YouTube / TikTok AshLee Digital", "Student iPad productivity setups", "Midnight Café", "Free starter tier + no sub resonates with students"),
        ("cr-13", "The Sherry Formula", "YouTube The Sherry Formula", "Warm cozy Pomodoro Study-With-Me", "Midnight Café", "Calm Pomodoro aesthetic + gentle break chimes"),
        ("cr-14", "ThisWood", "YouTube ThisWood", "Golden-hour nature desk Study-With-Me", "Dawn Patrol", "Coastal sunrise harbor matches golden-hour mood"),
    ]

    dm_template = """Hey [Creator Name] — loved your [specific recent desk/study video]. I built Tick & Kin, a cozy offline flip-clock timer for iPhone & iPad (zero subs, soft voices, Live Activities). [Matched Pack] matches your desk vibe — want a free unlock code to try? No strings ⏳"""

    email_template = """Subject: Cozy no-sub flip-clock timer for your desk setup? (Free code)

Hi [Creator Name],

Loved your recent [specific video / iPad setup]. I built Tick & Kin — an offline flip-clock Pomodoro timer for iPhone and iPad with illustrated rooms, soft spoken break chimes, and Live Activities (free timer + 3 companions, never a subscription).

[Matched Pack] fits your desk aesthetic, so here's a free code that unlocks all 12 extra companions: [PROMO_CODE]

App Store: [APP_STORE_URL] · Browser preview: https://tick-and-kin.theory-a.com/timer

No obligation to post — hope it makes your next study block a little calmer.

Best,
[YOUR_NAME]"""

    # Build HTML cleanly without colored left-border cards (following UI design rules)
    total_tasks = len(prep_items) + len(schedule_items) + len(posts) + len(creators)

    def esc(s: str) -> str:
        return html.escape(s, quote=True)

    prep_html = "\n".join(
        f'''<label class="check-row" data-task-id="{tid}">
          <input type="checkbox" class="task-cb" data-task-id="{tid}">
          <span>{esc(text)}</span>
        </label>'''
        for tid, text in prep_items
    )

    sched_html = "\n".join(
        f'''<label class="check-row" data-task-id="{tid}">
          <input type="checkbox" class="task-cb" data-task-id="{tid}">
          <span class="pill-mono">{esc(day)}</span>
          <span>{esc(desc)}</span>
        </label>'''
        for tid, day, desc in schedule_items
    )

    videos_html = "\n".join(
        f'''<article class="media-card">
          <div class="video-wrap">
            <video controls playsinline preload="metadata" src="{v['uri']}"></video>
          </div>
          <div class="media-body">
            <div class="mono-tag">{esc(v['file'])}</div>
            <h3>{esc(v['title'])}</h3>
            <p class="muted">{esc(v['meta'])}</p>
            <p class="where"><strong>Upload to:</strong> {esc(v['where'])}</p>
          </div>
        </article>'''
        for v in videos_data
    )

    images_html = "\n".join(
        f'''<article class="media-card">
          <div class="img-wrap">
            <img src="{im['uri']}" alt="{esc(im['title'])}" loading="lazy">
          </div>
          <div class="media-body">
            <div class="mono-tag">{esc(im['file'])}</div>
            <h3>{esc(im['title'])}</h3>
            <p class="muted">{esc(im['meta'])}</p>
            <p class="where"><strong>Use on:</strong> {esc(im['where'])}</p>
          </div>
        </article>'''
        for im in images_data
    )

    posts_html_parts = []
    for p in posts:
        pid = p["id"]
        posts_html_parts.append(
            f'''<article class="post-card" data-cat="{esc(p['category'])}" data-task-id="{pid}">
              <div class="post-head">
                <div class="post-meta-left">
                  <label class="done-toggle">
                    <input type="checkbox" class="task-cb" data-task-id="{pid}">
                    <span>Done</span>
                  </label>
                  <span class="cat-badge">{esc(p['category'])}</span>
                  <span class="pill-mono">{esc(p['timing'])}</span>
                </div>
                <div class="btn-row">
                  <button type="button" class="btn-secondary copy-btn" data-target="title-{pid}">Copy Title</button>
                  <button type="button" class="btn-primary copy-btn" data-target="body-{pid}">Copy Body</button>
                </div>
              </div>
              <h3>{esc(p['channel'])}</h3>
              <div class="rule-strip">
                <span><strong>Attach:</strong> {esc(p['asset'])}</span>
                <span class="dot">·</span>
                <span><strong>Rules:</strong> {esc(p['rules'])}</span>
              </div>
              <div class="copy-block">
                <div class="copy-label">Title / Subject</div>
                <pre class="copy-text" id="title-{pid}" data-raw="{esc(p['title'])}">{esc(p['title'])}</pre>
              </div>
              <div class="copy-block">
                <div class="copy-label">Post / Email Body</div>
                <pre class="copy-text" id="body-{pid}" data-raw="{esc(p['body'])}">{esc(p['body'])}</pre>
              </div>
            </article>'''
        )
    posts_html = "\n".join(posts_html_parts)

    creators_rows = "\n".join(
        f'''<tr data-task-id="{cid}">
          <td><input type="checkbox" class="task-cb" data-task-id="{cid}" aria-label="Reached out to {esc(name)}"></td>
          <td><strong>{esc(name)}</strong><div class="mono-small">{esc(handle)}</div></td>
          <td>{esc(niche)}</td>
          <td><span class="pack-pill">{esc(pack)}</span></td>
          <td class="muted">{esc(hook)}</td>
          <td><button type="button" class="btn-secondary copy-creator-dm" data-name="{esc(name)}" data-pack="{esc(pack)}">Copy DM</button></td>
        </tr>'''
        for cid, name, handle, niche, pack, hook in creators
    )

    doc = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Tick &amp; Kin — Launch Asset &amp; Pitch Hub</title>
<style>
  :root {{
    --bg: #fdf8f0;
    --surface: #ffffff;
    --surface-soft: #f7efe2;
    --border: #e6dccb;
    --ink: #14383f;
    --ink-soft: #486469;
    --accent: #16433f;
    --warm: #9a4629;
    --warm-soft: #faece3;
    --good: #1f6b53;
    --good-soft: #e6f4ee;
    --radius: 14px;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0;
    background: var(--bg);
    color: var(--ink);
    font: 15px/1.55 -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", system-ui, sans-serif;
    -webkit-font-smoothing: antialiased;
  }}
  header.topbar {{
    position: sticky;
    top: 0;
    z-index: 50;
    background: rgba(253, 248, 240, 0.94);
    backdrop-filter: blur(10px);
    border-bottom: 1px solid var(--border);
  }}
  .wrap {{ max-width: 1180px; margin: 0 auto; padding: 0 22px; }}
  .head-row {{
    display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between;
    gap: 14px; padding: 14px 0 10px;
  }}
  .brand h1 {{
    margin: 0; font: 700 22px/1.2 Georgia, "New York", serif; letter-spacing: -0.02em;
  }}
  .brand p {{ margin: 2px 0 0; font-size: 13px; color: var(--ink-soft); }}
  .progress-box {{ display: flex; align-items: center; gap: 12px; min-width: 240px; }}
  .bar-track {{ flex: 1; height: 8px; background: var(--surface-soft); border-radius: 99px; overflow: hidden; border: 1px solid var(--border); }}
  .bar-fill {{ height: 100%; width: 0%; background: var(--accent); transition: width 0.25s ease; }}
  .progress-label {{ font: 600 12px/1 ui-monospace, SFMono-Regular, Menlo, monospace; color: var(--ink-soft); white-space: nowrap; }}
  .vars-bar {{
    display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
    gap: 10px; padding: 8px 0 12px;
  }}
  .var-field {{ display: flex; flex-direction: column; gap: 4px; }}
  .var-field label {{ font: 600 11px/1 ui-monospace, SFMono-Regular, Menlo, monospace; text-transform: uppercase; letter-spacing: 0.05em; color: var(--ink-soft); }}
  .var-field input {{
    border: 1px solid var(--border); border-radius: 9px; padding: 8px 10px;
    background: var(--surface); color: var(--ink); font-size: 13px;
  }}
  .var-field input:focus {{ outline: 2px solid rgba(22,67,63,0.22); border-color: var(--accent); }}
  nav.tabs {{
    display: flex; gap: 6px; overflow-x: auto; padding-bottom: 10px;
  }}
  nav.tabs button {{
    border: 1px solid var(--border); background: var(--surface); color: var(--ink-soft);
    border-radius: 999px; padding: 7px 14px; font: 600 13px/1 inherit; cursor: pointer;
    white-space: nowrap; transition: all 0.15s ease;
  }}
  nav.tabs button.active {{
    background: var(--accent); color: #fff6e5; border-color: var(--accent);
  }}
  main {{ padding: 26px 0 64px; }}
  section.panel {{ display: none; }}
  section.panel.active {{ display: block; }}
  h2 {{
    margin: 26px 0 12px; font: 700 22px/1.25 Georgia, "New York", serif; letter-spacing: -0.015em;
  }}
  h2:first-child {{ margin-top: 0; }}
  h3 {{ margin: 0 0 6px; font-size: 16px; font-weight: 700; }}
  .muted {{ color: var(--ink-soft); font-size: 13.5px; margin: 4px 0; }}
  .grid-3 {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 14px; }}
  .grid-2 {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(360px, 1fr)); gap: 16px; }}
  .card {{
    background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius);
    padding: 18px 20px;
  }}
  .eyebrow {{
    display: inline-block; font: 700 11px/1 ui-monospace, SFMono-Regular, Menlo, monospace;
    text-transform: uppercase; letter-spacing: 0.06em; color: var(--warm);
    margin-bottom: 6px;
  }}
  .check-list {{ display: flex; flex-direction: column; gap: 8px; }}
  .check-row {{
    display: flex; align-items: flex-start; gap: 10px;
    background: var(--surface); border: 1px solid var(--border); border-radius: 11px;
    padding: 11px 14px; cursor: pointer; transition: background 0.15s;
  }}
  .check-row:hover {{ background: #fffdf9; }}
  .check-row.is-done {{ opacity: 0.62; text-decoration: line-through; background: var(--surface-soft); }}
  .check-row input[type="checkbox"] {{ margin-top: 3px; width: 16px; height: 16px; accent-color: var(--accent); flex-shrink: 0; }}
  .pill-mono {{
    display: inline-block; font: 600 11.5px/1.2 ui-monospace, SFMono-Regular, Menlo, monospace;
    background: var(--surface-soft); border: 1px solid var(--border); color: var(--ink);
    padding: 3px 8px; border-radius: 99px; white-space: nowrap;
  }}
  .cat-badge {{
    display: inline-block; font: 700 11.5px/1.2 inherit;
    background: var(--warm-soft); color: var(--warm);
    padding: 3px 9px; border-radius: 99px;
  }}
  .pack-pill {{
    display: inline-block; font: 600 12px/1.2 inherit;
    background: var(--good-soft); color: var(--good);
    padding: 3px 9px; border-radius: 99px;
  }}
  .media-grid {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(320px, 1fr)); gap: 16px; }}
  .media-card {{
    background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius);
    overflow: hidden; display: flex; flex-direction: column;
  }}
  .video-wrap {{ background: #0e1d21; display: flex; justify-content: center; align-items: center; padding: 12px; }}
  .video-wrap video {{ max-height: 440px; max-width: 100%; border-radius: 8px; }}
  .img-wrap {{ background: var(--surface-soft); padding: 12px; display: flex; justify-content: center; align-items: center; }}
  .img-wrap img {{ max-height: 360px; max-width: 100%; border-radius: 8px; object-fit: contain; }}
  .media-body {{ padding: 14px 16px; }}
  .mono-tag {{ font: 600 11.5px/1.2 ui-monospace, SFMono-Regular, Menlo, monospace; color: var(--warm); margin-bottom: 5px; }}
  .mono-small {{ font: 500 12px/1.3 ui-monospace, SFMono-Regular, Menlo, monospace; color: var(--ink-soft); }}
  .where {{ font-size: 13px; margin: 8px 0 0; }}
  .filter-bar {{ display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 16px; }}
  .filter-btn {{
    border: 1px solid var(--border); background: var(--surface); color: var(--ink-soft);
    border-radius: 999px; padding: 6px 12px; font: 600 12.5px/1 inherit; cursor: pointer;
  }}
  .filter-btn.active {{ background: var(--ink); color: #fff; border-color: var(--ink); }}
  .post-card {{
    background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius);
    padding: 18px 20px; margin-bottom: 16px;
  }}
  .post-card.is-done {{ opacity: 0.68; background: #fbf7ef; }}
  .post-head {{
    display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px;
    margin-bottom: 10px; padding-bottom: 10px; border-bottom: 1px solid var(--surface-soft);
  }}
  .post-meta-left {{ display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }}
  .done-toggle {{ display: inline-flex; align-items: center; gap: 6px; font-weight: 600; font-size: 13px; cursor: pointer; }}
  .done-toggle input {{ width: 16px; height: 16px; accent-color: var(--accent); }}
  .btn-row {{ display: flex; gap: 8px; }}
  button.btn-primary, button.btn-secondary {{
    border-radius: 8px; padding: 7px 12px; font: 600 12.5px/1 inherit; cursor: pointer;
    transition: transform 0.08s ease, background 0.15s;
  }}
  button.btn-primary {{ background: var(--accent); color: #fff6e5; border: 1px solid var(--accent); }}
  button.btn-primary:hover {{ background: #1e5752; }}
  button.btn-secondary {{ background: var(--surface-soft); color: var(--ink); border: 1px solid var(--border); }}
  button.btn-secondary:hover {{ background: #efe4d2; }}
  .rule-strip {{
    font-size: 13px; color: var(--ink-soft); background: var(--surface-soft);
    border-radius: 9px; padding: 8px 12px; margin: 8px 0 12px;
  }}
  .rule-strip .dot {{ margin: 0 8px; }}
  .copy-block {{ margin-top: 10px; }}
  .copy-label {{ font: 700 11px/1 ui-monospace, SFMono-Regular, Menlo, monospace; text-transform: uppercase; letter-spacing: 0.05em; color: var(--ink-soft); margin-bottom: 5px; }}
  pre.copy-text {{
    margin: 0; white-space: pre-wrap; word-break: break-word;
    background: #fcfaf5; border: 1px solid var(--border); border-radius: 10px;
    padding: 12px 14px; font: 13.5px/1.55 -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
    color: var(--ink);
  }}
  table.creators {{
    width: 100%; border-collapse: collapse; background: var(--surface);
    border: 1px solid var(--border); border-radius: var(--radius); overflow: hidden;
  }}
  table.creators th, table.creators td {{
    text-align: left; padding: 11px 12px; border-bottom: 1px solid var(--surface-soft); vertical-align: top;
  }}
  table.creators th {{
    background: var(--surface-soft); font: 700 11.5px/1 ui-monospace, SFMono-Regular, Menlo, monospace;
    text-transform: uppercase; letter-spacing: 0.05em; color: var(--ink-soft);
  }}
  table.creators tr.is-done {{ opacity: 0.55; }}
  .tier-list {{ margin: 10px 0 0; padding-left: 18px; }}
  .tier-list li {{ margin-bottom: 7px; font-size: 14px; }}
  .toast {{
    position: fixed; bottom: 20px; right: 20px; z-index: 99;
    background: var(--accent); color: #fff6e5; padding: 10px 16px; border-radius: 10px;
    font: 600 13px/1 inherit; opacity: 0; transform: translateY(8px);
    transition: all 0.2s ease; pointer-events: none;
  }}
  .toast.show {{ opacity: 1; transform: translateY(0); }}
</style>
</head>
<body>
<header class="topbar">
  <div class="wrap">
    <div class="head-row">
      <div class="brand">
        <h1>Tick &amp; Kin — Launch Asset &amp; Pitch Hub</h1>
        <p>Self-contained launch dashboard · 7 videos, 13 visuals, playable web timer, channel-native copy &amp; 14 creators</p>
      </div>
      <div class="progress-box">
        <div class="bar-track"><div class="bar-fill" id="progressFill"></div></div>
        <div class="progress-label" id="progressLabel">0 / {total_tasks} done</div>
      </div>
    </div>
    <div class="vars-bar">
      <div class="var-field">
        <label for="varAppUrl">App Store URL (live-replaces [APP_STORE_URL])</label>
        <input id="varAppUrl" type="text" placeholder="https://apps.apple.com/app/id...">
      </div>
      <div class="var-field">
        <label for="varPromies">Promies.net Link (for r/AppHookup)</label>
        <input id="varPromies" type="text" placeholder="https://promies.net/promotion/...">
      </div>
      <div class="var-field">
        <label for="varName">Your Name (for Press &amp; Creator Emails)</label>
        <input id="varName" type="text" placeholder="David">
      </div>
    </div>
    <nav class="tabs" role="tablist">
      <button type="button" class="tab-btn active" data-tab="start">1. Start Here &amp; Cadence</button>
      <button type="button" class="tab-btn" data-tab="media">2. Videos (7) &amp; Images (13)</button>
      <button type="button" class="tab-btn" data-tab="posts">3. Copy-Paste Launch Posts ({len(posts)})</button>
      <button type="button" class="tab-btn" data-tab="creators">4. Micro-Creators ({len(creators)})</button>
      <button type="button" class="tab-btn" data-tab="auto">5. Automation Plan (ego-lite)</button>
    </nav>
  </div>
</header>

<main class="wrap">
  <!-- TAB 1: START HERE -->
  <section class="panel active" id="tab-start">
    <h2>Direct Answers Before You Start</h2>
    <div class="grid-3">
      <div class="card">
        <span class="eyebrow">Reddit Account</span>
        <h3>Do NOT create a fresh alt account</h3>
        <p class="muted">AutoModerator &amp; Crowd Control silently remove posts from 0-karma accounts on r/iosapps, r/AppHookup, r/iOSProgramming, and r/ADHD, and risk shadowbanning your domain.</p>
        <p class="muted"><strong>Do instead:</strong> Post from an aged account with real history and openly disclose you're the solo indie dev — or warm up a studio account genuinely for 2–3 weeks (~100 karma) first.</p>
      </div>
      <div class="card">
        <span class="eyebrow">Hacker News</span>
        <h3>Show HN: Moderate fit, worth 1 clean shot</h3>
        <p class="muted">Skip lifestyle fluff — frame it purely around engineering &amp; anti-subscription craft: 100% offline SwiftUI, tactile flip clock, Live Activities, zero tracking, $0 core + optional one-time packs.</p>
        <p class="muted"><strong>When:</strong> Weekday ~9:00 AM ET (Day 4). Low effort, meaningful upside if anti-subscription resonates.</p>
      </div>
      <div class="card">
        <span class="eyebrow">Kids / Parenting / ADHD</span>
        <h3>Underrated sleeper channel (be gentle!)</h3>
        <p class="muted">Parents &amp; ADHD families love offline, zero-ad, zero-account iPad timers with gentle spoken cues instead of loud buzzers or dead-tree guilt.</p>
        <p class="muted"><strong>Rule:</strong> Never cold-post ads in r/ADHDparenting or r/homeschooling. Reply helpfully only when someone asks for a visual/homework timer (using our Tier A radar).</p>
      </div>
    </div>

    <h2>Zero-CAC Economics &amp; Browser Web Wedge (From Ad Economics Audit)</h2>
    <div class="grid-3">
      <div class="card">
        <span class="eyebrow">No Paid Ads Guardrail</span>
        <h3>Keep Tick &amp; Kin 100% organic</h3>
        <p class="muted">One-time packs ($3.99–$8.99) yield ~$0.30–$0.70 blended LTV/install vs. $2–$5+ paid CPI. Save paid ad spend for higher-LTV subscription/exam-prep apps (like Kanso).</p>
      </div>
      <div class="card">
        <span class="eyebrow">Trojan-Horse Creative Lab</span>
        <h3>7 vertical hooks built &amp; ready</h3>
        <p class="muted">Test all 4 new verticalized hooks (ADHD anti-guilt, iPhone tabletop clock, Midnight Café finals, offline iPad homework) across TikTok/Reels/Shorts. Track <strong>Saves + Comments</strong> and double down on winners.</p>
      </div>
      <div class="card">
        <span class="eyebrow">Playable Web Wedge</span>
        <h3>Deploy <code>web-timer-wedge.html</code></h3>
        <p class="muted">A single-file playable browser flip clock (3 worlds + real bundled voices + chime) is ready in <code>Design/LaunchKit/web-timer-wedge.html</code>. Drop it on <code>tick-and-kin.theory-a.com/timer</code> and point all 4 Pinterest pins &amp; bios there.</p>
      </div>
    </div>

    <h2>Step 0 — What You Need To Prep (~20 Minutes)</h2>
    <div class="check-list">{prep_html}</div>

    <h2>14-Day Robot Launch Cadence (Spaced to Avoid Spam Filters)</h2>
    <div class="check-list">{sched_html}</div>
  </section>

  <!-- TAB 2: MEDIA -->
  <section class="panel" id="tab-media">
    <h2>Rendered Short-Form Videos (Playable Here With Real App Voices &amp; Chime)</h2>
    <p class="muted">All 7 H.264/AAC MP4s live in <code>Design/LaunchKit/videos/</code> — click play below to preview with audio.</p>
    <div class="media-grid">{videos_html}</div>

    <h2>Static Launch Visuals, 4 Pinterest Pins &amp; Carousels</h2>
    <p class="muted">All 13 full-resolution PNGs live in <code>Design/LaunchKit/images/</code> — attach the original PNGs when uploading.</p>
    <div class="media-grid">{images_html}</div>
  </section>

  <!-- TAB 3: POSTS -->
  <section class="panel" id="tab-posts">
    <h2>Copy-Paste Launch Posts, Press Pitches &amp; Social Captions</h2>
    <p class="muted">Every block is uniquely written for its channel's rules. Fill the Live Link Bar above once and click Copy.</p>
    <div class="filter-bar">
      <button type="button" class="filter-btn active" data-filter="ALL">All ({len(posts)})</button>
      <button type="button" class="filter-btn" data-filter="Reddit">Reddit</button>
      <button type="button" class="filter-btn" data-filter="Hacker News">Hacker News</button>
      <button type="button" class="filter-btn" data-filter="Directories">Directories</button>
      <button type="button" class="filter-btn" data-filter="Apple Press">Apple Press</button>
      <button type="button" class="filter-btn" data-filter="Short-Form &amp; Social">Short-Form &amp; Social</button>
      <button type="button" class="filter-btn" data-filter="Parenting / ADHD">Parenting / ADHD</button>
    </div>
    {posts_html}
  </section>

  <!-- TAB 4: CREATORS -->
  <section class="panel" id="tab-creators">
    <h2>14 Researched Micro-Creators (Matched to Companion Packs)</h2>
    <p class="muted">Send in 3 spaced batches (Days 3, 5, 10). Always offer a free Four-Pack Collection promo code with zero strings attached.</p>
    <div style="overflow-x:auto; margin-bottom: 20px;">
      <table class="creators">
        <thead>
          <tr>
            <th>Done</th>
            <th>Creator &amp; Handle</th>
            <th>Niche / Vibe</th>
            <th>Matched Pack</th>
            <th>Why They Fit</th>
            <th>Quick Action</th>
          </tr>
        </thead>
        <tbody>{creators_rows}</tbody>
      </table>
    </div>

    <div class="grid-2">
      <div class="card">
        <div class="post-head">
          <h3>Template A — TikTok / Instagram DM (&lt;280 chars)</h3>
          <button type="button" class="btn-primary copy-btn" data-target="tpl-dm">Copy DM</button>
        </div>
        <pre class="copy-text" id="tpl-dm" data-raw="{esc(dm_template)}">{esc(dm_template)}</pre>
      </div>
      <div class="card">
        <div class="post-head">
          <h3>Template B — YouTube Business Email</h3>
          <button type="button" class="btn-primary copy-btn" data-target="tpl-email">Copy Email</button>
        </div>
        <pre class="copy-text" id="tpl-email" data-raw="{esc(email_template)}">{esc(email_template)}</pre>
      </div>
    </div>
  </section>

  <!-- TAB 5: AUTOMATION -->
  <section class="panel" id="tab-auto">
    <h2>Honest Automation Plan: <code>/schedule</code> + <code>ego-lite</code></h2>
    <p class="muted">Answering your question about "randomized timer + ego-lite avataring at a human pace" — here is the highest-leverage split that grows Tick &amp; Kin without risking account bans or domain shadowbans.</p>
    <div class="grid-3">
      <div class="card">
        <span class="eyebrow">Tier A · 100% Automated</span>
        <h3>Zero Ban Risk (Run via /schedule)</h3>
        <ul class="tier-list">
          <li><strong>Intent-Listening Radar (2×/day):</strong> Scans Reddit, HN, X &amp; Bluesky for fresh posts asking for "Forest alternative", "no subscription pomodoro", "cozy iPad desk clock", or "ADHD homework timer". Writes tailored, human reply drafts to a local daily queue.</li>
          <li><strong>Creator Discovery Batches:</strong> Finds new 10k–100k StudyTok &amp; iPad micro-creators, matches them to a companion pack, and drafts personalized DMs/emails.</li>
          <li><strong>Asset &amp; Video Variants:</strong> Batch-renders new pack reels (Midnight Café, Moonlight Academy, Orbital Night Shift) with real bundled voices.</li>
          <li><strong>Cadence Tracker:</strong> Nudges you on Days 3, 5, 8, 10 for the next spaced launch drop.</li>
        </ul>
      </div>
      <div class="card">
        <span class="eyebrow">Tier B · ego-lite Copilot</span>
        <h3>Human-in-the-Loop (10× Speed)</h3>
        <ul class="tier-list">
          <li><strong>Directory Form Pre-Fill Sprint:</strong> Agent uses your logged-in <code>ego-lite</code> session to fill Product Hunt, AlternativeTo, Uneed, MicroLaunch, Peerlist &amp; IndieAppCircle forms + upload images — you review each tab, solve any CAPTCHA, and click Submit.</li>
          <li><strong>Daily 10-Min Reply Staging:</strong> Agent opens the top 3–5 high-intent threads from Tier A in <code>ego-lite</code> tabs with tailored replies pre-drafted — you check tone &amp; click Post.</li>
          <li><strong>Result:</strong> 90% of the robot work automated, 100% genuine human judgment &amp; pacing.</li>
        </ul>
      </div>
      <div class="card">
        <span class="eyebrow">Tier C · Do Not Unattended-Bot</span>
        <h3>Why Randomized Auto-Posting Still Hurts</h3>
        <ul class="tier-list">
          <li><strong>Domain &amp; Velocity Fingerprinting:</strong> Reddit/X/TikTok detect repeated domain links and automated session patterns even on random 7–14 min timers — risking a sitewide ban on <code>tick-and-kin.theory-a.com</code>.</li>
          <li><strong>Subreddit Rule Traps:</strong> Missing a flair, Modmail rule (r/AppHookup), or misreading a venting thread in r/ADHDparenting triggers instant bans and community backlash.</li>
          <li><strong>CAPTCHAs:</strong> Turnstile/reCAPTCHA stalls unattended loops anyway and must be completed by a human.</li>
        </ul>
      </div>
    </div>
  </section>
</main>

<div class="toast" id="toast">Copied to clipboard!</div>

<script>
(function() {{
  const STATE_KEY = 'tickkin_launch_hub_v1';
  const VARS_KEY = 'tickkin_launch_vars_v1';
  const TOTAL = {total_tasks};

  function loadJSON(key, fallback) {{
    try {{ return JSON.parse(localStorage.getItem(key) || '') || fallback; }}
    catch (e) {{ return fallback; }}
  }}
  const state = loadJSON(STATE_KEY, {{}});
  const vars = loadJSON(VARS_KEY, {{ appUrl: '', promies: '', name: '' }});

  const elApp = document.getElementById('varAppUrl');
  const elPromies = document.getElementById('varPromies');
  const elName = document.getElementById('varName');
  elApp.value = vars.appUrl || '';
  elPromies.value = vars.promies || '';
  elName.value = vars.name || '';

  function renderPlaceholders(str) {{
    let out = str;
    if (vars.appUrl && vars.appUrl.trim()) out = out.split('[APP_STORE_URL]').join(vars.appUrl.trim());
    if (vars.promies && vars.promies.trim()) out = out.split('[PROMIES_NET_LINK]').join(vars.promies.trim());
    if (vars.name && vars.name.trim()) out = out.split('[YOUR_NAME]').join(vars.name.trim());
    return out;
  }}

  function refreshCopyBlocks() {{
    document.querySelectorAll('.copy-text').forEach(el => {{
      const raw = el.getAttribute('data-raw') || '';
      el.textContent = renderPlaceholders(raw);
    }});
  }}

  [elApp, elPromies, elName].forEach(inp => {{
    inp.addEventListener('input', () => {{
      vars.appUrl = elApp.value;
      vars.promies = elPromies.value;
      vars.name = elName.value;
      localStorage.setItem(VARS_KEY, JSON.stringify(vars));
      refreshCopyBlocks();
    }});
  }});
  refreshCopyBlocks();

  function updateProgress() {{
    const doneCount = Object.values(state).filter(Boolean).length;
    const pct = Math.round((doneCount / TOTAL) * 100);
    document.getElementById('progressFill').style.width = pct + '%';
    document.getElementById('progressLabel').textContent = doneCount + ' / ' + TOTAL + ' done (' + pct + '%)';
  }}

  document.querySelectorAll('.task-cb').forEach(cb => {{
    const id = cb.getAttribute('data-task-id');
    const isDone = !!state[id];
    cb.checked = isDone;
    const parent = cb.closest('[data-task-id]');
    if (parent && isDone) parent.classList.add('is-done');
    cb.addEventListener('change', () => {{
      state[id] = cb.checked;
      localStorage.setItem(STATE_KEY, JSON.stringify(state));
      if (parent) parent.classList.toggle('is-done', cb.checked);
      updateProgress();
    }});
  }});
  updateProgress();

  // Tabs
  document.querySelectorAll('.tab-btn').forEach(btn => {{
    btn.addEventListener('click', () => {{
      document.querySelectorAll('.tab-btn').forEach(b => b.classList.remove('active'));
      document.querySelectorAll('.panel').forEach(p => p.classList.remove('active'));
      btn.classList.add('active');
      document.getElementById('tab-' + btn.getAttribute('data-tab')).classList.add('active');
    }});
  }});

  // Category filter
  document.querySelectorAll('.filter-btn').forEach(btn => {{
    btn.addEventListener('click', () => {{
      document.querySelectorAll('.filter-btn').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      const f = btn.getAttribute('data-filter');
      document.querySelectorAll('.post-card').forEach(card => {{
        const show = f === 'ALL' || card.getAttribute('data-cat') === f;
        card.style.display = show ? '' : 'none';
      }});
    }});
  }});

  // Copy toast
  let toastTimer = null;
  function showToast(msg) {{
    const t = document.getElementById('toast');
    t.textContent = msg;
    t.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => t.classList.remove('show'), 1800);
  }}
  function copyText(txt, label) {{
    if (navigator.clipboard && navigator.clipboard.writeText) {{
      navigator.clipboard.writeText(txt).then(() => showToast(label));
    }} else {{
      const ta = document.createElement('textarea');
      ta.value = txt; document.body.appendChild(ta); ta.select();
      document.execCommand('copy'); document.body.removeChild(ta);
      showToast(label);
    }}
  }}

  document.querySelectorAll('.copy-btn').forEach(btn => {{
    btn.addEventListener('click', () => {{
      const el = document.getElementById(btn.getAttribute('data-target'));
      copyText(el.textContent, 'Copied to clipboard!');
    }});
  }});

  const rawDm = {json.dumps(dm_template)};
  document.querySelectorAll('.copy-creator-dm').forEach(btn => {{
    btn.addEventListener('click', () => {{
      const name = btn.getAttribute('data-name');
      const pack = btn.getAttribute('data-pack');
      const txt = renderPlaceholders(rawDm.replace('[Creator Name]', name).replace('[Matched Pack]', pack));
      copyText(txt, 'Copied personalized DM for ' + name + '!');
    }});
  }});
}})();
</script>
</body>
</html>
'''

    OUT_HTML.write_text(doc, encoding="utf-8")
    size_mb = OUT_HTML.stat().st_size / (1024 * 1024)
    print(f"Wrote {OUT_HTML} ({size_mb:.2f} MB)")


if __name__ == "__main__":
    main()
