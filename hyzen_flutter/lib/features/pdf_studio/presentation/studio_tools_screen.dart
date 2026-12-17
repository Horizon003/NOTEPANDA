import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:hyzen_pharmd/core/widgets/glass_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/media_upload.dart';
import '../../../core/widgets/common.dart';
import '../data/pdf_studio_repository.dart';
import '../data/studio_file_item.dart';
import '../data/studio_pdf_engine.dart';
import 'studio_page_thumbnail.dart';
import 'page_grid.dart';

import '../../../core/widgets/panda_icon.dart';
import '../data/page_plan.dart';
import 'office_ui.dart';
import 'workspace_picker.dart';
import 'project_editor_screen.dart';
import 'pdf_crop.dart';

enum StudioTool {
  open,
  merge,
  split,
  extract,
  organize,
  images,
  document,
  rotate,
  delete,
  crop,
  reorder,
}

class StudioToolsScreen extends ConsumerStatefulWidget {
  const StudioToolsScreen({
    super.key,
    required this.tool,
    this.initialFile,
    this.files = const [],
  });
  final StudioTool tool;
  final StudioFileItem? initialFile;
  final List<StudioFileItem> files;

  @override
  ConsumerState<StudioToolsScreen> createState() => _StudioToolsScreenState();
}

class _StudioToolsScreenState extends ConsumerState<StudioToolsScreen> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  final _range = TextEditingController();
  final _sources = <PageSource>[];
  final _pages = <StudioPage>[];
  final _selected = <int>{};
  bool _busy = false;
  String? _rangeError;

  bool get _images => widget.tool == StudioTool.images;
  bool get _merge => widget.tool == StudioTool.merge;
  bool get _organize => widget.tool == StudioTool.organize;
  bool get _split => widget.tool == StudioTool.split;
  bool get _extract => widget.tool == StudioTool.extract;
  bool get _document => widget.tool == StudioTool.document;
  bool get _batch =>
      _organize ||
      widget.tool == StudioTool.crop ||
      widget.tool == StudioTool.rotate ||
      widget.tool == StudioTool.delete;

  String get _heading => switch (widget.tool) {
    StudioTool.open => 'Open a file',
    StudioTool.merge => 'Merge PDFs',
    StudioTool.images => 'Images to PDF',
    StudioTool.document => 'Document writer',
    StudioTool.split => 'Split PDF',
    StudioTool.extract => 'Extract pages',
    StudioTool.organize => 'Organize pages',
    StudioTool.reorder => 'Reorder pages',
    StudioTool.rotate => 'Rotate pages',
    StudioTool.crop => 'Crop pages',
    StudioTool.delete => 'Delete pages',
  };

  @override
  void initState() {
    super.initState();
    final files = [
      if (widget.initialFile != null) widget.initialFile!,
      ...widget.files,
    ];
    if (files.isNotEmpty) {
      _title.text = files.first.displayName.replaceFirst(
        RegExp(r'\.[^.]+$'),
        ' copy',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _work(() => _add(files));
      });
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _range.dispose();
    super.dispose();
  }

  Future<void> _work(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        showHSnack(
          context,
          e is FormatException
              ? e.message
              : 'Could not process this file. Check that it opens and is not locked.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    final files = await pickWorkspaceInputs(
      context,
      ref,
      kind: _images
          ? StudioInput.image
          : widget.tool == StudioTool.open || _document
          ? StudioInput.any
          : StudioInput.pdf,
      multiple: _merge || _images,
    );
    if (mounted && files.isNotEmpty) await _work(() => _add(files));
  }

  Future<void> _add(List<StudioFileItem> files) async {
    if (widget.tool == StudioTool.open) {
      final first = files.first;
      if (first.isProject) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ProjectEditorScreen(
              slides: first.isPresentation,
              project: first,
            ),
          ),
        );
      } else {
        _openSaved(first.id);
      }
      return;
    }
    if (_document) {
      final text = await StudioPdfEngine.readText(files.first.internalFilePath);
      if (mounted) setState(() => _text.text = text);
      return;
    }
    final sources = <PageSource>[];
    var count = (_merge || _images) ? _pages.length : 0;
    for (final file in files) {
      final path = file.internalFilePath;
      if (!(_images ? StudioInput.image : StudioInput.pdf).accepts(path)) {
        throw const FormatException('Choose compatible documents.');
      }
      final length = _images ? 1 : await StudioPdfEngine.pageCount(path);
      if (length < 1) {
        throw const FormatException('This PDF contains no pages.');
      }
      count += length;
      if (_images && count > 30) {
        throw const FormatException('Choose up to 30 images per PDF.');
      }
      if (count > 150) {
        throw const FormatException('Select up to 150 pages per operation.');
      }
      sources.add(PageSource(PickedStudioFile(file.displayName, path), length));
    }
    if (mounted) {
      setState(() {
        if (!_merge && !_images) _sources.clear();
        _sources.addAll(sources);
        _rebuildOrder();
      });
    }
  }

  void _rebuildOrder() {
    _pages
      ..clear()
      ..addAll(_sources.expand((s) => s.pages));
    _selected.clear();
    _range.clear();
    _rangeError = null;
  }

  void _movePage(int from, int to) => setState(() {
    final selectedIds = {for (final i in _selected) _pages[i].id};
    final page = _pages.removeAt(from);
    _pages.insert(to, page);
    _selected
      ..clear()
      ..addAll([
        for (var i = 0; i < _pages.length; i++)
          if (selectedIds.contains(_pages[i].id)) i,
      ]);
  });

  void _rangeChanged(String input) => setState(() {
    _selected.clear();
    _rangeError = null;
    if (input.trim().isEmpty) return;
    try {
      _selected.addAll(splitPageGroups(input, _pages.length).expand((g) => g));
    } on FormatException catch (e) {
      _rangeError = e.message;
    }
  });

  List<List<int>> get _groups => _range.text.trim().isNotEmpty
      ? splitPageGroups(_range.text, _pages.length)
      : [
          for (final i in _selected.toList()..sort()) [i],
        ];

  void _toggle(int i) => setState(() {
    _range.clear();
    _rangeError = null;
    if (!_selected.add(i)) _selected.remove(i);
  });

  void _remove(Set<int> indices) {
    if (indices.length >= _pages.length) {
      showHSnack(context, 'Keep at least one page.', error: true);
      return;
    }
    setState(() {
      for (final i in indices.toList()..sort((a, b) => b.compareTo(a))) {
        _pages.removeAt(i);
      }
      _selected.clear();
    });
  }

  Future<void> _crop(Set<int> indices) => _work(() async {
    final bounds = await cropStudioPage(context, _pages[indices.first]);
    if (mounted && bounds != null) {
      setState(() {
        for (final index in indices) {
          _pages[index] = _pages[index].cropped(bounds);
        }
        _selected.clear();
      });
    }
  });

  void _rotate(Set<int> indices) => setState(() {
    for (final i in indices) {
      _pages[i] = _pages[i].rotate();
    }
    _selected.clear();
  });
  Future<void> _finish(
    String path,
    String name,
    String badge, {
    int? expectedPages,
  }) async {
    final pdf = name.toLowerCase().endsWith('.pdf');
    final item = await ref
        .read(pdfStudioHistoryProvider.notifier)
        .saveToolResult(
          path,
          originalFileName: name,
          sourceType: badge,
          operationBadge: badge,
          expectedPages: expectedPages,
        );
    if (!mounted) return;
    final destination = await showGlassSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Iconsax.tick_circle_copy),
              title: Text('Saved: ${item.displayName}'),
              subtitle: const Text('Copy saved to Workspace'),
            ),
            ListTile(
              leading: const Icon(Iconsax.document_download_copy),
              title: const Text('Save As on device'),
              onTap: () => Navigator.pop(c, 'device'),
            ),
            ListTile(
              leading: const Icon(Iconsax.share_copy),
              title: const Text('Share file'),
              onTap: () => Navigator.pop(c, 'share'),
            ),
            ListTile(
              leading: const Icon(Iconsax.book_1_copy),
              title: const Text('Open file'),
              onTap: () => Navigator.pop(c, 'open'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (destination == 'device') {
      await MediaUpload.exportDocument(
        item.internalFilePath,
        item.displayName,
        pdf ? 'application/pdf' : 'text/plain',
      );
    }
    if (destination == 'share') {
      await MediaUpload.shareDocument(
        item.internalFilePath,
        item.displayName,
        pdf ? 'application/pdf' : 'text/plain',
      );
    }
    if (!mounted) return;
    if (destination == 'open') {
      _openSaved(item.id);
    } else {
      Navigator.pop(context);
    }
  }

  void _openSaved(String id) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push('/pdf-studio/viewer/$id');
  }

  Future<void> _saveGroups(String name) async {
    final groups = _groups;
    if (groups.length == 1) {
      await _finish(
        await StudioPdfEngine.compose([
          for (final i in groups.single) _pages[i],
        ]),
        '$name.pdf',
        'SPLIT',
        expectedPages: groups.single.length,
      );
      return;
    }
    final repo = ref.read(pdfStudioHistoryProvider.notifier);
    final saved = <StudioFileItem>[];
    try {
      for (final group in groups) {
        final path = await StudioPdfEngine.compose([
          for (final i in group) _pages[i],
        ]);
        final item = await repo.saveToolResult(
          path,
          originalFileName: '$name - ${saved.length + 1}.pdf',
          sourceType: 'SPLIT',
          operationBadge: 'SPLIT',
          expectedPages: group.length,
        );
        saved.add(item);
      }
    } catch (_) {
      // Only this operation's newly registered outputs are rolled back.
      for (final file in saved) {
        await repo.delete(file.id);
      }
      rethrow;
    }
    if (mounted) {
      showHSnack(context, '${saved.length} PDFs saved to Workspace');
      Navigator.pop(context);
    }
  }

  Future<void> _create() => _work(() async {
    final typed = _title.text.trim().replaceFirst(
      RegExp(r'\.(pdf|txt)$', caseSensitive: false),
      '',
    );
    final name = typed.isEmpty ? 'Studio document' : typed;
    if (_document) {
      await _finish(
        await StudioPdfEngine.textFile(_text.text),
        '$name.txt',
        'CREATED',
      );
    } else if (_split) {
      await _saveGroups(name);
    } else if (_images) {
      await _finish(
        await StudioPdfEngine.imagesToPdf([
          for (final s in _sources) s.file.path,
        ]),
        '$name.pdf',
        'CREATED',
        expectedPages: _sources.length,
      );
    } else {
      final plan = _extract
          ? [for (final i in _selected.toList()..sort()) _pages[i]]
          : _pages;
      if (plan.isEmpty) throw const FormatException('Select pages first.');
      final path = await StudioPdfEngine.compose(plan);
      await _finish(
        path,
        '$name.pdf',
        _extract
            ? 'EXTRACTED'
            : _merge
            ? 'MERGED'
            : 'EDITED',
        expectedPages: plan.length,
      );
    }
  });

  Widget _sequence() => SliverReorderableList(
    itemCount: _sources.length,
    onReorder: (from, to) => setState(() {
      if (to > from) to--;
      _sources.insert(to, _sources.removeAt(from));
      _rebuildOrder();
    }),
    itemBuilder: (context, i) {
      final source = _sources[i];
      return ReorderableDelayedDragStartListener(
        key: ObjectKey(source),
        index: i,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: ListTile(
            leading: SizedBox(
              width: 40,
              height: 54,
              child: _images
                  ? OfficeFileThumbnail(
                      path: source.file.path,
                      version: 'source',
                    )
                  : StudioPageThumbnail(page: source.pages.first),
            ),
            title: Text(
              source.file.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${i + 1} · ${_images ? 'Image' : '${source.pages.length} pages'}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Remove file',
                  icon: const PandaIcon(PandaMark.close, size: 18),
                  onPressed: () => setState(() {
                    _sources.removeAt(i);
                    _rebuildOrder();
                  }),
                ),
                ReorderableDragStartListener(
                  index: i,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.drag_handle_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final select = _batch || _extract || _split;
    final allowed = _document
        ? _text.text.trim().isNotEmpty
        : _merge
        ? _sources.length >= 2
        : _split || _extract
        ? _selected.isNotEmpty && _rangeError == null
        : _pages.isNotEmpty;
    final dirty =
        _pages.any((page) => page.rotation != 0 || page.crop != null) ||
        _pages.length != _sources.expand((s) => s.pages).length;
    final editing =
        widget.tool == StudioTool.crop ||
        widget.tool == StudioTool.rotate ||
        widget.tool == StudioTool.delete;
    final enabled = allowed && !_busy && (!editing || dirty);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        appBar: AppBar(
          title: Text(_heading, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            if (select && _pages.isNotEmpty)
              IconButton(
                tooltip: _selected.length == _pages.length
                    ? 'Clear selection'
                    : 'Select all',
                icon: Icon(
                  _selected.length == _pages.length
                      ? Icons.deselect
                      : Icons.select_all_rounded,
                ),
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _range.clear();
                        _rangeError = null;
                        if (_selected.length == _pages.length) {
                          _selected.clear();
                        } else {
                          _selected.addAll(
                            List.generate(_pages.length, (i) => i),
                          );
                        }
                      }),
              ),
            if (_merge || _images)
              IconButton(
                tooltip: _images ? 'Add images' : 'Add PDFs',
                icon: const PandaIcon(PandaMark.plus),
                onPressed: _busy ? null : _pick,
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: AbsorbPointer(
            absorbing: _busy,
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_busy && (ModalRoute.isCurrentOf(context) ?? true))
                          const LinearProgressIndicator(),
                        if (widget.tool != StudioTool.open)
                          TextField(
                            controller: _title,
                            maxLength: 100,
                            decoration: InputDecoration(
                              labelText: _document
                                  ? 'Document name'
                                  : 'PDF name',
                              counterText: '',
                            ),
                          ),
                        if (_split && _pages.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _range,
                            onChanged: _rangeChanged,
                            decoration: InputDecoration(
                              labelText: 'Page ranges',
                              hintText: '1-3, 5, 8-10',
                              errorText: _rangeError,
                              helperText: 'One PDF per range or tapped page.',
                              helperMaxLines: 2,
                            ),
                          ),
                        ],
                        if (_merge ||
                            _images ||
                            _organize ||
                            widget.tool == StudioTool.reorder)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              (_merge || _images)
                                  ? '${_sources.length} files · Hold and drag to reorder'
                                  : 'Hold and drag a page to reorder.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        if (_batch && _selected.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'Select pages to edit. A copy will be saved.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_document)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: _text,
                        maxLines: null,
                        minLines: 5,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Write your document',
                        ),
                      ),
                    ),
                  )
                else if (_pages.isEmpty)
                  SliverToBoxAdapter(
                    child: Center(
                      child: FilledButton.tonalIcon(
                        onPressed: _busy ? null : _pick,
                        icon: const PandaIcon(PandaMark.files),
                        label: Text(
                          _images
                              ? 'Choose images'
                              : widget.tool == StudioTool.open
                              ? 'Choose a file'
                              : 'Choose PDF',
                        ),
                      ),
                    ),
                  )
                else if (_merge || _images)
                  _sequence()
                else
                  PageGrid(
                    sliver: true,
                    count: _pages.length,
                    identity: (i) => _pages[i].id,
                    image: (i) => StudioPageThumbnail(page: _pages[i]),
                    selected: _selected,
                    onSelect: select ? _toggle : null,
                    onMove: _movePage,
                    canMove: _organize || widget.tool == StudioTool.reorder,
                    onEdit: _organize || widget.tool == StudioTool.crop
                        ? (i) => _crop({i})
                        : null,
                    onRotate: _organize || widget.tool == StudioTool.rotate
                        ? (i) => _rotate({i})
                        : null,
                    onRemove: _organize || widget.tool == StudioTool.delete
                        ? (i) => _remove({i})
                        : null,
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: widget.tool == StudioTool.open
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_batch && _selected.isNotEmpty)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${_selected.length} selected',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_organize || widget.tool == StudioTool.crop)
                              IconButton(
                                tooltip: 'Crop selected',
                                icon: const PandaIcon(PandaMark.crop),
                                onPressed: _busy
                                    ? null
                                    : () => _crop(_selected),
                              ),
                            if (_organize || widget.tool == StudioTool.rotate)
                              IconButton(
                                tooltip: 'Rotate selected',
                                icon: const PandaIcon(PandaMark.rotate),
                                onPressed: _busy
                                    ? null
                                    : () => _rotate(_selected),
                              ),
                            if (_organize || widget.tool == StudioTool.delete)
                              IconButton(
                                tooltip: 'Delete selected',
                                icon: const PandaIcon(PandaMark.trash),
                                onPressed: _busy
                                    ? null
                                    : () => _remove(_selected),
                              ),
                          ],
                        ),
                      FilledButton(
                        key: const ValueKey('save-page-operation'),
                        onPressed: enabled ? _create : null,
                        child: Text(
                          _split && allowed
                              ? 'Save ${_groups.length} ${_groups.length == 1 ? 'PDF' : 'PDFs'}'
                              : _extract
                              ? 'Extract selected pages'
                              : _merge
                              ? 'Merge & save PDF'
                              : _document
                              ? 'Save document'
                              : 'Save PDF',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
