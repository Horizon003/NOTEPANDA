part of 'office_import.dart';

/// Resolve the actual presentation relationship order. Slide filenames need
/// not be consecutive or agree with the order a presenter sees.
class _Slides extends _Reader {
  _Slides(super.file);
  static const _part = 'ppt/presentation.xml';
  String _slidePath = '';
  late double _scale;
  late double _height;
  final scheme = <String, String>{'tx1': _ink, 'bg1': _white};
  final _placeholders = <String, XmlElement>{};
  final _masterPositions = <String, XmlElement>{};
  final _placeholderTypes = <String, String>{};
  String? _masterPath, _layoutPath;
  XmlElement? _master, _layout;
  final _animationTargets = <String, _Json>{};

  @override
  _Json read() {
    final main = file.xml(_part);
    final size = main.child('sldSz');
    final w = size?.number('cx') ?? 0, h = size?.number('cy') ?? 0;
    final ratio = w / h;
    if (w <= 0 || h <= 0) throw _invalid;
    final shape = (ratio - 16 / 9).abs() < .018
        ? '16:9'
        : (ratio - 4 / 3).abs() < .018
        ? '4:3'
        : (ratio - 1).abs() < .012
        ? '1:1'
        : null;
    if (shape == null) {
      throw const FormatException(
        'Editable copies currently support 16∶9, 4∶3 and square slides.',
      );
    }
    _scale = 1280 / w;
    _height = shape == '1:1'
        ? 1280
        : shape == '4:3'
        ? 960
        : 720;
    if (file.parts.containsKey('ppt/theme/theme1.xml')) {
      final colors = file.xml('ppt/theme/theme1.xml').find('clrScheme');
      if (colors != null) {
        for (final swatch in colors.childElements) {
          final value = _color(
            swatch.child('srgbClr')?.valAttr ??
                swatch.child('sysClr')?.attr('lastClr'),
          );
          if (value != null) scheme[swatch.name.local] = value;
        }
        scheme['tx1'] = scheme['dk1'] ?? _ink;
        scheme['bg1'] = scheme['lt1'] ?? _white;
      }
    }
    final ids = main.child('sldIdLst')?.childrenNamed('sldId').toList();
    if (ids == null || ids.isEmpty) throw _invalid;
    if (ids.length > 250) throw _tooLarge;
    final slides = <_Json>[];
    for (final id in ids) {
      final path = file.local(_part, id.rid, 'slide');
      if (path == null) throw _invalid;
      _slidePath = path;
      slides.add(_slide());
    }
    return {
      'version': 1,
      'kind': 'slides',
      'ratio': shape,
      'theme': 0,
      'assets': file.assets,
      'slides': slides,
    };
  }

  String? _fill(XmlElement? node) {
    final fill = node?.child('solidFill') ?? node;
    return _color(fill?.child('srgbClr')?.valAttr) ??
        scheme[fill?.child('schemeClr')?.valAttr];
  }

  String? _related(String type, [String? from]) {
    final relationship = file
        .relationships(from ?? _slidePath)
        .values
        .where((e) => !e.external && e.type == type)
        .firstOrNull;
    return file.parts.containsKey(relationship?.target)
        ? relationship?.target
        : null;
  }

  // A slide placeholder inherits from the layout by index. A layout in
  // turn inherits from the master by placeholder type, not its file name
  // or z-order. Retain at most one parsed layout and master at a time.
  String _masterType(String type) => switch (type) {
    'ctrTitle' => 'title',
    'obj' ||
    'subTitle' ||
    'chart' ||
    'tbl' ||
    'pic' ||
    'media' ||
    'clipArt' ||
    'dgm' => 'body',
    _ => type,
  };
  String _placeholderId(XmlElement ph) => ph.attr('idx') ?? '0';
  void _readPlaceholders() {
    final path = _related('slideLayout');
    if (path == _layoutPath) return;
    _layoutPath = path;
    _layout = path == null ? null : file.xml(path);
    _placeholders.clear();
    _placeholderTypes.clear();
    final master = path == null ? null : _related('slideMaster', path);
    if (master != _masterPath) {
      _masterPath = master;
      _master = master == null ? null : file.xml(master);
      _masterPositions.clear();
      if (_master != null) {
        for (final shape in _master!.all('sp')) {
          final ph = shape.find('ph');
          final transform = shape.child('spPr')?.child('xfrm');
          if (ph == null || transform == null) continue;
          final type = _masterType(ph.attr('type') ?? 'obj');
          _masterPositions.putIfAbsent(type, () => transform);
        }
      }
    }
    if (_layout == null) return;
    for (final shape in _layout!.all('sp')) {
      final ph = shape.find('ph');
      if (ph == null) continue;
      final id = _placeholderId(ph), type = ph.attr('type') ?? 'obj';
      _placeholderTypes[id] = type;
      final transform = shape.child('spPr')?.child('xfrm');
      if (transform != null) _placeholders[id] = transform;
    }
  }

