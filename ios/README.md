# Tick & Kin for iPhone, iPad, and iPhone Duo

Released on the [App Store](https://apps.apple.com/us/app/tick-kin/id6833866597).

**v1.0.1 (build 2):** [release preparation and remaining steps](Release/1.0.1/next-steps.txt), [build verification](Release/1.0.1/verification.json), and [release notes](Release/1.0.1/whats-new.json). This update includes the timer, audio, input and appearance fixes; Apple verification and the TestFlight purchase check remain release gates.

**v1.0 release handoff:** [asset gallery](Release/1.0/index.html), [submission checklist](Release/1.0/SUBMISSION.md), and [current audit](Release/1.0/AUDIT.md). Local release checks are complete; Apple account/product setup, signing and the owner’s TestFlight/hardware checks remain. Older verification notes describe earlier builds.

A native, offline SwiftUI companion Pomodoro app inspired by the web timer. The free starter set is **Mochi**, a cream desk cat, **Pip**, a botanical apprentice, and **Pebble**, a gentle river otter. This is an independent iOS target; the web app is unchanged.

## Localized app names

The app header follows the language selected inside the app. The Home Screen/Siri display name follows iOS’s language selection for the app. Both are generated from `Localization/app-names.json`; the compiled `InfoPlist.strings` and `Localizable.strings` agree in all nine locales. The Xcode project/scheme names, bundle identifiers and saved-data keys remain internal `Banke` identifiers.

| Language | App name | Naming intent |
| --- | --- | --- |
| English | Tick & Kin | Time and close companionship |
| Japanese | ときのとも | A companion for your time; soft hiragana |
| Korean | 째깍친구 | A ticking-clock friend |
| Simplified Chinese | 伴刻 | Companionship in each moment |
| Traditional Chinese | 伴刻 | Companionship in each moment |
| Spanish | Tiempo y Compañía | Time and company |
| Brazilian Portuguese | Tempo & Companhia | Time and company |
| French | Temps Complice | Time shared with a trusted companion |
| German | Taktfreunde | Friends sharing a rhythm |

English was selected by the user; the other names adapt the warm time-and-companionship idea instead of transliterating Chinese or translating “kin” literally. Public search checks were preliminary, not name reservations or trademark clearance. Native-language editorial review remains part of the broader localization release review.

## Visual direction

The native screen keeps the web app’s pixel companions, original hourglass brand mark, translucent controls, circular carousel arrows, and mechanical split-flap clock. Phone and iPad use 24 custom room backgrounds composed for their portrait and landscape screens; live characters stand on the illustrated floor. The paper texture remains available for secondary screens, and the mark is reused from `public/brand/`. The blue and warm scholarly material colors follow `src/character-theme.css`, and the buttons follow `src/timer-action.css`. Native translucent materials approximate the web glass treatment; the web refraction shader is not ported.

Mochi, Pip and Pebble are the three free pixel-art companions. Swipe horizontally or use the arrows to switch companion and palette. The main scene stays focused on the companion and clock; there is no task or intention input. Screenshots are in `Verification/`.

The clock bundles the web's Manrope Bold font under its SIL Open Font License, with no runtime download. Its blue, brown and lavender faces use the web's four gradient stops, separator ink, matte paper treatment, a fixed center seam, and a 450 ms flip with a permanently visible hinge. Delayed updates snap to the current second. The café and orbital palettes extend the same material recipe. After rebuilding, visually check Pip against the warm web clock, Mochi's blue face, and a premium face while paused and flipping; browser and native text/compositing can still differ slightly.

## Run

Open `Banke.xcodeproj` in **Xcode 27.1 or newer**, select the **Banke** scheme and an iPhone, iPad, or iPhone Duo simulator, and Run. Deployment target is iOS 17; Duo APIs are availability-gated to iOS 27.1. For a physical device, select your signing team and a bundle identifier you own under Signing & Capabilities. No third-party Swift packages, backend, credentials, or development server are required.

```sh
# From the repository root:
swift test --package-path ios
xcodebuild -project ios/Banke.xcodeproj -scheme Banke \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/banke-derived CODE_SIGNING_ALLOWED=NO build
```

`Scripts/make_project.py` deterministically rebuilds the project file, copies the extracted sprites into the asset catalog, and renders the web play/pause clicks and two-strike completion bell through `make_effects.py`. Run it after adding Swift files. It uses only Python’s standard library. The checked-in project and resources can be built directly without running this script.

## Free functionality

- 25-minute focus, 5-minute short break, 15-minute long break; typed minute entry (with increment/decrement controls) and Gentle / Classic / Deep / one-minute Quick try presets.
- Short and long breaks can be enabled independently. Long breaks replace the fourth short break when enabled; with long breaks off, short breaks continue after every focus session. With both off, the next phase is focus. Active/paused sessions keep their remaining time; each next session still starts explicitly.
- Pause, resume, slide-to-reset (88% threshold, accessible confirmation), break skipping, and a long break after four completed focus sessions. Each next phase starts explicitly.
- Timestamp-based timekeeping and persisted active/paused sessions. Returning late completes one session, preserves its original completion deadline, and waits for the next action. UI polling never counts time.
- The release stays centered on the timer and companion: no intention input, journal, daily statistics, or lifetime progress screen. Legacy saved intentions are ignored and dropped on the next save.
- Three permanently free companions using the same seated idle and happy reactions as the paid companions. Drag-linked cylinder rotation, scene blending, tap-to-greet, floating mouth-anchored speech and speaking reactions. Outlined phrases pop in and fade away without a subtitle panel; countdown digits are larger. Reduce Motion removes spatial rotation, breathing and hinge effects.
- Opt-in local notifications, optional bundled completion chime, and keep-awake while timing (on by default; existing preferences are preserved). Tap the countdown board to open Settings. Pause/reset cancels pending reminders; a unique notification ID also cancels a stale asynchronous scheduling operation safely.
- No login, ads, analytics, runtime generation, or AI service. Optional companions use Apple in-app purchases. Local settings/current-session state use UserDefaults; the privacy manifest declares this access.

The UI, captions, notifications and purchase copy have translations for English, Japanese, Korean, Simplified Chinese, Traditional Chinese, Spanish, Brazilian Portuguese, French and German. Settings can follow the device or select a language explicitly; all languages are free. Translation and voice performance still need native-speaker release review. The web app’s branded character art and voices are not bundled. This is a Pomodoro workflow with explicit breaks, rather than the web timer’s focus → wrap-up → scolding/overtime workflow.

## Phone, pad, and Duo

Layout follows current window geometry and device idiom, without `UIScreen.main`. All four orientations are supported. Phone and iPad reuse the six painted Duo ledge rooms, including the paid packs, with responsive portrait and landscape framing. Portrait places the companion above the timer; landscape places them side by side. Narrow iPad windows use the tall composition. Background architecture preserves its aspect ratio and aligns the painted seat edge with each companion’s seated body, letting feet hang over the ledge. The quiet lower edge blends into the existing paper texture behind the timer. Portrait keeps the artwork attached to the ledge while the timer scrolls independently. The header remains inside the system safe area. See [the room asset manifest and prompts](Design/DeviceBackgrounds/README.md).

On iOS 27.1, actual active `.division` reserved regions select the folded layout. Book mode uses `ArrangementView(.split)` with independent scrolling panes. Tabletop mode registers scene artwork to the horizontal division and reserves the area below its hanging limbs for the independently scrolling timer. The clock and controls stay together, with larger clock faces when height and width allow. `onHingeChange` gently changes the original carousel room’s light; it never drives timekeeping, starts a session, or grants progress. A single app-owned store survives inner/outer display transitions.

The outer screen keeps the primary timer action visible at normal text size. Unfolding reveals a wider study corner; folding preserves the selected companion, phase, and deadline. In a tabletop pose the intended interaction is a companion above and stable controls below; in a book pose they sit on opposite pages.

Tabletop mode uses dedicated illustrations for all twelve companions. The header shares the top row with the native status controls when space allows, leaving their right-hand lane clear; narrow and accessibility layouts retain a separate safe-area row. The artwork extends behind the header and status area, with the measured bottom edges of the ledges aligned to the horizontal division; paws and boots extend below it, and the live timer begins beneath the artwork. These scenes are static illustrations with live floating speech, carousel browsing among available companions, and timer controls. The images contain no baked-in UI. The upper-left name/dot panel is removed in tabletop mode; arrows and swipes still switch companions. The timer uses the lower pane’s width with larger cards instead of the previous 132-point cap. Book mode and the outer screen retain the original layout.

For a quick simulator check, edit the **BankeStoreKit** scheme → **Run → Arguments**, add `-preview-tabletop` under **Arguments Passed On Launch**, then run on iPhone Duo (or an iPad simulator). This Debug-only argument forces the tabletop composition without requiring a fold gesture. Use the companion arrows to switch between Mochi, Pip and Pebble, tap them to check floating speech, and start/pause the real timer. Remove the argument to test automatic fold-driven layout changes.

**Both displays simultaneously:** Apple’s documented `CameraCaptureAccessory` requires an active camera session and is intended for camera apps. We do not turn on a camera to obtain an outer-screen pet. This version follows the active display. A future Live Activity could give the timer a separate glanceable system presentation; it is not implemented here.

Apple references consulted:

- [Prepare an app for iPhone Duo](https://developer.apple.com/iphone-duo/prepare/)
- [Adaptive layouts, reserved regions, and arrangements](https://developer.apple.com/videos/play/tech-talks/111463/)
- [Hinge changes and multi-display scene accessories](https://developer.apple.com/videos/play/tech-talks/111464/)
- [Local notification scheduling](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app)

## Assets

`Design/` contains the exact generation prompts, original sheets, extracted poses, extraction manifests, and contact sheets. The original companions, app icon, nine paid companion sheets, and three paid background paintings were made with the built-in image generator. Paid characters use the free originals as style references, without the prior branded characters. The transparent sprites in `Banke/Assets.xcassets` are the runtime copies. The clicks and two-strike bell are rendered from `src/audio.js` recipes by `Scripts/make_effects.py`; no external recording is used.

The live companion scene uses the twelve registered `duo-sprite-*` idle/poked sheets on every display through one `CompanionArtwork` renderer. Phone, iPad and Duo vary only sprite geometry and room composition. The original twelve `*-pixel/` extractions remain as source history; their source sheets and exact prompts are saved alongside the first illustrated versions. The built-in image generator redrew the original characters, and the extraction utility produced matching transparent canvases. Mochi has clean extraction flags. Pip’s happy cell has an edge-alpha flag; visual inspection of the source and extracted sprite shows the hat, sprout and boots intact. The main scene switches to the dedicated poked cell for two seconds after a tap, independently of timer completion or speaking. All layouts share that timing, the carousel transition and mouth-anchored speech. Storefront and Settings previews reuse the same seated idle/poked sprites and painted shelves. Art and names remain production prototypes, not trademark/name clearance.

## Verification

See `Verification/README.md` for the actual checks and remaining physical-device spot checks. Automated tests cover the timer core; a successful build alone is not a claim that all hardware behavior is verified.

## Companion packs

Mochi, Pip and Pebble, all timer features, and language support remain free. All nine UI language options and their matching voice languages are included without an extra charge. Traditional and Simplified Chinese share Mandarin recordings with separate written captions.

| Pack | Companions | Scenes | Suggested US price |
| --- | --- | --- | --- |
| Midnight Café | Jun, the barista; Bean, the café cat; Maple, the red-panda baker | Café room + three Duo café scenes | $3.99 once |
| Moonlight Academy | Luna, the scholar; Atlas, the owl; Wisp, the moth librarian | Library room + three Duo library scenes | $3.99 once |
| Orbital Night Shift | Nova, the astronaut; Orbit, the robot; Comet, the rabbit courier | Orbital study room + three Duo console scenes | $3.99 once |
| Three-Pack Collection | All nine above | All included scenes above | $8.99 once |

Each character previews its seated idle and happy expressions. Existing pack and collection purchases include their new companion without a second purchase; the product identifiers are unchanged. Each pack includes matching clock/control colors. Settings → **Companion packs** opens the storefront. Preview both seated expressions and the companion voice before purchasing; previews do not change the active timer or unlock selection. The main carousel and its dots show only free or owned companions. All twelve companions remain in Settings, where unowned companions use muted artwork and lock labels and open the matching pack. The collection is hidden after any individual purchase to avoid overlapping charges. It includes these three packs, not future packs.

StoreKit 2 supplies localized prices and verified non-consumable entitlements. The app listens for external approval/refund updates, restores purchases explicitly, and refreshes access on foreground. Revoking the selected character returns to Mochi without resetting the timer. Existing verified StoreKit entitlements work offline; buying and restoring need the App Store. No local saved Boolean unlocks content.

### Try purchases without money

Select **BankeStoreKit** in Xcode and Run. This scheme uses `Commerce/Companions.storekit` and local test transactions; it does not charge an Apple Account. Use Xcode’s StoreKit transaction manager to clear, refund, or approve purchases while checking UI behavior. The normal **Banke** scheme uses real App Store product lookup and intentionally shows unavailable purchase buttons until products are configured there. Neither the local configuration nor StoreKitTest is bundled in a normal app archive.

```sh
xcodebuild -project ios/Banke.xcodeproj -scheme BankeStoreKit \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
```

`PurchaseTests/` runs against Apple’s local StoreKit service. `Tests/` remains a standalone Swift package for the timer/catalog core. See [pricing and release setup](Commerce/README.md) for product IDs, rationale, and the remaining App Store Connect work.

Distribution signing, live App Store product configuration, App Store submission, native-speaker release review, cloud sync, widgets, and Live Activities remain outside this implementation.

## Voices and localization workflow

`Localization/*.tsv`, `Localization/voice-lines.json` and `Localization/app-names.json` are the editable translation sources. Run `python3 ios/Scripts/make_localizations.py` from the repository root to rebuild the String Catalog, then `python3 ios/Scripts/make_commerce_localizations.py` to rebuild the local StoreKit copy and the unpublished App Store Connect copy draft. No language unlock product exists. Prices always follow the Apple Account storefront.

The selected auditions remain canonical in `Design/Voices/VoiceCasting/approved-choices.json`. Mochi uses Maple B (Marshmallow baker); Jun uses Jun round 2 C (Sleepy café boy). The original library regenerated every voice through VoxCPM2; this preserved reference hashes but did not preserve the approved sound. That legacy generator is now prevented from overwriting app voices.

The replacement workflow is `Scripts/selected_voice_pipeline.py`. It requires the exported listening review at `Verification/SelectedEnginePilot/tick-and-kin-engine-review.json`. The user chose **Reuse original voice** for Pip, Pebble, Atlas and Comet (Qwen Base with the original lossless audition), and **Original design process** for Mochi, Bean, Jun, Luna, Wisp and Nova (Qwen VoiceDesign) and Maple and Orbit (VoxCPM2). No character silently switches model families. Each method uses the instruction/reference and settings of its accepted pilot. This records acceptance of the method; transcript checks are not evidence of acting quality on every new line.

Replacements stage in `Verification/SelectedEngineVoices`; lossless sources and review provenance are retained in `Design/Voices/SelectedEngineProduction`. AAC output targets 128 kbit/s with decoded headroom checks. Countdown takes must fit naturally without time or pitch processing. The full library is 1,248 clips (13 cues × 12 companions × 8 spoken language directories); Traditional Chinese aliases Mandarin.

The repair retains five explicit tap-reaction wording variants: Korean `아` in place of `앗` for Luna, Nova, Wisp and Orbit, and Chinese `了` in place of `啦` for Jun. Their complete sentences preserve the reaction's meaning. `Verification/selected-engine-wording-variants.json` keeps the actual transcripts, original scores and file hashes; the listening page labels them as variants. This does not certify accent or acting quality. Other mismatches, additional speech, wrong numbers and stale checks still fail validation.

Foreign Qwen reference recordings explicitly use `lang_code` for their target language; English preserves the reviewed pilot's automatic language setting. The wrapper's unused `language` keyword is not accepted as evidence of target-language conditioning. Countdown repair uses quiet boundaries and checks the encoded five-to-one sequence before accepting a take. Bean and Wisp use the equivalent native Korean number forms. All countdowns play at their natural speed.

Run `verify_release_resources.py --audio-root ios/Verification/SelectedEngineVoices --decode` and `verify_voices.py --audio-root ios/Verification/SelectedEngineVoices --report ios/Verification/selected-engine-transcripts.json` on staging. `repair_selected_voices.py` retakes uncertain words using the same approved method. `install_approved_voices.py` requires the complete set, a matching listening review, current wording checks and valid source/encoded hashes, then retains a rollback copy before replacing `Banke/Audio/Voices`. `Verification/SelectedEnginePilot/production-english.html` embeds the original auditions and actual replacement greetings for local listening without a server.

A fresh focus starts after its spoken 3–2–1/go cues; breaks and ordinary pause/resume start directly. An interrupted opening replays its countdown on resume. Pause/reset/backgrounding cancel unfinished starts. The last five seconds have one cue per displayed second; delayed ticks skip stale numbers. The header mute and Settings sound switch control all voices, effects, previews and reminder bells together. Legacy per-channel preferences are removed while the master mute is preserved. Foreground sound uses the playback category with mixing, so it works in silent mode without interrupting other audio; media volume and the selected output route still apply. Audio activation is renewed for playback after suspension, and interruption recovery never replays old cues; captions remain visible while muted. Foreground completion uses the bell and phase-specific speech. Background reminders use the same bell through iOS notifications.

`Scripts/verify_voices.py` uses local Whisper to flag transcript mismatches. It is a diagnostic, not proof of native accent, acting quality or naturalness. Full countdown performances are recognized, split at word boundaries, then checked again as the actual encoded five-to-one sequence. `selected_voice_pipeline.py --only 1,2,3,4,5 --retake 1 --countdown-recognizer medium` retries selected countdown sets with the same approved voice method and natural timing. The resource check validates all encoded countdowns and decodes every bundled clip. Native-speaker review remains a release check. The current four-pose artwork uses a happy speaking reaction, **not the web character-specific mouth overlays/lip sync**. See `Verification/MIGRATION.md` for the explicit parity audit and remaining checks.


Open [the offline voice audition page](Verification/voices.html) directly in a browser to listen to all 1,248 recordings. It reads neighboring bundled files and needs no server or network. Choose a companion and spoken language, then play any cue. Transcript differences are shown for listening review, including ordinary Japanese spelling and Chinese homophone differences.

```sh
# Standard-library resource checker; --decode also requires ffmpeg/ffprobe.
python3 ios/Scripts/verify_release_resources.py --decode
# Refresh the local audition page after generation/transcript checks.
python3 ios/Scripts/make_voice_audition.py
```

The synthesis tools require local Qwen3-TTS VoiceDesign/Base and VoxCPM2 models, MLX Audio, NumPy and SoundFile. The Qwen Base download is currently cached at `/tmp/banke-models/Qwen3-TTS-12Hz-1.7B-Base-bf16`; use `--base-model` if moved. The original design models are in `~/Models/tts`. Transcript/countdown checks use the cached faster-whisper small model and zhconv. These are development tools; none runs inside the app. Audio-session activation and player preparation run off the UI actor, while effects and speech have independent cancellation.

### Automatic shelf composition

`ShelfComposition` calculates one sprite frame from the actual window/stage dimensions and the painted shelf coordinate. `ShelfCharacterMetrics` stores each character's sitting landmark, optical weight, and comfortable display height once. Idle and poked frames use the same geometry. Phone, Max, iPad, mini, and Duo all use this solver; no hardware-name lookup, tuning preferences, or per-device character transforms remain.

The shared portrait/landscape rules preserve the confirmed shelf positions. In Duo hinge mode the room's lower edge tracks the hinge while its painted upper seat surface provides the character's sitting coordinate. For every layout: `sprite.minY + sprite.height * seatY == paintedShelfY`. Width, headroom, and hanging feet constrain the fit without stretching the sprite. Aspect-based blending is continuous rather than keyed to device families.

The iPad exports (`valspadmini.md`, `valspro11.md`) and prior Duo confirmations provide **96 confirmed geometry references**. Another 48 phone/Max cases are explicitly **unverified old baselines**, not manual approvals; their exports contained only `tuned: false` placeholders. Only confirmed cases enter the ±10% tolerance check. The original exports lack viewport/safe-area measurements, so the reference geometry uses representative header allowances and is not a pixel-exact screenshot reconstruction.

Phone aspect ratio no longer bypasses a character's optical weight or substitutes a generic height ceiling. This fixes oversized Mochi on tall/Max screens. Phone results are extrapolated from the confirmed character proportions and require visual review, not a fabricated approval percentage.

Review `Verification/ShelfCalibration/index.html` locally, or regenerate the sheets without starting a server:

```sh
swiftc -module-cache-path /tmp/whale-module-cache ios/Banke/Core/*.swift ios/Scripts/review_shelf_layout.swift -o /tmp/review-shelf-layout
/tmp/review-shelf-layout
```

Temporary controls and their preference readers are removed. Rebuild normally; no reinstall or preference reset is necessary. For a new character, register its sitting point and optical proportions once. New device sizes use the same solver automatically. Replacing a room painting requires measuring its shelf landmark once.
