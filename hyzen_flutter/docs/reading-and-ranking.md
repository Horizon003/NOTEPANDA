# Reading sessions and account points

A ready document must remain visible in the foreground for ten seconds. The first ten seconds receive no credit. At ten seconds the Android timer starts at zero. Closing a file pauses credit immediately. Returning within the existing 30-second grace period retains the session and starts a new qualification period. After an Android pause the same qualified document resumes with its previous elapsed time. The notification shade can temporarily make an activity inactive while it remains visible.

The timer uses a local Android chronometer and the existing notification permission. In Settings, Notifications, Live study timer, turn the switch on to request permission if needed. The app requests promoted ongoing presentation on API 36+. Android and the device manufacturer determine eligibility and placement. No file title or contents are included in the notification. A refresh every 30 seconds renews the 75-second expiry on Android 8 and later.

## Ranking rollout

The all-time public score matches confirmed daily and badge points plus one point per 36 seconds of verified study time. Weekly and monthly scores retain the existing focused-minute scoring. Only members who have explicitly selected a public alias participate. Displaying the board requires membership. The real-time listener expands in pages of 30 as learners open more results. The client falls back to the legacy validated ledger on older servers.

Use the project owner’s Firebase deployment workflow. The optional audit input reads the current release, ranking index states and reconciliation counts using the existing Actions identity. Leave deploy disabled for the audit.

1. The compatibility policy in backend/firebase-study.rules.fragment accepts the exact verified account total or the existing server-validated ledger total. An older installation can write its study-only total again. The current app repairs that projection when the member opens the board or writes a confirmed score. The strict [account-points.rules.fragment](account-points.rules.fragment) is for use after legacy clients retire.
2. To deploy the reviewed ranking change, supply the previous release source SHA-256 as reviewed_rules_sha256 and a PEM public certificate as backup_certificate with deploy enabled. This checks the source digest, changes only the ranking function and adds its helper, saves an encrypted backup, tests the merge, publishes it, then reconciles and verifies public rows. Decrypt the CMS artifact with the matching private key in restricted operator storage. Review the active release before retrying a partially completed rollout.
3. Check the two-user emulator test with Auth on port 9099 and Firestore on port 8080. Set FIRESTORE_TEST_PORT with a Dart define for another local port. The test uses the demo-hyzen-native project and the existing emulator rules fixture.
4. To reconcile existing consenting accounts, run tools/backfill-account-points.cjs with Node and firebase-admin 13 in an isolated operator environment using Application Default Credentials. Review the dry-run totals. Use the apply option only on the intended project after backup. The script reads each membership transactionally, replaces changed public rows using the public field allowlist and removes stale ranking documents for private, invalid-alias and missing memberships. The removed count includes orphaned ranking documents. Wallets, activity, ledgers and memberships are read-only. It can be run again. Keep admin credentials out of the app.

```sh
flutter test --platform chrome --dart-define=HYZEN_FIREBASE_EMULATOR_TEST=true test/firebase_native_live_test.dart
node ../tools/backfill-account-points.cjs PROJECT_ID
node ../tools/backfill-account-points.cjs PROJECT_ID --apply
```

## Production cutover and rollback

Record the current Firestore release and keep its source and immutable ruleset ID in restricted operator storage. Before applying the backfill, save a typed backup of professionalRanks with document IDs, fields and update times in the same restricted storage. Do not upload account data to repository artifacts. Record the migration window and dry-run counts. Review the source wallet and activity write protections in the active release before treating these values as authoritative.

Test a consenting legacy client whose wallet makes its account score differ from its study ledger. Exercise a claim, heartbeat, opt-out and rejoin on the merged rules. The strict projection cannot roll out while those supported clients still require the legacy projection. Keep the existing rules active through the client rollout. Recheck compatibility and dry-run counts immediately before cutover.

After apply, dry-run again and investigate remaining changes against concurrent legitimate activity. To roll back, restore the saved ruleset after checking the active release still matches the cutover release. Reconcile public rows transactionally using current consent, the active score definition and current source data. Use the backup to identify affected rows and verify historical values. Never bulk-restore opted-out rows, extra private fields or stale balances. Leave rows changed since cutover for individual reconciliation.

## Video scope

The walkthrough combines Flutter widget recordings, seeded test profiles and rankings, sample scan pages and the bundled offline editors in Chromium. Login and signed-in sections use separate test fixtures. Camera capture, device notifications, successful live authentication, production points, Android WebView rendering, native sharing and device frame pacing require separate device checks. It covers the main flows and selected editor tools.
