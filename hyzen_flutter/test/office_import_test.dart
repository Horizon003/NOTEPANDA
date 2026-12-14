import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/office_import.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_file_item.dart';

Uint8List fixture(String name) =>
    File('qa/workspace/exports/$name').readAsBytesSync();

Map<String, dynamic> read(ImportedProject result) =>
    jsonDecode(utf8.decode(result.data)) as Map<String, dynamic>;

Uint8List replacePart(
  Uint8List bytes,
  String path,
  String Function(String) transform,
) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final existing = archive.findFile(path)!;
  final newData = utf8.encode(
    transform(utf8.decode(existing.content as List<int>)),
  );
  archive.addFile(ArchiveFile(path, newData.length, newData));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  test('DOCX imports preserve independent margins and warn on clamping', () {
    ImportedProject importWithMargin(int left) {
      final file = replacePart(
        fixture('report.docx'),
        'word/document.xml',
        (s) => s.replaceFirst(
          RegExp(r'<w:pgMar\b[^>]*?/>'),
          '<w:pgMar w:top="900" w:right="0" w:bottom="1280" w:left="$left" w:gutter="0"/>',
        ),
      );
      return importOfficeCopy((bytes: file, slides: false));
    }

    final result = importWithMargin(1800);
    expect(result.warnings, isEmpty);
    expect(read(result)['page']['margins'], {
      'top': 60.0,
      'right': 0.0,
      'bottom': 1280 / 15,
      'left': 120.0,
    });
    final large = importWithMargin(3600);
    expect(large.warnings, contains(contains('margin')));
    expect(read(large)['page']['margins']['left'], 192.0);
  });

  for (final independent in [true, false]) {
    final name = independent ? 'outline' : 'styled';
    test('Named paragraph styles and multilevel numbering from $name.docx', () {
      final content = importOfficeCopy((
        bytes: fixture('$name.docx'),
        slides: false,
      ));
      final project = read(content);
      final style = (project['styles'] as List).single;
      final blocks = project['doc']['content'] as List;
      expect(style['font'], 'Georgia');
      expect(style['name'], independent ? 'Reference note' : 'Study prompt');
      expect(blocks.first['attrs']['role'], style['role']);
      final list = blocks[1];
      expect(list['type'], 'orderedList');
      expect(list['attrs']['start'], independent ? 4 : 1);
      expect(list['content'], hasLength(2));
      final nested = list['content'][0]['content'][1];
      expect(nested['type'], independent ? 'bulletList' : 'orderedList');
      expect(nested['content'], hasLength(2));
      expect((list['content'] as List).last['content'], hasLength(1));
      if (!independent) {
        for (final mark in [
          'superscript',
          'subscript',
          'strike',
          'https://example.org/study',
        ]) {
          expect(blocks.toString(), contains(mark));
        }
      }
    });
  }

  test('PowerPoint reopens effects on the referenced chart only', () {
    final input = fixture('effects.pptx');
    final result = importOfficeCopy((bytes: input, slides: true));
    final objects = read(result)['slides'].first['objects'] as List;
    expect(objects.map((o) => o['type']), ['image', 'table', 'chart']);
    for (final other in objects.take(2)) {
      expect(other['exit'], isNull);
      expect(other['entrance'], isNull);
    }
    expect(objects.last['entrance'], 'rise');
    expect(objects.last['exit'], 'fade');
    expect(result.warnings.where((s) => s.contains('effects')), isEmpty);
    final changed = replacePart(
      input,
      'ppt/slides/slide1.xml',
      (xml) => xml.replaceFirst('presetID="42"', 'presetID="27"'),
    );
    final limited = importOfficeCopy((bytes: changed, slides: true));
    expect(limited.warnings.any((s) => s.contains('effects')), isTrue);
    final chart = read(limited)['slides'].first['objects'].last;
    expect(chart['entrance'], isNull);
    expect(chart['exit'], 'fade');
  });
  test('Office input and native project types stay distinct', () {
    StudioFileItem example(String ext) => StudioFileItem(
      id: 'test',
      originalFileName: 'a.$ext',
      displayName: 'a.$ext',
      internalFilePath: '/a.$ext',
      editStateJsonPath: '/a.state',
      sourceType: 'IMPORTED',
      fileCategory: 'OFFICE',
      fileSizeBytes: 10,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    expect(example('docx').isEditableOffice, isTrue);
    expect(example('PPTX').isOfficePresentation, isTrue);
    expect(example('pptx').isProject, isFalse);
    expect(example('npdoc').isProject, isTrue);
    expect(example('npslides').isEditableOffice, isFalse);
    expect(example('doc').isEditableOffice, isFalse);
    expect(example('pptx.zip').isEditableOffice, isFalse);
  });

  test('DOCX headings and editable table content survive the import', () {
    final input = fixture('report.docx');
    final before = Uint8List.fromList(input);
    final result = importOfficeCopy((bytes: input, slides: false));
    expect(input, before);
    final model = read(result);
    expect(model['kind'], 'word');
    final blocks = model['doc']['content'] as List;
    final title = blocks.firstWhere((e) => e['type'] == 'heading');
    expect(title['attrs']['role'], 'title');
    expect(title['content'][0]['text'], 'Community pharmacy access');
    expect(title['content'][0]['marks'].toString(), contains('color'));
    final table = blocks.firstWhere((e) => e['type'] == 'table');
    expect(table['content'].length, greaterThan(1));
    expect(model['page']['size'], 'A4');
  });

  test('PPTX items remain editable, including charts and images', () {
    final result = importOfficeCopy((
      bytes: fixture('startup.pptx'),
      slides: true,
    ));
    final deck = read(result);
    expect(deck['kind'], 'slides');
    expect(deck['ratio'], '16:9');
    expect(result.pages, 10);
    final slides = deck['slides'] as List;
    expect(slides.first['bg'], isNot('#ffffff'));
    final all = slides.expand((s) => s['objects'] as List).toList();
    expect(
      all.map((o) => o['type']),
      containsAll(['text', 'image', 'shape', 'chart', 'table']),
    );
    expect(
      all.firstWhere((o) => o['type'] == 'chart')['values'].length,
      greaterThan(2),
    );
    for (final o in all.where((o) => o['type'] == 'image')) {
      expect(deck['assets'][o['asset']], startsWith('data:image/'));
    }
  });

  test(
    'Slide order follows presentation relationships, not the part names',
    () {
      final original = fixture('startup.pptx');
      final newDeck = replacePart(original, 'ppt/presentation.xml', (text) {
        final pattern = RegExp(r'<p:sldId\s+[^>]+/>');
        final ids = pattern.allMatches(text).map((m) => m.group(0)!).toList();
        expect(ids, hasLength(10));
        return text.replaceAllMapped(pattern, (_) => ids.removeLast());
      });
      final before = read(importOfficeCopy((bytes: original, slides: true)));
      final after = read(importOfficeCopy((bytes: newDeck, slides: true)));
      final first = after['slides'][0];
      expect(first['bg'], before['slides'][9]['bg']);
      expect(jsonEncode(first), isNot(contains('A desk for every learner')));
      expect(
        jsonEncode(after['slides'][9]),
        contains('A desk for every learner'),
      );
    },
  );

  test('Unrepresentable content is reported before the copy is saved', () {
    final source = replacePart(
      fixture('report.docx'),
      'word/document.xml',
      (text) => text.replaceFirst(
        '<w:body>',
        '<w:body><w:commentRangeStart w:id="2"/>',
      ),
    );
    final result = importOfficeCopy((bytes: source, slides: false));
    expect(result.warnings.join(), contains('comments'));
  });

  test('Truncated, mismatched and invalid packages cannot become projects', () {
    for (final bytes in [
      Uint8List(20),
      fixture('startup.pptx'),
      fixture('report.docx').sublist(0, 130),
      replacePart(
        fixture('report.docx'),
        'word/document.xml',
        (_) => '<!DOCTYPE body><body/>',
      ),
      replacePart(
        fixture('report.docx'),
        'word/document.xml',
        (_) => '<w:document/>',
      ),
    ]) {
      expect(
        () => importOfficeCopy((bytes: bytes, slides: false)),
        throwsFormatException,
      );
    }
  });
}
