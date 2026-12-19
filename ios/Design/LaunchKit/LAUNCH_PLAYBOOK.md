# Tick & Kin — Launch Playbook & Execution Kit

> **Product:** Tick & Kin (iPhone, iPad, and foldable tabletop desk layout)  
> **Website:** `https://tick-and-kin.theory-a.com/`  
> **Web Timer Wedge:** `https://tick-and-kin.theory-a.com/timer` (deploy `Design/LaunchKit/web-timer-wedge.html`)  
> **Pricing:** Free timer + 3 companions (**Mochi**, **Pip**, **Pebble**). Optional one-time worlds at **$3.99 each** (*Midnight Café*, *Moonlight Academy*, *Orbital Night Shift*, *Dawn Patrol*), or **$8.99 once** for all 12 extra companions. Zero ads, zero accounts, zero subscriptions, 100% offline.

---

## 0. Direct Strategy Answers

### Q1: "Do I create an alt Reddit account?"
**No — do NOT launch from a brand-new alt account.**
- `r/iosapps`, `r/AppHookup`, `r/ADHD`, `r/iOSProgramming`, and `r/SideProject` use AutoModerator + Crowd Control filters that quietly remove posts from 0-karma accounts and can shadowban your domain (`tick-and-kin.theory-a.com`).
- **Do instead:** Post from an **existing, aged account** with real history and state upfront that you built the app. If you want a separate studio account, comment genuinely for 2–3 weeks (~100+ comment karma) before posting links. Never use an alt to upvote or reply to your own threads.

### Q2: "Hacker News (`Show HN`) — good fit?"
**Moderate fit, 3-minute effort, worth ONE clean shot.**
- Skip cozy lifestyle copy. Frame it strictly around native SwiftUI craft, 100% offline bundled audio, zero telemetry, and one-time IAP vs. subscription fatigue.
- Post once on a weekday ~9:00 AM ET with a factual title and an engineering-first maker comment.

