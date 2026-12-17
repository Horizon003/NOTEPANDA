import 'package:hyzen_pharmd/core/widgets/glass_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/panda_icon.dart';
import '../../../core/widgets/ui_kit.dart';
import 'office_ui.dart';
import '../data/pdf_studio_repository.dart';
import '../data/studio_file_item.dart';
import '../data/studio_pdf_engine.dart';

enum StudioInput {
  any,
  pdf,
  image;

  bool accepts(String path) {
    final ext = path.split('.').last.toLowerCase();
    return switch (this) {
      StudioInput.pdf => ext == 'pdf',
      StudioInput.image => const {'jpg', 'jpeg', 'png', 'webp'}.contains(ext),
      StudioInput.any => true,
    };
  }
}

/// This is the only entry point for processing phone files. Tools receive
/// registered Workspace records, never a native picker cache path.
Future<List<StudioFileItem>> importPhoneSelection(
  PdfStudioRepository repository,
  StudioInput kind, {
  required bool multiple,
}) async {
  final picked = await StudioPdfEngine.pickFiles(
    kind: kind.name,
    multiple: multiple,
  );
  try {
    if (!multiple && picked.length > 1) {
      throw const FormatException('Choose a single file.');
    }
    if (picked.any((f) => !kind.accepts(f.path) || !kind.accepts(f.name))) {
      throw FormatException(
        kind == StudioInput.image
            ? 'Choose JPG, PNG or WebP images.'
            : 'Choose PDF files.',
      );
    }
    final saved = <StudioFileItem>[];
    for (final file in picked) {
      saved.add(
        await repository.importFile(
          file.path,
          originalFileName: file.name,
          sourceType: 'PHONE',
        ),
      );
    }
    return saved;
  } finally {
    await StudioPdfEngine.releasePickerCopies(picked);
  }
}

Future<List<StudioFileItem>> pickWorkspaceInputs(
  BuildContext context,
  WidgetRef ref, {
  required StudioInput kind,
  bool multiple = false,
  String? title,
}) async {
  final phone = await showGlassSheet<bool>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PickerHeading(
              title ??
                  switch (kind) {
                    StudioInput.any => 'Open a file',
                    StudioInput.image =>
                      multiple ? 'Select images' : 'Select an image',
                    StudioInput.pdf =>
                      multiple ? 'Select PDFs' : 'Select a PDF',
                  },
            ),
            const Divider(height: 1),
            const SizedBox(height: 6),
            ListTile(
              leading: const PandaIcon(PandaMark.workspace),
              title: const Text('From Workspace'),
              subtitle: const Text('Choose a saved file'),
              onTap: () => Navigator.pop(sheet, false),
            ),
            ListTile(
              leading: const PandaIcon(PandaMark.import),
              title: const Text('From Phone'),
              subtitle: const Text('Save a copy to Workspace first'),
              onTap: () => Navigator.pop(sheet, true),
            ),
          ],
        ),
      ),
    ),
  );
  if (phone == null || !context.mounted) return [];
  try {
    if (phone) {
      final navigator = Navigator.of(context, rootNavigator: true);
      final repo = ref.read(pdfStudioHistoryProvider.notifier);
      final progress = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 18),
                Expanded(child: Text('Importing to Workspace…')),
              ],
            ),
          ),
        ),
      );
      navigator.push(progress);
      try {
        return await importPhoneSelection(repo, kind, multiple: multiple);
      } finally {
        if (progress.isActive && navigator.mounted) {
          navigator.removeRoute(progress);
        }
      }
    }
    final all = ref
        .read(pdfStudioHistoryProvider)
        .where((f) => kind.accepts(f.internalFilePath))
        .toList();
    final result = await showGlassSheet<List<StudioFileItem>>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => _WorkspaceSelection(files: all, multiple: multiple),
    );
    if (result == null || !context.mounted) return [];
    final storage = ref.read(studioStorageProvider);
    for (final file in result) {
      if (!await storage.exists(file.internalFilePath)) {
        throw FormatException(
          '${file.displayName} is unavailable. Import it again.',
        );
      }
    }
    return result;
  } catch (error) {
    if (context.mounted) {
      showHSnack(context, switch (error) {
        FormatException() => error.message,
        PlatformException() =>
          error.message ?? 'Unable to open the file picker.',
        _ =>
          'Could not save to Workspace. Check available storage and try again.',
      }, error: true);
    }
    return [];
  }
}

