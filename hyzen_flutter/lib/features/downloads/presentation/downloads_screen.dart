import 'transfer_controls.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../core/widgets/glass_sheet.dart';
import '../../../core/utils/media_upload.dart';
import '../../viewer/viewer_screen.dart'
    show savedDownloadName, savedDownloadMime;
import '../../academics/domain/models.dart';
import '../../academics/presentation/library_screens.dart';
import '../../shell/app_shell.dart';
import '../data/downloads_controller.dart';
import '../domain/download_record.dart';
import '../../viewer/external_files.dart';

enum _Sort { newest, name, size }

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});
  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  LibraryKind? _kind;
  LibraryStatus _status = LibraryStatus.all;
  String _q = '';
  int _searchGeneration = 0;
  _Sort _sort = _Sort.newest;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(downloadsProvider).values.toList();
    final external = ref.watch(externalHistoryProvider);
    final opened = external
        .where(
          (item) =>
              (all.isEmpty || _status == LibraryStatus.all && _kind == null) &&
              (_q.isEmpty ||
                  item.title.toLowerCase().contains(_q.toLowerCase())),
        )
        .toList();
    final saved = all.where((r) => r.isAvailableOffline).length;
    final empty = all.isEmpty && external.isEmpty;
    final used = all
        .where((r) => r.isAvailableOffline)
        .fold(0, (s, r) => s + r.sizeBytes);
    var list = all
        .where(
          (r) =>
              _status.accepts(r) &&
              (_kind == null || r.kind == _kind) &&
              (_q.isEmpty ||
                  '${r.title} ${r.subtitle}'.toLowerCase().contains(
                    _q.toLowerCase(),
                  )),
        )
        .toList();
    list.sort(
      (a, b) => switch (_sort) {
        _Sort.newest => (b.savedAt ?? DateTime(2100)).compareTo(
          a.savedAt ?? DateTime(2100),
        ),
        _Sort.name => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        _Sort.size => b.sizeBytes.compareTo(a.sizeBytes),
      },
    );
    final t = Theme.of(context);
    return TabPage(
      title: 'Downloads',
      subtitle: "$saved saved · ${formatBytes(used)}",
      actions: [
        const HyzenBrandIcon(size: 42),
        if (all.length > 1)
          PopupMenuButton<_Sort>(
            tooltip: 'Sort',
            icon: const Icon(Iconsax.sort_copy),
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Sort.newest, child: Text('Newest first')),
              PopupMenuItem(value: _Sort.name, child: Text('Name A\u2013Z')),
              PopupMenuItem(value: _Sort.size, child: Text('Largest first')),
            ],
          ),
      ],
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
          sliver: SliverList.list(
            children: [
              if (kIsWeb)
                Text(
                  'Offline downloads are available in the Android app.',
                  style: t.textTheme.bodySmall,
                ),
              const Gap(HSpace.md),
              if (!empty) ...[
                HSearchField(
                  key: ValueKey(_searchGeneration),
                  hint: 'Search downloads',
                  onChanged: (v) => setState(() => _q = v),
                ),
                const Gap(HSpace.sm),
                if (all.isNotEmpty) ...[
                  DownloadFilters(
                    value: _status,
                    onChanged: (v) => setState(() => _status = v),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PopupMenuButton<int>(
                      tooltip: 'Filter by category',
                      initialValue: _kind?.index ?? -1,
                      onSelected: (index) => setState(
                        () => _kind = index == -1
                            ? null
                            : LibraryKind.values[index],
                      ),
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: -1,
                          child: Text('All categories'),
                        ),
                        for (final kind in LibraryKind.values)
                          PopupMenuItem(
                            value: kind.index,
                            child: Text(kind.shortTitle),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Iconsax.filter_copy, size: 18),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _kind?.shortTitle ?? 'All categories',
                                  style: t.textTheme.labelLarge,
                                ),
                              ),
                              const Icon(Icons.expand_more),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
              if (empty) ...[
                EmptyState(
                  icon: Iconsax.cloud_change_copy,
                  title: 'No downloads yet',
                  message: 'Open any file and tap “Save offline”.',
                  action: HButton(
                    label: 'Browse library',
                    onPressed: () => context.go('/study'),
                  ),
                ),
              ],
              if (list.isEmpty && opened.isEmpty && !empty)
                EmptyState(
                  icon: Iconsax.cloud_change_copy,
                  title: _q.isNotEmpty || _kind != null
                      ? 'No matches'
                      : switch (_status) {
                          LibraryStatus.failed => 'No failed downloads',
                          LibraryStatus.pending => 'No transfers in progress',
                          LibraryStatus.saved => 'No saved downloads yet',
                          LibraryStatus.all => 'No matches',
                        },
                  action: TextButton.icon(
                    icon: const Icon(Iconsax.refresh_left_square_copy),
                    label: const Text('Reset search and filters'),
                    onPressed: () => setState(() {
                      _q = '';
                      _kind = null;
                      _status = LibraryStatus.all;
                      _searchGeneration++;
                    }),
                  ),
                ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
          sliver: SliverList.builder(
            itemCount: list.length,
            itemBuilder: (_, index) =>
                _DownloadRow(key: ValueKey(list[index].key), r: list[index]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
          sliver: SliverList.list(
            children: [
              if (opened.isNotEmpty) ...[
                const Gap(HSpace.lg),
                Text('Opened with NotePanda', style: t.textTheme.titleMedium),
                Text(
                  'Files from WhatsApp or your phone stay here for offline reading.',
                  style: t.textTheme.bodySmall,
                ),
                const Gap(HSpace.sm),
                for (final item in opened)
                  ResourceTile(
                    icon: Iconsax.document_1_copy,
                    color: t.colorScheme.primary,
                    title: item.title,
                    subtitle:
                        'Opened ${item.openedAt.toLocal().toString().split('.').first}',
                    onTap: () {
                      final updated = ExternalDocument(
                        item.id,
                        item.title,
                        item.path,
                        DateTime.now(),
                      );
                      ref.read(externalHistoryProvider.notifier).add(updated);
                      context.push('/imported-viewer', extra: updated);
                    },
                    trailing: IconButton(
                      tooltip: 'Delete imported file',
                      icon: const Icon(Iconsax.trash_copy),
                      onPressed: () async {
                        if (await confirmDialog(
                          context,
                          title: 'Delete this file?',
                          message:
                              'This removes NotePanda’s local copy of “${item.title}”.',
                          confirm: 'Delete',
                          destructive: true,
                        )) {
                          await ref
                              .read(externalHistoryProvider.notifier)
                              .delete(item);
                        }
                      },
                    ),
                  ),
              ],
              if (all.isNotEmpty &&
                  _status == LibraryStatus.all &&
                  _kind == null &&
                  _q.isEmpty) ...[
                const Gap(HSpace.md),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: HColors.error),
                  onPressed: () async {
                    if (await confirmDialog(
                      context,
                      title: 'Delete all downloads?',
                      message:
                          'Local copies are removed from this phone. Original files are not affected.',
                      confirm: 'Delete all',
                      destructive: true,
                    )) {
                      await ref.read(downloadsProvider.notifier).removeAll();
                    }
                  },
                  icon: const Icon(Iconsax.trash_copy),
                  label: Text(
                    'Delete all local copies',
                    style: t.textTheme.labelLarge?.copyWith(
                      color: HColors.error,
                    ),
                  ),
                ),
              ],
              if (opened.isNotEmpty && _q.isEmpty)
                TextButton.icon(
                  onPressed: () async {
                    if (await confirmDialog(
                      context,
                      title: 'Clear reader history?',
                      message:
                          'Imported local files will be removed from NotePanda.',
                      confirm: 'Clear history',
                      destructive: true,
                    )) {
                      for (final item in List<ExternalDocument>.from(
                        ref.read(externalHistoryProvider),
                      )) {
                        await ref
                            .read(externalHistoryProvider.notifier)
                            .delete(item);
                      }
                    }
                  },
                  icon: const Icon(Iconsax.clock_copy),
                  label: const Text('Clear reader history'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DownloadRow extends ConsumerWidget {
  const _DownloadRow({super.key, required this.r});
  final DownloadRecord r;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = FileRef(
      kind: r.kind,
      title: r.title,
      url: r.sourceUrl,
      trail: r.trail,
    );
    final downloading = r.status == DownloadStatus.downloading;
    Future<void> resume() async {
      try {
        await ref.read(downloadsProvider.notifier).save(file);
      } catch (_) {
        if (context.mounted &&
            ref.read(downloadsProvider)[r.key]?.status !=
                DownloadStatus.paused) {
          showHSnack(
            context,
            'Download interrupted. Check your connection and try again.',
            error: true,
          );
        }
      }
    }

    return ResourceTile(
      icon: kindIcon(r.kind),
      color: kindColor(r.kind),
      title: r.title,
      subtitle: r.isAvailableOffline
          ? '${r.kind.shortTitle} · ${formatBytes(r.sizeBytes)}'
          : null,
      badge: r.isReady
          ? Text(
              r.isAvailableOffline
                  ? 'Available offline'
                  : 'Checking local file…',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: r.isAvailableOffline
                    ? adaptiveAccent(context, HColors.success)
                    : null,
              ),
            )
          : TransferDetails(
              record: r,
              onPause: () => ref.read(downloadsProvider.notifier).cancel(r.key),
              onRetry: resume,
            ),
      onTap: r.isAvailableOffline
          ? () => context.push('/viewer', extra: file)
          : downloading || r.isReady
          ? null
          : resume,
      trailing: IconButton(
        tooltip: 'Download options',
        icon: const Icon(Icons.more_horiz_rounded),
        onPressed: () async {
          final value = await showGlassSheet<String>(
            context: context,
            showDragHandle: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            builder: (c) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (r.isAvailableOffline)
                    ListTile(
                      leading: const Icon(Iconsax.share_copy),
                      title: const Text('Share'),
                      onTap: () => Navigator.pop(c, 'share'),
                    ),
                  if (!r.isReady)
                    ListTile(
                      leading: Icon(
                        downloading ? Icons.pause : Icons.play_arrow,
                      ),
                      title: Text(downloading ? 'Pause' : 'Resume / retry'),
                      onTap: () =>
                          Navigator.pop(c, downloading ? 'pause' : 'resume'),
                    ),
                  ListTile(
                    leading: const Icon(Iconsax.trash_copy),
                    textColor: Theme.of(c).colorScheme.error,
                    title: const Text('Delete'),
                    onTap: () => Navigator.pop(c, 'delete'),
                  ),
                ],
              ),
            ),
          );
          if (!context.mounted || value == null) return;
          if (value == 'share') {
            try {
              final path = r.localPath!;
              final name = savedDownloadName(file, path);
              if (!await MediaUpload.shareDocument(
                path,
                name,
                savedDownloadMime(name),
              )) {
                throw StateError('Share unavailable');
              }
            } catch (_) {
              if (context.mounted) {
                showHSnack(
                  context,
                  'Could not share this file. Try downloading it again.',
                  error: true,
                );
              }
            }
            return;
          }
          if (value == 'pause') {
            ref.read(downloadsProvider.notifier).cancel(r.key);
            return;
          }
          if (value == 'resume') {
            await resume();
            return;
          }
          if (await confirmDialog(
            context,
            title: 'Delete local copy?',
            message: 'This only removes the copy on this device.',
            confirm: 'Delete',
            destructive: true,
          )) {
            await ref.read(downloadsProvider.notifier).remove(r.key);
            if (context.mounted) showHSnack(context, 'Local copy deleted');
          }
        },
      ),
    );
  }
}
