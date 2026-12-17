part of 'office_import.dart';

/// Map WordprocessingML to the same block/inline model as a typed document.
/// The source is read-only. Automatic line breaks are left to the editor.
class _Word extends _Reader {
  _Word(super.file);
  static const _part = 'word/document.xml';
  final objects = <_Json>[];
  late final _WordFormatting _formatting = _WordFormatting(file, warnings);
  int _page = 0;
  bool _numbered = false;
  final _margins = <String, double>{
    for (final side in const ['top', 'right', 'bottom', 'left']) side: 76,
  };

  @override
  _Json read() {
    final root = file.xml(_part);
    final body = root.child('body');
    if (root.name.local != 'document' || body == null) throw _invalid;
    final sections = body.all('sectPr').toList();
    if (sections.length > 1) {
      warnings.add('The last section’s page settings apply to the whole copy.');
    }
    final section = sections.lastOrNull;
    final size = section?.child('pgSz');
    final landscape = size?.attr('orient') == 'landscape';
    final width = (size?.number(landscape ? 'h' : 'w', 11910) ?? 11910) / 15;
    final height = (size?.number(landscape ? 'w' : 'h', 16845) ?? 16845) / 15;
    final paper = switch ((width, height)) {
      (>= 810 && <= 825, >= 1048 && <= 1065) => 'Letter',
      (>= 810 && <= 825, >= 1334 && <= 1353) => 'Legal',
      (>= 550 && <= 570, >= 787 && <= 805) => 'A5',
      _ => 'A4',
    };
    if (paper == 'A4' &&
        ((width - 794).abs() > 4 || (height - 1123).abs() > 4)) {
      warnings.add('The original paper size was adjusted to A4.');
    }
    final margins = section?.child('pgMar');
    if (margins != null) {
      for (final side in _margins.keys.toList()) {
        final pixels = margins.number(side, 1140) / 15;
        _margins[side] = pixels.clamp(0, 192).toDouble();
        if (_margins[side] != pixels) {
          warnings.add(
            'Page margins outside the supported 0–50.8 mm range were adjusted.',
          );
        }
      }
      if (margins.number('gutter') != 0) {
        warnings.add('Binding gutters are not retained.');
      }
    }
    final header = _runningText(section, 'header');
    final footer = _runningText(section, 'footer');
    if (body.find('del') != null ||
        body.find('ins') != null ||
        body.find('commentRangeStart') != null ||
        body.find('footnoteReference') != null ||
        body.find('oMath') != null) {
      warnings.add(
        'Review history, comments, footnotes and equations are not retained.',
      );
    }
    final content = _blocks(body);
    if (content.isEmpty && objects.isEmpty) {
      throw const FormatException('No editable Word content was found.');
    }
    if (content.isEmpty || content.last['type'] == 'pageBreak') {
      content.add(paragraph());
    }
    return {
      'version': 1,
      'kind': 'word',
      'assets': file.assets,
      'objects': objects,
      'styles': _formatting.palette,
      'doc': {'type': 'doc', 'content': content},
      'page': {
        'size': paper,
        'margin': _margins['left'],
        'margins': _margins,
        'landscape': landscape,
        'background': _color(root.child('background')?.attr('color')) ?? _white,
        'header': header,
        'footer': footer,
        'numbers': _numbered,
      },
    };
  }

  String _runningText(XmlElement? section, String location) {
    final part = file.local(
      _part,
      section?.child('${location}Reference')?.rid,
      location,
    );
    if (part == null) return '';
    final xml = file.xml(part);
    _numbered |= xml
        .all('instrText')
        .any(
          (e) =>
              RegExp(r'\bPAGE\b', caseSensitive: false).hasMatch(e.innerText),
        );
    if (xml.find('drawing') != null || xml.all('p').length > 1) {
      warnings.add('Headers and footers use plain text.');
    }
    return xml.all('t').map((e) => e.innerText).join().trim();
  }

