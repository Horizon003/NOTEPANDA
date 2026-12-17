# Note Panda motion and icon audit

[Review the screens](Note-Panda-Glass.pdf) · [Watch Workspace transitions](Note-Panda-Glass-Motion.mp4) · [Inspect individual captures](../../hyzen_flutter/qa/glass-review)

The dashboard reference uses a cool gray canvas, high contrast navigation, white surfaces, a violet hero and smaller pastel accents. The mobile layout keeps the Outfit type family, adapts the rail to the floating dock, and uses darker tones at night. The supplied editor images informed the tinted header, selection and bottom tools. Document colors are independent of the surrounding UI.

| Area | What the code already did | Changes in this revision |
| --- | --- | --- |
| Navigation | Route fade and slide, a spring dock, press feedback on shared cards | Retuned push and pop timing, added tab entry motion while retaining navigator state, adjusted dock spring and icon scale. |
| Home | Focus border and a searchable index, taps open calendar dates | Animated the goal total, points and progress. Search scopes expand and collapse. Added staged entry, a pale lavender hero, mint and lilac plan cards, and vector quick actions. |
| Study | Category tiles with illustrated assets | Staggered resource entry and updated search and year controls. Change year still opens the existing profile editor. |
| Workspace | Tools and Files already expanded over a blurred backdrop | New wing icons, focus feedback, animated filter colors, file entry and consistent modal backdrops. Each action has a distinct destination. |
| Reader | Tap to hide, native page gestures and file actions | The app header slides away. Narrow or large-text views place the filename below the controls. The local reader and Drive viewer share this header. The embedded Google document is controlled by Google. |
| Profile and Settings | The avatar opened a combined sheet | Avatar opens Profile. Its gear opens Settings. Orders, support, downloads and authorized admin links remain accessible there. The Profile screen shows identity, study activity and academic details. |
| Scan and annotate | Sliders displayed values while the image renderer waited for release | Dragging requests intermediate frames, with one render in flight. Apply waits for the latest settings. Selected annotation width previews during the drag and commits once on release. |
| Word and Slides | Existing toolbar reveal, pinch, slide reorder and dialog blur | Drag the zoom percentage horizontally to scrub, tap it to reset. Added active icon feedback, save animation, slide emphasis, translucent tools and a tinted editor header. |
| Shop, downloads, notifications, authentication, study progress and admin | Shared theme and routes plus screen-specific controls | Adopted the new palette and shared controls where used, including icon replacements and modal sheets. |

## Remaining differences

- The [Iconsax Flutter package](https://pub.dev/packages/iconsax_flutter/versions/1.0.1) provides the outline glyphs under its BSD 3-Clause license. Home, Study, Profile, Settings and reader controls use these glyphs. The illustrations in hero cards, category tiles, rewards, empty states and some file thumbnails are still artwork. Notification artwork also remains in the inbox.
- Specialized Workspace tools retain hand-drawn vectors, the offline editor uses local SVG paths, and the Android camera uses native drawing. Some Material symbols remain for selection, drag handles, split, merge, compression and connectivity. Social logos keep their original shapes.
- The blur is an app effect. No device-specific liquid glass API is required. The sheet barrier uses a dim fallback for reduced motion and high contrast. Individual platform dialogs, keyboard transitions and provider-owned screens follow their host.
- File removal and sorting still update directly. Filter pills animate in place. There is no continuous shared indicator traveling between filters. Numeric animations cover the main dashboard counters. Timers and many metadata labels update directly.
- These are Flutter widget and mobile Chromium review captures with sample data. The clip uses the Flutter test clock. The reader image is a local example. Hardware frame pacing, TalkBack, Android WebView composition, camera latency and the live Drive connection still require device checks.
