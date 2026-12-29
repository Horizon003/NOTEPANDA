import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/features/admin/domain/import_templates.dart';
import 'package:hyzen_pharmd/features/admin/domain/import_formats.dart';
import 'package:hyzen_pharmd/features/collaborations/center.dart';
import 'package:hyzen_pharmd/features/collaborations/manifest.dart';
import 'package:hyzen_pharmd/features/notifications/push_api.dart';

void main() {
  final table = [chapterColumns, exampleRow];
  final doc = readChapterTable(table);
  test(
    'CSV and XLSX chapter templates reproduce the same manifest as JSON',
    () {
      final csv = Uint8List.fromList(utf8.encode(tableCsv(table)));
      final xlsx = chapterTemplateXlsx(table);
      for (final file in [
        (name: 'book.csv', bytes: csv),
        (name: 'book.xlsx', bytes: xlsx),
      ]) {
        expect(readManifest(decodeImport(file)), doc);
      }
      expect(
        doc['collaboration']['books'][0]['chapters'][0]['driveFileId'],
        isNull,
      );
      expect(
        () => readChapterTable([
          chapterColumns,
          exampleRow,
          ['other', ...exampleRow.skip(1)],
        ]),
        throwsFormatException,
      );
      expect(() => readManifest('[' * 11 + ']' * 11), throwsFormatException);
    },
  );
  test('Drive parsing and collaboration API destination are restricted', () {
    const id = 'sampleFile01';
    for (final link in [
      id,
      'https://drive.google.com/file/d/$id/view?usp=sharing',
      'https://drive.google.com/open?id=$id',
    ]) {
      expect(chapterId(link), id);
    }
    for (final link in [
      'https://wrong.test/file/d/$id/view',
      'https://drive.google.com/drive/folders/$id',
      'http://drive.google.com/open?id=$id',
      'https://drive.google.com/open?id=$id&id=anotherFile',
      'https://drive.google.com/file/d/$id/view?id=anotherFile',
      'short',
    ]) {
      expect(() => chapterId(link), throwsFormatException);
    }
    const server = 'https://hyzen-onesignal-sender.harisaslam003.workers.dev';
    expect(
      pushEndpoint(server, '/v1/admin/collaborations').host,
      Uri.parse(server).host,
    );
    expect(
      () => pushEndpoint(server, '/v1/admin/collaborations/other'),
      throwsStateError,
    );
  });
  test('Prompt includes the current contract and rejects sensitive input', () {
    String prompt(String metadata) => buildImportPrompt(
      partner: 'Partner',
      year: 2,
      subject: 'Subject',
      department: '',
      metadata: metadata,
      schema: {
        'properties': {
          'version': {'const': '1.0'},
          'books': {'type': 'array'},
        },
      },
    );
    expect(prompt('Intro'), contains('"books":{"type":"array"}'));
    expect(prompt('Intro'), contains('Professional year: 2'));
    for (final sensitive in [
      'private@example.org',
      'Bearer abc',
      'https://drive.google.com',
      'access_token=abc',
    ]) {
      expect(() => prompt(sensitive), throwsFormatException);
    }
  });

  testWidgets(
    'Owner reviews a manual chapter at 320 dp and editing invalidates the preview',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final preview = readChapterTable(table);
      final chapter =
          preview['collaboration']['books'][0]['chapters'][0] as Manifest;
      chapter.remove('driveFileId');
      chapter['hasFile'] = false;
      final operations = <String>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            collaborationRequestProvider.overrideWithValue((body) async {
              operations.add(body['operation']);
              return {
                'books': preview['collaboration']['books'],
                'pending': ['Missing file'],
                'counts': {
                  'years': 1,
                  'subjects': 1,
                  'books': 1,
                  'chapters': 1,
                },
              };
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const ImportCenter(),
          ),
        ),
      );
      Future<void> tap(String label) async {
        final finder = find.text(label);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap('Create or scan Drive');
      for (final (idx, s) in [
        'Partner',
        'Subject',
        'Title',
        'Edition',
        'Intro',
      ].indexed) {
        await tester.enterText(find.byType(TextField).at(idx), s);
      }
      await tap('Use in JSON editor');
      final editor = find.byType(TextField).last;
      final text = tester.widget<TextField>(editor).controller!.text;
      expect(readManifest(text)['collaboration']['name'], 'Partner');
      await tap('Validate and preview');
      expect(operations, ['preview']);
      expect(find.text('Missing file'), findsOneWidget);
      await tester.enterText(editor, '{}');
      await tester.pumpAndSettle();
      expect(find.text('Missing file'), findsNothing);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Save draft'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('Only selected Drive files reach the editor', (tester) async {
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          collaborationRequestProvider.overrideWithValue((body) async {
            expect(body, {'operation': 'scan', 'folder': 'folderExample'});
            return {
              'files': [
                for (final i in [2, 10])
                  {
                    'name': 'Chapter $i.pdf',
                    'id': 'exampleFile$i',
                    'size': 1024,
                    'version': '1',
                  },
              ],
              'warnings': [],
            };
          }),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const ImportCenter()),
      ),
    );
    Future<void> tap(String label) async {
      final finder = find.text(label);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap('Import with Prompt');
    expect(find.text('Review prompt'), findsOneWidget);
    await tap('Auto-fetch from Google Drive');
    for (final (idx, s) in [
      'Example partner',
      'Example subject',
      'Example book',
      'Edition',
      'folderExample',
    ].indexed) {
      await tester.enterText(find.byType(TextField).at(idx), s);
    }
    await tap('Scan folder');
    await tap('Chapter 10.pdf');
    expect(find.text('2 PDFs · 1 selected'), findsOneWidget);
    await tap('Use in JSON editor');
    final text = tester
        .widget<TextField>(find.byType(TextField).last)
        .controller!
        .text;
    expect(text, contains('exampleFile10'));
    expect(text, isNot(contains('exampleFile2')));
  });
  if (const bool.fromEnvironment('STUDY_WORKER_TEST')) {
    testWidgets(
      'Flutter saves and reopens an actual Worker collaboration draft',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('np-collection');
        addTearDown(() => dir.deleteSync(recursive: true));
        Future<Manifest> request(Manifest body) async {
          final call = Process.runSync('node', [
            '../push-worker/test/layout-bridge.js',
            '${dir.path}/db.sqlite',
            'owner',
            '/v1/admin/collaborations',
            jsonEncode(body),
          ]);
          expect(call.exitCode, 0, reason: '${call.stdout} ${call.stderr}');
          return jsonDecode(call.stdout) as Manifest;
        }

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              collaborationRequestProvider.overrideWithValue(request),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const ImportCenter(),
            ),
          ),
        );
        await tester.enterText(find.byType(TextField).first, 'test-partner');
        await tester.enterText(find.byType(TextField).last, jsonEncode(doc));
        for (final label in ['Validate and preview', 'Save draft']) {
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
        }
        final stored = await request({
          'operation': 'read',
          'id': 'test-partner',
        });
        expect(stored['document'], doc);
        expect(stored['state'], 'draft');
        final preview = await request({
          'operation': 'preview',
          'document': stored['document'],
          'year': 2,
        });
        expect(preview['books'], isEmpty);
        expect(find.text('Check Drive metadata'), findsOneWidget);
      },
    );
  }
}
