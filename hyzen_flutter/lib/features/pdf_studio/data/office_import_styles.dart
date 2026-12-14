part of 'office_import.dart';

typedef _ListDefinition = ({String kind, int start});
typedef _NumberedParagraph = ({String id, int level, _ListDefinition format});

/// Word stores numbering and styles outside the document body. Read only the
/// safe, supported properties and map them to the editor's typed attributes.
class _WordFormatting {
  _WordFormatting(_Package file, this.warnings) {
    if (file.parts.containsKey('word/styles.xml')) {
      for (final entry in file.xml('word/styles.xml').childrenNamed('style')) {
        final key = entry.attr('styleId');
        if (key == null || entry.attr('type') != 'paragraph') continue;
        _styles[key] = entry;
        if (entry.attr('default') == '1') _default = key;
      }
    }
    if (file.parts.containsKey('word/numbering.xml')) {
      _readLists(file.xml('word/numbering.xml'));
    }
    if (file.parts.containsKey('docProps/core.xml')) {
      // The Note Panda writer compensates for the font metrics used by
      // Word's automatic line spacing. Avoid compounding that on re-import.
      final creator = file.xml('docProps/core.xml').child('creator')?.innerText;
      if (creator == 'Note Panda') _lineScale = 215;
    }
  }
  final Set<String> warnings;
  final _styles = <String, XmlElement>{};
  final _cache = <String, List<XmlElement>>{};
  final _registered = <String, _Json>{};
  final _numbers = <String, Map<int, _ListDefinition>>{};
  String? _default;
  double _lineScale = 240;
  List<_Json> get palette => _registered.values.toList();

  List<XmlElement> _chain(String? key) {
    if (key == null || !_styles.containsKey(key)) return const [];
    return _cache.putIfAbsent(key, () {
      // Cap traversal even when a source contains cycles.
      final items = <XmlElement>[];
      final seen = <String>{};
      String? id = key;
      while (id != null && _styles.containsKey(id)) {
        if (items.length == 32 || !seen.add(id)) {
          warnings.add('Some inherited styles were simplified.');
          break;
        }
        final item = _styles[id]!;
        items.add(item);
        id = item.child('basedOn')?.valAttr;
      }
      return items;
    });
  }

  void _readLists(XmlElement root) {
    final formats = <String, Map<int, _ListDefinition>>{};
    _ListDefinition entry(XmlElement level) {
      final value = level.child('numFmt')?.valAttr;
      return (
        kind: value == 'bullet' ? 'bulletList' : 'orderedList',
        start: (level.child('start')?.number('val', 1) ?? 1).toInt().clamp(
          1,
          999999,
        ),
      );
    }

    for (final a in root.childrenNamed('abstractNum')) {
      formats[a.attr('abstractNumId') ?? ''] = {
        for (final level in a.childrenNamed('lvl'))
          level.number('ilvl').toInt().clamp(0, 8): entry(level),
      };
    }
    for (final n in root.childrenNamed('num')) {
      final levels = {...?formats[n.child('abstractNumId')?.valAttr]};
      for (final override in n.childrenNamed('lvlOverride')) {
        final i = override.number('ilvl').toInt();
        if (i < 0 || i > 8) continue;
        final replacement = override.child('lvl');
        if (replacement != null) levels[i] = entry(replacement);
        final start = override.child('startOverride');
        if (start != null && levels[i] != null) {
          levels[i] = (
            kind: levels[i]!.kind,
            start: start.number('val', 1).toInt().clamp(1, 999999),
          );
        }
      }
      _numbers[n.attr('numId') ?? ''] = levels;
    }
  }

  _NumberedParagraph? numbering(XmlElement? properties, String? id) {
    final inherited = _chain(
      id ?? _default,
    ).map((s) => s.child('pPr')?.child('numPr')).nonNulls;
    final definitions = [
      if (properties?.child('numPr') case final n?) n,
      ...inherited,
    ];
    final key = definitions
        .map((e) => e.child('numId')?.valAttr)
        .nonNulls
        .firstOrNull;
    if (key == null || key == '0') return null;
    final level =
        definitions
            .map((e) => e.child('ilvl')?.number('val'))
            .nonNulls
            .firstOrNull
            ?.toInt() ??
        0;
    final levels = _numbers[key];
    final format = levels?[level] ?? levels?[0];
    if (format == null) {
      warnings.add('An unknown list format was converted to bullets.');
    }
    return (
      id: key,
      level: level,
      format: format ?? (kind: 'bulletList', start: 1),
    );
  }

