# Design and engineering skill setup verification

Date: 2026-12-13

Agent: Codex. Environment: Linux Cloud, Node 24.22.3, npm 11.19.1, Chromium available. Project: /workspace/NOTEPANDA, branch design/note-panda-refresh, Flutter/Dart Android app with native Android document/scanner integrations. The initial setup needed no Flutter SDK. Subsequent app work used Flutter 3.35.4 and Dart 3.9.2.

## Installation method and verification

Read the official repositories' installation instructions and relevant SKILL.md files before installation. Cloned only the three user-specified official repositories, then installed from the reviewed local clones with the official skills CLI using --agent codex --copy --yes. This avoids a second download and preserves the reviewed versions. The full Codex-specific portable Impeccable folder was selected. No app runtime dependencies were installed.

All 24 installed skills were recognized by `npx skills@latest list --agent codex --json`. Every copied source file was checked against its official checkout with SHA-256: zero mismatches. Supporting assets, scripts and references were included. Full repository commit IDs and file counts are in skill-installation-manifest.json.

## Installed skills

| Name | Official repository | Installation path | Status |
|---|---|---|---|
| ask-sonner | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/ask-sonner | Installed; Codex-discoverable; source verified |
| pick-ui-library | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/pick-ui-library | Installed; Codex-discoverable; source verified |
| animate-expo | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/animate-expo | Installed; Codex-discoverable; source verified |
| apple-design | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/apple-design | Installed; Codex-discoverable; source verified |
| gestures | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/gestures | Installed; Codex-discoverable; source verified |
| find-animation-opportunities | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/find-animation-opportunities | Installed; Codex-discoverable; source verified |
| emil-design-eng | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/emil-design-eng | Installed; Codex-discoverable; source verified |
| break-ui | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/break-ui | Installed; Codex-discoverable; source verified |
| ask-emil | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/ask-emil | Installed; Codex-discoverable; source verified |
| choreograph | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/choreograph | Installed; Codex-discoverable; source verified |
| write-swift | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/write-swift | Installed; Codex-discoverable; source verified |
| animate | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/animate | Installed; Codex-discoverable; source verified |
| animation-performance | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/animation-performance | Installed; Codex-discoverable; source verified |
| remove-animations | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/remove-animations | Installed; Codex-discoverable; source verified |
| prototype | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/prototype | Installed; Codex-discoverable; source verified |
| learn-taste | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/learn-taste | Installed; Codex-discoverable; source verified |
| interrupt-ui | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/interrupt-ui | Installed; Codex-discoverable; source verified |
| mobile-native | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/mobile-native | Installed; Codex-discoverable; source verified |
| improve-animations | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/improve-animations | Installed; Codex-discoverable; source verified |
| fix-layout-shift | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/fix-layout-shift | Installed; Codex-discoverable; source verified |
| animation-vocabulary | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/animation-vocabulary | Installed; Codex-discoverable; source verified |
| review-animations | https://github.com/emilkowalski/skills | /workspace/NOTEPANDA/.agents/skills/review-animations | Installed; Codex-discoverable; source verified |
| design-taste-frontend | https://github.com/Leonxlnx/taste-skill | /workspace/NOTEPANDA/.agents/skills/design-taste-frontend | Installed; Codex-discoverable; source verified |
| impeccable | https://github.com/pbakaus/impeccable | /workspace/NOTEPANDA/.agents/skills/impeccable | Installed; Codex-discoverable; source verified |

## Capabilities and adaptation

- Emil: motion decisions, springs, gesture tracking, interruptibility, choreography, component polish, native-feeling mobile interactions and performance diagnosis. React/Expo/Swift/CSS implementation details must be translated to Flutter only when applicable.
- Taste (2.5.1): typography, hierarchy, spacing, alignment, coherent systems and visual quality. Node 22+ requirement is satisfied. Its HTML/browser checker, photo/website scaffolding and Claude Stop hook are not a Flutter test suite or a verified Codex lifecycle hook.
- Impeccable (4.13.8): critique, accessibility audit, native Android adaptivity, layout, typography, hardening, refinement, and 24 command playbooks under one skill. Native Android, audit.native and adapt.native references were read. Its detector, live mode and automatic edit hooks are web-only.

AGENTS.md supplies the user-requested conflict resolution and role split. PRODUCT.md sets Platform to android so Impeccable uses native references. During setup, tracked project instructions, existing skills and application configuration were unchanged. The subsequent application implementation is recorded separately. skills-lock.json is an agent-skill installation record, not an application dependency lockfile.

## Limits and loading

- Start a new Codex session rooted at /workspace/NOTEPANDA to refresh automatic skill discovery/menu. This running conversation can read and use the files explicitly; menu hot-reload was not verified.
- Portable skills installation was used; no automatic lifecycle hooks or native subagent configuration were installed. These are unnecessary for native Flutter audits and were not claimed as active.
- The initial setup phase made no application changes. The user subsequently requested implementation in this conversation.
- The project lock now references the reviewed commits in all three official GitHub repositories. Existing project skills and their configuration were preserved. The setup is included in the [GitHub checkpoint](https://github.com/Horizon003/NOTEPANDA/commit/4618857a8954c97eb0faaf2f5f68d2932a82de00). The source copies are installed locally and the repository carries exact restore instructions and hashes.

## Clean restore

The skills CLI initially recorded local clone paths. Those references have been replaced with the official repository names, commit IDs and exact SKILL.md paths. The installer-generated content hashes and copy mode are preserved. From a clean directory containing only this lock file, the following command restored all 24 skills.

```sh
npx skills@1.10.1 install --frozen-lockfile --agent codex
npx skills@1.10.1 list --agent codex --json
```

All 1,731 files were checked using SHA-256 against both the reviewed checkouts and the clean restore. They matched byte for byte. Codex discovery reports all 24 as project-scoped, GitHub-sourced and tracked. The three additional skills on disk are outside this installation.

## Executable verification

Impeccable context launcher executed successfully and resolved Platform to android. It initially reported a missing PRODUCT schema marker in the newly created setup file; the documented schema marker was added. Subsequent `impeccable doctor --json` returned findings: [], ruleRegistryAvailable: true, platform: android. No unresolved setup errors. The checkout was initially limited to skills and design documents. The Flutter source, Android integration, tools and related tests are now checked out.

CLI discovery verification was repeated and asserted all 24 expected names have Codex compatibility. Design work followed the later implementation request.
