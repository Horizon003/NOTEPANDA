import 'package:hyzen_pharmd/core/widgets/coach_pose.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/surfaces.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers.dart';

import '../../../core/utils/media_upload.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../downloads/domain/download_record.dart';
import '../../viewer/external_files.dart';
import '../../viewer/offline_pdf.dart';
import '../../viewer/reader_chrome.dart';
import '../data/pdf_studio_repository.dart';
import '../data/studio_file_item.dart';
import 'studio_tools_screen.dart';
import 'workspace_actions.dart';
import 'workspace_picker.dart';
import 'project_editor_screen.dart';
import 'office_file_actions.dart';
import 'office_ui.dart';
import '../../shell/app_shell.dart';
import 'studio_export_sheet.dart';
import 'studio_annotation_screen.dart';

enum _StudioFilter {
  all,
  starred,
  projects,
  scanned,
  edited,
  mergedSplit,
  docs,
}

class PdfStudioScreen extends ConsumerStatefulWidget {
  const PdfStudioScreen({super.key});

  @override
  ConsumerState<PdfStudioScreen> createState() => _PdfStudioScreenState();
}

class _PdfStudioScreenState extends ConsumerState<PdfStudioScreen> {
  _StudioFilter _filter = _StudioFilter.all;
  String _query = '';
  int _searchGeneration = 0;

  bool _matches(StudioFileItem file) {
    final filterMatch = switch (_filter) {
      _StudioFilter.all => true,
      _StudioFilter.starred => file.isStarred,
      _StudioFilter.projects => file.isProject,
      _StudioFilter.scanned =>
        file.sourceType.contains('SCAN') || file.operationBadge == 'SCANNED',
      _StudioFilter.edited => file.operationBadge == 'EDITED',
      _StudioFilter.mergedSplit =>
        file.operationBadge == 'MERGED' ||
            file.operationBadge == 'SPLIT' ||
            file.operationBadge == 'EXTRACTED',
      _StudioFilter.docs => file.fileCategory == 'DOC',
    };
    return filterMatch &&
        (_query.isEmpty ||
            '${file.displayName} ${file.originalFileName}'
                .toLowerCase()
                .contains(_query.toLowerCase()));
  }

  Future<void> _saveExternal(ExternalDocument file) async {
    try {
      final item = await ref
          .read(pdfStudioHistoryProvider.notifier)
          .importFile(
            file.path,
            originalFileName: file.title,
            sourceType: 'EXTERNAL_INTENT',
            operationBadge: 'IMPORTED',
          );
      await ref
          .read(sharedPrefsProvider)
          .setString('external_studio_${file.id}', item.id);
      if (mounted) {
        showHSnack(context, 'Saved to Office Workspace');
        openStudioReader(context, item);
      }
    } catch (_) {
      if (mounted) {
        showHSnack(
          context,
          'Could not copy this file into Studio.',
          error: true,
        );
      }
    }
  }

