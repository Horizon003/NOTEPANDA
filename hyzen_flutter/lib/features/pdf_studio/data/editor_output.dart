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
  if (const {'jpg', 'png', 'webp'}.contains(input.extension)) {
    if (input.pages != 1 || bytes.length < 24) {
      throw const FormatException('Invalid slide image.');
    }
    final data = ByteData.sublistView(bytes);
    final valid = switch (input.extension) {
      'jpg' =>
        data.getUint16(0) == 0xffd8 &&
            data.getUint16(bytes.length - 2) == 0xffd9,
      'png' =>
        data.getUint32(0) == 0x89504e47 &&
            data.getUint32(4) == 0x0d0a1a0a &&
            data.getUint32(bytes.length - 8) == 0x49454e44,
      _ =>
        data.getUint32(0) == 0x52494646 &&
            data.getUint32(8) == 0x57454250 &&
            data.getUint32(4, Endian.little) + 8 == bytes.length,
    };
    if (!valid) throw const FormatException('Invalid slide image.');
    return bytes;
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
  if (input.extension == 'doc' || input.extension == 'ppt') {
    _checkOffice97(bytes, input.extension == 'doc');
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

// Verify the compact stream layout emitted by the offline writer.
// This is not a parser for untrusted third-party Office files.
void _checkOffice97(Uint8List bytes, bool word) {
  const bad = FormatException('The Office 97 export could not be verified.');
  final data = ByteData.sublistView(bytes);
  int number(int at) => data.getUint32(at, Endian.little);
  if (bytes.length < 5120 ||
      bytes.length % 512 != 0 ||
      number(0) != 0xe011cfd0 ||
      number(4) != 0xe11ab1a1 ||
      number(48) != 0 ||
      number(44) < 1 ||
      number(44) > 109) {
    throw bad;
  }
  int stream(int index, String name) {
    final at = 512 + 128 * index;
    if (bytes[at + 66] != 2 || bytes[at + 64] != 2 * (name.length + 1)) {
      throw bad;
    }
    for (var j = 0; j < name.length; j++) {
      if (data.getUint16(at + j * 2, Endian.little) != name.codeUnitAt(j)) {
        throw bad;
      }
    }
    final len = number(at + 120);
    final start = len < 4096
        ? (1 + number(628)) * 512
        : (1 + number(at + 116)) * 512;
    if (len < 8 ||
        start < 1024 ||
        start + len > number(76) * 512 + 512 ||
        start + len > bytes.length) {
      throw bad;
    }
    return start;
  }

  final aux = stream(1, word ? '1Table' : 'Current User');
  final main = stream(2, word ? 'WordDocument' : 'PowerPoint Document');
  if (!word && bytes[960] != 0) {
    stream(3, 'Pictures');
  }
  if (word) {
    if (data.getUint16(main, Endian.little) != 0xa5ec ||
        main + 80 > bytes.length ||
        number(main + 28) != 2048 + number(main + 76) * 2 ||
        number(main + 28) > number(888)) {
      throw bad;
    }
  } else {
    if (aux + 20 > bytes.length ||
        data.getUint16(main + 2, Endian.little) != 1000) {
      throw bad;
    }
    final edit = main + number(aux + 16);
    if (edit + 36 > bytes.length ||
        data.getUint16(edit + 2, Endian.little) != 4085) {
      throw bad;
    }
  }
}
