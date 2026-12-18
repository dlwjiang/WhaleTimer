# Tick & Kin 1.1.0 (1)

Local release candidate for iPhone, iPad and iPhone Duo. No upload, App Store Connect edit, submission or release was made during this audit.

## Build and review materials

- Use the [App Store IPA](../../ReleaseArtifacts/TickKin-1.1.0-1-rc2-AppStore/Banke.ipa) and [signed archive](../../ReleaseArtifacts/TickKin-1.1.0-1-rc2.xcarchive) from the normal Banke scheme. These files stay on the build Mac. The earlier candidate in Superseded predates a change to reminder cancellation.
- See [verification](verification.json), [export settings](ExportOptions.plist) and the [art review](../../Verification/PerchedRooms/README.md). From the repository root, run `python3 ios/Release/1.1.0/verify.py` to check the exported bundles, audio, metadata and capture dimensions. Pass another IPA path as the first argument to verify a new export.
- Review the [listing](metadata/app-store.json), [What's New](whats-new.json), [English release notes](whats-new-en.txt), [purchase localizations](metadata/in-app-purchases.json) and [reviewer instructions](review-notes.txt). The nine language drafts need native-language signoff.
- The [seven iPhone screens](screenshots/iphone/) and [five purchase review images](iap-review/) are English captures from the local StoreKit configuration at 1206 × 2622. They show US test prices. Check the existing device and language slots before replacing storefront images. The captures here do not cover all screen sizes.

## Store checks before submission

1. In [App Store Connect](https://appstoreconnect.apple.com/apps/6833866597/distribution/ios/version/inflight), check the current version, any open 1.0.1 draft and available build number before upload. Confirm signing, app group, privacy answers, age rating, paid agreement, banking, taxes, territories and support links.
2. Check [all five non-consumables](../../Commerce/README.md). Configure Dawn Patrol as `app.banke.companions.dawnPatrol.v1`. Keep `app.banke.companions.collection.v1` for the expanded collection so earlier owners retain access. Confirm the proposed US prices of $3.99 per pack and $8.99 for all four. Attach the relevant purchase screenshots and include any products awaiting review with the version.
3. Coordinate the collection copy with the release. Earlier clients recognize only the original three packs. Verify the update and restore flow before advertising Dawn Patrol to existing owners.
4. Upload the verified candidate when authorized, check Apple processing and run TestFlight checks below. Review the localized listing and release controls before submitting.

## Device signoff

- With a fresh sandbox account, open Settings → Companion packs. Verify all previews, the four-pack offer, purchase, restore after reinstall, offline relaunch and refund. With a single pack, verify the collection disappears. Upgrade an existing collection owner and confirm Maris, Wick and Cove unlock without another purchase.
- Run Quick with sound and reminders enabled. Check start, pause, resume, reset, background completion and explicit break start. Repeat with reminders disabled. Use a widget or Shortcut while the app is backgrounded and confirm prompt response, no stale reminders and correct Live Activity state.
- Watch Pip throughout the lead-in and final break countdown. Check Wick’s map, Mochi’s paws, tap reactions and relative sizes. On Duo, fold and rotate mid-session and inspect the seat line through the hinge. Check iPad landscape, large text, captions and both appearances.
- Listen to the new cast before signoff. Maris, Wick and Cove share Wisp, Atlas and Pebble recordings respectively. The collection adds twelve characters across four rooms.
