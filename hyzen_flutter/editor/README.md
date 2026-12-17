# Offline Workspace editor

Flutter opens the bundled editor assets inside the Android WebView. Tiptap and ProseMirror manage flowing Word paragraphs. Presentation slides have their own object model. The Flutter host imports media, persists revisions, creates output files and opens the platform share sheet. Each project keeps its editable data after export.

Run these commands here after changing editor source. Commit the updated files in the sibling assets/editor directory with the source change.

```sh
npm ci
npm run build
npm test
```

To exercise the built assets in Chromium, install the Python dependencies from requirements-test.txt in a virtual environment and run the following commands. CHROMIUM can point to a browser executable and PANDA_OUTPUT selects the output directory. The browser harness simulates the native message bridge. Android storage, lifecycle and platform controls require separate verification.

```sh
python test/run_interactions.py
python test/touch.py
python test/responsive.py
python test/playback.py
```

See the [implementation and compatibility report](../../docs/design-review/workspace-implementation.md) for examples, review captures and Office limitations.
