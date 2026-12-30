![NotePanda • PharmD study notes, daily goals and a PDF workspace for Android](docs/assets/notepanda.png)

<p align="center">
  <a href="https://github.com/Horizon003/NOTEPANDA/releases"><strong>Android releases</strong></a> &nbsp; · &nbsp;
  <a href="#inside-notepanda">Screenshots</a> &nbsp; · &nbsp;
  <a href="#run-locally">Developer setup</a> &nbsp; · &nbsp;
  <a href="CONTRIBUTING.md">Contribute</a>
</p>

NotePanda helps PharmD students find material for their professional year, save PDFs for offline reading and plan their week. Scan handouts, annotate pages and build documents in the same app.

## Inside NotePanda

**1.5.14 Android preview** · Captured with Flutter widget tests using sample data from the [ARM64 review source](https://github.com/Horizon003/NOTEPANDA/tree/4f9d54b). These previews show the development interface. The [1.5.13 prerelease](https://github.com/Horizon003/NOTEPANDA/releases/tag/v1.5.13-22) has an earlier design.

| Daily goal | Study library | PDF workspace |
| :---: | :---: | :---: |
| ![OLED black Home with a yellow goal banner and quick actions](docs/assets/screens/home-dark.png) | ![Light Study library with year selection, notes, MCQs and past papers](docs/assets/screens/study-light.png) | ![Dark workspace with scanning, creation and Open a file](docs/assets/screens/pdf-studio-dark.png) |
| **Calendar** | **Daily streak** | **Study progress** |
| ![Light calendar with date selection and Add event](docs/assets/screens/study-calendar-light.png) | ![Dark streak calendar with panda milestones and daily points](docs/assets/screens/study-streak-dark.png) | ![Light progress screen with focus timer, goals and reminders](docs/assets/screens/study-progress-light.png) |

<details>
<summary>Compare the same six screens in the other theme</summary>

| Daily goal | Study library | PDF workspace |
| :---: | :---: | :---: |
| ![Home in light mode](docs/assets/screens/home-light.png) | ![Study in dark mode](docs/assets/screens/study-dark.png) | ![Workspace in light mode](docs/assets/screens/pdf-studio-light.png) |
| **Calendar** | **Daily streak** | **Study progress** |
| ![Calendar in dark mode](docs/assets/screens/study-calendar-dark.png) | ![Streaks in light mode](docs/assets/screens/study-streak-light.png) | ![Progress in dark mode](docs/assets/screens/study-progress-dark.png) |

</details>

## Study and create

- **Prepare for exams.** Browse notes, books, past papers and MCQs. Search within PDFs, bookmark pages and return to saved downloads.
- **Make a study plan.** Set daily goals, add events to the calendar and follow your reading time and streak.
- **Work with documents.** Scan pages, run Latin-script OCR, reorder or merge PDFs and add annotations. Create documents and presentations from templates or structured input.

See the [PDF tool limits](hyzen_flutter/docs/PDF_STUDIO_1_4_1.md) and [Drive setup guide](hyzen_flutter/docs/DRIVE_PIPELINE_1_4.md) before testing conversion, scanning or cloud access.

## Run locally

Use Flutter 3.35.4, Dart 3.9.2, JDK 17 and the Android SDK. Connect an Android device or start an emulator.

```sh
git clone https://github.com/Horizon003/NOTEPANDA.git
cd NOTEPANDA/hyzen_flutter
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter run
```

The maintained app lives in [hyzen_flutter](hyzen_flutter/README.md). Check its [pubspec](hyzen_flutter/pubspec.yaml) for the version on your branch. Live accounts, Drive and push notifications require configured services. Keep signing keys and service credentials out of Git.

| Area | Source |
| --- | --- |
| Flutter screens, navigation and storage | [App](hyzen_flutter/lib/) · [Tests](hyzen_flutter/test/) |
| Firebase configuration and functions | [Backend guide](backend/README.md) · [Functions](backend/functions/) |
| Push notifications | [Worker](push-worker/) |
| Android build and verification | [Workflows](.github/workflows/) · [CI tools](tools/ci/) |

## Project resources

[Report an issue](https://github.com/Horizon003/NOTEPANDA/issues) · [Security policy](SECURITY.md) · [Security review](docs/SECURITY_REVIEW_2026-11-03.md) · [Release archive](docs/RELEASE_1_3_3_ARCHIVE.md)

The [MIT license](LICENSE) covers original project code. The NotePanda and Hyzen brands, mascot, illustrations and third-party materials have separate terms. Read the [asset policy](ASSET_POLICY.md) before reusing artwork.