  List<_Json> _blocks(XmlElement parent, {bool nested = false}) {
    final result = <_Json>[];
    final lists = _WordListStack(warnings);
    void pageBreak() {
      if (nested) {
        warnings.add('Page breaks in text boxes and cells were omitted.');
        return;
      }
      lists.clear();
      result.add({'type': 'pageBreak'});
      _page++;
    }

    for (final child in parent.childElements) {
      if (child.name.local != 'p') lists.clear();
      switch (child.name.local) {
        case 'p':
          final props = child.child('pPr');
          if (props?.enabled('pageBreakBefore') == true) pageBreak();
          final styleId = props?.child('pStyle')?.valAttr;
          final style = styleId?.toLowerCase() ?? '';
          final level = style == 'title'
              ? 1
              : int.tryParse(
                  RegExp(r'^heading\s*([123])').firstMatch(style)?[1] ?? '',
                );
          final list = _formatting.numbering(props, styleId);
          final indent = props?.child('ind')?.number('left') ?? 0;
          final attrs = <String, dynamic>{
            ..._formatting.attributes(props, styleId, list: list != null),
            if (level != null) 'level': level,
            if (level != null)
              'role': style == 'title' ? 'title' : 'heading$level',
            if (style == 'subtitle') 'role': 'subtitle',
            if (indent > 0 && list == null)
              'indent': (indent / 15).clamp(0, 400),
          };
          var runs = <_Json>[];
          var addedBreak = false;
          void flush() {
            final p = <String, dynamic>{
              'type': level != null && list == null ? 'heading' : 'paragraph',
              'attrs': attrs,
              'content': runs,
            };
            if (list == null) {
              lists.clear();
              result.add(p);
            } else {
              lists.add(result, p, list);
            }
            runs = <_Json>[];
          }
          void collect(XmlElement container, [String? link]) {
            for (final element in container.childElements) {
              switch (element.name.local) {
                case 'r':
                  for (final item in element.childElements) {
                    switch (item.name.local) {
                      case 't':
                        if (item.innerText.isNotEmpty) {
                          runs.add(
                            _run(
                              item.innerText,
                              element.child('rPr'),
                              link,
                              styleId,
                            ),
                          );
                        }
                      case 'tab':
                        runs.add(text('\t'));
                      case 'br':
                      case 'cr':
                        if (item.attr('type') == 'page') {
                          if (runs.isNotEmpty) flush();
                          pageBreak();
                          addedBreak = true;
                        } else {
                          runs.add({'type': 'hardBreak'});
                        }
                      case 'drawing':
                        if (nested) {
                          warnings.add(
                            'Drawings inside text boxes or tables were omitted.',
                          );
                          continue;
                        }
                        final inline = _drawing(item);
                        if (inline != null) runs.add(inline);
                      case 'pict':
                      case 'object':
                        warnings.add(
                          'Legacy drawings and embedded objects were omitted.',
                        );
                    }
                  }
                case 'hyperlink':
                  collect(element, file.hyperlink(_part, element.rid));
                case 'ins':
                case 'sdt':
                case 'sdtContent':
                case 'smartTag':
                case 'fldSimple':
                  collect(element, link);
              }
            }
          }
          collect(child);
          if (runs.isEmpty && props?.child('pBdr')?.child('bottom') != null) {
            lists.clear();
            result.add({'type': 'horizontalRule'});
          } else if (runs.isNotEmpty || !addedBreak) {
            flush();
          }
        case 'tbl':
          if (nested) {
            warnings.add('Nested tables were converted to text.');
            result.add(
              paragraph([
                text(child.all('t').map((e) => e.innerText).join(' ')),
              ]),
            );
          } else {
            result.add(_table(child));
          }
        case 'sdt':
          final content = child.child('sdtContent');
          if (content != null) result.addAll(_blocks(content, nested: nested));
        case 'altChunk':
          warnings.add('Embedded documents were omitted.');
      }
      if (result.length > 18000 || _page > 500) throw _tooLarge;
    }
    return result;
  }

  _Json _run(String value, XmlElement? r, String? link, String? styleId) {
    bool flag(String name) => r?.child(name) != null
        ? r!.enabled(name)
        : _formatting.inheritedFlag(styleId, name);
    final highlight = r?.child('highlight')?.valAttr;
    const palette = {
      'yellow': '#ffff00',
      'cyan': '#00ffff',
      'magenta': '#ff00ff',
      'green': '#00ff00',
      'red': '#ff0000',
      'blue': '#0000ff',
    };
    return text(
      value,
      family: r?.child('rFonts')?.attr('ascii'),
      size: r?.child('sz') == null
          ? null
          : r!.child('sz')!.number('val') * 2 / 3,
      color: _color(r?.child('color')?.valAttr),
      highlight: _color(r?.child('shd')?.attr('fill')) ?? palette[highlight],
      bold: flag('b'),
      italic: flag('i'),
      underline: flag('u'),
      strike: flag('strike'),
      href: link,
      vertical: r?.child('vertAlign')?.valAttr,
    );
  }

