---
name: notepanda-flutter-ui
description: Design, review and implement Note Panda Flutter interfaces while preserving its approved panda identity and improving study completion, document workflows and accessibility.
---

# Note Panda Flutter UI

Use for Note Panda screen design, interaction review and Flutter UI work. This skill complements the repository's ui-ux-pro-max skill; it does not install an external plugin.

## Establish the baseline

- Confirm the user's intended branch and commit before reviewing screenshots. Main may lag the design branch.
- Inspect the latest screen captures and corresponding Dart code. Distinguish stored review screenshots, generated concepts and freshly captured app states.
- The baseline reviewed on 2026-12-12 is design/note-panda-refresh at 3f885af: docs/design-review/note-panda-refresh/. These screenshots use sample data.
- Read relevant repository instructions and existing UI guidance. User-approved brand choices take precedence over generic style preferences.

## Preserve the product

- Note Panda is a Pharm D study companion plus an Office/PDF workspace, not a generic note editor.
- Preserve the chosen rounded typography, panda mascot, pastel category surfaces and dark action buttons unless the user requests another direction.
- Keep learning and document tasks visible. Do not turn every surface into a decorative hero.
- Reuse actual supported routes, features and assets. Identify proposals explicitly; never imply that mockup features already work.

## Design workflow

1. Identify the main user task, current friction and one measurable outcome.
2. Show the existing screen and proposed changes before implementation when the user requests design first.
3. Give each screen one dominant action. Home prioritizes resuming study; Study prioritizes finding resources; Office prioritizes scan/import and recent files.
4. Use consistent spacing tokens, aligned content and small secondary illustrations. Keep long resource names readable, normally up to two lines with access to the full name.
5. Keep bottom navigation stable; respect configured visibility and route identity. Treat removal of Shop or other tabs as a proposal, not an automatic change.
6. Validate empty, loading, offline, error and populated states. An empty library is not necessarily a forthcoming feature; choose copy based on actual availability.

## Useful engagement

- Prefer resume reading, a user-selected daily target, short practice after study, and revision of weak topics.
- Reward learning milestones with brief panda reactions or optional cosmetic badges. Do not reward app-open time as if it proved learning.
- Require sourced, reviewed question content and answer explanations for Pharm D practice. Generated drafts must not silently become authoritative assessments.
- Add spaced review only when question history and resource mapping support it.
- Reminders are opt-in, scheduled by the user, capped and easy to mute. Recovery after missed days should be supportive.
- Avoid guilt prompts, fake urgency, fabricated rankings and compulsory social competition.
- Measure session completion, return-to-study rate, revision completion and reminder opt-outs. Record only necessary events; avoid sending note or document contents to analytics.

## Flutter implementation and verification

- Reuse ThemeData, color/type/spacing tokens and existing components rather than introducing scattered constants.
- Use SafeArea and sufficient scroll padding so the dock and keyboard never cover final list items or actions.
- Use at least 48 logical-pixel Android touch targets, readable contrast, semantic labels and visible focus where relevant.
- Check 320/390 logical-pixel widths, 200% text scaling, long names, light/dark mode and reduced-motion settings.
- Bound and compress mascot assets; do not continuously animate offscreen content. Avoid expensive rebuilds in lists.
- Preserve existing navigation and data behavior. Tests should cover meaningful changed behavior, not mirror widget implementation.
- Run applicable Flutter analysis and tests for implementation work; verify affected screens visually. Documentation-only work needs content/path review, not app builds.

## Reference use

Use official product references for a specific principle, not a copied layout or mascot:

- https://design.duolingo.com/ — product design and feedback references.
- https://quizlet.com/features/learn — short adaptive practice and active recall.
- https://www.headspace.com/ — approachable tone and goal-oriented content discovery.
- https://www.adobe.com/acrobat/mobile.html — scan, read, annotate and share document workflows.
- https://m3.material.io/ — Android component and accessibility reference; verify current guidance before implementation.

Do not describe fetched text as a visual UI inspection. Record access failures and distinguish recommendations from verified product features.

## Deliverable

State the baseline, proposed changes, reason, validation and limitations. Report local-only changes accurately; do not claim a GitHub push or plugin installation without verification.
