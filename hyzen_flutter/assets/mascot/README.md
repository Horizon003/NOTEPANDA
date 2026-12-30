# Hyzen Rive mascot handoff

The production rigged mascot export belongs at `hyzen_mascot.riv`.

Required state machine names: `welcome`, `loading`, `peeking`, `studying`, `downloading`, `success`, and `error`.

The Flutter wrapper is `lib/core/widgets/rive_mascot.dart`. It checks for the asset at runtime and uses the approved transparent pose pack as a safe fallback until the binary Rive export is supplied. Do not rename the state machines without updating the wrapper and tests.

## Study coach

The dashboard uses two locally bundled NotePanda illustrations generated for this project with OpenAI image generation. No third-party artwork or external download is required.

- `coach.png` is a transparent three-column, two-row pose sheet. Rows run left to right, starting with the upper left. Keep cells square.
- `notebook.png` is the yellow stationery background under the goal and progress text.

The original logo and the Rive fallback pack remain separate. The dashboard poses follow the ambient motion preference and platform reduced motion.

## Achievement artwork

`trophy.webp` is an original AI-generated NotePanda illustration based on the app's existing coach poses. It is bundled locally for the achievement gallery, rank badges, profile and milestone celebrations. The book and folder marks in `plan_icon.dart` are original Flutter vector drawings. No third-party Lumen fonts, photos or scripts are bundled.
