The manifest selects the current source art under Refresh. Original two-cell sheets, earlier paintings and work.json in this directory are historical references.

The built-in image generator created the seven 1536×1024 paintings and fifteen transparent character sheets. See Refresh/prompts.json and ../DawnPatrol/production-prompts.json for the references and prompts. Each production PNG is a registered 2×2 sheet with 900×600 cells ordered idle, focus, rest, happy. The manifest records alpha bounds above 18 in cell pixels.

Extraction used image-assets imgtool.py slice with native alpha, 2 rows, 2 columns and per-cell trim. Jun and Nova received hand corrections through image generation. Jun uses the corrected focus cell and the other three original cells. A centered crop removed separator artifacts from Jun’s corrected cell and Orbit before trimming. Registration used uniform scaling and aligned feet. The registered PNGs are the source of truth.

The corrections section in Refresh/prompts.json records the replacement cells. Mochi and Bean keep both front paws in view without waving. Bean reads a book placed at the paws. Cove has one split tail. Nova’s helmet rests alongside her in all four poses. The helmet contributes to sprite width, so use visible height for comparisons between companions.

Update the corresponding Banke/Assets.xcassets imagesets, manifest and InteractionGeometry.swift together. Regenerate portraits with swift ios/Scripts/make_widget_assets.swift and copy the printed seat values into CompanionAccent. Run the resource verifier and core tests, then regenerate the offline review as described in Verification/PerchedRooms.
