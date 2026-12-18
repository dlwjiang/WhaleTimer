# Tick & Kin 1.2 — Initial Launch Playbook & Robot Execution Kit

> **Product:** Tick & Kin 1.2 (iPhone & iPad, plus iPhone Duo tabletop mode)  
> **Website:** `https://tick-and-kin.theory-a.com/`  
> **Pricing:** Free timer + 3 starter companions (**Mochi**, **Pip**, **Pebble**). Optional one-time packs at **$3.99 each** (*Midnight Café*, *Moonlight Academy*, *Orbital Night Shift*, *Dawn Patrol*), or **$8.99 one-time** for the **Four-Pack Collection** (all 12 paid companions). Zero ads, zero account, zero subscription, works 100% offline.  
> **New in 1.2:** *Dawn Patrol* harbor pack (Maris, Wick, Cove), Home Screen & Lock Screen Widgets + Live Activities, 1-minute Quick preset, 4 poses per companion, 7 refreshed painted rooms, 9 languages.

---

## 0. Direct Answers to Your Questions First

### Q1: "Do I create an alt Reddit account?"
**No — do NOT launch from a brand-new alt account.**
- Most high-value subreddits (`r/iosapps`, `r/AppHookup`, `r/ADHD`, `r/iOSProgramming`, `r/SideProject`) run **AutoModerator + Reddit Crowd Control** rules that silently filter or auto-remove posts from fresh, low-karma accounts, or require prior local community karma.
- Reddit also flags brand-new accounts that immediately post external links as spam, which can shadowban your domain (`tick-and-kin.theory-a.com`).
- **What to do instead:**
  1. **Best option:** Post from an **existing, aged Reddit account** with real comment history. Explicitly disclose *"I'm the solo indie dev behind this"* in every post (Redditors strongly prefer transparency over sockpuppets).
  2. **If you don't want it tied to your personal account:** Create a clean indie-studio account (e.g., `u/TheoryA_Indie` or `u/TickAndKinDev`), **comment genuinely** in `r/iosapps`, `r/iOSProgramming`, `r/ipad`, and `r/GetStudying` for **2–3 weeks** until you have ~100+ comment karma, and *then* start posting launch threads. Never use an alt to upvote or comment on your own posts (instant sitewide suspension).

### Q2: "Hacker News (`Show HN`) — probably not a good fit?"
**Verdict: Moderate fit, low effort, worth ONE clean shot — if framed strictly around engineering & anti-subscription craft.**
- HN will ignore cozy lifestyle fluff (*"meet your cute focus buddy!"*), **but** HN genuinely loves:
  1. Independent native iOS apps with **zero subscriptions, zero accounts, zero analytics/ads, 100% offline**, and
  2. Real SwiftUI / CoreGraphics / WidgetKit craft (custom tactile flip-clock animations, Live Activities, bundled offline voice cues).
- Post **once** on a weekday morning (~8:30–10:30 AM ET) with a calm, factual title and a technical maker comment. If it hits the front page, great; if it gets 12 upvotes, you spent 3 minutes and risked nothing.

### Q3: "Kids / Parenting / ADHD Homework Forums?"
**Verdict: Underrated SLEEPER channel — actually one of Tick & Kin's strongest fits, but requires a gentle, non-salesy approach.**
- Why parents & ADHD families love this exact feature set:
  - **100% offline, zero ads, zero accounts, zero social feeds** — completely safe to leave open on a kid's iPad on the kitchen table.
  - **No harsh buzzing alarms or guilt mechanics** (unlike Forest where a tree dies if a kid gets distracted; unlike ticking kitchen timers that spike anxiety).
  - **Gentle spoken countdowns & break prompts** (*"Well done! Time for a little break."*) act as neutral external executive-function cues for transitions, without the parent having to nag.
  - **1-minute Quick preset** + custom short intervals work great for *"just read for 10 minutes"* or *"tidy up for 5 minutes"*.
- **Critical rule:** Parenting and ADHD communities (`r/ADHDparenting`, `r/ADHD`, `r/homeschooling`, `r/Parenting`, Facebook homeschool groups) have **very strict anti-self-promotion rules**. Do NOT cold-pitch drive-by ads there. Instead:
  - Participate in weekly *"What's working this week / Tools thread"* posts, OR
  - Reply authentically **only when someone explicitly asks** for a gentle visual timer, iPad homework timer, or no-subscription Forest alternative (always disclosing you built it + noting the core timer & 3 companions are free).

---

## 1. What I Need From You Before You Run the Checklist

Do these **6 quick prep items** once (~20 minutes total), then you can execute the entire launch like a robot:

