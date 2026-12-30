# NotePanda for Android

The Android application ID remains `com.hyzen.pharmd`. See [pubspec.yaml](pubspec.yaml) for the version and the [project gallery](../README.md#inside-notepanda) for screen previews.

Use Flutter 3.35.4, Dart 3.9.2 and JDK 17.

## Documents and reading

PDF Studio includes Create PDF / native document scanning, on-device Latin OCR,
lossless page operations, editable PDF annotations, AES password and compression
exports, and a structured PDF/DOCX writer. Read docs/PDF_STUDIO_1_4_1.md for
scope and physical-device requirements. Drive cloud setup remains pending;
original online preview and public offline downloads now work as fallback routes.

See the [compact reader notes](docs/COMPACT_READER_1_4_2.md) for earlier changes and validation details.

## Drive and offline access

Read **docs/DRIVE_PIPELINE_1_4.md** before testing live Drive files. The native
Drive API/PDFium pipeline needs owner Google Cloud API/OAuth setup. The existing
Firebase key is restricted from DriveFiles.Get and no Android OAuth client is
configured in the original Google services file. Missing/disabled API setup
automatically selects the original Google online preview. Public downloads use
Google's download/export endpoints, including bounded large-file confirmation;
Google still enforces file permissions and download restrictions. Native API
reading remains the preferred configured route, with an Online preview action
if the reader fails. This app contains no service
account credentials or OAuth client secrets. The Google connection is optional
for local files and separate from email/password app login.

Native offline transfers stream to app storage, show progress, retain paused
partials and resume when validators and HTTP Range permit. A PDF is finalized
only after type/end-marker/length checks. Deletion only affects local copies.

The project retains all existing backend URLs and existing owner signing
identity. Release signing secrets are excluded from this archive and restored
only in the owner's private GitHub build. Do not replace the key.

## Local checks

```sh
flutter pub get
dart format --output=none lib test
flutter analyze --no-pub
flutter test --no-pub
flutter run
```

Actual live Google speed comparison, signed-in backend acceptance and physical
phone gesture testing require the owner's configured accounts/devices.
PDF Studio page manipulation preserves text/vectors; flattening is explicit.
See docs/PDF_STUDIO_1_4_1.md for implemented tools and remaining format limits.