  ({XmlElement? element, String part}) _background(XmlElement slide) {
    for (final (body, part) in [
      (slide, _slidePath),
      (_layout?.child('cSld'), _layoutPath),
      (_master?.child('cSld'), _masterPath),
    ]) {
      final bg = body?.child('bg');
      if (bg != null && part != null) {
        return (element: bg.child('bgPr') ?? bg.child('bgRef'), part: part);
      }
    }
    return (element: null, part: _slidePath);
  }

  _Json _slide() {
    final root = file.xml(_slidePath);
    final body = root.child('cSld'), tree = body?.child('spTree');
    if (root.name.local != 'sld' || body == null || tree == null) {
      throw _invalid;
    }
    _readPlaceholders();
    final source = _background(body);
    final bg = source.element;
    final background = bg?.find('blip') == null
        ? null
        : picture(bg!, source.part);
    final trans = root
        .child('transition')
        ?.childElements
        .firstOrNull
        ?.name
        .local;
    final supported = ['fade', 'push'].contains(trans);
    if (trans != null && !supported) {
      warnings.add('Some presentation effects were omitted.');
    }
    final items = <_Json>[];
    _animationTargets.clear();
    _objects(tree, items, (sx: _scale, sy: _scale, x: 0.0, y: 0.0));
    final timing = root.child('timing');
    if (timing != null) _readEffects(timing);
    if (items.isEmpty && tree.find('t') != null) {
      throw const FormatException(
        'One slide has no supported editable elements.',
      );
    }
    final notesPath = _related('notesSlide');
    final notes = <String>[];
    if (notesPath != null) {
      for (final shape in file.xml(notesPath).all('sp')) {
        final ph = shape.find('ph');
        if (ph != null && ph.attr('type') != 'body') continue;
        for (final p in shape.all('p')) {
          final line = p.all('t').map((r) => r.innerText).join();
          if (line.isNotEmpty) notes.add(line);
        }
      }
    }
    return {
      'id': file.id(),
      'bg': _fill(bg) ?? _white,
      if (background != null) 'image': background,
      'layout': 'Imported',
      'notes': notes.join('\n'),
      'transition': supported ? trans : 'none',
      'objects': items,
    };
  }

  /// Keep supported whole-object PowerPoint effects. A timing target is the
  /// drawing's non-visual shape ID, which is scoped to the current slide.
  void _readEffects(XmlElement timing) {
    var matched = 0;
    const omitted = 'Some presentation effects were omitted.';
    for (final time in timing.all('cTn')) {
      final kind = time.attr('presetClass');
      if (kind == null) continue;
      final id = time.attr('presetID');
      final incoming = kind == 'entr';
      final rise = incoming && id == '42';
      final actions = time.child('childTnLst');
      final effect = actions?.child('animEffect');
      final target = effect?.find('spTgt');
      final object = _animationTargets[target?.attr('spid')];
      if (object == null ||
          (!incoming && kind != 'exit') ||
          (id != '10' && !rise) ||
          target?.childElements.isNotEmpty == true ||
          effect?.attr('filter') != 'fade' ||
          effect?.attr('transition') != (incoming ? 'in' : 'out') ||
          (rise &&
              actions?.child('anim')?.find('attrName')?.innerText != 'ppt_y')) {
        warnings.add(omitted);
        continue;
      }
      final key = incoming ? 'entrance' : 'exit';
      if (object.containsKey(key)) warnings.add(omitted);
      object[key] = rise ? 'rise' : 'fade';
      matched++;
    }
    if (matched == 0 ||
        matched != timing.all('animEffect').length ||
        [
          'animMotion',
          'animRot',
          'animClr',
          'animScale',
          'audio',
          'video',
        ].any((key) => timing.find(key) != null)) {
      warnings.add(omitted);
    }
  }

