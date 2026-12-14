import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

part 'office_import_word.dart';
part 'office_import_styles.dart';
part 'office_import_slides.dart';

typedef OfficeSource = ({Uint8List bytes, bool slides});
typedef ImportedProject = ({Uint8List data, List<String> warnings, int pages});

/// Import is always a separate project. It never writes to the source package
/// and never requests data from an external relationship. Call via compute().
ImportedProject importOfficeCopy(OfficeSource source) {
  try {
    final file = _Package(source.bytes);
    final reader = source.slides ? _Slides(file) : _Word(file);
    final model = reader.read();
    final bytes = utf8.encode(jsonEncode(model));
    if (bytes.length > 64 * 1024 * 1024) {
      throw const FormatException(
        'This project needs more than 64 MB. Try a smaller file.',
      );
    }
    return (
      data: bytes,
      warnings: reader.warnings.toList(),
      pages: source.slides ? (model['slides'] as List).length : 0,
    );
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException(
      'Could not read this Office file. The original is unchanged.',
    );
  }
}

typedef _Json = Map<String, dynamic>;
typedef _Link = ({String type, String target, bool external});

const _invalid = FormatException('Incomplete or unsupported Office document.');
const _tooLarge = FormatException(
  'This Office file is too large or complex for local editing.',
);
const _ink = '#242431';
const _white = '#ffffff';

extension _Xml on XmlElement {
  XmlElement? child(String name) =>
      childElements.where((e) => e.name.local == name).firstOrNull;
  Iterable<XmlElement> childrenNamed(String name) =>
      childElements.where((e) => e.name.local == name);
  Iterable<XmlElement> all(String name) =>
      descendants.whereType<XmlElement>().where((e) => e.name.local == name);
  XmlElement? find(String name) => all(name).firstOrNull;
  String? attr(String key) =>
      attributes.where((a) => a.name.local == key).firstOrNull?.value;
  String? get rid => attributes
      .where((a) => a.name.local == 'id' && a.name.prefix != null)
      .firstOrNull
      ?.value;
  double number(String key, [double fallback = 0]) {
    final n = double.tryParse(attr(key) ?? '');
    return n != null && n.isFinite ? n : fallback;
  }

  String? get valAttr => attr('val');
  bool enabled(String prop) {
    final flag = child(prop);
    return flag != null &&
        !const {'0', 'false', 'off', 'none'}.contains(flag.valAttr);
  }
}

class _Package {
  _Package(Uint8List bytes) {
    if (bytes.length > 50 * 1024 * 1024) throw _tooLarge;
    final zip = ZipDecoder().decodeBytes(bytes);
    var expanded = 0;
    if (zip.files.length > 3000) throw _tooLarge;
    for (final part in zip.files.where((e) => e.isFile)) {
      expanded += part.size;
      if (part.size < 0 || expanded > 100 * 1024 * 1024) throw _tooLarge;
      if (parts.containsKey(part.name)) throw _invalid;
      parts[part.name] = part;
    }
    if (!parts.containsKey('[Content_Types].xml') ||
        !parts.containsKey('_rels/.rels')) {
      throw _invalid;
    }
  }
  final parts = <String, ArchiveFile>{};
  final _relationships = <String, Map<String, _Link>>{};
  final _images = <String, String>{};
  final assets = <String, String>{};
  int _totalImages = 0;
  int _count = 0;
  String id() => 'part-${++_count}';
  List<int> data(String path, int maxBytes) {
    final entry = parts[path];
    if (entry == null) throw _invalid;
    if (entry.size > maxBytes) throw _tooLarge;
    final bytes = entry.content as List<int>;
    if (bytes.length != entry.size ||
        entry.crc32 != null && getCrc32(bytes) != entry.crc32) {
      throw _invalid;
    }
    return bytes;
  }

  XmlElement xml(String path) {
    final raw = utf8.decode(data(path, 12 * 1024 * 1024));
    if (raw.contains('<!DOCTYPE') || raw.contains('<!ENTITY')) throw _invalid;
    return XmlDocument.parse(raw).rootElement;
  }

  Map<String, _Link> relationships(String path) =>
      _relationships.putIfAbsent(path, () {
        final at = path.lastIndexOf('/') + 1;
        final rels = '${path.substring(0, at)}_rels/${path.substring(at)}.rels';
        final result = <String, _Link>{};
        if (!parts.containsKey(rels)) return result;
        for (final link in xml(rels).childrenNamed('Relationship')) {
          final target = link.attr('Target');
          final key = link.attr('Id');
          if (key == null || target == null || result.containsKey(key)) {
            throw _invalid;
          }
          final external = link.attr('TargetMode') == 'External';
          final uri = Uri.parse('/$path').resolve(target);
          if (!external && (uri.hasScheme || uri.hasAuthority)) continue;
          result[key] = (
            type: link.attr('Type')?.split('/').last ?? '',
            target: external ? target : uri.pathSegments.join('/'),
            external: external,
          );
        }
        return result;
      });
  String? local(String path, String? key, String type) {
    final link = relationships(path)[key];
    return link != null &&
            !link.external &&
            link.type == type &&
            parts.containsKey(link.target)
        ? link.target
        : null;
  }

