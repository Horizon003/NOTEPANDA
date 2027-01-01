import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/features/academics/domain/models.dart';
import 'package:hyzen_pharmd/features/downloads/domain/download_record.dart';
import 'package:hyzen_pharmd/features/downloads/presentation/transfer_controls.dart';

void main() {
  final record = DownloadRecord(
    key: 'test',
    title: 'PDF',
    sourceUrl: 'https://example.org/a.pdf',
    kind: LibraryKind.notes,
    status: DownloadStatus.downloading,
    sizeBytes: 256,
    totalBytes: 1024,
  );
  test('Unconfirmed local paths never qualify for Saved', () {
    final ready = record.copyWith(
      status: DownloadStatus.ready,
      localPath: 'test.pdf',
    );
    expect(LibraryStatus.saved.accepts(ready), isTrue);
    expect(
      LibraryStatus.saved.accepts(DownloadRecord.fromMap(ready.toMap())!),
      isFalse,
    );
    expect(LibraryStatus.pending.accepts(record), isTrue);
    expect(
      LibraryStatus.pending.accepts(
        record.copyWith(status: DownloadStatus.paused),
      ),
      isTrue,
    );
  });
  testWidgets(
    'Real progress, pause and retry work at 320 with large text and reduced motion',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var status = LibraryStatus.all;
      var transfer = record;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              body: StatefulBuilder(
                builder: (context, update) => Column(
                  children: [
                    DownloadFilters(
                      value: status,
                      onChanged: (v) => update(() => status = v),
                    ),
                    SizedBox(
                      width: 154,
                      child: TransferDetails(
                        record: transfer,
                        onPause: () => update(
                          () => transfer = record.copyWith(
                            status: DownloadStatus.paused,
                          ),
                        ),
                        onRetry: () => update(() => transfer = record),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        .25,
      );
      for (final item in LibraryStatus.values) {
        await tester.tap(find.text(item.label));
        await tester.pump();
        expect(status, item);
      }
      await tester.tap(find.text('Pause'));
      await tester.pump();
      expect(find.text('Paused · 25%'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pump();
      expect(find.text('Downloading · 25%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