- [ ] **1. Copy your exact App Store URL** (replace `[APP_STORE_URL]` in the copy blocks below, and confirm `https://tick-and-kin.theory-a.com/` has a prominent App Store button above the fold).
- [ ] **2. Generate 40–50 App Store Promo Codes** in App Store Connect:
  - 25–30 codes for **Dawn Patrol** (`$3.99`) or **Four-Pack Collection** (`$8.99`) → paste into **[Promies.net](https://promies.net/)** so you have a single claim link for `r/AppHookup` (prevents bots scraping raw codes in comments).
  - 15–20 codes kept in your Notes app for **micro-creators** and **Apple press editors** (9to5Mac / MacStories).
- [ ] **3. Confirm your Reddit account** (aged account with karma, or start warming up a studio account).
- [ ] **4. Create/log into directory accounts** (Product Hunt, AlternativeTo, Uneed, MicroLaunch, Peerlist, IndieHackers) — we can use `ego-lite` to pre-fill these with you.
- [ ] **5. Optional (High-ROI for TikTok/Reels):** Film **one 12-second raw phone video** of your real iPhone/iPad running Tick & Kin 1.2 on a cozy desk next to a mug/notebook (organic desk POV clips often outperform polished graphics on TikTok; use our 3 rendered MP4s alongside it!).
- [ ] **6. Set your launch anchor day (Day 1)** — ideally **Tuesday, Wednesday, or Thursday** for Product Hunt & Show HN.

---

## 2. Your Launch Asset Map (`Design/LaunchKit/`)

| File | Dimensions / Spec | Best Channels |
|---|---|---|
| `videos/video-01-tiktok-dawn-patrol.mp4` | `720×1280` · 11.0s · Maris voice + 3-2-1-Go + chime | **TikTok**, **Instagram Reels**, **YouTube Shorts** |
| `videos/video-02-world-switcher-reel.mp4` | `720×1280` · 10.5s · Mochi voice + 4 worlds | **TikTok**, **IG Reels**, **YT Shorts** (Day 3–4 follow-up) |
| `videos/video-03-landscape-demo-x-reddit.mp4` | `1280×720` · 10.0s · Countdown `00:03→00:00` + real chime + happy Maris | **X / Twitter**, **Product Hunt**, **Reddit video post**, **Threads/Bluesky** |
| `images/carousel-01-hook.png` → `04-dawn.png` | 4 slides · `1080×1350` (4:5 portrait) | **TikTok Photo Mode**, **Instagram Carousel**, **LinkedIn/Threads** |
| `images/card-no-sub-hero.png` | `1600×900` (16:9) | **Reddit image posts**, **Product Hunt gallery #1**, **X card**, **Press kit** |
| `images/02-harbor-iphone-hero.png` | `3840×1646` (editorial banner) | **App Store / Landing Hero**, **Product Hunt**, **9to5Mac/MacStories press email** |
| `images/03-worlds-trio-studio.png` | `3840×1646` (3-world studio) | **Product Hunt gallery #2**, **AlternativeTo**, **Press kit** |
| `images/01-harbor-cinema.png` | `3840×1646` (cinematic Dawn Patrol) | **X header / Blog header / Newsletter banner** |
| `images/duo-desk-morning.png` | Tabletop desk photo | **`r/ipad`**, **`r/GetStudying`**, **Product Hunt gallery #3** |
| `images/pinterest-pin-dawn.png` | `1000×1500` (2:3 vertical) | **Pinterest** (evergreen StudyTok/iPad search traffic) |

---

## 3. Robot 14-Day Launch Schedule (Spaced to Stay Human & Avoid Spam Filters)

| Day | Action | Channel(s) |
|---|---|---|
| **Day 0** | Complete 6 prep items above (App Store URL + 40 promo codes + Promies link). | App Store Connect / Promies |
| **Day 1 (Tue)** | Submit to **AlternativeTo**, **Uneed**, **MicroLaunch**, **Peerlist**, **IndieAppCircle** + post **X / Threads / Bluesky** launch clip (`video-03`) + post `r/SideProject`. | Directories + X + `r/SideProject` |
| **Day 2 (Wed)** | Launch on **Product Hunt** (12:01 AM PT) + email **9to5Mac**, **MacStories**, **AppAdvice** + upload **TikTok / IG Reels / YT Shorts #1** (`video-01`). | PH + Apple Press + Short-form |
| **Day 3 (Thu)** | Post to **`r/iosapps`** (verify 30-day rule; if <30 days old, post in the monthly *App Shelf* megathread) + send Creator Batch 1 (5 outreach DMs/emails). | `r/iosapps` + Creators (1–5) |
| **Day 4 (Fri)** | Post **`Show HN`** (~9:00 AM ET) + post **TikTok Photo Mode / IG Carousel** (`carousel-01..04`) + pin `pinterest-pin-dawn.png`. | Hacker News + Carousel + Pinterest |
| **Day 5 (Sat)** | Post to **`r/iOSProgramming`** (Saturday Self-Promo only!) + send Creator Batch 2 (5 outreach DMs/emails). | `r/iOSProgramming` + Creators (6–10) |
| **Day 6–7** | Upload **TikTok / Reels / Shorts #2** (`video-02`) + reply to all PH/Reddit/HN comments. | Short-form + Community |
| **Day 8 (Tue)** | Post **`r/AppHookup`** promo-code giveaway via Promies.net (message mods first if offering IAP codes!) + post **`r/indiehackers`**. | `r/AppHookup` + `r/indiehackers` |
| **Day 10 (Thu)** | Post desk setup on **`r/ipad`** (`duo-desk-morning.png`) + send Creator Batch 3 (remaining 4 creators). | `r/ipad` + Creators (11–14) |
| **Ongoing** | Turn on **Intent-Listening Radar** (automated `/schedule` scan every 12h for Reddit/X/HN questions about cozy timers, Forest alternatives, ADHD/homework timers → human-reviewed helpful replies). | Ongoing organic tail |

---

## 4. Subreddit Playbook & Ready-to-Paste Copy

> **Rule of thumb:** Never copy-paste the exact same post across subreddits. Each block below is uniquely written to fit that subreddit's culture and rules.

### 4.1 `r/SideProject` (Day 1)
- **Rules:** Show & Tell / build story friendly; explain *why* you built it and share screenshots/video.
- **Attach:** `videos/video-03-landscape-demo-x-reddit.mp4` (or `images/card-no-sub-hero.png`).
- **Title:**
  > I built a cozy flip-clock Pomodoro companion for iPhone & iPad with zero subscriptions, zero ads, and offline voices (Tick & Kin 1.2)
- **Body:**
  > Hey everyone — I'm an indie iOS dev and just shipped **Tick & Kin 1.2**!
  >
  > I got tired of focus timers that either lock basic features behind an $8/mo subscription, require an account just to count down 25 minutes, or punish you by killing a virtual tree if you glance away.
  >
  > So I built **Tick & Kin**: a tactile flip-clock focus timer paired with small illustrated companions sitting in painted rooms.
  >
  > **What's inside:**
  > - **Free core app:** Full timer + 3 starter companions (*Mochi* the desk cat, *Pip* the botanical study buddy, *Pebble* the river otter).
  > - **Gentle spoken voices:** Soft greetings, 3-2-1 countdowns, and break reminders (all bundled offline — zero cloud calls).
  > - **New in 1.2:** Home Screen & Lock Screen Widgets + Live Activities, a 1-minute Quick preset, 4 animated poses per companion, and the new *Dawn Patrol* harbor pack (Maris, Wick & Cove).
  > - **Honest pricing:** No ads, no account, no subscription. Optional one-time theme packs are $3.99 each (or $8.99 once for all 12 extra companions).
  >
  > Works on iPhone (including tabletop Duo mode) and iPad.
  >
  > Link: https://tick-and-kin.theory-a.com/ (App Store: [APP_STORE_URL])
  >
  > Would love honest feedback on the UI, onboarding, or what companion world I should paint next!

### 4.2 `r/iosapps` (Day 3)
- **Rules (IMPORTANT):**
  - 1 post per developer per 30 days.
  - Requires prior community karma & explicit developer disclosure.
  - Main feed requires the app to have been live on the App Store for **30+ days** (if younger, post in the pinned monthly **App Shelf** megathread instead!).
  - Must clearly explain: what problem it solves, how it differs from existing apps, and full pricing/IAP transparency.
- **Attach:** `images/card-no-sub-hero.png` + `images/02-harbor-iphone-hero.png`.
- **Title:**
  > [iOS / iPadOS] [Free + Optional One-Time IAP] Tick & Kin 1.2 — Cozy flip-clock Pomodoro timer with illustrated companions, Widgets & Live Activities (No subscription, offline)
- **Body:**
  > Hi r/iosapps! Full disclosure: I'm the indie developer behind **Tick & Kin**, and I just released version 1.2.
  >
  > **The problem I wanted to solve:**  
  > Most Pomodoro/focus apps on iOS have drifted toward either heavy $5–$10/mo subscriptions, mandatory accounts, or guilt-based streaks ("your plant died"). I wanted a calm desk clock I could prop up on my iPhone or iPad that feels warm and tactile without nagging me.
  >
  > **How it's different:**
  > - **Tactile flip clock + illustrated rooms:** 7 painted rooms (window desk, greenhouse, riverside, midnight café, academy, orbital deck, sunrise harbor) with 15 companions (4 poses each).
  > - **Bundled gentle voices:** Optional soft spoken start/break prompts — works 100% offline with zero network calls or accounts.
  > - **Native iOS 1.2 features:** Home Screen & Lock Screen Widgets, Live Activities, iPad support, iPhone Duo tabletop mode, 1-minute Quick preset, and 9 languages.
  >
  > **Pricing (100% transparent):**
  > - **Free forever:** Full focus timer, flip clock, widgets/Live Activities, and 3 companions (*Mochi, Pip, Pebble*). No ads, no account, no paywalled basic settings.
  > - **Optional one-time packs:** $3.99 per themed 3-companion pack (*Midnight Café*, *Moonlight Academy*, *Orbital Night Shift*, *Dawn Patrol*), or **$8.99 one-time** for the Four-Pack Collection (all 12 extra companions). Zero subscriptions.
  >
  > App Store: [APP_STORE_URL]  
  > Website: https://tick-and-kin.theory-a.com/
  >
  > Happy to answer any questions or take feature requests — and if anyone wants to try the new *Dawn Patrol* pack, I have a handful of promo codes I can share in the replies!

### 4.3 `r/iOSProgramming` (Day 5 — **SATURDAYS ONLY**)
- **Rules:** Self-promotion is strictly allowed **Saturdays only** (max 1 app promo per year; highlight technical craft, not just marketing).
- **Attach:** `videos/video-03-landscape-demo-x-reddit.mp4` or `images/card-no-sub-hero.png`.
- **Title:**
  > [Saturday] Shipped Tick & Kin 1.2 — SwiftUI tactile flip-clock focus companion with Live Activities, 100% offline audio & zero subscriptions
- **Body:**
  > Happy Saturday r/iOSProgramming! Sharing my indie app **Tick & Kin 1.2** (iPhone & iPad) and a few technical lessons from building it.
  >
  > **What it is:** A cozy Pomodoro flip-clock companion with 15 illustrated characters across 7 painted rooms, gentle offline voice cues, Widgets, and Live Activities.
  >
  > **A few fun iOS implementation details:**
  > - **Tactile flip clock & theme palettes:** Every companion/room drives a coordinated flip-tile gradient, hinge highlight, and seam color scheme so the UI stays legible across dark space decks, sunlit desks, and pastel harbors.
  > - **Zero-backend architecture:** All voice clips (across 9 languages), art assets, and timers run completely on-device — no auth, no analytics SDKs, no remote config.
  > - **StoreKit 2 one-time packs:** Deliberately skipped subscriptions in favor of a generous free tier (3 starter companions + full timer) plus $3.99 themed packs / $8.99 bundle.
  > - **1.2 additions:** Added WidgetKit + ActivityKit Live Activities so the active companion and countdown stay visible on the Lock Screen and Dynamic Island, plus an iPhone tabletop Duo layout.
  >
  > App Store: [APP_STORE_URL] | Site: https://tick-and-kin.theory-a.com/
  >
  > Happy to nerd out on the flip-clock rendering, StoreKit 2 pack setup, or Live Activity state syncing if anyone's curious!

### 4.4 `r/AppHookup` (Day 8 — Promo Code Giveaway via Promies)
- **Rules (STRICT — read before posting!):**
  - **No launch sales** — only genuine freebies, price drops, or promo code giveaways.
  - **Title format is mandatory:** `[Apple AppStore] [App Name] [Price Change] [Brief Description]`
  - **NEVER paste raw promo codes in the post** — distribute them via **[Promies.net](https://promies.net/)**.
  - **Modmail first!** `r/AppHookup` requires moderator approval before posting IAP promo codes (as opposed to paid-app codes). Send a polite 2-sentence Modmail 24 hours ahead.
- **Title:**
  > [iOS] [Tick & Kin — Dawn Patrol Pack IAP] [$3.99 -> Free (30 Promo Codes)] [Cozy flip-clock Pomodoro companion timer with Widgets & Live Activities, no ads/subs]
- **Body:**
  > Giving away **30 promo codes** for the new *Dawn Patrol* companion pack ($3.99 one-time IAP) in **Tick & Kin 1.2**!
  >
  > Claim a code here: [PROMIES_NET_LINK]  
  > App Store (free base app + 3 starter companions): [APP_STORE_URL]
  >
  > *Tick & Kin* is a calm, offline flip-clock focus timer for iPhone & iPad with gentle spoken voice cues, Widgets, Live Activities, no ads, no accounts, and no subscriptions.
  >
  > *(Please comment if you grabbed a code so others know how many are left — enjoy!)*

### 4.5 `r/indiehackers` (Day 8)
- **Flair:** `Self Promotion` (1 post per product, ask for constructive feedback).
- **Title:**
  > Built an anti-subscription cozy focus timer for iOS (Tick & Kin 1.2) — would love feedback on positioning & pack pricing
- **Body:**
  > Just launched **Tick & Kin 1.2** on iOS/iPadOS — a cozy flip-clock Pomodoro companion app inspired by the wave of "gentle productivity" apps, but deliberately built **without** subscriptions, accounts, or guilt mechanics.
  >
  > **Business model experiment:**
  > - Core app + 3 companions = 100% free, offline, no ads.
  > - Monetization = optional one-time cosmetic/companion worlds ($3.99 per 3-character pack, or $8.99 bundle for all 12 paid companions).
  >
  > Site: https://tick-and-kin.theory-a.com/ | App Store: [APP_STORE_URL]
  >
  > For folks who've monetized indie consumer iOS apps with one-time IAP packs instead of subscriptions: how did you balance free-tier generosity vs. bundle conversion? Would love any critique of the landing page or positioning!

### 4.6 `r/ipad` (Day 10 — Setup Showcase)
- **Rules:** Keep it genuinely about iPad desk setups (avoid hard ad copy).
- **Attach:** `images/duo-desk-morning.png` (or a real photo of your iPad on your desk running Tick & Kin!).
- **Title:**
  > Turned my iPad into a calm bedside/desk flip clock while studying (built this little offline companion timer)
- **Body:**
  > I love propping my iPad up beside my laptop while working, so I built an offline flip-clock timer (**Tick & Kin**) with little illustrated companions and soft spoken break prompts instead of harsh alarms.
  >
  > Core timer + 3 companions (*Mochi, Pip, Pebble*) are free with no ads/account/subscription, and I just added Widgets + Live Activities in 1.2. Happy to share the link if anyone wants a cozy desk clock: https://tick-and-kin.theory-a.com/

### 4.7 Kids / Parenting / ADHD Homework Communities (`r/ADHDparenting`, `r/homeschooling`, `r/ADHD`, Facebook Homeschool Groups)
- **Rule:** **DO NOT cold-post ads.** Only reply when a parent/student asks for a visual homework timer, gentle transition timer, or Forest alternative (use the automated Intent-Listening Radar in Section 8 to spot these threads!).
- **Helpful, Transparent Reply Template (customize to their exact post!):**
  > One thing that's helped with homework transitions is pairing a visual countdown with a soft, neutral spoken cue instead of a loud buzzer (and avoiding "punishment" timers where a tree dies if they look away).
  >
  > Full disclosure — I'm the indie dev who built **Tick & Kin** for iPhone/iPad, so take this with a grain of salt, but it might fit what you're describing: it's a calm flip-clock timer with little illustrated characters, gentle spoken start/break reminders, a 1-minute quick timer + custom short blocks, and it works **100% offline with zero ads and zero accounts** (safe to leave on a kid's iPad). The full timer + 3 companions are free, no subscription. Happy to send a promo code for extra worlds if your kid likes it! [APP_STORE_URL]

---

## 5. Hacker News (`Show HN`) — Day 4 (~9:00 AM ET)

- **URL:** `https://tick-and-kin.theory-a.com/`
- **Title (keep under 80 chars, zero hype):**
  > Show HN: Tick & Kin – Offline flip-clock Pomodoro companion for iOS/iPadOS
- **Maker First Comment (post immediately after submitting):**
  > Hi HN! I built Tick & Kin, an offline flip-clock Pomodoro timer for iPhone and iPad.
  >
  > Most iOS focus timers I tried pushed $5–$10/mo subscriptions, required an account just to start a 25-minute countdown, or relied on streak-punishment mechanics. I wanted something calmer that I could prop on my desk next to my laptop.
  >
  > Technical / design choices:
  > - 100% offline: no accounts, no analytics SDKs, no ads, and all gentle voice prompts (9 languages) are bundled locally.
  > - Tactile flip clock with room-coordinated palettes, 7 painted rooms, and 15 illustrated companions (4 poses each).
  > - Native iOS/iPadOS with Home Screen & Lock Screen Widgets, Live Activities, and a tabletop Duo mode on iPhone.
  > - Business model: the timer and 3 starter companions are free forever; optional themed companion packs are a one-time $3.99 purchase (or $8.99 once for all 12 extra companions). Zero subscriptions.
  >
  > Just shipped v1.2 with Widgets, Live Activities, and a new harbor pack. Would love any feedback on the UX, accessibility, or pricing model!

---

## 6. Indie Directories & Apple Press Kit

### 6.1 Product Hunt (Day 2 — 12:01 AM PT)
- **Name:** Tick & Kin
- **Tagline (59 chars):** Cozy flip-clock focus companion for iOS. Zero subscriptions.
- **Topics:** Productivity, iOS, Design Tools (or Education)
- **Gallery Upload Order:**
  1. `videos/video-03-landscape-demo-x-reddit.mp4` (auto-play demo!)
  2. `images/card-no-sub-hero.png`
  3. `images/02-harbor-iphone-hero.png`
  4. `images/03-worlds-trio-studio.png`
  5. `images/duo-desk-morning.png`
- **Description:**
  > Tick & Kin turns your iPhone or iPad into a calm, tactile flip-clock focus desk with illustrated companions, soft spoken voice cues, and Widgets + Live Activities. Start completely free with 3 companions (Mochi, Pip & Pebble). No ads, no account, 100% offline, and zero subscriptions — optional one-time themed worlds start at $3.99.
- **First Maker Comment:**
  > Hey Product Hunt! 👋 I'm the indie maker behind **Tick & Kin 1.2**.
  >
  > I built Tick & Kin because I wanted a focus timer that felt like sitting in a quiet café or sunlit study desk — without paying $8/month, creating another account, or feeling guilty when life interrupts a 25-minute block.
  >
  > **What's new in 1.2:**
  > - 🌅 **Dawn Patrol** — a brand-new sunrise harbor world with Maris (lighthouse keeper), Wick (puffin), and Cove (harbor seal)
  > - 📱 **Widgets & Live Activities** — keep your companion & countdown on your Lock Screen and Dynamic Island
  > - ⚡ **1-Minute Quick Preset** + 4 poses per companion + 7 refreshed rooms + 9 languages
  >
  > **Forever free:** Full timer + 3 companions (Mochi, Pip, Pebble). Zero ads, zero tracking, works offline. Optional one-time packs are $3.99 each or $8.99 for all 12 paid companions.
  >
  > Drop a comment with which companion world is your favorite (*Midnight Café*, *Moonlight Academy*, *Orbital Night Shift*, or *Dawn Patrol*) — I'll DM promo codes to the first 10 folks who want to try a pack! ⏳

### 6.2 AlternativeTo (Day 1 — Huge Evergreen SEO!)
- **Submit URL:** `https://alternativeto.net/` → Add Application
- **Tag as Alternative To:** **Forest**, **Focus Friend**, **Flora**, **Flocus**, **Session**, **Be Focused**, **Flip Clock**
- **Tags:** `pomodoro-timer`, `focus-timer`, `flip-clock`, `cozy`, `offline`, `no-subscription`, `ipad`, `iphone`, `adhd-friendly`
- **Description:**
  > Tick & Kin is an offline iOS and iPadOS flip-clock Pomodoro focus companion app with illustrated characters, painted rooms, gentle spoken voice prompts, Home Screen Widgets, and Live Activities. Free core timer with 3 starter companions, zero ads, no account required, and optional one-time companion packs instead of subscriptions.

### 6.3 Quick Directory Blurbs (Uneed, MicroLaunch, Peerlist, IndieHackers, IndieAppCircle)
- **One-liner:** *A cozy, offline iOS/iPadOS flip-clock Pomodoro timer with illustrated companions, gentle voices & Live Activities — no ads, no account, no subscription.*
- **Short Blurb (250 chars):** *Turn your iPhone or iPad into a calm focus desk. Tick & Kin pairs a tactile flip clock with 15 illustrated companions across 7 painted worlds, soft offline voices, and Live Activities. Free with 3 companions; optional one-time packs ($3.99).*

### 6.4 Apple Press Pitch Emails (Day 2 — Send Individually, Never BCC!)

#### A) 9to5Mac — Indie App Spotlight (`tips@9to5mac.com`, Attn: Ryan Christoffel)
- **Subject:** Indie App Spotlight pitch: Tick & Kin 1.2 — cozy offline flip-clock focus companion (no subscription)
- **Body:**
  > Hi Ryan,
  >
  > Big fan of your Indie App Spotlight column. I'm an indie iOS developer and just shipped **Tick & Kin 1.2** for iPhone and iPad — a cozy, tactile flip-clock Pomodoro companion built as an anti-subscription alternative to apps like Forest and Focus Friend.
  >
  > **Why it might be fun for 9to5Mac readers:**
  > - **Tactile flip clock + illustrated worlds:** 15 companions across 7 painted rooms (including the new *Dawn Patrol* harbor pack in 1.2) with gentle, bundled offline voice cues.
  > - **Native Apple polish:** Just added Home Screen & Lock Screen Widgets, Dynamic Island Live Activities, iPad support, and an iPhone tabletop Duo mode.
  > - **Reader-friendly pricing:** Free timer + 3 companions forever; zero ads, zero accounts, 100% offline. Optional one-time themed packs ($3.99 each or $8.99 for all 12 extra companions) — no subscriptions.
  >
  > App Store: [APP_STORE_URL]  
  > Website & screenshots: https://tick-and-kin.theory-a.com/  
  > Here's a complimentary promo code for the full Four-Pack Collection in case you'd like to test everything: **[PROMO_CODE_1]**
  >
  > Thanks so much for your time,  
  > [Your Name]
- **Attach:** `images/02-harbor-iphone-hero.png` (compressed or link) + `images/card-no-sub-hero.png`.

#### B) MacStories (Federico Viticci / John Voorhees — check `macstories.net/about/` for current editorial address)
- **Subject:** Tick & Kin 1.2: tactile flip-clock focus companion for iPhone & iPad (Widgets, Live Activities, no sub)
- **Body:**
  > Hi Federico / John,
  >
  > I'm an indie dev who just released **Tick & Kin 1.2** for iPhone and iPad, and thought it might be right up MacStories' alley for a quick App Debuts / Weekly mention.
  >
  > It's a calm, offline flip-clock focus timer paired with illustrated companions and soft spoken voice prompts — designed to sit cleanly on an iPad desk setup or iPhone StandBy/tabletop Duo layout. Version 1.2 adds Widgets, Live Activities, a 1-minute Quick preset, and our new *Dawn Patrol* coastal pack.
  >
  > Most importantly for folks burnt out on $8/mo focus subscriptions: the timer + 3 starter companions are completely free with no account/ads, and extra companion worlds are optional one-time IAPs ($3.99 each or $8.99 for all 12).
  >
  > App Store: [APP_STORE_URL] | Site: https://tick-and-kin.theory-a.com/  
  > Promo code for the Four-Pack Collection if you'd like to take a look: **[PROMO_CODE_2]**
  >
  > Best,  
  > [Your Name]

#### C) AppAdvice (`appadvice.com/page/contact` or editorial tips)
- **Subject:** App submission: Tick & Kin 1.2 — Cozy Flip-Clock Pomodoro Companion (Free, No Subscription)
- **Body:** *(Use the same concise body as 9to5Mac with `[PROMO_CODE_3]`.)*

---

## 7. Specific Micro-Creator Outreach List (14 Real Creators + Scripts)

> **Why micro-creators (10k–150k) beat big influencers:** Much higher reply rates, authentic desk-setup audiences, and many will happily showcase a genuinely aesthetic iPad/iPhone app for a **free full-unlock promo code** with zero strings attached.  
> **Hot positioning hook right now:** Hank Green's *Focus Friend* proved massive TikTok appetite for cozy study companions. Position Tick & Kin as *"the tactile flip-clock companion for iPhone/iPad with 15 illustrated worlds, Live Activities, and zero subscriptions."*

| # | Creator | Platform & Handle | Niche / Vibe | Matched Companion Pack | Outreach Hook |
|---|---|---|---|---|---|
| 1 | **Liz** | TikTok `@studywithlizzz` | Late-night clean tech study setups | *Midnight Café* / *Moonlight Academy* | Her cozy night desk matches Jun/Luna's warm lamps |
| 2 | **Dr. Kat** | TikTok `@medical_kat` | Med school early-morning desk routines | *Dawn Patrol* | Early 6 AM study shift → Maris lighthouse keeper |
| 3 | **Shrisha** | TikTok `@studyingwithshrisha` | Structured study motivation & timers | *Moonlight Academy* | Visual Pomodoro routines for exams |
| 4 | **Zahra Nuryasa** | TikTok `@zahranuryasa` | Cinematic cozy desk vlogs | *Midnight Café* | Aesthetic wooden desk + café lighting |
| 5 | **Elesha Jacobs** | TikTok `@eleshanaomi` / YT `@eleshajacobs` | Apple & iPad aesthetic workflows | *Dawn Patrol* + iPad mode | Loves clean, indie Apple-native apps |
| 6 | **Brian Lesniak** | TikTok `@brianlesniaktech` / YT `@briannlesniak` | Practical iPadOS tips & hidden gems | *Orbital Night Shift* + Widgets | Great fit for "underrated no-sub iPad apps" roundups |
| 7 | **Paperless Lab** | YouTube `@PaperlessLab` | iPad study apps & GoodNotes setups | *Moonlight Academy* | Students looking for side-by-side iPad study timers |
| 8 | **Kayla Le Roux** | TikTok / YT `@kaylaleroux02` | Cozy desk makeovers & ambient setups | *Midnight Café* | Tactile flip clock looks awesome on desk-tour B-roll |
| 9 | **Marisa (Mesh Times)** | TikTok / YT `@meshtimes` | UX designer cozy desk aesthetics | *Dawn Patrol* | Designer eye will appreciate custom flip-tile palettes |
| 10 | **Jayce Journal** | TikTok `@jayce.journal` / YT `@jaycejournal` | Warm ambient small-desk routines | *Dawn Patrol* / *Mochi* | Warm cream + morning light palette match |
| 11 | **Kirstin (KDigitalStudio)** | TikTok `@kdigitalstudio` / YT `KDigitalStudio` | iPad digital planning & cozy tech | *Moonlight Academy* | Core audience = cozy iPad planners |
| 12 | **AshLee Digital** | YT / TikTok `AshLee Digital` | Student iPad productivity setups | *Midnight Café* | Free starter tier + no subscription resonates with students |
| 13 | **The Sherry Formula** | YouTube `The Sherry Formula` | Warm cozy Pomodoro Study-With-Me | *Midnight Café* | Calm Pomodoro aesthetic + soft break chimes |
| 14 | **ThisWood** | YouTube `ThisWood` | Golden-hour nature desk Study-With-Me | *Dawn Patrol* | Coastal sunrise harbor art matches her golden-hour aesthetic |

### Creator Outreach Templates (Short, Human, Zero Pressure)

#### Template A — TikTok / Instagram DM (keep under 350 characters!)
> Hey [Name]! Love your cozy desk/study setups — especially the [mention 1 specific recent video/vibe]. I'm an indie dev and just launched **Tick & Kin 1.2** (an offline flip-clock focus companion for iPhone & iPad — zero subs, illustrated rooms + Live Activities). Think the *[Matched Pack]* world fits your desk aesthetic! Mind if I send you a free full-unlock code to try? Zero strings attached ⏳

#### Template B — YouTube / Business Email (look in YouTube "About" tab)
- **Subject:** Cozy no-sub iPad/iPhone focus clock for your desk setup? (Free code inside)
- **Body:**
  > Hi [Name],
  >
  > I've been watching your [iPad setup / cozy desk / study-with-me] videos and love how calm your setup feels.
  >
  > I'm a solo indie iOS developer and just released **Tick & Kin 1.2** — a tactile flip-clock Pomodoro companion for iPhone & iPad with illustrated worlds, gentle spoken voices, and Live Activities. The core app + 3 companions are free with no ads or subscriptions (optional one-time packs only).
  >
  > I thought the **[Matched Pack]** world would look right at home on your desk, so here's a complimentary promo code that unlocks all 12 extra companions: **[PROMO_CODE]**
  >
  > App Store: [APP_STORE_URL] | Preview: https://tick-and-kin.theory-a.com/
  >
  > Totally no obligation to post — just hope it makes your next study/work block a little cozier!
  >
  > Best,  
  > [Your Name]

### Short-Form Posting Captions (Pair With Our Rendered Assets)

- **Video 1 (`video-01-tiktok-dawn-patrol.mp4`) — TikTok / Reels / YT Shorts:**
  > POV: studying at 6 AM with a tiny lighthouse keeper instead of a harsh alarm clock 🌅⏳ No ads, no account, no $8/mo subscription — just a tactile flip clock & gentle voices on iPhone & iPad. Search **Tick & Kin** on the App Store (free with 3 starter companions!).  
  > `#studytok #cozydesk #ipadstudy #pomodorotimer #indieapp #focusapp #adhdstudy #desksetup`
- **Video 2 (`video-02-world-switcher-reel.mp4`) — TikTok / Reels / YT Shorts:**
  > Pick your study world: Midnight Café ☕, Moonlight Academy 🌙, Orbital Night Shift 🚀, or Dawn Patrol 🌅 — which one are you focusing in tonight? Search **Tick & Kin** on the App Store (core timer + 3 companions always free, zero subscriptions).  
  > `#cozydesk #studywithme #pomodoro #iosapp #ipadapps #aestheticdesk #studymotivation`
- **4-Slide Photo Carousel (`carousel-01` → `04`) — TikTok Photo Mode / IG Carousel:**
  > If you love cozy study timers like Forest or Focus Friend but hate subscriptions & guilt streaks, meet **Tick & Kin** ⏳✨ Free flip-clock timer + 3 starter companions, offline voices, Widgets & Live Activities on iPhone and iPad.  
  > `#studytok #focusapp #cozyproductivity #ipadproductivity #indiedev #appstore`
- **Pinterest Pin (`pinterest-pin-dawn.png`):**
  > **Title:** Cozy Flip-Clock Study Timer for iPhone & iPad (Free, No Subscription)  
  > **Description:** Turn your iPhone or iPad into an aesthetic desk clock with Tick & Kin. Tactile flip clock, 15 illustrated focus companions, gentle spoken voice cues, Widgets & Live Activities. Works 100% offline with zero ads or subscriptions.  
  > **Destination URL:** `https://tick-and-kin.theory-a.com/`

---

## 8. Automation Matrix: What We CAN Safely Automate vs. What Stays Human

You asked: *"What about randomized timer + `ego-lite` avataring for me at a very human pace?"*  
Here is the honest, practical breakdown so you get **maximum automation leverage without getting your Reddit/X/TikTok accounts banned or hurting Tick & Kin's cozy indie reputation**:

### Tier A — 100% Fully Automatable Right Now (Zero Ban Risk)
We can run these unattended on a recurring `/schedule` (e.g., twice daily or every few hours):
1. **Intent-Listening Radar (`/schedule` + web search / read-only feeds):**
   - Automatically searches Reddit (`site:reddit.com`), Hacker News, and X/Bluesky for fresh threads matching high-intent queries like:
     - `"looking for a focus timer" OR "Forest alternative" OR "no subscription pomodoro"`
     - `"iPad desk clock app" OR "cozy study timer iOS"`
     - `"ADHD homework timer iPad" OR "gentle visual timer kids"`
   - Filters out already-seen threads, scores relevance, and appends **tailored, non-spammy draft replies** into a local daily queue (`Design/LaunchKit/daily-opportunities.md`).
2. **Micro-Creator Prospecting & Contact Enrichment:**
   - Batch-researches new 10k–100k StudyTok / iPad / ADHD-parent creators, pairs each with their best Tick & Kin pack, and writes personalized DM/email drafts to your outreach sheet.
3. **Asset & Video Batch Rendering:**
   - Auto-generates fresh seasonal/pack variations of our carousel slides, Pinterest pins, and MP4 reels (e.g., *Midnight Café* rainy POV, *Orbital Night Shift* late-night coding POV) using Swift + `ffmpeg` + your real bundled voices.
4. **Launch Tracking & Follow-Up Reminders:**
   - Tracks which directories/creators/subreddits are done and nudges you on Day 3, Day 5, Day 8, etc.

### Tier B — `ego-lite` Interactive Copilot (Human-in-the-Loop, High Leverage, Low Risk)
This is the **sweet spot** for `ego-lite`: instead of blind background automation, `ego-lite` does 90% of the tedious typing and clicking while you remain the pilot:
1. **Directory Form Pre-Fill Marathon:**
   - Open AlternativeTo, Uneed, MicroLaunch, Peerlist, Product Hunt, and IndieAppCircle in `ego-lite` using your logged-in session → agent fills title, tagline, description, tags, and uploads screenshots → **you eyeball each tab, solve any CAPTCHA if one appears, and click Submit**. Turns 2 hours of copy-paste drudgery into 10 minutes.
2. **Drafted Reply / Creator DM Staging:**
   - From the Tier A daily opportunity queue, `ego-lite` opens the top 3–5 matching threads or creator email drafts in tabs with your tailored message ready → **you review for tone and press Send** (takes ~20 seconds per reply, 100% human timing & judgment).

### Tier C — Why Unattended Auto-Posting / Auto-DMing (Even on a Randomized 10-Min Timer) Is Still Risky
Even with a randomized timer (e.g. every 7–14 minutes), fully unattended autonomous posting/commenting/DMing via browser automation carries four real failure modes:
1. **Behavioral & Velocity Fingerprinting:** Reddit, X, and TikTok don't just check fixed intervals — they check session entropy, repeated domain links (`tick-and-kin.theory-a.com`), comment-to-link ratios, and identical DM patterns. One auto-flag can shadowban your app's domain across Reddit.
2. **Subreddit Rules, Flairs & Context Traps:** A bot replying to a venting thread in `r/ADHDparenting` or missing a required flair/Modmail rule in `r/AppHookup` gets an instant ban and angry replies — and for a *cozy indie app*, reputation matters way more than raw volume.
3. **CAPTCHAs & Anti-Bot Gates:** Directory submissions, Reddit posts, and cold DMs routinely trigger Turnstile/reCAPTCHA challenges, which will immediately stall an unattended loop anyway (and cannot be bypassed).
4. **Diminishing Returns vs. Quality:** **5 deeply relevant, human-checked replies per day** to people literally asking *"anyone know a cozy Forest alternative without a subscription?"* convert 10x better than 50 semi-relevant automated posts.

> **Recommended Setup:** Run **Tier A** automatically via `/schedule` (e.g. 2×/day scouting → local queue), and do a **10-minute Tier B `ego-lite` copilot sprint** once a day where I stage the forms/replies and you click Send!