### Q3: "Kids / Parenting / ADHD Homework Forums?"
**Sleeper high-intent channel — handle gently.**
- Why it lands: 100% offline, zero ads, zero accounts (safe to leave open on a kid's iPad), no harsh buzzers or dying-tree guilt, soft spoken break cues (*"Well done! Time for a little break."*), and short presets (down to 1 minute) for quick reading or tidy-up blocks.
- **Rule:** Never cold-post ads in `r/ADHDparenting`, `r/homeschooling`, or `r/ADHD`. Only reply when someone asks for a gentle visual/homework timer or Forest alternative, and disclose plainly that you built it.

### Q4: Paid Ads vs. Organic Guardrail
**Keep Tick & Kin 100% organic — do not run paid CPI ads here.**
- With optional one-time packs ($3.99–$8.99), blended LTV per install is ~$0.30–$0.70 while Productivity CPIs run $2–$5+. Save paid acquisition for higher-LTV subscription products.
- **3 zero-CAC growth engines in this kit:**
  1. **7 Vertical Hook Videos (`video-01`–`07`):** Each opens with a concrete pain or desk-aesthetic hook (ADHD guilt-free, foldable desk clock, midnight finals, offline iPad homework). Track **Saves + Comments** and double down on winners.
  2. **Playable Browser Flip Clock (`web-timer-wedge.html`):** Drop this single file onto `tick-and-kin.theory-a.com/timer` so Pinterest, Google, and bio traffic can hear the real voices and run a 25-minute block in 1 second before downloading iOS.
  3. **4 Pinterest Vertical Pins + 14 Matched Micro-Creators + Spaced Community Launches.**

---

## 1. Prep Checklist (~20 Minutes Once)

- [ ] **1. Copy your exact App Store URL** (replace `[APP_STORE_URL]` in the copy blocks below, and verify `tick-and-kin.theory-a.com` has a clear App Store button above the fold).
- [ ] **2. Generate 40–50 App Store Promo Codes** in App Store Connect:
  - 30 codes for **Dawn Patrol** (`$3.99`) or **Four-Pack Collection** (`$8.99`) → paste into **[Promies.net](https://promies.net/)** for `r/AppHookup` (never paste raw codes in comments).
  - 15–20 codes saved locally for micro-creators and Apple press.
- [ ] **3. Confirm your aged Reddit account** (real karma, no fresh alt).
- [ ] **4. Log into directory accounts** (Product Hunt, AlternativeTo, Uneed, MicroLaunch, Peerlist, IndieHackers).
- [ ] **5. Deploy `web-timer-wedge.html`** to `https://tick-and-kin.theory-a.com/timer` (update `APP_STORE_URL` inside its `<script>`). Link all 4 Pinterest pins and social bios here.
- [ ] **6. Optional high-ROI bonus:** Shoot **one 10–12s raw phone clip** of your real iPhone or iPad running Tick & Kin beside a mug/notebook (and one real iPad desk photo for `r/ipad`).
- [ ] **7. Pick launch Day 1** (Tuesday–Thursday works best for Product Hunt & Show HN).

---

## 2. Launch Asset Map (`Design/LaunchKit/`)

| File | Dimensions / Spec | Best Channels |
|---|---|---|
| `web-timer-wedge.html` | Single-file playable browser flip clock (3 worlds + real voices + chime) | **Deploy to `tick-and-kin.theory-a.com/timer`** (SEO + Pinterest + Bio funnel) |
| `videos/video-01-tiktok-dawn-patrol.mp4` | `720×1280` · 11.0s · Maris voice + 3-2-1-Go + chime | **TikTok / Reels / Shorts** — 6 AM Dawn Patrol POV |
| `videos/video-02-world-switcher-reel.mp4` | `720×1280` · 10.5s · Mochi voice + 4 painted worlds | **TikTok / Reels / Shorts** — Pick Your Study World |
| `videos/video-03-landscape-demo-x-reddit.mp4` | `1280×720` · 10.0s · Countdown `00:03→00:00` + chime + happy Maris | **X / Bluesky / Threads**, **Product Hunt**, **Reddit video** |
| `videos/video-04-hook-adhd-guiltfree.mp4` | `720×1280` · 10.5s · Pip voice + chime · *"Quit when a virtual tree died?"* | **TikTok / Reels / Shorts** — ADHD / Anti-Guilt Hook |
| `videos/video-05-hook-iphone-duo.mp4` | `720×1280` · 10.5s · Mochi voice + chime · Foldable tabletop desk clock | **TikTok / Reels / Shorts** — Desk Setup / Hardware Hook |
| `videos/video-06-hook-midnight-cafe.mp4` | `720×1280` · 10.5s · Jun voice + chime · *"Studying past midnight for finals"* | **TikTok / Reels / Shorts** — Late-Night StudyTok / Finals |
| `videos/video-07-hook-parent-ipad.mp4` | `720×1280` · 10.5s · Pebble voice + `00:00` chime · *"Offline iPad homework timer"* | **TikTok / Reels / Shorts** — Parenting / ADHD Homework |
| `images/carousel-01-hook.png` → `04-dawn.png` | 4 slides · `1080×1350` (4:5) | **TikTok Photo Mode**, **Instagram Carousel**, **Threads** |
| `images/card-no-sub-hero.png` | `1600×900` (16:9) | **Reddit image posts**, **Product Hunt gallery #2**, **X**, **Press** |
| `images/02-harbor-iphone-hero.png` | `3840×1646` (editorial banner) | **Web Hero**, **Product Hunt**, **9to5Mac / MacStories** |
| `images/03-worlds-trio-studio.png` | `3840×1646` (3-world studio) | **Product Hunt gallery #3**, **AlternativeTo**, **Press** |
| `images/01-harbor-cinema.png` | `3840×1646` (Dawn Patrol cinema) | **X Header / Blog / Newsletter** |
| `images/duo-desk-morning.png` | Foldable phone tabletop desk photo | **X / DeskTok**, **Product Hunt gallery #4** *(Note: foldable phone, NOT an iPad!)* |
| `images/pinterest-pin-dawn.png` | `1000×1500` (2:3) | **Pinterest #1** — Sunrise Harbor (→ `/timer`) |
| `images/pinterest-pin-cafe.png` | `1000×1500` (2:3) | **Pinterest #2** — Midnight Café (→ `/timer`) |
| `images/pinterest-pin-academy.png` | `1000×1500` (2:3) | **Pinterest #3** — Moonlight Academy (→ `/timer`) |
| `images/pinterest-pin-orbital.png` | `1000×1500` (2:3) | **Pinterest #4** — Orbital Night Shift (→ `/timer`) |

---

## 3. Spaced 14-Day Launch Schedule

| Day | Action | Channel(s) |
|---|---|---|
| **Day 0** | Complete Prep Checklist (App Store URL + promo codes + Promies + deploy `web-timer-wedge.html` to `/timer`). | App Store / Website |
| **Day 1 (Tue)** | Submit **AlternativeTo**, **Uneed**, **MicroLaunch**, **Peerlist**, **IndieAppCircle** + post **X / Bluesky / Threads** (`video-03`) + post **`r/SideProject`**. | Directories + X + `r/SideProject` |
| **Day 2 (Wed)** | Launch **Product Hunt** (12:01 AM PT) + email **9to5Mac**, **MacStories**, **AppAdvice** + upload **Video #1** (`video-01`). | PH + Apple Press + Short-form |
| **Day 3 (Thu)** | Post **`r/iosapps`** (or monthly *App Shelf* if <30 days live) + Creator Batch 1 (#1–5) + **Pinterest #1** (`dawn` → `/timer`). | `r/iosapps` + Creators + Pinterest |
| **Day 4 (Fri)** | Post **`Show HN`** (~9:00 AM ET) + post **4-Slide Carousel** (TikTok Photo Mode / IG) + upload **Video #4** (ADHD anti-guilt). | HN + Carousel + Vertical Hook |
| **Day 5 (Sat)** | Post **`r/iOSProgramming`** (Saturdays only!) + Creator Batch 2 (#6–10) + **Pinterest #2** (`cafe` → `/timer`). | `r/iOSProgramming` + Creators + Pinterest |
| **Day 6–7** | Upload **Video #5** (foldable desk clock) & **Video #2** (4 worlds) + reply to every PH / Reddit / HN comment. | Vertical Hooks + Community |
| **Day 8 (Tue)** | Modmail `r/AppHookup` 24h prior, then post Promies giveaway + post **`r/indiehackers`** + **Pinterest #3** (`academy` → `/timer`). | `r/AppHookup` + `r/indiehackers` + Pinterest |
| **Day 10 (Thu)** | Post **`r/ipad`** (real iPad desk photo or `card-no-sub-hero.png`) + Creator Batch 3 (#11–14) + upload **Video #6** (Midnight Café finals). | `r/ipad` + Creators + Vertical Hook |
| **Day 12 (Sat)** | Upload **Video #7** (offline iPad homework) + **Pinterest #4** (`orbital` → `/timer`). | Vertical Hook + Pinterest |
| **Day 14+** | Compare **Saves + Comments** across all 7 videos, produce 3 follow-ups in the winning hook style, and run **Intent-Listening Radar** (`/schedule`). | Creative Lab + Organic Tail |

---

## 4. Subreddit Playbook & Copy

> Each post is written natively for its subreddit — never duplicate verbatim across subs.

### 4.1 `r/SideProject` (Day 1)
- **Attach:** `videos/video-03-landscape-demo-x-reddit.mp4` (or `images/card-no-sub-hero.png`).
- **Title:**
  > I built a flip-clock Pomodoro timer with illustrated companions because I got tired of $8/mo focus subscriptions
- **Body:**
  > Every focus timer I liked either moved behind an $8/mo paywall, asked for an account just to count down 25 minutes, or killed a virtual tree when I answered a text.
  >
  > So I built **Tick & Kin** for iPhone and iPad — a tactile flip clock paired with illustrated companions sitting in painted rooms.
  >
  > - **Gentle spoken voices:** Soft greetings, 3-2-1 starts, and break chimes — all bundled on-device, zero network calls.
  > - **Native Apple desk feel:** Home Screen & Lock Screen Widgets, Dynamic Island Live Activities, and iPad support.
  > - **No subscriptions, ever:** The timer and 3 companions (*Mochi*, *Pip*, *Pebble*) are free with no ads or account. Extra companion worlds are optional one-time packs ($3.99 each, or $8.99 once for all 12).
  >
  > Try the flip clock in your browser: https://tick-and-kin.theory-a.com/timer  
  > App Store: [APP_STORE_URL]
  >
  > Curious what world you'd want to focus in next — rainy train car, greenhouse at night, or something else?

### 4.2 `r/iosapps` (Day 3)
- **Rules:** 1 post / 30 days. Requires local karma + dev disclosure + 30+ days live (if younger, use pinned monthly *App Shelf*).
- **Attach:** `images/card-no-sub-hero.png` + `images/02-harbor-iphone-hero.png`.
- **Title:**
  > [iOS / iPadOS] [Free + Optional One-Time IAP] Tick & Kin — Offline flip-clock Pomodoro companion with Widgets & Live Activities (No ads, no subscription)
- **Body:**
  > I'm the indie developer behind **Tick & Kin** — a calm flip-clock focus timer for iPhone and iPad.
  >
  > **Why I built it:** Most focus apps on iOS now push $5–$10/mo subscriptions, require sign-up, or rely on guilt streaks. I wanted an offline desk clock I could leave beside my laptop that feels warm and tactile without nagging.
  >
  > **What makes it different:**
  > - Tactile flip clock with room-matched color palettes across 7 painted spaces and 15 illustrated companions.
  > - Soft spoken start and break prompts bundled locally (9 languages, zero cloud calls).
  > - Home Screen & Lock Screen Widgets, Dynamic Island Live Activities, and short focus blocks down to 1 minute.
  >
  > **Pricing (transparent):**
  > - **Free forever:** Full focus timer, flip clock, Widgets/Live Activities, and 3 companions (*Mochi*, *Pip*, *Pebble*). Zero ads, zero accounts.
  > - **Optional one-time IAP:** $3.99 per 3-companion world (*Midnight Café*, *Moonlight Academy*, *Orbital Night Shift*, *Dawn Patrol*), or $8.99 once for all 12 extra companions. No subscriptions.
  >
  > App Store: [APP_STORE_URL]  
  > Interactive web preview: https://tick-and-kin.theory-a.com/timer
  >
  > I have a handful of promo codes for the *Dawn Patrol* harbor pack if anyone wants to try it — drop a comment and I'll send one over.

### 4.3 `r/iOSProgramming` (Day 5 — **SATURDAYS ONLY**)
- **Rules:** Saturdays only, 1 app promo/year, technical craft focus.
- **Attach:** `videos/video-03-landscape-demo-x-reddit.mp4`.
- **Title:**
  > [Saturday] Tick & Kin 1.2 — SwiftUI flip-clock focus companion with Live Activities, bundled offline audio & StoreKit 2 one-time packs
- **Body:**
  > Sharing **Tick & Kin 1.2** (iPhone & iPad) and a few engineering trade-offs from shipping an offline-first focus timer.
  >
  > **Under the hood:**
  > - **Palette-driven flip clock:** Each painted room defines a coordinated top/bottom tile gradient, seam, hinge highlight, and digit ink so contrast holds across dark orbital decks, warm cafés, and pastel harbors.
  > - **Zero-backend audio & state:** All voice lines (9 languages), pose sheets, and timers live on-device — no auth, no analytics SDKs, no remote config.
  > - **WidgetKit + ActivityKit:** Just shipped Lock Screen / Dynamic Island Live Activities and Home Screen Widgets in 1.2 so the active companion and countdown stay visible when you lock the phone.
  > - **StoreKit 2 non-consumables over subscriptions:** Full timer + 3 companions free; optional $3.99 themed packs / $8.99 bundle.
  >
  > App Store: [APP_STORE_URL] · Site: https://tick-and-kin.theory-a.com/
  >
  > Happy to dig into the flip-tile animation, ActivityKit timer sync, or StoreKit 2 bundle setup if anyone's building something similar.

### 4.4 `r/AppHookup` (Day 8 — Modmail 24h Prior!)
- **Rules:** Strict bracketed title. Use Promies.net (never raw codes). Modmail approval required for IAP promo codes.
- **Title:**
  > [iOS] [Tick & Kin — Dawn Patrol Pack IAP] [$3.99 -> Free (30 Promo Codes)] [Offline flip-clock Pomodoro companion with Widgets & Live Activities, no ads/subs]
- **Body:**
  > Giving away **30 promo codes** for the *Dawn Patrol* harbor pack ($3.99 one-time IAP) in **Tick & Kin**.
  >
  > Claim a code: [PROMIES_NET_LINK]  
  > App Store (free timer + 3 companions): [APP_STORE_URL]
  >
  > Offline flip-clock focus timer for iPhone & iPad with gentle spoken voice cues, Widgets, Live Activities, no ads, no accounts, and no subscriptions.
  >
  > *(Comment if you claim one so folks know when they're gone.)*

### 4.5 `r/indiehackers` (Day 8)
- **Flair:** `Self Promotion`
- **Attach:** `images/card-no-sub-hero.png`
- **Title:**
  > Skipping subscriptions on a consumer iOS focus app ($3.99 packs / $8.99 bundle) — how do you balance free-tier generosity vs. conversion?
- **Body:**
  > Most iOS Pomodoro apps charge $5–$10/mo. With **Tick & Kin** (an offline flip-clock focus companion for iPhone & iPad), I'm testing the opposite:
  >
  > - **Free forever:** Full timer, Widgets, Live Activities, and 3 companions — zero ads, zero account.
  > - **Paid:** Optional one-time cosmetic worlds ($3.99 per 3-companion pack, or $8.99 once for all 12 extra companions).
  >
  > Site: https://tick-and-kin.theory-a.com/ · Playable web timer: https://tick-and-kin.theory-a.com/timer · App Store: [APP_STORE_URL]
  >
  > For anyone who's monetized consumer iOS apps with one-time cosmetic packs instead of subscriptions: did a generous free tier help word-of-mouth enough to offset lower paywall pressure, or did you end up adjusting bundle pricing?

### 4.6 `r/ipad` (Day 10 — Setup Showcase)
- **Attach:** **Snap a real photo of your iPad on your desk running Tick & Kin** (or `images/card-no-sub-hero.png`). *Do NOT attach `duo-desk-morning.png` — that image shows a foldable phone, not an iPad.*
- **Title:**
  > Turned my iPad into a quiet desk flip clock while working (made an offline companion timer with no subscription)
- **Body:**
  > I like keeping my iPad propped beside my laptop as a dedicated clock while studying, so I built **Tick & Kin** — a tactile flip clock with illustrated companions and soft spoken break chimes instead of harsh buzzers.
  >
  > The full timer and 3 companions (*Mochi*, *Pip*, *Pebble*) are free with no ads, account, or subscription. If you want to try the flip clock before downloading, there's a browser version too: https://tick-and-kin.theory-a.com/timer (App Store: [APP_STORE_URL])

### 4.7 Parenting / ADHD Homework Communities (`r/ADHDparenting`, `r/homeschooling`, `r/ADHD` — Replies Only)
- **Rule:** Never cold-post ads. Reply only when someone asks for a gentle visual/homework timer or Forest alternative.
- **Reply Template (adapt to their post!):**
  > Pairing a big visual countdown with a calm, neutral spoken cue (*"Time for a little break"*) works much better for transitions than loud kitchen buzzers — or apps that punish kids by killing a virtual tree if they glance away.
  >
  > Full disclosure: I built **Tick & Kin** for iPhone/iPad, and it covers that exact gap — tactile flip clock, soft spoken start/break prompts, quick 1-to-25 minute blocks, and **100% offline with zero ads and zero accounts**, so it's safe to leave open on a kid's iPad. The timer and 3 companions are free (no subscription). Happy to DM a code for extra worlds if your kid enjoys it: [APP_STORE_URL]

---

## 5. Hacker News (`Show HN`) — Day 4 (~9:00 AM ET)

- **URL:** `https://tick-and-kin.theory-a.com/`
- **Title:**
  > Show HN: Tick & Kin – Offline flip-clock Pomodoro companion for iOS and iPadOS
- **Maker Comment:**
  > Hi HN — I built Tick & Kin, an offline flip-clock Pomodoro timer for iPhone and iPad.
  >
  > Most iOS focus timers I tried either pushed $5–$10/mo subscriptions, required an account just to start a 25-minute countdown, or relied on streak-punishment mechanics. I wanted a calm desk clock I could prop beside my laptop without network calls or nags.
  >
  > Design & technical choices:
  > - 100% on-device: no accounts, no analytics SDKs, no ads; all voice prompts (9 languages) are bundled locally.
  > - Tactile flip clock with room-coordinated palettes across 7 painted spaces and 15 illustrated companions.
  > - Native SwiftUI with Home Screen & Lock Screen Widgets and Dynamic Island Live Activities (just shipped in v1.2).
  > - Pricing: full timer + 3 companions are free forever; optional themed packs are $3.99 one-time (or $8.99 once for all 12 extra companions). Zero subscriptions.
  >
  > There's also a standalone browser preview if you want to hear the voices without installing: https://tick-and-kin.theory-a.com/timer  
  > App Store: [APP_STORE_URL]
  >
  > Would appreciate feedback on the UI, accessibility, or one-time pack pricing.

---

## 6. Directories & Apple Press Kit

### 6.1 Product Hunt (Day 2 — 12:01 AM PT)
- **Name:** Tick & Kin
- **Tagline (59 chars):** Cozy flip-clock focus companion for iOS. Zero subscriptions.
- **Topics:** Productivity, iOS, Design Tools
- **Gallery Order:** `video-03` → `card-no-sub-hero.png` → `02-harbor-iphone-hero.png` → `03-worlds-trio-studio.png` → `duo-desk-morning.png`
- **Description:**
  > Turn your iPhone or iPad into a calm flip-clock focus desk. Tick & Kin pairs tactile flip tiles with illustrated companions, soft offline voices, Widgets, and Live Activities. Free timer + 3 companions forever. Zero ads, zero accounts, zero subscriptions — optional one-time worlds start at $3.99.
- **First Maker Comment:**
  > Hey Product Hunt — I built **Tick & Kin** for anyone who wants a warm desk timer without paying $8/month, creating another account, or feeling guilty when life interrupts a 25-minute block.
  >
  > - **Tactile flip clock + illustrated worlds:** From a sunlit desk and rainy Midnight Café to a sunrise harbor (*Dawn Patrol*) and Orbital Night Shift.
  > - **Soft offline voices:** Gentle spoken greetings, 3-2-1 starts, and break chimes — zero cloud calls.
  > - **Built for iOS & iPadOS:** Lock Screen Live Activities, Home Screen Widgets, and short focus presets down to 1 minute.
  > - **Forever free core:** Full timer + 3 companions (*Mochi*, *Pip*, *Pebble*). Optional one-time packs are $3.99 each, or $8.99 once for all 12 extra companions.
  >
  > You can test the flip clock and voices right in your browser: https://tick-and-kin.theory-a.com/timer  
  > Drop a comment with your favorite world — I'll send promo codes to the first 10 folks who want to unlock a pack.

### 6.2 AlternativeTo (Day 1 — Evergreen SEO)
- **Tag as Alternative To:** Forest, Focus Friend, Flora, Flocus, Session, Be Focused, Flip Clock
- **Tags:** `pomodoro-timer`, `focus-timer`, `flip-clock`, `cozy`, `offline`, `no-subscription`, `ipad`, `iphone`, `adhd-friendly`
- **Description:**
  > Tick & Kin is an offline iOS and iPadOS flip-clock Pomodoro timer with illustrated companions, painted rooms, gentle spoken voice prompts, Widgets, and Live Activities. Free core timer with 3 companions, zero ads, zero accounts, and optional one-time packs ($3.99 each or $8.99 bundle) instead of subscriptions.

### 6.3 Quick Directory Blurbs (Uneed, MicroLaunch, Peerlist, IndieAppCircle)
- **One-liner:** *Offline flip-clock Pomodoro companion for iOS & iPadOS — gentle voices, Live Activities, zero ads, zero subscriptions.*
- **Short Blurb (230 chars):** *Turn your iPhone or iPad into a calm flip-clock focus desk. Illustrated companions, soft offline voices, Widgets & Live Activities. Free timer + 3 companions forever; optional one-time worlds ($3.99).*

### 6.4 Apple Press Pitches (Day 2 — Send Individually)

#### A) 9to5Mac — Indie App Spotlight (`tips@9to5mac.com`, Attn: Ryan Christoffel)
- **Subject:** Indie App Spotlight: Tick & Kin — offline flip-clock focus companion (zero subscriptions)
- **Body:**
  > Hi Ryan,
  >
  > Sharing **Tick & Kin** for Indie App Spotlight — a tactile flip-clock Pomodoro companion for iPhone and iPad built as an offline, no-subscription alternative to Forest and Focus Friend.
  >
  > Instead of harsh alarms or streak guilt, it pairs a custom flip clock with 15 illustrated companions across 7 painted rooms and soft, bundled offline voice cues. The latest release adds Home Screen & Lock Screen Widgets, Dynamic Island Live Activities, and a sunrise harbor pack (*Dawn Patrol*).
  >
  > The full timer and 3 companions are free forever with zero ads or accounts; optional themed packs are a one-time $3.99 (or $8.99 once for all 12 extra companions).
  >
  > App Store: [APP_STORE_URL] · Web demo: https://tick-and-kin.theory-a.com/timer  
  > Full Four-Pack Collection promo code if you'd like to test: **[PROMO_CODE_1]**
  >
  > Thanks,  
  > [YOUR_NAME]
- **Attach:** `images/card-no-sub-hero.png` + link to `images/02-harbor-iphone-hero.png`.

#### B) MacStories / AppAdvice
- **Subject:** Tick & Kin: tactile flip-clock focus companion for iPhone & iPad (Widgets, Live Activities, no sub)
- **Body:**
  > Hi Federico / John,
  >
  > Sharing **Tick & Kin** for a possible App Debuts / Weekly mention — an offline flip-clock Pomodoro companion for iPhone and iPad with Lock Screen Live Activities, Home Screen Widgets, and soft bundled voice prompts.
  >
  > It's built for people burnt out on $8/mo focus subscriptions: the full timer and 3 companions are free with zero ads or accounts, and extra illustrated worlds (*Midnight Café*, *Moonlight Academy*, *Orbital Night Shift*, *Dawn Patrol*) are optional one-time purchases ($3.99 each or $8.99 once for all 12).
  >
  > App Store: [APP_STORE_URL] · Playable browser preview: https://tick-and-kin.theory-a.com/timer  
  > Promo code for all four packs: **[PROMO_CODE_2]**
  >
  > Best,  
  > [YOUR_NAME]

---

## 7. Micro-Creator Outreach List (14 Creators + Tight Scripts)

| # | Creator | Platform & Handle | Niche / Vibe | Matched Pack | Hook |
|---|---|---|---|---|---|
| 1 | **Liz** | TikTok `@studywithlizzz` | Late-night clean tech study setups | *Midnight Café* / *Moonlight Academy* | Warm night desk lamps match Jun & Luna |
| 2 | **Dr. Kat** | TikTok `@medical_kat` | Med school 6 AM desk routines | *Dawn Patrol* | Early shift matches Maris at the harbor |
| 3 | **Shrisha** | TikTok `@studyingwithshrisha` | Structured study routines & timers | *Moonlight Academy* | Visual Pomodoro blocks for exam prep |
| 4 | **Zahra Nuryasa** | TikTok `@zahranuryasa` | Cinematic cozy desk vlogs | *Midnight Café* | Warm wood desk + café lighting |
| 5 | **Elesha Jacobs** | TikTok `@eleshanaomi` / YT `@eleshajacobs` | Apple & iPad aesthetic workflows | *Dawn Patrol* | Clean, indie Apple-native focus desk |
| 6 | **Brian Lesniak** | TikTok `@brianlesniaktech` / YT `@briannlesniak` | Practical iPadOS tips & hidden gems | *Orbital Night Shift* | Fits "underrated no-sub iPad apps" roundups |
| 7 | **Paperless Lab** | YouTube `@PaperlessLab` | iPad study apps & GoodNotes setups | *Moonlight Academy* | Side-by-side iPad study timer |
| 8 | **Kayla Le Roux** | TikTok / YT `@kaylaleroux02` | Cozy desk makeovers & ambient setups | *Midnight Café* | Flip clock shines in desk-tour B-roll |
| 9 | **Marisa (Mesh Times)** | TikTok / YT `@meshtimes` | UX designer cozy desk aesthetics | *Dawn Patrol* | Custom room-matched flip-tile palettes |
| 10 | **Jayce Journal** | TikTok `@jayce.journal` / YT `@jaycejournal` | Warm ambient small-desk routines | *Dawn Patrol* / *Mochi* | Warm cream + morning light match |
| 11 | **Kirstin (KDigitalStudio)** | TikTok `@kdigitalstudio` / YT `KDigitalStudio` | iPad digital planning & cozy tech | *Moonlight Academy* | Core audience = cozy iPad planners |
| 12 | **AshLee Digital** | YT / TikTok `AshLee Digital` | Student iPad productivity setups | *Midnight Café* | Free core + zero subscription for students |
| 13 | **The Sherry Formula** | YouTube `The Sherry Formula` | Warm Pomodoro Study-With-Me | *Midnight Café* | Calm Pomodoro aesthetic + soft break chimes |
| 14 | **ThisWood** | YouTube `ThisWood` | Golden-hour nature desk Study-With-Me | *Dawn Patrol* | Sunrise harbor matches golden-hour mood |

### Creator Scripts

#### Template A — TikTok / Instagram DM (<280 chars)
> Hey [Creator Name] — loved your [specific recent desk/study video]. I built **Tick & Kin**, a cozy offline flip-clock timer for iPhone & iPad (zero subs, soft voices, Live Activities). *[Matched Pack]* matches your desk vibe — want a free unlock code to try? No strings ⏳

#### Template B — YouTube Business Email
- **Subject:** Cozy no-sub flip-clock timer for your desk setup? (Free code)
- **Body:**
  > Hi [Creator Name],
  >
  > Loved your recent [specific video / iPad setup]. I built **Tick & Kin** — an offline flip-clock Pomodoro timer for iPhone and iPad with illustrated rooms, soft spoken break chimes, and Live Activities (free timer + 3 companions, never a subscription).
  >
  > *[Matched Pack]* fits your desk aesthetic, so here's a free code that unlocks all 12 extra companions: **[PROMO_CODE]**
  >
  > App Store: [APP_STORE_URL] · Browser preview: https://tick-and-kin.theory-a.com/timer
  >
  > No obligation to post — hope it makes your next study block a little calmer.
  >
  > Best,  
  > [YOUR_NAME]

### Short-Form & Pinterest Captions

- **Video #1 (`video-01-tiktok-dawn-patrol.mp4`):**
  > 6 AM study block with a tiny lighthouse keeper instead of a blaring phone alarm 🌅⏳ Free flip clock + gentle offline voices on iPhone & iPad — zero ads, zero subscription. Search **Tick & Kin** on the App Store (or try it in your browser via bio).  
  > `#studytok #cozydesk #ipadstudy #pomodorotimer #indieapp #focusapp #desksetup`
- **Video #2 (`video-02-world-switcher-reel.mp4`):**
  > Café ☕, Academy 🌙, Space Station 🚀, or Sunrise Harbor 🌅 — which room are you locking in tonight? Search **Tick & Kin** on the App Store (free to start, never a subscription).  
  > `#cozydesk #studywithme #pomodoro #iosapp #ipadapps #aestheticdesk`
- **Video #4 (`video-04-hook-adhd-guiltfree.mp4`):**
  > Ever rage-quit a focus app because it killed your virtual tree? 🌿⏳ Meet **Tick & Kin** — a calm flip clock with soft offline voices and zero guilt streaks. Free on iPhone & iPad, or test the browser clock in bio.  
  > `#adhdproductivity #adhdstudy #adhdtok #pomodorotimer #focusapp #indieapp`
- **Video #5 (`video-05-hook-iphone-duo.mp4`):**
  > Fold your phone into a cozy flip clock beside your laptop — or prop up your iPad 🖥️⏳ Illustrated companions, Lock Screen Live Activities, zero monthly subscription. Search **Tick & Kin** on the App Store (web clock in bio).  
  > `#desksetup #cozydesk #iphonesetup #ipadsetup #flipclock #aestheticdesk`
- **Video #6 (`video-06-hook-midnight-cafe.mp4`):**
  > Studying past midnight for finals without an alarm that wrecks your nervous system ☕🌙 Soft spoken 3-2-1 start + gentle break chime in **Tick & Kin** (free on iPhone & iPad, 100% offline, no sub).  
  > `#finalsweek #latenightstudy #studytok #studywithme #cozydesk #pomodoro #ipadstudy`
- **Video #7 (`video-07-hook-parent-ipad.mp4`):**
  > The offline iPad homework timer that stops you from having to nag 🦦⏳ Gentle spoken break prompts (*"Well done! Time for a little break."*), zero ads, zero accounts, 100% offline. Free on the App Store: **Tick & Kin**.  
  > `#adhdparenting #homeworkhelp #homeschooling #ipadforkids #visualtimer`
- **4-Slide Carousel (`carousel-01` → `04`):**
  > Cozy focus timers shouldn't cost $8/month or punish you with dead trees ⏳✨ Meet **Tick & Kin** — tactile flip clock, soft offline voices, Widgets & Live Activities on iPhone and iPad. Free with 3 companions.  
  > `#studytok #focusapp #cozyproductivity #ipadproductivity #indieapp`
- **4 Pinterest Vertical Pins (ALL link to `https://tick-and-kin.theory-a.com/timer`):**
  1. **`pinterest-pin-dawn.png`:** *Cozy Sunrise Flip-Clock Study Timer (Free Online + iOS)* — Stop studying with an ugly phone timer. Run a calm sunrise flip clock right in your browser or on iPhone & iPad. Zero ads, zero subscriptions.
  2. **`pinterest-pin-cafe.png`:** *Midnight Café Aesthetic Pomodoro Flip Clock (Free)* — Late-night finals and quiet writing sessions in a warm painted café. Soft break chimes, tactile flip clock, zero subscriptions.
  3. **`pinterest-pin-academy.png`:** *Dark Academia Study Timer & Cozy iPad Desk Clock (Free)* — Turn your iPad or browser into a candlelit study clock with illustrated companions and offline voices. Zero ads.
  4. **`pinterest-pin-orbital.png`:** *Lo-Fi Space Desk Flip-Clock Timer for Deep Work (Free)* — Calm dark-mode Pomodoro flip clock for deep coding and late-night sessions. Try free in browser or on iPhone & iPad.

---

## 8. Automation Matrix (`ego-lite` + `/schedule`)

### Tier A — 100% Automated (Zero Ban Risk, via `/schedule`)
1. **Intent-Listening Radar (2×/day):** Searches Reddit, HN, X & Bluesky for people actively asking for *"Forest alternative"*, *"no subscription pomodoro"*, *"cozy iPad desk clock"*, or *"ADHD homework timer"*, and appends tailored reply drafts to `Design/LaunchKit/daily-opportunities.md`.
2. **Creator Prospecting:** Finds new 10k–100k StudyTok / iPad / ADHD-parent creators, pairs each with a companion world, and writes personalized DMs/emails.
3. **Asset Batch Rendering:** Generates fresh world/seasonal variants of pins and short-form videos with real bundled voices.
4. **Launch Cadence Nudges:** Tracks completed channels and prompts the next spaced drop.

### Tier B — `ego-lite` Copilot (Human-in-the-Loop)
1. **Directory Form Pre-Fill Sprint:** Agent fills AlternativeTo, Uneed, MicroLaunch, Peerlist, Product Hunt, and IndieAppCircle forms + uploads visuals in your logged-in `ego-lite` session; you eyeball each tab, complete any CAPTCHA, and click Submit.
2. **Daily 10-Min Reply Staging:** Opens the top 3–5 matching threads from Tier A with replies pre-drafted; you check context and press Send.

### Tier C — Why Unattended Auto-Posting / Auto-DMing Hurts
Even on a randomized 7–14 minute timer, unattended posting risks domain shadowbans (`tick-and-kin.theory-a.com`), subreddit rule/flair bans (especially `r/AppHookup` & `r/ADHDparenting`), and stalled CAPTCHAs. Five human-verified replies to people actively asking convert 10× better than 50 semi-relevant automated drops.
