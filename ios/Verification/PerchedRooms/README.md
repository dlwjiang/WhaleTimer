# Companion refresh review

[Duo hinge comparison](duo-hinge.jpg) shows the 15 idle sprites on a 669 × 951 point canvas with a 120 point header allowance. The dashed line marks the hinge midpoint. The image shows the top 600 points with motion disabled. Rows follow catalog order, with the free group first and Dawn Patrol last.

The 96 approved Duo and iPad frames in `../ShelfCalibration/references.json` remain the size and placement baseline. In addition to comparing frame sizes, the core tests check visible sprite heights across all poses. Each animal and Orbit should stay below 90% of the height of the human in its group. Check the actual drawings for extra limbs, changes in body size between poses and contact with the shelf whenever replacing a sheet.

[All 60 poses](poses.png) appear in catalog order. [Dawn Patrol](dawn-patrol.png) shows just the last three rows. The columns show idle, focus, rest and happy. [Circular widget crops](widget-circles.png) show three characters per row in catalog order, with focus, happy, rest and idle for each. The circular mask approximates the widget and Live Activity crop.

[Phone portrait](phone.png), [phone landscape](phone-landscape.png), [iPad portrait](ipad-portrait.png) and [iPad landscape](ipad-landscape.png) each show Mochi, Pip, Pebble, Jun, Luna, Nova and Maris. These offline AppKit renders use bundled artwork and shared shelf geometry. The device sheets use representative safe areas, approximate paper blending and omit live controls.

Recreate the pose and device sheets from the repository root.

```sh
swiftc -module-cache-path /tmp/whale-module-cache ios/Banke/Core/*.swift ios/Scripts/render_perched_rooms.swift -o /tmp/perch-review
/tmp/perch-review
```

For a live check, rotate phone and iPad, swipe across rooms, tap a companion, and transition from running to pause, break and completion. Check speech alignment and text in both appearances. Inspect the shelf at the Duo hinge and verify the small widget and Live Activity on device. The older DeviceRooms and 1.0 store screenshots predate this artwork.
