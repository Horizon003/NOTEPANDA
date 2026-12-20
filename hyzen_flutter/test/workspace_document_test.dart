import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:hyzen_pharmd/core/storage/local_store.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/annotation_history.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/editor_output.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/page_plan.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/pdf_studio_repository.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/project_files_io.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_pdf_engine.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_text_export.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/workspace_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Markdown keeps page numbers, escapes literal text and detects image-only PDFs',
    () {
      expect(studioTextPages(['', ' \n\t']), isEmpty);
      expect(studioTextPages(['', ' '], markdown: true), isEmpty);
      final source = ['Cardiac *care*\n1. Recheck\n[a](b)', 'سلام <x>'];
      final md = studioTextPages(source, markdown: true);
      expect(md, startsWith('## Page 1\n\n'));
      expect(md, contains(r'Cardiac \*care\*'));
      expect(md, contains(r'1\. Recheck'));
      expect(md, contains(r'\[a\](b)'));
      expect(md, contains('## Page 2'));
      expect(md, contains(r'سلام \<x\>'));
      expect(studioTextPages(source), contains('1. Recheck'));
    },
  );
  group('Document pages', () {
    test('ordered ranges split separately, including a repeated cover', () {
      expect(splitPageGroups(' 3-5 , 1, 2-3 , 1 ', 5), [
        [2, 3, 4],
        [0],
        [1, 2],
        [0],
      ]);
      for (final bad in [
        '',
        '4-2',
        '0',
        '1,',
        '-1',
        '3-6',
        '1.2',
        'abc',
        '4 5',
        '2,,3',
      ]) {
        expect(() => splitPageGroups(bad, 5), throwsFormatException);
      }
      expect(
        () => splitPageGroups(List.filled(151, '1').join(','), 1),
        throwsFormatException,
      );
    });
    test(
      'including the same PDF twice creates two independent page sequences',
      () {
        const picked = PickedStudioFile('a.pdf', '/workspace/input.pdf');
        final first = PageSource(picked, 2);
        final second = PageSource(picked, 2);
        first.pages.removeLast();
        expect(second.pages, hasLength(2));
        expect(second.pages.last.toMap(), containsPair('page', 1));
      },
    );
    test('annotation undo crosses pages and a new edit invalidates redo', () {
      final history = AnnotationHistory();
      final pages = <String, PageMarks>{'1': [], '3': []};
      history.remember(1, pages['1']!);
      pages['1']!.add({'text': 'First mark'});
      history.remember(3, pages['3']!);
      pages['3']!.add({'text': 'Later mark'});
      history.remember(3, pages['3']!);
      pages['3']!.clear();
      expect(history.restore(pages, redo: false), 3);
      expect(pages['3']!.single['text'], 'Later mark');
      expect(history.restore(pages, redo: false), 3);
      expect(pages['3'], isEmpty);
      expect(history.restore(pages, redo: false), 1);
      expect(pages['1'], isEmpty);
      expect(history.canUndo, isFalse);
      expect(history.restore(pages, redo: true), 1);
      expect(pages['1']!.single['text'], 'First mark');
      history.remember(1, pages['1']!);
      pages['1']!.clear();
      expect(history.canRedo, isFalse);
      expect(history.restore(pages, redo: true), isNull);
    });
    test('drag clamps the whole mark and leaves the old points untouched', () {
      final mark = {
        'tool': 'line',
        'points': [
          [.1, .2],
          [.6, .7],
        ],
      };
      final moved = translateAnnotation(mark, .9, -.5);
      final points = moved['points'] as List;
      expect(points.first, [.5, 0.0]);
      expect(points.last[0], 1);
      expect(points.last[1], closeTo(.5, 1e-8));
      expect(mark['points'], [
        [.1, .2],
        [.6, .7],
      ]);
    });
  });
  group('Output validation', () {
    Uint8List read(String file) =>
        File('qa/workspace/exports/$file').readAsBytesSync();
    Uint8List validate(List<int> bytes, String extension, int pages) =>
        decodeEditorOutput((
          data: base64Encode(bytes),
          extension: extension,
          pages: pages,
        ));
    test(
      'real DOCX, PPTX and PDF from the bundled editors pass validation',
      () {
        for (final item in [
          ('report.docx', 1),
          ('proposal.docx', 1),
          ('report.pdf', 1),
          ('startup.pptx', 10),
          ('startup.pdf', 10),
        ]) {
          final bytes = read(item.$1);
          expect(
            validate(bytes, item.$1.split('.').last, item.$2).length,
            bytes.length,
          );
        }
      },
    );
    test(
      'wrong format, page count and truncated files cannot be registered',
      () {
        final presentation = read('startup.pptx');
        expect(() => validate(presentation, 'docx', 10), throwsFormatException);
        expect(() => validate(presentation, 'pptx', 11), throwsFormatException);
        expect(
          () => validate(read('report.docx'), 'pdf', 1),
          throwsFormatException,
        );
        expect(
          () => validate(utf8.encode('%PDF-1.7 '), 'pdf', 1),
          throwsFormatException,
        );
      },
    );
    test('malformed slide fails even with a valid presentation root', () {
      final zip = ZipDecoder().decodeBytes(read('startup.pptx'));
      final broken = Archive();
      for (final part in zip.files) {
        if (part.name == 'ppt/slides/slide3.xml') {
          final data = utf8.encode(
            '<?xml version="1.0"?>${utf8.decode(part.content as List<int>)}',
          );
          broken.addFile(ArchiveFile(part.name, data.length, data));
        } else {
          broken.addFile(part);
        }
      }
      expect(
        () => validate(ZipEncoder().encode(broken)!, 'pptx', 10),
        throwsFormatException,
      );
    });
  });
  group('Workspace persistence', () {
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late Directory folder;
    late ProviderContainer container;
    late PdfStudioRepository repository;
    setUp(() async {
      folder = await Directory.systemTemp.createTemp('panda-workspace-');
      messenger.setMockMethodCallHandler(
        pathProvider,
        (call) async => folder.path,
      );
      Hive.init(folder.path);
      await Hive.openBox<String>(Boxes.pdfStudioHistory);
      container = ProviderContainer();
      repository = container.read(pdfStudioHistoryProvider.notifier);
    });
    tearDown(() async {
      container.dispose();
      messenger.setMockMethodCallHandler(pathProvider, null);
      await Hive.close();
      await folder.delete(recursive: true);
    });
    const filesChannel = MethodChannel('com.hyzen.pharmd/csv_files');
    const pdfChannel = MethodChannel('com.hyzen.pharmd/pdf_studio');
    test(
      'writer publishes verified results once and reclaims only cache outputs',
      () async {
        final input = File('qa/workspace/exports/report.pdf');
        final path = '${folder.path}/hyzen_document_1234.pdf';
        final tmp = await input.copy(path);
        addTearDown(() => messenger.setMockMethodCallHandler(pdfChannel, null));
        messenger.setMockMethodCallHandler(pdfChannel, (call) async {
          expect(call.method, 'pageCount');
          expect(call.arguments['path'], path);
          return 1;
        });
        final result = await repository.saveToolResult(
          tmp.path,
          originalFileName: 'Part 1.pdf',
          operationBadge: 'SPLIT',
          expectedPages: 1,
        );
        expect(result.pageCount, 1);
        expect(await tmp.exists(), isFalse);
        expect(
          await File(result.internalFilePath).readAsBytes(),
          await input.readAsBytes(),
        );
        expect(
          JsonBox(Boxes.pdfStudioHistory).get(result.id)!['page_count'],
          1,
        );
        await input.copy(path);
        await expectLater(
          repository.saveToolResult(
            path,
            originalFileName: 'Part 2.pdf',
            operationBadge: 'SPLIT',
            expectedPages: 2,
          ),
          throwsFormatException,
        );
        expect(await tmp.exists(), isFalse);
        expect(container.read(pdfStudioHistoryProvider), hasLength(1));
        final other = await Directory('${folder.path}/external').create();
        final sameName = await input.copy(
          '${other.path}/hyzen_document_1234.pdf',
        );
        await releaseWriterOutput(sameName.path);
        await releaseWriterOutput(result.internalFilePath);
        expect(await sameName.exists(), isTrue);
        expect(await File(result.internalFilePath).exists(), isTrue);
      },
    );
    test(
      'native picker copies are released only after each Workspace record is durable',
      () async {
        final staging = await Directory('${folder.path}/picker').create();
        final source = File('qa/workspace/exports/report.pdf');
        final picked = [
          for (final index in [1, 2])
            await source.copy('${staging.path}/item$index.pdf'),
        ];
        final calls = <String>[];
        addTearDown(() {
          messenger.setMockMethodCallHandler(filesChannel, null);
          messenger.setMockMethodCallHandler(pdfChannel, null);
        });
        messenger.setMockMethodCallHandler(filesChannel, (call) async {
          calls.add(call.method);
          if (call.method == 'pickStudioFiles') {
            expect(call.arguments, {'kind': 'pdf', 'multiple': true});
            return [
              for (final f in picked) {'name': 'Research.pdf', 'path': f.path},
            ];
          }
          expect(call.method, 'releaseStudioFiles');
          expect(call.arguments['paths'], picked.map((f) => f.path).toList());
          final saved = container.read(pdfStudioHistoryProvider);
          expect(saved, hasLength(2));
          for (final entry in saved) {
            expect(
              JsonBox(
                Boxes.pdfStudioHistory,
              ).get(entry.id)?['internal_file_path'],
              entry.internalFilePath,
            );
            expect(
              await File(entry.internalFilePath).readAsBytes(),
              await source.readAsBytes(),
            );
          }
          for (final f in picked) {
            await f.delete();
          }
          return true;
        });
        messenger.setMockMethodCallHandler(pdfChannel, (call) async {
          calls.add(call.method);
          expect(call.method, 'pageCount');
          final path = call.arguments['path'] as String;
          expect(path, contains('/pdf_studio/workspace/'));
          expect(
            container
                .read(pdfStudioHistoryProvider)
                .any((e) => e.internalFilePath == path),
            isTrue,
          );
          expect(await File(path).exists(), isTrue);
          return 1;
        });
        final documents = await importPhoneSelection(
          repository,
          StudioInput.pdf,
          multiple: true,
        );
        expect(documents.map((d) => d.displayName), [
          'Research.pdf',
          'Research (2).pdf',
        ]);
        expect(picked.every((f) => !f.existsSync()), isTrue);
        for (final d in documents) {
          expect(await StudioPdfEngine.pageCount(d.internalFilePath), 1);
        }
        expect(calls, [
          'pickStudioFiles',
          'releaseStudioFiles',
          'pageCount',
          'pageCount',
        ]);
      },
    );
    test(
      'picker cancellation, wrong formats and extra selections cannot launch processing',
      () async {
        addTearDown(
          () => messenger.setMockMethodCallHandler(filesChannel, null),
        );
        var response = <Map<String, String>>[];
        var releases = 0;
        messenger.setMockMethodCallHandler(filesChannel, (call) async {
          if (call.method == 'releaseStudioFiles') {
            releases++;
            return true;
          }
          return response;
        });
        expect(
          await importPhoneSelection(
            repository,
            StudioInput.image,
            multiple: false,
          ),
          isEmpty,
        );
        response = [
          {'name': 'Test.png', 'path': 'fake.pdf'},
        ];
        await expectLater(
          importPhoneSelection(repository, StudioInput.image, multiple: false),
          throwsFormatException,
        );
        response = List.filled(2, {
          'name': 'Report.pdf',
          'path': 'staging.pdf',
        });
        await expectLater(
          importPhoneSelection(repository, StudioInput.pdf, multiple: false),
          throwsFormatException,
        );
        await expectLater(
          importPhoneSelection(repository, StudioInput.pdf, multiple: true),
          throwsA(isA<FileSystemException>()),
        );
        expect(releases, 3);
        expect(container.read(pdfStudioHistoryProvider), isEmpty);
      },
    );
    test(
      'same phone name imports independently before the source disappears',
      () async {
        final source = File('qa/workspace/exports/report.pdf');
        final picked = await source.copy('${folder.path}/picked.pdf');
        final files = await Future.wait([
          repository.importFile(
            picked.path,
            originalFileName: 'Lecture.pdf',
            sourceType: 'PHONE',
          ),
          repository.importFile(
            picked.path,
            originalFileName: 'Lecture.pdf',
            sourceType: 'PHONE',
          ),
        ]);
        await picked.delete();
        expect(files.map((f) => f.displayName).toSet(), {
          'Lecture.pdf',
          'Lecture (2).pdf',
        });
        for (final file in files) {
          expect(file.internalFilePath, contains('/pdf_studio/workspace/'));
          expect(
            await File(file.internalFilePath).readAsBytes(),
            await source.readAsBytes(),
          );
          expect(await File(file.editStateJsonPath).exists(), isTrue);
          expect(
            JsonBox(Boxes.pdfStudioHistory).get(file.id)?['internal_file_path'],
            file.internalFilePath,
          );
        }
        await repository.delete(files.first.id);
        expect(await File(files.last.internalFilePath).exists(), isTrue);
      },
    );
    test(
      'Markdown and text exports keep their MIME extensions in the Workspace copy',
      () async {
        for (final ext in ['md', 'txt']) {
          final text = studioTextPages([
            'تعارف',
            'Chapter 2',
          ], markdown: ext == 'md');
          final file = await repository.saveGenerated(
            utf8.encode(text),
            'Revision.$ext',
            ext,
          );
          expect(file.displayName, 'Revision.$ext');
          expect(file.internalFilePath, endsWith('.$ext'));
          expect(await File(file.internalFilePath).readAsString(), text);
          expect(file.fileCategory, 'DOC');
        }
      },
    );
    test(
      'slide image exports preserve bytes and reject wrong formats',
      () async {
        final source = await File('test/fixtures/scan-page.png').readAsBytes();
        Uint8List decode(String ext, int pages) => decodeEditorOutput((
          extension: ext,
          pages: pages,
          data: base64Encode(source),
        ));
        expect(() => decode('webp', 1), throwsFormatException);
        expect(() => decode('jpg', 1), throwsFormatException);
        expect(() => decode('png', 2), throwsFormatException);
        final image = await repository.saveGenerated(
          decode('png', 1),
          'Slide.png',
          'png',
          pageCount: 1,
        );
        expect(image.displayName, 'Slide.png');
        expect(image.fileCategory, 'IMAGE_SCAN');
        expect(await File(image.internalFilePath).readAsBytes(), source);
      },
    );
    test('failed imports leave no registered or partial document', () async {
      final empty = await File('${folder.path}/empty.pdf').create();
      await expectLater(
        repository.importFile(empty.path),
        throwsA(isA<FileSystemException>()),
      );
      final wrong = await File(
        '${folder.path}/unsupported.bak',
      ).writeAsString('x');
      await expectLater(
        repository.importFile(wrong.path),
        throwsFormatException,
      );
      expect(container.read(pdfStudioHistoryProvider), isEmpty);
      expect(
        folder.listSync(recursive: true).where((f) => f.path.endsWith('.part')),
        isEmpty,
      );
    });
    test(
      'reopen, change, preview, duplicate and delete preserve editable data and copies',
      () async {
        for (final ext in ['npdoc', 'npslides']) {
          final kind = ext == 'npdoc' ? 'word' : 'slides';
          Uint8List model(String title) => utf8.encode(
            jsonEncode({
              'version': 1,
              'kind': kind,
              'assets': {},
              if (kind == 'word')
                'doc': {
                  'type': 'doc',
                  'content': [
                    {
                      'type': 'paragraph',
                      'content': [
                        {'type': 'text', 'text': title},
                      ],
                    },
                  ],
                },
              if (kind == 'slides')
                'slides': [
                  {'id': 'first', 'notes': title, 'objects': []},
                ],
            }),
          );
          final created = await repository.saveGenerated(
            model('before'),
            'My project',
            ext,
          );
          final updated = await repository.saveProject(
            created.id,
            model('after'),
            'Edited',
            1,
          );
          expect(updated.visibleTitle, 'Edited');
          expect(updated.isPresentation, kind == 'slides');
          expect(
            await File(updated.internalFilePath).readAsBytes(),
            model('after'),
          );
          final png = await File(
            'qa/workspace/workspace-light.png',
          ).readAsBytes();
          await repository.setProjectPreview(updated.id, png);
          final duplicate = await repository.duplicate(updated.id);
          expect(duplicate.id, isNot(updated.id));
          expect(await File(duplicate.thumbnailPath!).readAsBytes(), png);
          expect(
            await File(duplicate.internalFilePath).readAsBytes(),
            model('after'),
          );
          await repository.saveProject(updated.id, model('later'), 'Final', 2);
          await expectLater(
            replaceProjectFile(updated.internalFilePath, Uint8List(0)),
            throwsA(isA<FileSystemException>()),
          );
          expect(
            await File(updated.internalFilePath).readAsBytes(),
            model('later'),
          );
          expect(
            await File(duplicate.internalFilePath).readAsBytes(),
            model('after'),
          );
          container.dispose();
          await Hive.close();
          Hive.init(folder.path);
          await Hive.openBox<String>(Boxes.pdfStudioHistory);
          container = ProviderContainer();
          repository = container.read(pdfStudioHistoryProvider.notifier);
          final restored = container
              .read(pdfStudioHistoryProvider)
              .firstWhere((f) => f.id == created.id);
          expect(restored.visibleTitle, 'Final');
          expect(restored.pageCount, 2);
          expect(restored.thumbnailPath, isNotNull);
          await repository.delete(created.id);
          expect(await File(restored.internalFilePath).exists(), isFalse);
          expect(await File(restored.thumbnailPath!).exists(), isFalse);
          expect(await File(duplicate.internalFilePath).exists(), isTrue);
        }
      },
    );
  });
}
