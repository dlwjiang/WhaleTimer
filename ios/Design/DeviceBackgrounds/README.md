# Phone and iPad rooms

The current app uses the [six refreshed paintings](../DuoLayers/Refresh/) on every display. The measured front edge of each shelf anchors the companions. The lower lip aligns with the hinge on Duo. See the [offline review](../../Verification/PerchedRooms/README.md) for the current compositions.

## Archived floor compositions

The 24 earlier device-specific backgrounds and their original generation records below are design history. They are outside the runtime asset catalog. The validation instructions below describe the earlier version.

24 backgrounds cover all six companion rooms in four independently generated compositions:

- `phone`: 9:19.5 portrait, centered companion above the timer.
- `phone-landscape`: 19.5:9, companion on the left and timer on the right.
- `pad-portrait`: 3:4, spacious centered stage and quiet lower floor.
- `pad-landscape`: 4:3, companion on the left and timer on the right.

The window, woodland study and river rooms belong to Mochi, Pip and Pebble. Café, academy and orbital rooms cover all companions in their respective premium packs. The existing Duo art and framing are separate.

Created with built-in imagegen, using the corresponding Duo landscape images as style references. Each deliverable was generated individually. `plan.json` preserves the exact prompts. `manifest.json` records selected files, dimensions, hashes, catalog asset names and measured floor landmarks. The phone river image uses `phone-river-v2.png`; `river-repair.json` records its seam repair. The first river take is retained for provenance and is not bundled.

Runtime assets are copied into `Banke/Assets.xcassets/device-<format>-<room>.imageset`. `DeviceRoomFormat` chooses a composition by window shape, including narrow iPad multitasking windows. Uniform scaling fills the window while aligning the painted floor; the image is never stretched independently along its axes. `DeviceRoomSprite` places the shared idle/poked sprite sheet on that floor using the union of both frames’ measured alpha bounds. `CompanionArtwork` is the single renderer for phone, iPad and Duo; only frame geometry changes by display. The character carousel and speech remain interactive layers.

Validation:

```sh
python3 ios/Scripts/verify_release_resources.py
```

`ReleaseExperienceTests` checks all bundled formats, floor registration, window coverage and all 12 characters across both registered expressions. `ReleaseExperienceTests/testDeviceRoomVisualReview` captures all six rooms with verified local StoreKit test purchases. Phone captures use actual simulator rotation. iPad captures render the production view in a native hosting controller at explicit 1024×1366 and 1366×1024 point sizes because its simulator window mode can reject programmatic rotation. Native review images are saved under the test app's temporary `DeviceRoomReview` folder; they require no preview server.
