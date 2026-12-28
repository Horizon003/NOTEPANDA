# NotePanda mobile refresh

## Try the main flows

- Open the daily goal to see progress. Study time starts automatically when a document opens.
- Add a future event in the calendar. Home links to the next event and changes when its minute has passed.
- Open a lesson, then return to Study. The most recent file from an enabled library appears above the library list. Clearing Home history removes this shortcut.
- Search for a term in Downloads with no matching file. Use **Search all resources** to keep the words and widen the search.
- In Office, select **Starred** and enter a filename that does not exist. **Reset search and filters** restores all documents.
- In the app, disable Shop in site settings and check that Downloads still opens its own tab.

## Reproduce the review build

From `hyzen_flutter/` with Flutter 3.35.4, run

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub -r expanded
flutter build web --release --no-pub --pwa-strategy=none --no-web-resources-cdn --target lib/main_account_review.dart --dart-define=HYZEN_REVIEW_ROUTE=/home
```

Serve `build/web` locally and use a phone viewport. The review entry point uses fixtures. Keep `lib/main.dart` as the production entry point. Check camera capture, offline reading, notifications and account sync on Android before distributing an APK.
