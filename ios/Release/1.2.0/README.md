# Tick & Kin 1.2 marketing kit

Use [What’s New](whats-new-en.txt) for the version update and [Promotional Text](promotional-text-en.txt) for the optional short pitch.

| Asset | Pixels | Suggested use |
| --- | --- | --- |
| [Dawn Patrol](marketing/launch-square.png) | 1080 × 1080 | Square announcement |
| [Four-Pack Collection](marketing/four-pack-collection.png) | 1080 × 1350 | Portrait post featuring all twelve paid companions |
| [Social preview](marketing/social-preview.png) | 1200 × 630 | Link preview |
| [Launch header](marketing/launch-header.png) | 2400 × 1200 | Newsletter or website |
| [Wide artwork](marketing/app-store-header.png) | 3840 × 1646 | Banner in the previous kit’s format |
| [Landscape artwork](marketing/app-store-search.png) | 3840 × 2560 | Promotional artwork in the previous kit’s format |
| [Five captioned iPhone screenshots](store-upload/en/iphone/) | 1206 × 2622 | English iPhone gallery |

For a refresh announcement, lead with Dawn Patrol. For a general storefront gallery, lead with Mochi and follow with Dawn Patrol, Quick, Pip and Luna. Use the screenshot cards only in matching display slots. The banners use the app’s room paintings and idle poses.

The cards use English captures from the 1.1.0 candidate. On December 16, 2026, we checked the seven app screens and five purchase screens against fresh iPhone simulator captures for 1.2.0 (1). Layouts, character artwork and local StoreKit prices matched.

To reproduce from the repository root on macOS, run the following commands.

```sh
swiftc ios/Banke/Core/*.swift ios/Scripts/render_refresh_marketing.swift -o /tmp/refresh-marketing
/tmp/refresh-marketing
```
