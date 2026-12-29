# Study layout v1 · development review

## Scope and progress

- [x] Stage 4 subset — authenticated Study presentation API, four levels of layout access, additive D1 migration, version checks, immutable application-level history.
- [x] Stage 5 subset — responsive Study blocks, existing GoRouter actions, scheduled and professional-year presentation, existing visibility settings and bundled fallback.
- [x] Stage 6 subset — Study page builder in Admin and a delegated editor entry on Study.
- [x] Stage 14 subset — last valid Study metadata per account and year. No files are stored here.
- [ ] Stage 4 remaining — resource entitlements, broader roles, collaboration and library schemas, server-authoritative enrollment and content policies.
- [ ] Stages 5–6 remaining — multi-page references, collaboration widgets, media, carousels, per-device variants, grouping, locking, four-corner resizing, typography controls and full admin redesign.
- [ ] Stages 7–13 — partner management, Drive, imports and templates, books, protected downloads, reader and Workspace enforcement.
- [ ] Stages 14–17 remaining — content sync, Downloads, other screens, profiling, device accessibility, security and release validation.

## Use

The owner opens **Admin → Content → Visual page builder**. A new installation starts with the existing Study screen. Select Start with enabled libraries to populate a new draft from current settings, or use Add component to create a card or button and select its destination. Add headings, text, banners, announcements, dividers and spacers as needed. Each item can be full width or half width when space permits. Text scaling can force a single column. Choose a year, start and end in local time, and visibility. Tap a block or layer to edit. Long-press a tile and drop it on another tile to reorder. Tap or drag the selected tile’s resize control to change its width. You can also reorder layers with Move up and Move down. Layer options include duplicate, resize, hide and delete. Undo and redo operate on the current session.

Preview shows the custom portion at the selected maximum width and year, constrained by available space. Disabled sections are labeled in Layers and omitted from the preview and student tiles. Student search, year settings and recent reading are applied separately. Saving a draft creates a shared revision. Publishing requires confirmation and a visible destination. The history menu shows the last 30 changes. Restoring a published version creates another publication. Reload after a conflict and reconcile local edits before discarding them.

The owner can look up an existing Firebase UID under Manage layout access. Reviewers can inspect the draft, designers can save drafts and publishers can also publish and restore. Confirm changes explicitly. Revocation works even if the profile has been removed. Delegates use Study → Visual page builder without access to unrelated Admin modules. Refresh Study after access changes. The server rechecks permission on every request.

Students open Study as before. A valid published page replaces the library tiles. Cards open existing sections. Pull down to refresh. When unavailable, the app uses previously validated presentation metadata, or its original Study screen. A page with no usable destinations falls back to the original libraries. Hiding a placement does not revoke library access.

## Contract

Use the existing allowlisted Worker origin configured by PUSH_API_BASE. The client sends a Firebase ID token as Bearer over HTTPS. No redirect is followed. Existing Worker origin checks and per-user rate limits apply. Responses use schema 1, with a request ID from the layout handler. Common errors include 401 for authentication, 403 for authorization, 409 for a stale revision, 413 for size, 422 for invalid blocks, 429 for rate limits and 503 for dependency failures.

| Method | Payload | Result |
| --- | --- | --- |
| POST /v1/study | Empty object or known tag | Published revision, server year, next schedule boundary, tag, review capability and filtered blocks. Matching tag returns unchanged in place of blocks. Revision zero means no publication. |
| GET /v1/admin/study | None | Current head including draft, permissions and recent revision summaries |
| POST /v1/admin/study | operation draft or publish, integer base, blocks | New revision with validated blocks |
| POST /v1/admin/study | operation restore, base, source | Revalidated published snapshot under a new revision |
| POST /v1/admin/study | operation lookup, uid | Owner-only role and version for a UID |
| POST /v1/admin/study | operation assign, uid, base, role | Owner-only role revision. Allowed values are reviewer, designer, publisher and revoked. |

The contract permits 48 flat blocks and a 64 KiB admin body. Every block has all of the following fields.

```json
{"id":"notes","type":"card","title":"Notes","subtitle":"","action":"notes","tone":"mint","span":1,"visible":true,"year":0,"start":null,"end":null}
```

Use unique IDs of 1–64 letters, digits, underscores or hyphens. Titles allow 96 UTF-16 units and subtitles 240. Types are card, button, banner, announcement, header, text, divider and spacer. Card and button actions must be notes, special, mcqs, papers, lectures, downloads or search. Other actions must be null. Tones are surface, mint, lavender, blue, peach and yellow. Span is 1 or 2. Year 0 means all, 1–5 filter by saved profile. Times are nullable UTC epoch milliseconds with inclusive start and exclusive end. No executable fields, arbitrary routes or remote file references are supported.

## Data, security and rollout

The existing Worker already authenticates Firebase tokens and has D1. Its D1 binding stores this small versioned presentation document to keep compare-and-append, actor and timestamps in a single SQL statement. Profile data remains in Firestore. This adapts the Phase 00 proposal without deploying historical Functions or requiring a privileged service key. Legacy settings, individual study data, downloads and document stores are untouched.

Treat titles and descriptions as public presentation copy. The profile year is student-editable. The projection is for personalization only. Never put protected files, external links, credentials or confidential material into a layout. This API grants no resource entitlements. Cache entries are ordinary preferences keyed by UID and year. They may persist across logout. Changes are checked on opening Study, refresh and at most five minutes between scheduled checks while subscribed. Offline clients can retain earlier labels. An offline role hint cannot authorize an API call.

**No production changes made.** After approval, back up D1 and the Worker revision. Review the additive Study v1 section of push-worker/schema.sql and apply that section first to an isolated staging database. Verify existing counts and rerun the migration. Test with staging bindings and Firebase identities. Verify the owner can read the professionalYear field through existing profile rules. The application only sends tokens to its pinned origin, so local tests use an injected transport. Release the reviewed Worker and app only after staging, device and owner checks. Do not deploy backend/study.rules as a replacement production policy.

For a content rollback use version history. For a code rollback restore the previous Worker and app binaries and retain the additive D1 objects. An older Worker cannot invalidate previously cached layouts in new clients. Publish a known good version before rollback when possible. Restore role access separately through owner controls.

## Reproduce locally

Use Node 22.13+ and Flutter 3.35.4. From push-worker run npm ci --ignore-scripts and npm test. From hyzen_flutter run flutter pub get, flutter analyze and flutter test. For the cross-runtime check run the following from hyzen_flutter.

```sh
flutter test --no-pub --dart-define=STUDY_WORKER_TEST=true test/navigation_test.dart --plain-name 'publish from Flutter'
```

The test passes editor JSON through the actual Worker layout handler and a temporary SQLite database, then reads as a student, simulates offline refresh, opens Notes and checks Back and provider disposal. Identity is injected in this adapter. A separate Worker HTTP test verifies signed test tokens, role enforcement, simulated Firestore projection, repeat migration, conflict detection and restoration. Neither substitutes for production D1, live Firebase or Android device verification.