  _Json _table(XmlElement node) {
    final rows = <_Json>[];
    final widths =
        node
            .child('tblGrid')
            ?.childrenNamed('gridCol')
            .map((col) => (col.number('w') / 15).round().clamp(15, 1600))
            .toList() ??
        <int>[];
    final merged = <int, _Json>{};
    int? expected;
    for (final row in node.childrenNamed('tr')) {
      final cells = <_Json>[];
      final tr = row.child('trPr');
      final height = (tr?.child('trHeight')?.number('val') ?? 0) / 15;
      int col = 0;
      for (final cell in row.childrenNamed('tc')) {
        final props = cell.child('tcPr');
        final span = (props?.child('gridSpan')?.number('val') ?? 1)
            .round()
            .clamp(1, 80);
        final vertical = props?.child('vMerge');
        if (vertical != null &&
            vertical.valAttr != 'restart' &&
            merged[col] != null) {
          final attrs = merged[col]!;
          attrs['rowspan'] = (attrs['rowspan'] as int) + 1;
          col += span;
          continue;
        }
        final fill = _color(props?.child('shd')?.attr('fill'));
        final border = _color(
          props?.child('tcBorders')?.child('top')?.attr('color'),
        );
        final attrs = <String, dynamic>{
          'colspan': span,
          'rowspan': 1,
          if (col + span <= widths.length)
            'colwidth': widths.sublist(col, col + span),
          if (fill != null) 'fill': fill,
          if (border != null) 'border': border,
          if (height > 0) 'height': height.clamp(8, 1200),
        };
        if (vertical == null) {
          merged.remove(col);
        } else {
          merged[col] = attrs;
        }
        final content = _blocks(cell, nested: true);
        cells.add({
          'type': tr?.enabled('tblHeader') == true
              ? 'tableHeader'
              : 'tableCell',
          'attrs': attrs,
          'content': content.isEmpty ? [paragraph()] : content,
        });
        col += span;
        if (col > 80) throw _tooLarge;
      }
      expected ??= col;
      if (col != expected || col == 0) {
        throw const FormatException(
          'This table has an unsupported cell layout.',
        );
      }
      rows.add({'type': 'tableRow', 'content': cells});
      if (rows.length > 1500) throw _tooLarge;
    }
    if (rows.isEmpty) throw _invalid;
    return {'type': 'table', 'content': rows};
  }

  _Json? _drawing(XmlElement node) {
    final inline = node.child('inline');
    final frame = inline ?? node.child('anchor');
    if (frame == null) {
      warnings.add('A drawing without a position was omitted.');
      return null;
    }
    final extent = frame.child('extent');
    final w = ((extent?.number('cx') ?? 952500) / 9525)
        .clamp(1, 3200)
        .toDouble();
    final h = ((extent?.number('cy') ?? 952500) / 9525)
        .clamp(1, 3200)
        .toDouble();
    final pic = frame.find('pic');
    final asset = pic == null ? null : picture(pic, _part);
    if (asset != null &&
        (inline != null || frame.child('wrapSquare') != null)) {
      return {
        'type': 'flowImage',
        'attrs': {
          'asset': asset,
          'width': w.round(),
          'height': h.round(),
          'wrap': inline != null
              ? 'inline'
              : frame.child('wrapSquare')?.attr('wrapText') == 'left'
              ? 'right'
              : 'left',
        },
      };
    }
    double offset(String direction) {
      final position = frame.child(direction);
      final raw =
          double.tryParse(position?.child('posOffset')?.innerText ?? '') ?? 0;
      return raw / 9525 +
          (position?.attr('relativeFrom') == 'page'
              ? 0
              : _margins[direction == 'positionH' ? 'left' : 'top']!);
    }

    final x = offset('positionH'), y = offset('positionV');
    final angle = (frame.find('xfrm')?.number('rot') ?? 0) / 60000;
    final box = frame.find('txbxContent');
    final style = frame.find('prstGeom')?.attr('prst');
    if (pic != null && asset == null) return null;
    final type = asset != null
        ? 'image'
        : box != null
        ? 'text'
        : 'shape';
    final obj = object(type, x, y, w, h, angle: angle)..['page'] = _page;
    if (asset != null) {
      obj.addAll({
        'asset': asset,
        'crop': crop(frame),
        'alt': frame.child('docPr')?.attr('descr') ?? 'Image',
      });
    } else if (box != null) {
      final textBlocks = _blocks(box, nested: true);
      obj.addAll({
        'family': 'Arial',
        'fontSize': 18,
        'color': _ink,
        'bold': false,
        'align': 'left',
        'lineHeight': 1.2,
        'doc': {
          'type': 'doc',
          'content': textBlocks.isEmpty ? [paragraph()] : textBlocks,
        },
      });
    } else {
      final visual = frame.find('spPr');
      final shape = _shapeKind(style);
      if (shape == null) {
        warnings.add('Unsupported Word drawing shapes were omitted.');
        return null;
      }
      obj.addAll({
        'style': shape,
        'fill':
            _color(visual?.child('solidFill')?.find('srgbClr')?.valAttr) ??
            _ink,
        'stroke': _color(visual?.child('ln')?.find('srgbClr')?.valAttr) ?? _ink,
        'strokeWidth': (visual?.child('ln')?.number('w') ?? 0) / 9525,
      });
    }
    objects.add(obj);
    return null;
  }
}
