# NotePanda controls and visual hierarchy

The supplied Lumen archive has 18 HTML demos. The horizontal Glass tint range in 07-Tint-and-Actions uses a 7 px rail, a 44 × 32 translucent white handle, a white edge and a soft shadow. The Flutter theme reproduces that geometry in logical pixels and uses the notebook yellow accent. The native Slider continues to own input, accessibility, discrete steps, focus and change callbacks. The control has a 48 dp interaction height.

## Range audit

| Source under hyzen_flutter/lib | User controls |
| --- | --- |
| core/widgets/display_preferences.dart | Text size and element size |
| features/study_layout/block_form.dart | Card width and minimum height |
| features/admin/presentation/push_center.dart | Image zoom and two caption sizes |
| features/pdf_studio/presentation/scan_filter_sheet.dart | Strength, brightness and contrast |
| features/pdf_studio/presentation/studio_annotation_screen.dart | Pen stroke width |

Six Slider constructors supply eleven controls. All inherit lumenSlider through AppTheme in light and dark mode. There are no vertical or dual-handle numeric sliders. The separate sliding selection control uses Lumen's moving highlight timing with a yellow translucent surface and the existing reduced-motion setting. Page swipes, resize gestures, switches and the unused SlideContinue action have distinct semantics.

## Styling

Shared spacing uses an 8 dp unit with 16, 24 and 32 dp layout steps. Small optical insets, accessibility hit regions and the supplied slider geometry retain their own dimensions. The shared type scale is 12, 14, 18 and 28 logical pixels before text scaling. Original welcome artwork, avatar initials, date graphics, user-sized document annotations and announcement typography keep their own scaling. Existing custom layouts can still have local padding.

The two Home plan cards share the streak grid. Their vector marks sit on translucent plates. A light edge and tinted shadows give local ambient light without adding screen-wide blur or changing the OLED background. Long press still opens the existing action preview. Milestones use one trophy panda with six tier colours. Daily claims keep the star panda.
