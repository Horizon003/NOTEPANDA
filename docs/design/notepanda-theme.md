# NotePanda theme foundation

The active Flutter entry point installs `AppTheme.light()` and `AppTheme.dark()`. The saved appearance preference selects Light, Dark or System. The shared shell keeps the platform text scaler and applies the student's text-size and density preferences.

## Choosing a color

| Use | Flutter role | Light appearance | Dark appearance |
|---|---|---|---|
| Page canvas | `surfaceContainerLowest` | Warm cream #FAF9F6 | #151412 |
| Card or sheet | `surface`, `onSurface` | White paper and #20201E text | #23211F paper and #FFF9EF text |
| Supporting text | `onSurfaceVariant` | #696963 | #D5CCC1 |
| Primary buttons, floating actions, selected chips and dock | `primaryFixed`, `onPrimaryFixed` | Yellow #FFDA53 and charcoal #242421 | Same brand pair |
| Quiet emphasis | `primaryContainer`, `onPrimaryContainer` | Secondary yellow and ink | Warm brown and cream |
| Boundary | `outlineVariant` | #EAE8E2 | #4B433B |
| Study category surface | `studyTint(context, tint)` | Lavender for Notes, blue for MCQs, mint for Special and peach for Past Papers | Category hue blended onto the dark surface |
| Status | `adaptiveAccent(context, color)` | Dark green for success, ochre for warning | Light green or yellow on dark paper |

Use the Material color pairs together. Keep the notebook yellow fill and charcoal foreground in both themes for primary actions, including new editor and collaboration flows. Use the shared FilledButton or ElevatedButton theme and reserve the error pair for destructive confirmations. Disabled controls use neutral surfaces. Keep explicit admin-defined announcement colors and personal calendar event colors. Inline actions use the theme foreground so they stay legible on paper. Download rows pair their status color with a text description and show progress from the download record.

## Type, layout and motion

Outfit supplies display styles at 44, 36 and 30 logical pixels; heading styles at 28, 24 and 20; body styles at 16, 14 and 12. Labels inherit the app text theme. Download status uses tabular figures for changing percentages. The shared action button wraps long labels. Size controls by minimum height so that translated and scaled text can grow.

Use `HSpace` for spacing from 4 to 48, `HRadius` for 10, 20, 26, 32 and pill corners, and `HShadow` for cards and floating surfaces. The shell caps content width at 1080. Dock width caps at 470, side margins narrow below 350, and the bottom inset follows the safe area. Each destination keeps its full semantic name when a smaller visual label fits the available space. The dock hides while the keyboard occupies the bottom edge.

Use `HMotion.duration(context, value)` for timed transitions. It resolves to zero for reduced motion. The dock also handles reduced motion in its spring controller. App-wide token adoption is underway. Custom editor canvases, native controls and individual screen overrides require separate visual and device checks.

## Assets used by the shared UI

| Source | Use and rights |
|---|---|
| `hyzen_flutter/assets/brand/hyzen_icon_square.png` | Approved 512 × 512 notebook panda mark, selected by `Brand.logoAsset`. Project brand-use terms apply. |
| `assets/fonts/Outfit-*.ttf` | Bundled 400–700 weights. The asset directory includes Outfit-OFL.txt. |
| `lib/core/widgets/panda_icon.dart` | App vector marks on a 24-unit grid and Iconsax outline glyphs. The editor asset directory includes the Iconsax license. |
| `assets/auth`, `assets/home`, `assets/illustrations`, `assets/mascot`, `assets/reference` | Bundled application artwork. Reuse within the project follows the repository asset policy. |
| Mr. Medico Program logo | Official partner artwork still required for production publication. |

The baseline and redesigned Study previews are rendered from the sample-data review entry point. Attach captures to the review with the source revision, route, viewport and theme. The repository's historical screenshots have been retired.

## First-run collaboration slide

In Admin → Settings, enter the official partner name and public HTTPS logo, set the heading, description and button label, and enable “Show collaboration before sign-in”. These public branding fields use the existing admin-controlled settings document. Use promotional artwork only. The welcome flow reads the settings through the existing cached content provider.

The enabled slide appears after the privacy page. Skip takes a first-time visitor to the collaboration when configured. Get Started opens account access. Finishing or skipping saves completion on the device, and subsequent signed-out starts open login. Signed-in students continue to Home.

For a development preview of NotePanda × Mr. Medico Program, run the existing web review entry point and open `?scenario=partner#/welcome`. That fixture identifies the missing official logo on screen. The production slide requires an official logo URL before it becomes eligible to display.
