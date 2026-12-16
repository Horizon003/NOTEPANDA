import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:hyzen_pharmd/core/widgets/glass_sheet.dart';
import '../../study_progress/document_study_scope.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/soft_pill_bar.dart';
import '../../../core/widgets/panda_icon.dart';
import '../data/annotation_history.dart';
import 'annotation_label.dart';
import '../data/pdf_studio_repository.dart';
import '../data/studio_file_item.dart';
import '../data/studio_pdf_engine.dart';

enum AnnotationStart { ink, highlight, text }

enum _MarkTool {
  select('Select', PandaMark.select),
  line('Line', PandaMark.line),
  arrow('Arrow', PandaMark.arrow),
  note('Note', PandaMark.note),
  ink('Draw', PandaMark.pen),
  highlight('Highlight', PandaMark.highlight),
  underline('Underline', PandaMark.underline),
  strike('Strikethrough', PandaMark.strike),
  rectangle('Rectangle', PandaMark.rectangle),
  circle('Circle', PandaMark.circle),
  text('Text', PandaMark.text),
  signature('Signature', PandaMark.signature);

  const _MarkTool(this.label, this.icon);
  final String label;
  final PandaMark icon;
}

class StudioAnnotationScreen extends ConsumerStatefulWidget {
  const StudioAnnotationScreen({
    super.key,
    required this.file,
    this.start = AnnotationStart.ink,
  });
  final AnnotationStart start;
  final StudioFileItem file;

  @override
  ConsumerState<StudioAnnotationScreen> createState() =>
      _StudioAnnotationScreenState();
}

