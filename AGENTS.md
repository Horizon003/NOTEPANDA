# Note Panda design and engineering skills

## Scope and precedence
This is a Flutter/Dart Android app; maintained application source is in hyzen_flutter/. Preserve existing architecture, user-approved branding, accessibility, platform conventions and performance requirements. Explicit user instructions take precedence over third-party skill preferences. Keep skill maintenance independent of application changes. A skill installation by itself does not authorize redesign work.

## Installed project skills
Use .agents/skills/ as the project-local Codex skill directory. Read the relevant SKILL.md and supporting references before applying a skill.

- Emil Kowalski: emil-design-eng, animate, gestures, choreograph, animation-performance, review-animations, interrupt-ui and the related skills for motion/interaction engineering. Translate principles to Flutter; React, Expo, Swift and CSS recipes do not authorize changing frameworks or adding libraries. Expanding navigation and floating panels must respect Android navigation, accessibility and insets.
- Taste: design-taste-frontend for hierarchy, typography, alignment, spacing and visual direction. Its company-website templates, full-screen hero rules, hover requirements, shaders, random palette selection and prohibition on lavender do not override Note Panda's mobile architecture or approved design. Do not copy its web starter/assets into the application or run HTML gates as Flutter validation.
- Impeccable: impeccable for critique, audit, adapt, harden and polish. Read reference/android.md, reference/audit.native.md and reference/adapt.native.md for this Android Flutter app. Browser detector/live/hook results are not native Flutter validation.

Keep upstream skill files intact. Resolve conflicts here or in task-specific design decisions, not by blindly combining incompatible advice. Preserve other existing skills. No new application dependencies are implied by installing skills.

## Verification expectations
Distinguish generated mockups, saved review captures, browser previews and real Android captures. Do not claim native motion/performance verification from a browser. Document any untested device behavior. Check reduced motion, TalkBack semantics, 48dp touch targets, large text, light/dark contrast, back navigation and keyboard/system insets when implementation is authorized.

## Session loading
Start Codex in this project directory. A new session may be needed to populate the automatic skills menu; files can be explicitly read in an existing session. See docs/design-review/skill-setup-report.md and skill-installation-manifest.json for installation provenance and limits.