  void _objects(
    XmlElement parent,
    List<_Json> items,
    ({double sx, double sy, double x, double y}) frame, {
    String? group,
    int depth = 0,
  }) {
    if (depth > 12) throw _tooLarge;
    for (final node in parent.childElements) {
      final tag = node.name.local;
      if (['nvGrpSpPr', 'grpSpPr', 'extLst'].contains(tag)) continue;
      if (!['sp', 'pic', 'cxnSp', 'graphicFrame', 'grpSp'].contains(tag)) {
        warnings.add('Some embedded media or drawings were omitted.');
        continue;
      }
      final props = node.child(tag == 'grpSp' ? 'grpSpPr' : 'spPr');
      final ph = node.find('ph');
      final id = ph == null ? null : _placeholderId(ph);
      final type = ph?.attr('type') ?? _placeholderTypes[id] ?? 'obj';
      final local = node.child('xfrm') ?? props?.child('xfrm');
      final layout = _placeholders[id];
      final master = ph == null ? null : _masterPositions[_masterType(type)];
      final transform = local ?? layout ?? master;
      XmlElement? inherited(String name) =>
          local?.child(name) ?? layout?.child(name) ?? master?.child(name);
      final origin = inherited('off'), extent = inherited('ext');
      final title = _masterType(type) == 'title';
      if (origin == null || extent == null) {
        if (tag != 'sp' || node.child('txBody')?.find('t') == null) {
          warnings.add('Objects missing position information were omitted.');
          continue;
        }
        warnings.add('Some slide placeholders use approximate positions.');
      }
      final x = origin == null ? 72.0 : frame.x + origin.number('x') * frame.sx;
      final y = origin == null
          ? (title ? 60.0 : _height * .3)
          : frame.y + origin.number('y') * frame.sy;
      final w = extent == null ? 1136.0 : extent.number('cx') * frame.sx;
      final h = extent == null
          ? (title ? 130.0 : _height * .6)
          : extent.number('cy') * frame.sy;
      final angle = (transform?.number('rot') ?? 0) / 60000;
      if (tag == 'grpSp') {
        final size = transform?.child('chExt'), pos = transform?.child('chOff');
        final cw = size?.number('cx') ?? 0, ch = size?.number('cy') ?? 0;
        final sx = cw > 0 ? w / cw : frame.sx, sy = ch > 0 ? h / ch : frame.sy;
        if (depth > 0 || angle != 0) {
          warnings.add('Nested or rotated groups were simplified.');
        }
        _objects(
          node,
          items,
          (
            sx: sx,
            sy: sy,
            x: x - (pos?.number('x') ?? 0) * sx,
            y: y - (pos?.number('y') ?? 0) * sy,
          ),
          group: group ?? file.id(),
          depth: depth + 1,
        );
        continue;
      }
      _Json add(String type) {
        final item = object(type, x, y, w, h, angle: angle);
        if (group != null) item['group'] = group;
        final shapeId = node.find('cNvPr')?.attr('id');
        if (shapeId != null) _animationTargets[shapeId] = item;
        items.add(item);
        return item;
      }

      if (tag == 'pic') {
        final asset = picture(node, _slidePath);
        if (asset == null) continue;
        final alpha = node.find('alphaModFix')?.number('amt', 100000) ?? 100000;
        add('image').addAll({
          'asset': asset,
          'crop': crop(node),
          'opacity': (alpha / 100000).clamp(0, 1),
          'alt': node.find('cNvPr')?.attr('descr') ?? 'Image',
        });
        continue;
      }
      if (tag == 'graphicFrame') {
        final table = node.find('tbl'), chart = node.find('chart');
        if (table != null) {
          final rows = table
              .childrenNamed('tr')
              .map(
                (tr) => tr
                    .childrenNamed('tc')
                    .map(
                      (tc) => tc
                          .all('p')
                          .map((p) => p.all('t').map((t) => t.innerText).join())
                          .join('\n'),
                    )
                    .toList(),
              )
              .toList();
          if (rows.isEmpty ||
              rows[0].isEmpty ||
              rows.any((row) => row.length != rows[0].length)) {
            throw _invalid;
          }
          if (rows.length > 100 || rows[0].length > 30) throw _tooLarge;
          final color = _fill(table.find('tcPr')) ?? '#352850';
          add('table').addAll({
            'header': color,
            'fill': _white,
            'border': '#d6d3e2',
            'fontSize': 24,
            'rows': rows,
          });
        } else if (chart != null) {
          final data = _chart(chart);
          if (data != null) add('chart').addAll(data);
        } else {
          warnings.add('SmartArt and unsupported media were omitted.');
        }
        continue;
      }
      final body = node.child('txBody');
      final hasText = body?.find('t') != null;
      final line = props?.child('ln');
      final fill = _fill(props);
      final shape = _shapeKind(
        props?.child('prstGeom')?.attr('prst') ??
            (tag == 'cxnSp' ? 'line' : 'rect'),
      );
      final border = _fill(line);
      if (shape != null && (!hasText || fill != null || border != null)) {
        final rule = shape == 'line';
        final arrow =
            rule && line?.child('tailEnd')?.attr('type') == 'triangle';
        if (!rule &&
            fill == null &&
            border == null &&
            props?.child('noFill') != null) {
          if (!hasText) continue;
        } else {
          final alpha =
              props?.child('solidFill')?.find('alpha')?.number('val', 100000) ??
              100000;
          add('shape').addAll({
            'style': arrow ? 'arrow' : shape,
            'fill': rule ? (border ?? _ink) : (fill ?? _white),
            'stroke': border ?? _ink,
            'strokeWidth': border != null || rule
                ? (line?.number('w', 19050) ?? 19050) * frame.sx
                : 0,
            'opacity': (alpha / 100000).clamp(0, 1),
          });
        }
      } else if (shape == null) {
        warnings.add('Unsupported shapes were omitted.');
      }
      if (hasText) _textBox(add('text'), body!, title);
    }
  }

