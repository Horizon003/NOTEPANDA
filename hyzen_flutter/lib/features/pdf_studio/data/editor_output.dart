import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

typedef EditorOutput = ({String data, String extension, int pages});

/// Validate all markup before registering an export. A valid presentation.xml
/// alone says nothing about whether an Office reader can load its slide parts.
/// This is deliberately run via compute() outside the UI isolate.
Uint8List decodeEditorOutput(EditorOutput input) {
  if (input.pages < 1) throw const FormatException('Empty document.');
  final bytes = base64Decode(input.data);
  if (bytes.isEmpty || bytes.length > 250 * 1024 * 1024) {
    throw const FormatException('Export must be between 1 byte and 250 MB.');
  }
  if (input.extension == 'pdf') {
    if (!latin1.decode(bytes.take(5).toList()).startsWith('%PDF-') ||
        !latin1
            .decode(
              bytes.sublist(bytes.length > 1024 ? bytes.length - 1024 : 0),
            )
            .contains('%%EOF')) {
      throw const FormatException('PDF creation failed.');
    }
    return bytes;
  }
  final word = input.extension == 'docx';
  if (!word && input.extension != 'pptx') {
    throw const FormatException('Unknown document type.');
  }
  const invalid = FormatException(
    'Office file validation failed. Your project is still saved.',
  );
  try {
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    final expected = word ? 'word/document.xml' : 'ppt/presentation.xml';
    final slidePath = RegExp(r'^ppt/slides/slide([1-9]\d*)\.xml$');
    final slides = <int>{};
    final names = <String>{};
    final ids = <String>{};
    final targets = <String, String>{};
    int markupBytes = 0;
    for (final file in archive.files) {
      final name = file.name;
      if (!file.isFile) continue;
      if (!names.add(name)) throw invalid;
      if (!name.endsWith('.xml') && !name.endsWith('.rels')) continue;
      markupBytes += file.size;
      if (markupBytes > 96 * 1024 * 1024) throw invalid;
      final markup = utf8.decode(file.content as List<int>);
      if (markup.indexOf('<?xml ', 1) >= 0 || markup.contains('<!DOCTYPE')) {
        throw invalid;
      }
      final root = XmlDocument.parse(markup).rootElement;
      if (name == '[Content_Types].xml' && root.name.local != 'Types') {
        throw invalid;
      }
      if (name.endsWith('.rels') && root.name.local != 'Relationships') {
        throw invalid;
      }
      if (name == expected) {
        if (root.name.local != (word ? 'document' : 'presentation')) {
          throw invalid;
        }
        if (word) {
          if (!root.childElements.any((e) => e.name.local == 'body')) {
            throw invalid;
          }
        } else {
          for (final element in root.descendants.whereType<XmlElement>().where(
            (e) => e.name.local == 'sldId',
          )) {
            final id = element.getAttribute('r:id');
            if (id == null || !ids.add(id)) throw invalid;
          }
        }
      }
      if (name == 'ppt/_rels/presentation.xml.rels') {
        for (final rel in root.childElements) {
          if (rel.getAttribute('Type')?.endsWith('/slide') == true) {
            final key = rel.getAttribute('Id'),
                target = rel.getAttribute('Target');
            if (key == null || target == null || targets.containsKey(key)) {
              throw invalid;
            }
            targets[key] = target;
          }
        }
      }
      final match = slidePath.firstMatch(name);
      if (match != null) {
        if (root.name.local != 'sld' ||
            !root.descendants.whereType<XmlElement>().any(
              (e) => e.name.local == 'spTree',
            )) {
          throw invalid;
        }
        slides.add(int.parse(match[1]!));
      }
    }
    if (!names.containsAll({expected, '[Content_Types].xml', '_rels/.rels'})) {
      throw invalid;
    }
    if (!word) {
      if (slides.length != input.pages ||
          ids.length != input.pages ||
          targets.length != input.pages) {
        throw invalid;
      }
      final orderedTargets = ids.map((id) => targets[id]).toList();
      for (var i = 1; i <= input.pages; i++) {
        if (!slides.contains(i) ||
            orderedTargets[i - 1] != 'slides/slide$i.xml') {
          throw invalid;
        }
      }
    }
    return bytes;
  } catch (_) {
    throw invalid;
  }
}