class _PickerHeading extends StatelessWidget {
  const _PickerHeading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 0, 6),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        ),
        SizedBox.square(
          dimension: 48,
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            tooltip: 'Close',
            icon: const PandaIcon(PandaMark.close, size: 20),
          ),
        ),
      ],
    ),
  );
}

/// Selections retain tap order across searches. An item hidden by the current
/// query stays selected until the user explicitly deselects it.
class _WorkspaceSelection extends StatefulWidget {
  const _WorkspaceSelection({required this.files, required this.multiple});
  final List<StudioFileItem> files;
  final bool multiple;
  @override
  State<_WorkspaceSelection> createState() => _WorkspaceSelectionState();
}

class _WorkspaceSelectionState extends State<_WorkspaceSelection> {
  final _selected = <StudioFileItem>[];
  String _query = '';
  void _pick(StudioFileItem file) {
    if (!widget.multiple) {
      Navigator.pop(context, [file]);
      return;
    }
    setState(() {
      if (!_selected.remove(file)) _selected.add(file);
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final colors = Theme.of(context).colorScheme;
    final visible = _query.isEmpty
        ? widget.files
        : widget.files
              .where(
                (f) => '${f.displayName} ${f.originalFileName}'
                    .toLowerCase()
                    .contains(_query),
              )
              .toList();
    final narrow = media.textScaler.scale(14) * 16 > media.size.width - 92;
    final add = SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.pop(context, _selected.toList()),
          child: Text('Add (${_selected.length})'),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(
        height: media.size.height * (keyboard > 0 ? .94 : .76),
        child: LayoutBuilder(
          builder: (context, box) {
            final pinButton =
                widget.multiple && box.maxHeight > 210 + media.padding.bottom;
            return Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: _PickerHeading('Workspace'),
                        ),
                      ),
                      if (widget.files.length > 5)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                            child: HSearchField(
                              initial: _query,
                              hint: 'Search',
                              onChanged: (s) =>
                                  setState(() => _query = s.toLowerCase()),
                            ),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: Divider(height: 1, color: colors.outlineVariant),
                      ),
                      if (visible.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _query.isEmpty
                                  ? 'No compatible files in Workspace.'
                                  : 'No files match this search.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      SliverList.builder(
                        itemCount: visible.length,
                        itemBuilder: (context, i) {
                          final file = visible[i];
                          final position = _selected.indexOf(file) + 1;
                          final slides =
                              file.isPresentation || file.isOfficePresentation;
                          final metadata = [
                            if (file.isProject) 'Editable',
                            if (file.pageCount > 0)
                              '${file.pageCount} ${slides ? 'slide' : 'page'}${file.pageCount == 1 ? '' : 's'}',
                            officeRelativeDate(file.updatedAt),
                          ].join('  ·  ');
                          return Semantics(
                            selected: position > 0,
                            value: position > 0 ? 'Selection $position' : null,
                            child: ListTile(
                              key: ValueKey(file.id),
                              selected: position > 0,
                              selectedTileColor: colors.primaryContainer,
                              selectedColor: colors.onPrimaryContainer,
                              contentPadding: const EdgeInsets.fromLTRB(
                                16,
                                4,
                                18,
                                4,
                              ),
                              minTileHeight: 72,
                              leading: narrow
                                  ? null
                                  : WorkspaceFilePreview(file),
                              title: Text(
                                file.visibleTitle,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                metadata,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: widget.multiple
                                  ? ExcludeSemantics(
                                      child: Container(
                                        alignment: Alignment.center,
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: position > 0
                                              ? colors.onPrimaryContainer
                                              : null,
                                          border: Border.all(
                                            color: position > 0
                                                ? colors.onPrimaryContainer
                                                : colors.outline,
                                          ),
                                        ),
                                        child: position > 0
                                            ? Padding(
                                                padding: const EdgeInsets.all(
                                                  3,
                                                ),
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    '$position',
                                                    style: TextStyle(
                                                      color: colors
                                                          .primaryContainer,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : null,
                                      ),
                                    )
                                  : null,
                              onTap: () => _pick(file),
                            ),
                          );
                        },
                      ),
                      if (widget.multiple && !pinButton)
                        SliverToBoxAdapter(child: add),
                      if (!widget.multiple)
                        SliverToBoxAdapter(
                          child: SizedBox(height: media.padding.bottom + 12),
                        ),
                    ],
                  ),
                ),
                if (pinButton) add,
              ],
            );
          },
        ),
      ),
    );
  }
}