  String? hyperlink(String path, String? key) {
    final link = relationships(path)[key];
    if (link == null || link.type != 'hyperlink' || !link.external) return null;
    final target = link.target;
    return target.length <= 2000 &&
            RegExp(
              r'^(https?://[^/\s]+|mailto:[^\s]+@[^\s]+)',
              caseSensitive: false,
            ).hasMatch(target)
        ? target
        : null;
  }

  String? image(String path, String? key) {
    final file = local(path, key, 'image');
    if (file == null) return null;
    if (_images[file] != null) return _images[file];
    final dataBytes = data(file, 12 * 1024 * 1024);
    if (dataBytes.length < 16) return null;
    String? kind;
    if (dataBytes[0] == 137 &&
        dataBytes[1] == 80 &&
        dataBytes[2] == 78 &&
        dataBytes[3] == 71) {
      kind = 'png';
    } else if (dataBytes[0] == 255 &&
        dataBytes[1] == 216 &&
        dataBytes[2] == 255) {
      kind = 'jpeg';
    }
    if (kind == null) return null;
    _totalImages += dataBytes.length;
    if (_totalImages > 42 * 1024 * 1024) throw _tooLarge;
    final name = id();
    _images[file] = name;
    assets[name] = 'data:image/$kind;base64,${base64Encode(dataBytes)}';
    return name;
  }
}

String? _color(String? hex) =>
    hex != null && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex) ? '#$hex' : null;
String _family(String? name) {
  const supported = [
    'Arial',
    'Times New Roman',
    'Courier New',
    'Georgia',
    'Outfit',
    'Poppins',
  ];
  for (final family in supported) {
    if (name?.toLowerCase() == family.toLowerCase()) return family;
  }
  return 'Arial';
}

String _alignment(String? value) => switch (value) {
  'center' || 'ctr' => 'center',
  'right' || 'r' || 'end' => 'right',
  'both' || 'just' || 'justify' => 'justify',
  _ => 'left',
};

abstract class _Reader {
  _Reader(this.file);
  final _Package file;
  final warnings = <String>{};
  int _elements = 0;
  _Json read();
  _Json object(
    String type,
    double x,
    double y,
    double w,
    double h, {
    double angle = 0,
  }) {
    if (++_elements > 4000) throw _tooLarge;
    return {
      'id': file.id(),
      'type': type,
      'x': x.clamp(-10000, 10000),
      'y': y.clamp(-10000, 10000),
      'w': w.clamp(1, 10000),
      'h': h.clamp(1, 10000),
      'angle': angle % 360,
      'opacity': 1,
      'lock': type == 'image',
    };
  }

  String? picture(XmlElement node, String part) {
    final image = file.image(part, node.find('blip')?.attr('embed'));
    if (image == null) {
      warnings.add('Linked or unsupported images were omitted.');
    }
    return image;
  }

  List<double> crop(XmlElement node) {
    final src = node.find('srcRect');
    double side(String name) =>
        ((src?.number(name) ?? 0) / 100000).clamp(0.0, 1.0);
    final x = side('l'),
        y = side('t'),
        w = 1 - x - side('r'),
        h = 1 - y - side('b');
    if (w < .01 || h < .01) return [0, 0, 1, 1];
    return [x, y, w, h];
  }

  _Json text(
    String text, {
    String? family,
    double? size,
    String? color,
    String? highlight,
    bool bold = false,
    bool italic = false,
    bool underline = false,
    bool strike = false,
    String? href,
    String? vertical,
  }) {
    final style = {
      if (family != null) 'fontFamily': _family(family),
      if (size != null)
        'fontSize': '${size.clamp(4, 350).toStringAsFixed(2)}px',
      if (color != null) 'color': color,
    };
    return {
      'type': 'text',
      'text': text,
      'marks': [
        if (style.isNotEmpty) {'type': 'textStyle', 'attrs': style},
        if (bold) {'type': 'bold'},
        if (italic) {'type': 'italic'},
        if (underline) {'type': 'underline'},
        if (strike) {'type': 'strike'},
        if (vertical == 'superscript' || vertical == 'subscript')
          {'type': vertical},
        if (highlight != null)
          {
            'type': 'highlight',
            'attrs': {'color': highlight},
          },
        if (href != null)
          {
            'type': 'link',
            'attrs': {'href': href},
          },
      ],
    };
  }

  _Json paragraph([List<_Json> children = const []]) => {
    'type': 'paragraph',
    'content': children,
  };
}

String? _shapeKind(String? kind) => switch (kind) {
  'rect' => 'rect',
  'ellipse' => 'ellipse',
  'roundRect' => 'round',
  'line' || 'straightConnector1' => 'line',
  'rightArrow' => 'arrow',
  'heart' => 'heart',
  'star5' => 'star',
  'diamond' => 'diamond',
  _ => null,
};