  Future<void> _launch(WorkspaceAction action) async {
    if (action.isCreation) {
      await openProjectEditor(
        context,
        slides: action == WorkspaceAction.slides,
      );
      return;
    }
    if (action == WorkspaceAction.gallery) {
      await context.push('/create-pdf?source=gallery');
      return;
    }
    final files = await pickWorkspaceInputs(
      context,
      ref,
      title: action.label,
      kind: switch (action) {
        WorkspaceAction.open => StudioInput.any,
        WorkspaceAction.images => StudioInput.image,
        _ => StudioInput.pdf,
      },
      multiple:
          action == WorkspaceAction.merge || action == WorkspaceAction.images,
    );
    if (files.isEmpty || !mounted) return;
    final file = files.first;
    final navigator = Navigator.of(context, rootNavigator: true);
    switch (action) {
      case WorkspaceAction.open:
        openStudioReader(context, file);
      case WorkspaceAction.compress:
        await compressStudioFile(context, ref, file);
      case WorkspaceAction.protect:
        await protectStudioFile(context, ref, file);
      case WorkspaceAction.ocr:
      case WorkspaceAction.toImages:
      case WorkspaceAction.convert:
        await showStudioExportSheet(
          context,
          file,
          group: switch (action) {
            WorkspaceAction.ocr => ExportGroup.ocr,
            WorkspaceAction.convert => ExportGroup.text,
            _ => ExportGroup.images,
          },
        );
      case WorkspaceAction.annotate:
      case WorkspaceAction.highlight:
      case WorkspaceAction.addText:
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => StudioAnnotationScreen(
              file: file,
              start: switch (action) {
                WorkspaceAction.highlight => AnnotationStart.highlight,
                WorkspaceAction.addText => AnnotationStart.text,
                _ => AnnotationStart.ink,
              },
            ),
          ),
        );
      case WorkspaceAction.split:
      case WorkspaceAction.merge:
      case WorkspaceAction.organize:
      case WorkspaceAction.reorder:
      case WorkspaceAction.extract:
      case WorkspaceAction.rotate:
      case WorkspaceAction.delete:
      case WorkspaceAction.crop:
      case WorkspaceAction.images:
        final tool = StudioTool.values.byName(action.name);
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => StudioToolsScreen(tool: tool, files: files),
          ),
        );
      case WorkspaceAction.gallery:
      case WorkspaceAction.word:
      case WorkspaceAction.slides:
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(pdfStudioHistoryProvider);
    final prefs = ref.watch(sharedPrefsProvider);
    final external = ref.watch(externalHistoryProvider);
    final known = {for (final f in all) f.internalFilePath};
    final knownIds = {for (final f in all) f.id};
    final notImported = external
        .where(
          (d) =>
              !known.contains(d.path) &&
              !knownIds.contains(prefs.getString('external_studio_${d.id}')),
        )
        .toList();
    final rest = all.where(_matches).toList();

    final media = MediaQuery.of(context);
    final available = math.max(
      1.0,
      media.size.width - media.padding.horizontal - 40,
    );
    final compact = media.textScaler.scale(14) * 14 > available;
    final landscape =
        media.size.height < 525 &&
        available > 560 &&
        media.textScaler.scale(14) <= 19;

    // Measure the actual Unbounded headline, including Android's nonlinear text
    // scaling. Give it two lines when necessary, keeping Workspace intact.
    final titleStyle = Theme.of(context).textTheme.headlineMedium!.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -.55,
      height: 1.16,
    );
    final titleSize = titleStyle.fontSize ?? 24;
    final measure = TextPainter(
      text: TextSpan(text: 'Workspace', style: titleStyle),
      textScaler: media.textScaler,
      textDirection: Directionality.of(context),
    )..layout();
    final scale = measure.width + 2 > available
        ? TextScaler.linear(
            media.textScaler.scale(titleSize) /
                titleSize *
                available /
                (measure.width + 2),
          )
        : media.textScaler;
    measure
      ..textScaler = scale
      ..text = TextSpan(text: 'Your Workspace', style: titleStyle)
      ..layout(maxWidth: available);
    final titleHeight = math.max(
      landscape ? 48.0 : 64.0,
      measure.height.ceilToDouble() + 16,
    );
    measure.dispose();
    final sectionTitle = Text(
      '${compact ? 'Files' : 'Workspace files'} (${rest.length})',
      style: TextStyle(
        color: OfficeColors.ink(context),
        fontSize: HType.heading,
        fontWeight: FontWeight.w600,
      ),
    );
    final search = HSearchField(
      key: ValueKey(_searchGeneration),
      hint: compact ? 'Search' : 'Search documents',
      onChanged: (v) => setState(() => _query = v),
    );
    return TabPage(
      title: 'Your Workspace',
      headerExtent: titleHeight,
      header: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              child: Text(
                'Your Workspace',
                textScaler: scale,
                style: titleStyle,
              ),
            ),
          ),
        ),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, landscape ? 8 : 12),
            child: WorkspaceActions(
              onScan: () => context.push('/create-pdf?source=camera'),
              onAction: _launch,
            ),
          ),
        ),
        if (all.isEmpty && notImported.isEmpty)
          SliverToBoxAdapter(
            child: _EmptyWorkspace(onOpen: () => _launch(WorkspaceAction.open)),
          ),
        if (all.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, landscape ? 0 : 14, 16, 0),
              child: landscape
                  ? Row(
                      children: [
                        Expanded(child: sectionTitle),
                        const SizedBox(width: 16),
                        Expanded(child: search),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                          child: sectionTitle,
                        ),
                        search,
                      ],
                    ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 32 + MediaQuery.textScalerOf(context).scale(16),
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in _StudioFilter.values)
                    if (f != _StudioFilter.projects ||
                        _filter == f ||
                        all.any((item) => item.isProject))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _FilterPill(
                          label: switch (f) {
                            _StudioFilter.all => 'All',
                            _StudioFilter.starred => 'Starred',
                            _StudioFilter.projects => 'Projects',
                            _StudioFilter.scanned => 'Scanned',
                            _StudioFilter.edited => 'Edited',
                            _StudioFilter.mergedSplit => 'Combined',
                            _StudioFilter.docs => 'Docs',
                          },
                          selected: _filter == f,
                          onTap: () => setState(() => _filter = f),
                        ),
                      ),
                ],
              ),
            ),
          ),
          if (rest.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text(
                      'No matching documents',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton.icon(
                      icon: const Icon(Iconsax.refresh_left_square_copy),
                      label: const Text('Reset search and filters'),
                      onPressed: () => setState(() {
                        _query = '';
                        _filter = _StudioFilter.all;
                        _searchGeneration++;
                      }),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: rest.length,
              itemBuilder: (_, i) => HEntrance(
                key: ValueKey(rest[i].id),
                order: math.min(i, 3),
                child: _FileRow(file: rest[i]),
              ),
            ),
        ],
        if (notImported.isNotEmpty &&
            (all.isEmpty ||
                (_filter == _StudioFilter.all && _query.isEmpty))) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
              child: Text(
                'Opened with NotePanda',
                style: TextStyle(
                  color: OfficeColors.ink(context),
                  fontSize: HType.body,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: notImported.length,
            itemBuilder: (_, i) {
              final d = notImported[i];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: Icon(
                  documentIconForName(d.title),
                  color: OfficeColors.ink(context),
                ),
                title: Text(
                  d.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: OfficeColors.ink(context)),
                ),
                subtitle: Text(
                  'Device file · ${officeRelativeDate(d.openedAt)}',
                  style: TextStyle(color: OfficeColors.muted(context)),
                ),
                trailing: IconButton(
                  tooltip: 'Save to Office Workspace',
                  icon: Icon(
                    Iconsax.document_download_copy,
                    color: OfficeColors.ink(context),
                  ),
                  onPressed: () => _saveExternal(d),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _FileRow extends ConsumerWidget {
  const _FileRow({required this.file});
  final StudioFileItem file;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ink = OfficeColors.ink(context);
    final slide = file.isPresentation || file.isOfficePresentation;
    final project = file.isProject;
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 19;
    final date = officeRelativeDate(file.lastOpenedAt ?? file.updatedAt);
    final metadata = [
      if (project) 'Editable',
      if (file.operationBadge == 'PROTECTED') 'Protected',
      if (file.pageCount > 0)
        '${file.pageCount} ${slide ? 'slide' : 'page'}${file.pageCount == 1 ? '' : 's'}',
      date,
      if (!project && file.operationBadge != 'PROTECTED')
        formatBytes(file.fileSizeBytes),
    ].join('  ·  ');
    final preview = WorkspaceFilePreview(file);
    final options = SizedBox.square(
      dimension: 48,
      child: IconButton(
        tooltip: 'Document actions',
        style: IconButton.styleFrom(
          side: BorderSide.none,
          backgroundColor: Colors.transparent,
          minimumSize: const Size.square(48),
        ),
        icon: Icon(Iconsax.more_copy, size: 20, color: ink),
        onPressed: () => showOfficeFileMore(context, ref, file),
      ),
    );
    const gap = SizedBox(width: 12);
    final badge = Icon(
      Iconsax.star_copy,
      semanticLabel: 'Starred',
      size: 17,
      color: OfficeColors.muted(context),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 3, 16, 5),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: OfficeColors.divider(context)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => openStudioReader(context, file),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: LayoutBuilder(
              builder: (context, box) {
                final stacked =
                    box.maxWidth - 108 <
                    MediaQuery.textScalerOf(context).scale(14) * 7.2;
                final title = Text(
                  file.visibleTitle,
                  maxLines: stacked
                      ? 3
                      : largeText
                      ? 2
                      : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ink,
                    fontSize: HType.body,
                    fontWeight: FontWeight.w600,
                  ),
                );
                final details = Text(
                  metadata,
                  maxLines: stacked
                      ? 4
                      : largeText
                      ? 2
                      : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: OfficeColors.muted(context),
                    fontSize: HType.caption,
                  ),
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          preview,
                          gap,
                          if (file.isStarred) badge,
                          const Spacer(),
                          options,
                        ],
                      ),
                      const SizedBox(height: 6),
                      title,
                      const SizedBox(height: 3),
                      details,
                    ],
                  );
                }
                return Row(
                  children: [
                    preview,
                    gap,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(child: title),
                              if (file.isStarred) ...[
                                const SizedBox(width: 6),
                                badge,
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          details,
                        ],
                      ),
                    ),
                    options,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: AnimatedContainer(
          duration: HMotion.duration(context),
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: selected
                ? OfficeColors.ink(context)
                : OfficeColors.sheet(context),
          ),
          child: Material(
            color: Colors.transparent,
            shape: StadiumBorder(
              side: BorderSide(
                color: selected
                    ? OfficeColors.ink(context)
                    : OfficeColors.divider(context),
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: AnimatedDefaultTextStyle(
                    duration: HMotion.duration(context),
                    style: Theme.of(context).textTheme.labelLarge!.copyWith(
                      color: selected
                          ? OfficeColors.page(context)
                          : OfficeColors.ink(context),
                      fontWeight: FontWeight.w600,
                    ),
                    child: Text(label),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _EmptyWorkspace extends StatelessWidget {
  const _EmptyWorkspace({required this.onOpen});
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
    child: Column(
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height < 550 ? 0 : 40),
        const CoachPose(3, size: 124),
        const SizedBox(height: 16),
        Text(
          'Start your first file',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: OfficeColors.ink(context),
            fontSize: HType.heading,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 310),
          child: Text(
            'Tap + to scan a page. Use Files to start a document or presentation.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.45, color: OfficeColors.muted(context)),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primaryFixed,
            foregroundColor: Theme.of(context).colorScheme.onPrimaryFixed,
            minimumSize: const Size(176, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
          ),
          onPressed: onOpen,
          icon: const Icon(Icons.folder_open_rounded, size: 25),
          label: const Text('Open a file'),
        ),
      ],
    ),
  );
}

class PdfStudioFileViewerScreen extends ConsumerStatefulWidget {
  const PdfStudioFileViewerScreen({
    super.key,
    required this.fileId,
    this.initialPage = 1,
  });
  final String fileId;
  final int initialPage;

  @override
  ConsumerState<PdfStudioFileViewerScreen> createState() =>
      _PdfStudioFileViewerScreenState();
}

class _PdfStudioFileViewerScreenState
    extends ConsumerState<PdfStudioFileViewerScreen> {
  final _tools = ReaderTools();

  void _tool(StudioTool tool, StudioFileItem file) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => StudioToolsScreen(tool: tool, initialFile: file),
        ),
      );

  Future<void> _rename(StudioFileItem file) async {
    final value = TextEditingController(text: file.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: value, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, value.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    value.dispose();
    if (name != null) {
      await ref.read(pdfStudioHistoryProvider.notifier).rename(file.id, name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(pdfStudioHistoryProvider);
    StudioFileItem? found;
    for (final item in files) {
      if (item.id == widget.fileId) found = item;
    }
    if (found == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Office Workspace')),
        body: const EmptyState(
          icon: Iconsax.danger_copy,
          title: 'Document not found',
          message: 'It may have been deleted from the workspace.',
        ),
      );
    }
    final active = found;
    if (active.isProject) {
      return ProjectEditorScreen(
        slides: active.isPresentation,
        project: active,
      );
    }
    final repository = ref.read(pdfStudioHistoryProvider.notifier);
    void edit() => Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => StudioAnnotationScreen(file: active),
      ),
    );
    void export() => showStudioExportSheet(context, active);
    return ReaderScaffold(
      title: active.displayName,
      onShare: () async {
        try {
          await MediaUpload.shareDocument(
            active.internalFilePath,
            active.displayName,
            studioMime(active.internalFilePath),
          );
        } catch (_) {
          if (context.mounted) {
            showHSnack(context, 'Could not share this file.', error: true);
          }
        }
      },
      actions: [
        ReaderAction(
          active.isStarred ? 'Remove bookmark' : 'Bookmark',
          Iconsax.archive_book_copy,
          () => ref
              .read(pdfStudioHistoryProvider.notifier)
              .setStarred(active.id, !active.isStarred),
        ),
        if (active.isEditableOffice)
          ReaderAction(
            'Edit a copy',
            Iconsax.receipt_edit_copy,
            () => editOfficeCopy(context, ref, active),
          ),
        ReaderAction('Save As', Iconsax.document_download_copy, export),
        ReaderAction(
          'Pages view',
          Iconsax.element_3_copy,
          () => _tools.run('pages', context),
        ),
        ReaderAction(
          'Search',
          Iconsax.search_normal_1_copy,
          () => _tools.run('search', context),
        ),
        ReaderAction('Rename', Iconsax.edit_2_copy, () => _rename(active)),
        if (active.fileCategory == 'PDF') ...[
          ReaderAction(
            'Edit / highlight',
            Iconsax.edit_2_copy,
            edit,
            group: 'File actions',
          ),
          ReaderAction(
            'Convert / export',
            Iconsax.document_text_copy,
            export,
            group: 'File actions',
          ),
          ReaderAction(
            'Merge PDFs',
            Icons.merge_type_rounded,
            () => _tool(StudioTool.merge, active),
            group: 'File actions',
          ),
          ReaderAction(
            'Sign',
            Iconsax.pen_tool_copy,
            edit,
            group: 'File actions',
          ),
          ReaderAction(
            'Extract from PDF',
            Icons.call_split_rounded,
            () => _tool(StudioTool.extract, active),
            group: 'File actions',
          ),
          ReaderAction(
            'Organize / rotate pages',
            Iconsax.rotate_right_copy,
            () => _tool(StudioTool.organize, active),
            group: 'Quick edits',
          ),
          ReaderAction(
            'Add Note',
            Iconsax.note_add_copy,
            edit,
            group: 'Quick edits',
          ),
        ],
        ReaderAction(
          'Zoom in',
          Iconsax.search_zoom_in_copy,
          () => _tools.run('in', context),
          group: 'View',
        ),
        ReaderAction(
          'Zoom out',
          Iconsax.search_zoom_out_copy,
          () => _tools.run('out', context),
          group: 'View',
        ),
        ReaderAction(
          'Send Feedback',
          Iconsax.messages_2_copy,
          () => context.push('/contact'),
          group: 'Support',
        ),
      ],
      child: OfflinePdf(
        path: active.internalFilePath,
        tools: _tools,
        initialPage: widget.initialPage,
        onOpened: isStudioPdf(active)
            ? null
            : () => repository.recordOpen(active.id),
        onPosition: (page, _) => repository.recordOpen(active.id, page: page),
      ),
    );
  }
}