  _Json _paragraph(XmlElement? p) {
    final space = p?.child('spacing');
    final line = space?.attr('line');
    return {
      if (p?.child('jc') case final style?)
        'textAlign': _alignment(style.valAttr),
      if (space?.attr('after') != null)
        'after': (space!.number('after') / 15).clamp(0, 240),
      if (space?.attr('before') != null)
        'before': (space!.number('before') / 15).clamp(0, 240),
      if (line != null && (space?.attr('lineRule') ?? 'auto') == 'auto')
        'spacing': (space!.number('line') / _lineScale).clamp(.75, 5),
    };
  }

  _Json attributes(XmlElement? p, String? key, {required bool list}) {
    final chain = _chain(key ?? _default);
    final style = <String, dynamic>{};
    for (final entry in chain.reversed) {
      final r = entry.child('rPr');
      style.addAll({
        ..._paragraph(entry.child('pPr')),
        if (r?.child('rFonts')?.attr('ascii') case final family?)
          'font': _family(family),
        if (r?.child('sz') case final size?)
          'size': (size.number('val') * 2 / 3).clamp(4, 350),
        if (_color(r?.child('color')?.valAttr) case final color?) 'ink': color,
      });
    }
    final declared = _styles[key];
    if (!list &&
        key != null &&
        declared != null &&
        (key.startsWith('custom') ||
            const {'1', 'true'}.contains(declared.attr('customStyle')))) {
      final name = declared.child('name')?.valAttr?.trim();
      if (name != null &&
          name.isNotEmpty &&
          (_registered.length < 128 || _registered.containsKey(key))) {
        final item = _registered.putIfAbsent(
          key,
          () => {
            'name': String.fromCharCodes(name.runes.take(60)),
            'role': 'customImport${_registered.length + 1}',
            'font': 'Arial',
            'size': 16,
            'ink': _ink,
            'spacing': 1.35,
            'after': 12,
            ...style,
          },
        );
        style['role'] = item['role'];
      } else {
        warnings.add(
          'Some paragraph styles were converted to direct formatting.',
        );
      }
    }
    return {...style, ..._paragraph(p)};
  }

  bool inheritedFlag(String? key, String prop) {
    for (final style in _chain(key ?? _default)) {
      final r = style.child('rPr');
      if (r?.child(prop) != null) return r!.enabled(prop);
    }
    return false;
  }
}

/// Consecutive Word paragraphs identify a list by numId and depth. A nested
/// list belongs to the preceding item, not the outer paragraph collection.
class _WordListStack {
  _WordListStack(this.warnings);
  final Set<String> warnings;
  final _levels = <({String id, String kind, List<_Json> items})>[];
  void clear() => _levels.clear();

  void add(List<_Json> result, _Json paragraph, _NumberedParagraph entry) {
    final depth = entry.level.clamp(0, _levels.length.clamp(0, 8));
    if (depth != entry.level) {
      warnings.add('Missing parent list levels were closed up.');
    }
    final format = entry.format;
    if (_levels.length > depth) {
      final current = _levels[depth];
      final same = current.id == entry.id && current.kind == format.kind;
      _levels.length = depth + (same ? 1 : 0);
    }
    if (_levels.length == depth) {
      final items = <_Json>[];
      final list = <String, dynamic>{
        'type': format.kind,
        if (format.kind == 'orderedList') 'attrs': {'start': format.start},
        'content': items,
      };
      if (depth == 0) {
        result.add(list);
      } else {
        final parent = _levels.last.items.last;
        (parent['content'] as List).add(list);
      }
      _levels.add((id: entry.id, kind: format.kind, items: items));
    }
    _levels.last.items.add({
      'type': 'listItem',
      'content': <_Json>[paragraph],
    });
  }
}
