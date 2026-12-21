import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/app/providers.dart';
import 'package:hyzen_pharmd/features/admin/domain/import_csv.dart';
import 'package:hyzen_pharmd/features/admin/domain/import_formats.dart';
import 'package:hyzen_pharmd/features/admin/domain/import_templates.dart';
import 'package:hyzen_pharmd/features/admin/data/admin_repository.dart';
import 'package:hyzen_pharmd/features/admin/presentation/bulk_import_screen.dart';
import 'package:hyzen_pharmd/features/admin/presentation/push_center.dart';
import 'package:hyzen_pharmd/features/academics/domain/models.dart';
import 'package:hyzen_pharmd/features/notifications/push_api.dart';
import 'package:hyzen_pharmd/features/content/data/content_source.dart';

class Source extends LegacyContentSource {
  Source() : super(null, online: true);
  final events = StreamController<ContentSnapshot>.broadcast();
  int watches = 0;
  @override
  Future<ContentSnapshot?> cached(String key) async =>
      ContentSnapshot(value: 'old', fromCache: true, fetchedAt: DateTime.now());
  @override
  Stream<ContentSnapshot> watch(String key) {
    watches++;
    return events.stream;
  }

  @override
  Future<ContentSnapshot> fetch(String key) =>
      throw StateError('redundant fetch');
}

class Repo extends Fake implements AdminRepository {
  int writes = 0;
  @override
  Future<List<Map<String, dynamic>>> tree(LibraryKind kind) async => [];
  @override
  Future<MergeResult> importRows(
    List<ImportRow> rows,
    List<String> names,
  ) async {
    writes++;
    return MergeResult(rows.length, 0);
  }
}

void main() {
  final tsv =
      '$sheetHeader\nBooks\t2nd Professional\tSemester 1\tPharmacy\t\t\tDrug guide.pdf\thttps://example.org/guide.pdf\ttrue';
  test(
    'Sheet and prompt share a header and clipboard rows reach the editable student library',
    () {
      expect(sheetPrompt, contains(sheetHeader));
      final rows = validateImport(
        dataFileCsv('clipboard', utf8.encode(tsv)),
        'clipboard',
      );
      expect(rows.errors, isEmpty);
      expect(rows.rows.single.labels.last, 'Drug guide');
      expect(rows.rows.single.labels[3], 'Books');
      final tree = <Map<String, dynamic>>[];
      var id = 0;
      expect(mergeRows(tree, rows.rows, () => 'n${id++}').added, 1);
      expect(mergeRows(tree, rows.rows, () => 'n${id++}').skipped, 1);
      expect(Library.parse(LibraryKind.notes, tree).fileCount, 1);
    },
  );
  test('Detects Excel and JSON by content and preserves old templates', () {
    expect(parseCsv(dataFileCsv('export.bin', importTemplateXlsx())).length, 7);
    expect(
      parseCsv(
        dataFileCsv('file.csv', utf8.encode(importTemplateJson())),
      ).length,
      7,
    );
    expect(
      parseCsv(
        dataFileCsv('empty', importTemplateXlsx(blank: true)),
      ).single.join('\t'),
      sheetHeader,
    );
  });
  test('Drive ID, optional topic, draft flag and semicolon sheet', () {
    const csv =
        'Year;Sem;Subject;File Name;Drive File ID;Published\n2;1;Pharmacy;MCQ.pdf;abcdefgABCDEFG123456789;no';
    final item = validateImport(csv, 'Sheet.csv').rows.single;
    expect(item.kind, LibraryKind.mcqs);
    expect(
      item.url,
      'https://drive.google.com/file/d/abcdefgABCDEFG123456789/view',
    );
    expect(item.published, isFalse);
  });
  test('Folders and non-HTTPS URLs produce row errors', () {
    for (final bad in [
      'https://drive.google.com/drive/folders/abc',
      'http://example.org/file.pdf',
    ]) {
      final result = validateImport(
        tsv.replaceFirst('https://example.org/guide.pdf', bad),
        'table',
      );
      expect(result.rows, isEmpty);
      expect(result.errors.first, contains('row 2'));
    }
  });
  test('Transport refuses wrong origins and unexpected paths', () {
    const base = 'https://hyzen-onesignal-sender.harisaslam003.workers.dev';
    expect(pushEndpoint(base, '/inbox').scheme, 'https');
    for (final url in [
      base.replaceFirst('https', 'http'),
      'https://other.example',
      '$base/path',
      '$base@other.example',
    ]) {
      expect(() => pushEndpoint(url, '/inbox'), throwsStateError);
    }
    expect(() => pushEndpoint(base, '/inbox/../send'), throwsStateError);
  });
  test(
    'Fresh offline cache still subscribes once for two consumers and reconnects',
    () async {
      final src = Source();
      final c = ProviderContainer(
        overrides: [contentSourceProvider.overrideWithValue(src)],
      );
      addTearDown(() async {
        c.dispose();
        await src.events.close();
      });
      final p = contentProvider('pw_notes_tree');
      expect((await c.read(p.future)).value, 'old');
      c.listen(p, (_, __) {});
      c.listen(p, (_, __) {});
      await Future<void>.delayed(Duration.zero);
      src.events.add(const ContentSnapshot(value: 'new', fromCache: false));
      await Future<void>.delayed(Duration.zero);
      expect(c.read(p).valueOrNull?.value, 'new');
      expect(src.watches, 1);
    },
  );
  testWidgets('Admin phone can paste a sheet, preview, and confirm once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = Repo();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData' ? {'text': tsv} : null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isAdminProvider.overrideWithValue(true),
          adminRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: BulkImportScreen()),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final node = find.text(label);
      await tester.scrollUntilVisible(
        node,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(node);
      await tester.pumpAndSettle();
      await tester.tap(node);
      await tester.pumpAndSettle();
    }

    await tap('Paste copied rows');
    expect(repo.writes, 0);
    await tap('Import 1 new file');
    expect(repo.writes, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Admin defaults to self test instead of mass delivery', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [isAdminProvider.overrideWithValue(true)],
        child: const MaterialApp(home: PushCenter()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Test · my account only'), findsOneWidget);
  });
}