class _StudioAnnotationScreenState
    extends ConsumerState<StudioAnnotationScreen> {
  Map<String, List<Map<String, dynamic>>> _all = {};
  ({Uint8List bytes, int width, int height})? _image;
  final _pending = <Offset>[];
  int _page = 1;
  int _total = 0;
  int _color = 0xFF6D35D4;
  double _stroke = 3;
  late _MarkTool _tool = _MarkTool.values.byName(widget.start.name);
  bool _working = true;
  int? _selected;
  Offset? _dragPoint;
  PageMarks? _beforeDrag;
  final _history = AnnotationHistory();

  void _modify(VoidCallback change) {
    setState(() {
      _history.remember(_page, _marks);
      change();
    });
    unawaited(_persist());
  }

  void _changeTool(_MarkTool tool) {
    setState(() {
      _tool = tool;
      _selected = null;
      _pending.clear();
      _dragPoint = null;
      _beforeDrag = null;
    });
  }

  void _restore(bool redo) {
    final page = _history.restore(_all, redo: redo);
    if (page == null) return;
    final switchPage = page != _page;
    setState(() {
      _page = page;
      _selected = null;
      _pending.clear();
      _dragPoint = null;
      _beforeDrag = null;
    });
    if (switchPage) unawaited(_showPage());
    unawaited(_persist());
  }

  void _changeColor(int value) {
    final index = _selected;
    if (index == null) {
      setState(() => _color = value);
      return;
    }
    if (_marks[index]['color'] == value) return;
    _modify(() {
      _color = value;
      _marks[index] = {..._marks[index], 'color': value};
    });
  }

  void _changeWidth(double value) {
    final index = _selected;
    if (index == null || _marks[index]['stroke'] == value) return;
    _modify(() => _marks[index] = {..._marks[index], 'stroke': value});
  }

  void _deleteSelected() {
    final index = _selected;
    if (index == null) return;
    _modify(() {
      _marks.removeAt(index);
      _selected = null;
    });
  }

  void _endDrag({bool cancelled = false}) {
    final before = _beforeDrag;
    _dragPoint = null;
    _beforeDrag = null;
    if (before == null) return;
    if (cancelled) {
      setState(() => _all['$_page'] = before);
    } else if (_selected != null &&
        !identical(before[_selected!], _marks[_selected!])) {
      setState(() => _history.remember(_page, before));
      unawaited(_persist());
    }
  }

  void _selectMark(Offset point, Size view) {
    _selected = null;
    for (var i = _marks.length - 1; i >= 0; i--) {
      final raw = _marks[i]['points'] as List? ?? const [];
      final points = [
        for (final p in raw)
          if (p is List && p.length == 2)
            Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      ];
      if (points.isEmpty) continue;
      final left =
          points.map((p) => p.dx).reduce((a, b) => a < b ? a : b) - .04;
      final top = points.map((p) => p.dy).reduce((a, b) => a < b ? a : b) - .04;
      final right =
          points.map((p) => p.dx).reduce((a, b) => a > b ? a : b) + .15;
      final bottom =
          points.map((p) => p.dy).reduce((a, b) => a > b ? a : b) + .05;
      final label = _marks[i]['text'] == null
          ? null
          : AnnotationLabel.layout(_marks[i], view);
      final hit =
          label?.bounds
              .inflate(10)
              .contains(
                Offset(point.dx * view.width, point.dy * view.height),
              ) ??
          Rect.fromLTRB(left, top, right, bottom).contains(point);
      label?.dispose();
      if (hit) {
        _selected = i;
        _stroke = (_marks[i]['stroke'] as num? ?? 3).toDouble().clamp(
          1.0,
          10.0,
        );
        _color = _marks[i]['color'] as int? ?? _color;
        break;
      }
    }
  }

  List<Map<String, dynamic>> get _marks => _all.putIfAbsent('$_page', () => []);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<dynamic>([
        StudioPdfEngine.pageCount(widget.file.internalFilePath),
        StudioPdfEngine.readAnnotations(widget.file.editStateJsonPath),
      ]);
      _all = results[1] as Map<String, List<Map<String, dynamic>>>;
      _total = results[0] as int;
      await _showPage();
    } catch (e) {
      if (mounted) {
        setState(() => _working = false);
        showHSnack(
          context,
          'Annotation editor could not open: $e',
          error: true,
        );
      }
    }
  }

  Future<void> _showPage() async {
    if (mounted) {
      setState(() {
        _working = true;
        _image = null;
      });
    }
    try {
      _selected = null;
      final result = await StudioPdfEngine.renderPage(
        widget.file.internalFilePath,
        _page - 1,
      );
      if (mounted) {
        setState(() {
          _image = (
            bytes: result.bytes,
            width: result.width,
            height: result.height,
          );
          _pending.clear();
          _working = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _working = false);
        showHSnack(context, 'Page could not render: $e', error: true);
      }
    }
  }

  Future<void> _save() async {
    await StudioPdfEngine.writeAnnotations(widget.file.editStateJsonPath, _all);
    await ref
        .read(pdfStudioHistoryProvider.notifier)
        .markEdited(widget.file.id);
  }

  Future<void> _persist() async {
    try {
      await _save();
    } catch (e) {
      if (mounted) {
        showHSnack(context, 'Could not save page edits: $e', error: true);
      }
    }
  }

  Offset _normalized(Offset point, Size size) => Offset(
    (point.dx / size.width).clamp(0.0, 1.0).toDouble(),
    (point.dy / size.height).clamp(0.0, 1.0).toDouble(),
  );

  void _finishStroke(Size view) {
    if (_pending.isEmpty) return;
    if (_marks.length >= 100) {
      setState(() => _pending.clear());
      showHSnack(context, 'This page has reached the edit limit.', error: true);
      return;
    }
    _modify(() {
      _marks.add({
        'tool': _tool.name,
        'points': [
          for (final point in _pending) [point.dx, point.dy],
        ],
        'color': _color,
        'stroke': _stroke,
        'viewWidth': view.width,
      });
      _pending.clear();
    });
  }

  Future<void> _placeText(Offset point, {int? editing, Size? view}) async {
    final controller = TextEditingController(
      text: editing == null ? '' : _marks[editing]['text'] as String?,
    );
    final value = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          editing != null
              ? 'Edit text'
              : _tool == _MarkTool.signature
              ? 'Typed signature'
              : 'Page text note',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 90,
          decoration: const InputDecoration(hintText: 'Write on this page'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, controller.text),
            child: Text(editing == null ? 'Place' : 'Apply'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (value == null || value.trim().isEmpty || !mounted) return;
    if (editing != null) {
      if (_marks[editing]['text'] != value.trim()) {
        _modify(
          () => _marks[editing] = {..._marks[editing], 'text': value.trim()},
        );
      }
      return;
    }
    if (_marks.length >= 100) {
      showHSnack(context, 'This page has reached the edit limit.', error: true);
      return;
    }
    _modify(
      () => _marks.add({
        'tool': _tool.name,
        'points': [
          [point.dx, point.dy],
        ],
        'color': _color,
        'stroke': _stroke,
        'text': value.trim(),
        if (view != null) 'viewWidth': view.width,
        if (view != null) 'viewHeight': view.height,
      }),
    );
  }

  Future<void> _export() async {
    setState(() => _working = true);
    try {
      await _save();
      final source = widget.file;
      final pages = [
        for (var index = 0; index < _total; index++)
          StudioPage(
            source.internalFilePath,
            index,
            annotations: [
              for (final mark
                  in _all['${index + 1}'] ?? const <Map<String, dynamic>>[])
                await AnnotationLabel.forExport(mark),
            ],
          ),
      ];
      final path = await StudioPdfEngine.compose(pages);
      final name = source.displayName.replaceFirst(
        RegExp(r'\.pdf$', caseSensitive: false),
        ' annotated.pdf',
      );
      final output = await ref
          .read(pdfStudioHistoryProvider.notifier)
          .saveToolResult(
            path,
            expectedPages: _total,
            originalFileName: name,
            sourceType: 'CREATED',
            operationBadge: 'EDITED',
          );
      if (mounted) {
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        router.push('/pdf-studio/viewer/${output.id}');
      }
    } catch (e) {
      if (mounted) {
        showHSnack(context, 'Could not export annotated PDF: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => DocumentStudyScope(
    ready: _image != null && !_working,
    child: _buildEditor(context),
  );

  Widget _buildEditor(BuildContext context) {
    const quickTools = [
      _MarkTool.select,
      _MarkTool.ink,
      _MarkTool.text,
      _MarkTool.signature,
    ];
    final quickToolIndex = quickTools.indexOf(_tool);
    final moreSelected = quickToolIndex < 0;
    final image = _image;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Annotate · ${widget.file.displayName}', maxLines: 1),
        actions: [
          IconButton(
            tooltip: 'Undo edit',
            onPressed: _working || !_history.canUndo
                ? null
                : () => _restore(false),
            icon: const PandaIcon(PandaMark.undo),
          ),
          IconButton(
            tooltip: 'Redo edit',
            onPressed: _working || !_history.canRedo
                ? null
                : () => _restore(true),
            icon: const PandaIcon(PandaMark.redo),
          ),
          IconButton(
            tooltip: 'Save edit layer',
            onPressed: _working
                ? null
                : () async {
                    try {
                      await _save();
                      if (context.mounted) showHSnack(context, 'Edits saved');
                    } catch (e) {
                      if (context.mounted) {
                        showHSnack(
                          context,
                          'Could not save edits: $e',
                          error: true,
                        );
                      }
                    }
                  },
            icon: const PandaIcon(PandaMark.save),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: SoftPillBar(
          expandSelected: true,
          selectedIndex: moreSelected ? quickTools.length : quickToolIndex,
          items: [
            for (final tool in quickTools)
              SoftPillItem(
                icon: PandaIcon(tool.icon),
                label: tool.label,
                onTap: () => _changeTool(tool),
                compactLabel: tool == _MarkTool.signature ? 'Sign' : null,
              ),
            SoftPillItem(
              icon: PandaIcon(moreSelected ? _tool.icon : PandaMark.more),
              shortLabel: moreSelected ? _tool.label : 'More',
              onTap: () => showGlassSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (sheet) => SafeArea(
                  child: SizedBox(
                    height: MediaQuery.sizeOf(sheet).height * .65,
                    child: ListView(
                      children: [
                        for (final tool in _MarkTool.values)
                          ListTile(
                            leading: PandaIcon(tool.icon),
                            title: Text(tool.label),
                            selected: tool == _tool,
                            onTap: () {
                              Navigator.pop(sheet);
                              _changeTool(tool);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              compactLabel: 'More',
              label: 'More edit tools',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_working) const LinearProgressIndicator(),
          if (_tool == _MarkTool.select &&
              _selected == null &&
              MediaQuery.sizeOf(context).height >= 540)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text('Tap a mark to edit it or drag it to move.'),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (_selected != null) ...[
                  IconButton(
                    tooltip: 'Delete selected mark',
                    onPressed: _deleteSelected,
                    icon: PandaIcon(
                      PandaMark.trash,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  if (_marks[_selected!]['text'] != null)
                    IconButton(
                      tooltip: 'Edit selected text',
                      onPressed: () =>
                          _placeText(Offset.zero, editing: _selected),
                      icon: const PandaIcon(PandaMark.text),
                    ),
                ],
                for (final color in [
                  0xFF6D35D4,
                  0xFFEF4978,
                  0xFF10886D,
                  0xFFE59A22,
                  0xFF18203B,
                ])
                  IconButton(
                    tooltip: switch (color) {
                      0xFF6D35D4 => 'Purple ink',
                      0xFFEF4978 => 'Pink ink',
                      0xFF10886D => 'Green ink',
                      0xFFE59A22 => 'Amber ink',
                      _ => 'Black ink',
                    },
                    onPressed: () => _changeColor(color),
                    icon: Icon(
                      _color == color ? Icons.circle : Icons.circle_outlined,
                      color: Color(color),
                    ),
                  ),
                const Text('Width'),
                SizedBox(
                  width: 100,
                  child: Slider(
                    value: _stroke,
                    min: 1,
                    max: 10,
                    semanticFormatterCallback: (v) =>
                        'Stroke width ${v.toStringAsFixed(1)}',
                    onChanged: (v) => setState(() => _stroke = v),
                    onChangeEnd: _changeWidth,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _working
                ? const Center(child: CircularProgressIndicator())
                : image == null
                ? Center(
                    child: TextButton(
                      onPressed: _total == 0 ? _load : _showPage,
                      child: const Text('Retry opening page'),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final width =
                          constraints.maxWidth <
                              constraints.maxHeight * image.width / image.height
                          ? constraints.maxWidth
                          : constraints.maxHeight * image.width / image.height;
                      final height = width * image.height / image.width;
                      final size = Size(width, height);
                      return Center(
                        child: SizedBox(
                          width: width,
                          height: height,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart:
                                (_tool == _MarkTool.text ||
                                    _tool == _MarkTool.signature ||
                                    _tool == _MarkTool.note)
                                ? null
                                : (d) {
                                    if (_tool == _MarkTool.select) {
                                      setState(() {
                                        _selectMark(
                                          _normalized(d.localPosition, size),
                                          size,
                                        );
                                        _beforeDrag = _selected == null
                                            ? null
                                            : List.of(_marks);
                                        _dragPoint = _normalized(
                                          d.localPosition,
                                          size,
                                        );
                                      });
                                      return;
                                    }
                                    setState(
                                      () => _pending
                                        ..clear()
                                        ..add(
                                          _normalized(d.localPosition, size),
                                        ),
                                    );
                                  },
                            onPanUpdate:
                                (_tool == _MarkTool.text ||
                                    _tool == _MarkTool.signature ||
                                    _tool == _MarkTool.note)
                                ? null
                                : (d) {
                                    final point = _normalized(
                                      d.localPosition,
                                      size,
                                    );
                                    if (_tool == _MarkTool.select) {
                                      if (_selected != null &&
                                          _dragPoint != null) {
                                        final delta = point - _dragPoint!;
                                        setState(() {
                                          _marks[_selected!] =
                                              translateAnnotation(
                                                _marks[_selected!],
                                                delta.dx,
                                                delta.dy,
                                              );
                                          _dragPoint = point;
                                        });
                                      }
                                      return;
                                    }
                                    setState(() {
                                      if (_tool == _MarkTool.rectangle ||
                                          _tool == _MarkTool.line ||
                                          _tool == _MarkTool.arrow ||
                                          _tool == _MarkTool.circle ||
                                          _tool == _MarkTool.underline ||
                                          _tool == _MarkTool.strike) {
                                        if (_pending.length == 1) {
                                          _pending.add(point);
                                        } else {
                                          _pending[1] = point;
                                        }
                                      } else if (_pending.length < 250 &&
                                          (_pending.isEmpty ||
                                              (point - _pending.last).distance >
                                                  .003)) {
                                        _pending.add(point);
                                      }
                                    });
                                  },
                            onPanCancel: () {
                              _endDrag(cancelled: true);
                              setState(() => _pending.clear());
                            },
                            onPanEnd: (_) {
                              if (_tool == _MarkTool.select) {
                                _endDrag();
                              } else {
                                _finishStroke(size);
                              }
                            },
                            onTapDown:
                                (_tool == _MarkTool.text ||
                                    _tool == _MarkTool.signature ||
                                    _tool == _MarkTool.note)
                                ? (details) => _placeText(
                                    _normalized(details.localPosition, size),
                                    view: size,
                                  )
                                : _tool == _MarkTool.select
                                ? (d) => setState(
                                    () => _selectMark(
                                      _normalized(d.localPosition, size),
                                      size,
                                    ),
                                  )
                                : null,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(image.bytes, fit: BoxFit.fill),
                                CustomPaint(
                                  painter: _MarksPainter(
                                    _selected == null
                                        ? _marks
                                        : [
                                            for (final (index, mark)
                                                in _marks.indexed)
                                              if (index == _selected)
                                                {...mark, 'stroke': _stroke}
                                              else
                                                mark,
                                          ],
                                    _pending,
                                    _tool,
                                    _color,
                                    _stroke,
                                    _selected,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous page',
                  onPressed: _working || _page <= 1
                      ? null
                      : () {
                          _page--;
                          _showPage();
                        },
                  icon: const Icon(Iconsax.arrow_left_2_copy),
                ),
                Expanded(
                  child: Text(
                    'Page $_page / $_total',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Next page',
                  onPressed: _working || _page >= _total
                      ? null
                      : () {
                          _page++;
                          _showPage();
                        },
                  icon: const Icon(Iconsax.arrow_right_3_copy),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _working || image == null ? null : _export,
                  icon: const PandaIcon(PandaMark.export, size: 20),
                  label: const Text('Export annotated PDF copy'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(
    this.marks,
    this.pending,
    this.tool,
    this.color,
    this.stroke,
    this.selected,
  );
  final int? selected;
  final List<Map<String, dynamic>> marks;
  final List<Offset> pending;
  final _MarkTool tool;
  final int color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, mark) in marks.indexed) {
      _draw(canvas, size, mark, active: selected == i);
    }
    if (pending.isNotEmpty) {
      _draw(canvas, size, {
        'tool': tool.name,
        'points': [
          for (final p in pending) [p.dx, p.dy],
        ],
        'color': color,
        'stroke': stroke,
      });
    }
  }

  void _draw(
    Canvas canvas,
    Size size,
    Map<String, dynamic> mark, {
    bool active = false,
  }) {
    final points = <Offset>[];
    for (final raw in mark['points'] as List? ?? const []) {
      if (raw is List && raw.length == 2 && raw[0] is num && raw[1] is num) {
        points.add(
          Offset(
            (raw[0] as num).toDouble() * size.width,
            (raw[1] as num).toDouble() * size.height,
          ),
        );
      }
    }
    if (points.isEmpty) return;
    if (mark['text'] != null) {
      final label = AnnotationLabel.layout(mark, size);
      if (active) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            label.bounds.inflate(3),
            const Radius.circular(5),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = const Color(0xff7451ce),
        );
      }
      label.paint(canvas);
      label.dispose();
      return;
    }
    if (active) {
      var bounds = Rect.fromPoints(points.first, points.first);
      for (final p in points.skip(1)) {
        bounds = bounds.expandToInclude(Rect.fromPoints(p, p));
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(bounds.inflate(5), const Radius.circular(5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xff7451ce),
      );
    }
    final type = mark['tool'] as String? ?? 'ink';
    final paint = Paint()
      ..color = Color(
        mark['color'] as int? ?? 0xFF6D35D4,
      ).withValues(alpha: type == 'highlight' ? .36 : 1)
      ..style = PaintingStyle.stroke
      ..strokeWidth =
          (mark['stroke'] as num? ?? 3).toDouble() *
          size.width /
          (mark['viewWidth'] as num? ?? size.width) *
          (type == 'highlight' ? 5 : 1)
      ..strokeCap = StrokeCap.round;
    final first = points.first;
    final last = points.last;
    if (type == 'rectangle' || type == 'circle') {
      final rect = Rect.fromPoints(first, last);
      if (type == 'rectangle') {
        canvas.drawRect(rect, paint);
      } else {
        canvas.drawOval(rect, paint);
      }
    } else {
      final path = Path()..moveTo(first.dx, first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, paint);
      if (type == 'arrow') {
        final angle = math.atan2(last.dy - first.dy, last.dx - first.dx);
        final head = math.max(10.0, paint.strokeWidth * 4);
        canvas.drawLine(
          last,
          last -
              Offset(math.cos(angle - .5) * head, math.sin(angle - .5) * head),
          paint,
        );
        canvas.drawLine(
          last,
          last -
              Offset(math.cos(angle + .5) * head, math.sin(angle + .5) * head),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarksPainter old) => true;
}
