# Note Panda Workspace

[Open the 25-page design review](Note-Panda-Review.pdf) or [watch the navigation and panels in motion](Note-Panda-Motion.mp4). The review starts with the six images available in the earlier commit. Its updated screen captures use sample files. The [native scanner captures](../../hyzen_flutter/qa/workspace/camera) show Android controls over a local page image. Device camera quality still needs a field test.

| Area | Changes |
| --- | --- |
| Browse and navigation | Updated Notes and Books icons, a floating dock with an expanding active label, safe area spacing, accessible names and reduced motion. |
| Workspace | A minimal header, mirrored concave Tools and Files buttons around the circular scanner action, animated panels and the existing collection underneath. The control follows the written geometry. The original drawing was unavailable for a measured comparison. |
| Scanner and PDF | CameraX capture, automatic and manual page boundaries, perspective correction, editable page order, filters and multipage PDF. Phone imports are copied into Workspace before tools process them. Page operations, merge, annotation, compression and protection use local processing. Compression savings depend on the input. |
| Documents | Local Word and slide projects support autosave, reopening, undo and redo. Word uses flowing paragraphs, styles, lists, tables and pagination. Slides use individually editable objects, slide ordering, layers and playback. The editors support object handles, Move mode and zoom. |
| Templates and output | Blank creation plus 12 Word and 11 presentation templates. Projects remain editable after DOCX, PPTX or PDF export. A Word project preserves its four page margins independently. |

The application uses the existing Flutter and Android architecture. Workspace storage, import validation and the WebView bridge live in [pdf_studio](../../hyzen_flutter/lib/features/pdf_studio). The [offline editor source](../../hyzen_flutter/editor/src) contains the document models, editing controls and export writers. The [skill setup report](skill-setup-report.md) records installation, source revisions, Codex discovery and clean restore of all three requested collections.

## Verification and limits

The [export evidence](../../hyzen_flutter/qa/workspace/exports) includes files you can open, schema validation, template checks and PDF previews. The Open XML validator checked 46 Office files including input fixtures and 17 embedded workbooks against the Office 2019 schema. LibreOffice independently opened and rendered sample outputs. The pagination example includes independent page margins. Chromium tests exercised the production editor bundle via a local platform adapter. Flutter tests covered navigation, file import, persistence, error handling and editor exit. Scanner layout tests covered 54 combinations of dimensions, text size and page count.

The editors support a subset of Office. Complex section layouts, tracked changes, macros, SmartArt and unsupported animation types can lose detail on import. Editor PDF export rasterizes page appearance and adds searchable text and links. It does not produce a tagged accessible PDF. Physical camera focus, TalkBack, native keyboard and sharing, mobile Microsoft Office rendering and performance on real phones remain unverified. No signed APK was produced in this environment.

Design references included [Word Mobile](https://play.google.com/store/apps/details?id=com.microsoft.office.word), [PowerPoint Mobile](https://play.google.com/store/apps/details?id=com.microsoft.office.powerpoint), [Canva](https://www.canva.dev/docs/apps/design-guidelines/) and [Android touch target guidance](https://support.google.com/accessibility/android/answer/7101858).

On the final verification run, Flutter analysis reported no issues, 305 Flutter tests passed and one opt-in Firebase test was skipped. That test passed separately with the Firebase emulators. All 12 browser interaction scenarios passed, including slow-save cancellation, retry after a storage error, editable Office files and PDF export. The local Android test runner passed 26 tests. The Android Flutter asset bundle matched the checked-in editor assets byte for byte.