  _Json? _chart(XmlElement chart) {
    final path = file.local(_slidePath, chart.rid, 'chart');
    final data = path == null ? null : file.xml(path);
    final series = data?.find('barChart')?.childrenNamed('ser').toList() ?? [];
    if (series.length == 1) {
      final first = series.single;
      List<String> values(String name) {
        final points = first.child(name)?.all('pt').toList() ?? [];
        points.sort((a, b) => a.number('idx').compareTo(b.number('idx')));
        return points.map((e) => e.child('v')?.innerText ?? '').toList();
      }

      final names = values('cat');
      final amounts = values('val').map(double.tryParse).toList();
      if (names.isNotEmpty &&
          amounts.length == names.length &&
          amounts.every((n) => n != null && n.isFinite && n >= 0)) {
        return {
          'labels': names,
          'values': amounts,
          'style': 'bar',
          'fill': _fill(first.child('spPr')) ?? '#594090',
        };
      }
    }
    warnings.add(
      'Only single-series column charts with nonnegative values are imported.',
    );
    return null;
  }

  void _textBox(_Json item, XmlElement body, bool title) {
    final first = body.find('rPr') ?? body.find('defRPr');
    final initial = title ? 54.0 : 28.0;
    final size = ((first?.number('sz', initial * 75) ?? initial * 75) / 75)
        .clamp(4.0, 350.0);
    final color = _fill(first) ?? _ink;
    final font = _family(first?.child('latin')?.attr('typeface'));
    final blocks = <_Json>[];
    for (final p in body.childrenNamed('p')) {
      final props = p.child('pPr');
      final spacing = props?.child('lnSpc');
      final exact = spacing?.child('spcPts')?.number('val');
      final fraction = spacing?.child('spcPct')?.number('val');
      final runs = <_Json>[];
      for (final run in p.childElements) {
        if (run.name.local == 'br') {
          runs.add({'type': 'hardBreak'});
          continue;
        }
        final value = run.child('t')?.innerText;
        if (value == null || value.isEmpty) continue;
        final r = run.child('rPr') ?? props?.child('defRPr');
        final family = _family(r?.child('latin')?.attr('typeface') ?? font);
        final runColor = _fill(r) ?? color;
        final runSize = (r?.number('sz', size * 75) ?? size * 75) / 75;
        final shift = r?.number('baseline') ?? 0;
        runs.add(
          text(
            value,
            family: family == font ? null : family,
            size: (size - runSize).abs() < .05 ? null : runSize,
            color: runColor == color ? null : runColor,
            highlight: _fill(r?.child('highlight')),
            bold:
                ['true', '1'].contains(r?.attr('b')) ||
                title && r?.attr('b') == null,
            italic: ['true', '1'].contains(r?.attr('i')),
            strike: ['sngStrike', 'dblStrike'].contains(r?.attr('strike')),
            underline: r?.attr('u') != null && r?.attr('u') != 'none',
            href: file.hyperlink(_slidePath, r?.child('hlinkClick')?.rid),
            vertical: shift > 0
                ? 'superscript'
                : shift < 0
                ? 'subscript'
                : null,
          ),
        );
      }
      final block = paragraph(runs)
        ..['attrs'] = {
          'textAlign': _alignment(props?.attr('algn')),
          if (exact != null || fraction != null)
            'spacing': (exact != null ? exact / 75 / size : fraction! / 100000)
                .clamp(.75, 5),
          'before':
              (props?.child('spcBef')?.child('spcPts')?.number('val') ?? 0) /
              75,
          'after':
              (props?.child('spcAft')?.child('spcPts')?.number('val') ?? 0) /
              75,
        };
      final list = props?.child('buAutoNum') != null
          ? 'orderedList'
          : props?.child('buChar') != null
          ? 'bulletList'
          : null;
      if (list == null) {
        blocks.add(block);
      } else {
        if (blocks.isEmpty || blocks.last['type'] != list) {
          blocks.add({'type': list, 'content': <_Json>[]});
        }
        (blocks.last['content'] as List).add({
          'type': 'listItem',
          'content': [block],
        });
      }
    }
    item.addAll({
      'fontSize': size,
      'family': font,
      'bold': false,
      'color': color,
      'align': 'left',
      'lineHeight': 1.2,
      'doc': {
        'type': 'doc',
        'content': blocks.isEmpty ? [paragraph()] : blocks,
      },
    });
  }
}
