import '../../study_layout/layout.dart';
import '../../study_layout/layout_store.dart';
import '../../study_layout/layout_view.dart';
import '../../../core/widgets/surfaces.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/workspace_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../app/providers.dart';
import '../../auth/domain/reference_data.dart';
import '../../home/data/recent_controller.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';

import '../../content/data/content_providers.dart';
import '../../downloads/data/downloads_controller.dart';
import '../../downloads/domain/download_record.dart';
import '../../shell/app_shell.dart';
import '../domain/models.dart';
import '../../../app/safe_nav.dart';

Color kindColor(LibraryKind k) => switch (k) {
  LibraryKind.notes => HColors.notes,
  LibraryKind.mcqs => HColors.mcqs,
  LibraryKind.papers => HColors.papers,
  LibraryKind.special => HColors.special,
};

IconData kindIcon(LibraryKind k) => switch (k) {
  LibraryKind.notes => Iconsax.book_1_copy,
  LibraryKind.mcqs => Iconsax.task_square_copy,
  LibraryKind.papers => Iconsax.teacher_copy,
  LibraryKind.special => Iconsax.book_1_copy,
};

/// Study tab: all libraries (only enabled sections, CONFIRMED sectionEnabled).
class StudyHubScreen extends ConsumerWidget {
  const StudyHubScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kinds = LibraryKind.values
        .where((k) => ref.watch(sectionEnabledProvider(k.sectionId)))
        .toList();
    final lectures = ref.watch(sectionEnabledProvider('lectures'));
    final page = watchStudyPage(ref);
    final year = ref.watch(professionalYearProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    final enabled = {
      ...kinds.map((k) => k.name),
      if (lectures) 'lectures',
      'downloads',
      'search',
    };
    final custom =
        page?.blocks
            .where(
              (b) =>
                  b.active(year, now) &&
                  (b.action == null || enabled.contains(b.action!.name)),
            )
            .toList() ??
        const <StudyBlock>[];
    final useCustom = custom.any((b) => b.action != null);
    final recent = ref
        .watch(recentProvider)
        .where((item) => kinds.contains(item.file.kind))
        .firstOrNull
        ?.file;
    return TabPage(
      title: 'Study library',
      subtitle: ReferenceData.yearLabel(ref.watch(professionalYearProvider)),
      onRefresh: () {
        ref.invalidate(publishedStudyProvider);
        return refreshContent(ref, [
          'pw_settings',
          ...LibraryKind.values.map((k) => k.storageKey),
          'pw_lectures_tree',
        ]);
      },
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
          sliver: SliverList.list(
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (kinds.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => context.go('/search', extra: true),
                      icon: const Icon(Iconsax.search_normal_1_copy, size: 18),
                      label: const Text('Search'),
                    ),
                  TextButton.icon(
                    onPressed: () => context.open('/profile/edit'),
                    icon: const Icon(Iconsax.setting_4_copy, size: 17),
                    label: const Text('Change year'),
                  ),
                ],
              ),
              if (page?.canReview == true)
                TextButton.icon(
                  onPressed: () => context.push('/study-designer'),
                  icon: const Icon(Iconsax.element_3_copy),
                  label: const Text('Visual page builder'),
                ),
              if (!useCustom && kinds.contains(LibraryKind.special))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: HShadow.soft,
                    ),
                    child: ResourceTile(
                      icon: kindIcon(LibraryKind.special),
                      color: HColors.special,
                      eyebrow: 'Featured',
                      title: LibraryKind.special.title,
                      subtitle: 'Explore the collection',
                      onTap: () => context.push('/study/special'),
                    ),
                  ),
                ),
              if (recent != null)
                HCard(
                  onTap: () => context.push('/viewer', extra: recent),
                  child: Row(
                    children: [
                      const Icon(Iconsax.book_1_copy),
                      const Gap(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Continue reading',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            Text(
                              recent.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Iconsax.arrow_right_3_copy),
                    ],
                  ),
                ),
              const Gap(10),
              if (useCustom)
                StudyLayoutView(blocks: custom)
              else
                LayoutBuilder(
                  builder: (context, c) {
                    final columns =
                        (c.maxWidth /
                                MediaQuery.textScalerOf(context).scale(145))
                            .floor()
                            .clamp(
                              c.maxWidth >= 275 &&
                                      MediaQuery.textScalerOf(
                                            context,
                                          ).scale(14) <
                                          20
                                  ? 2
                                  : 1,
                              4,
                            );
                    final width = (c.maxWidth - 12 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final (index, k)
                            in kinds
                                .where((k) => k != LibraryKind.special)
                                .indexed)
                          SizedBox(
                            width: width,
                            child: HEntrance(
                              order: index,
                              child: _LibraryCard(kind: k),
                            ),
                          ),
                        if (lectures)
                          SizedBox(
                            width: width,
                            child: HCard(
                              radius: 24,
                              color:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Theme.of(context).colorScheme.surface
                                  : HColors.mint,
                              onTap: () => context.push('/lectures'),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: (width * 1.25 - 32).clamp(
                                    146,
                                    220,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Iconsax.play_circle_copy,
                                      size: 45,
                                    ),
                                    Text(
                                      'Lectures',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    const Text('Video lectures'),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              if (!useCustom && kinds.isEmpty && !lectures)
                const EmptyState(
                  icon: Iconsax.lock_circle_copy,
                  title: 'Libraries are closed',
                  message: 'The admin has temporarily hidden all libraries.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LibraryCard extends ConsumerWidget {
  const _LibraryCard({required this.kind});
  final LibraryKind kind;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider(kind));
    final n = lib.valueOrNull?.data.fileCount;
    final t = Theme.of(context);
    final tint = switch (kind) {
      LibraryKind.notes => HColors.lavender,
      LibraryKind.mcqs => HColors.blue,
      LibraryKind.special => HColors.mint,
      LibraryKind.papers => HColors.nudePeach,
    };
    final glyph = switch (kind) {
      LibraryKind.notes => WorkspaceGlyph.notes,
      LibraryKind.mcqs => WorkspaceGlyph.mcqs,
      LibraryKind.special => WorkspaceGlyph.books,
      LibraryKind.papers => WorkspaceGlyph.papers,
    };
    return LayoutBuilder(
      builder: (context, c) {
        final compact = c.maxWidth < 145;
        return HCard(
          radius: 24,
          padding: EdgeInsets.all(compact ? 10 : 16),
          color: studyTint(context, tint),
          onTap: () => context.push('/study/${kind.name}'),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (c.maxWidth * 1.25 - 32).clamp(146, 220),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: WorkspaceIcon(glyph, size: compact ? 54 : 72),
                      ),
                    ),
                    const Icon(Iconsax.arrow_right_3_copy, size: 18),
                  ],
                ),
                const Gap(12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kind.title, style: t.textTheme.titleLarge),
                    const Gap(4),
                    Text(
                      n == null
                          ? (lib.isLoading ? 'Loading…' : 'Library')
                          : n == 1
                          ? '1 file'
                          : '$n files',
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurface.withValues(alpha: .77),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One reusable drill-down screen for every level of every library.
/// path = [yearId, semesterId, subjectId, sectionId, topicId]
class LibraryLevelScreen extends ConsumerStatefulWidget {
  const LibraryLevelScreen({super.key, required this.kind, required this.path});
  final LibraryKind kind;
  final List<String> path;
  @override
  ConsumerState<LibraryLevelScreen> createState() => _LibraryLevelScreenState();
}

class _LibraryLevelScreenState extends ConsumerState<LibraryLevelScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final enabled = ref.watch(sectionEnabledProvider(kind.sectionId));
    final async = ref.watch(libraryProvider(kind));
    final color = kindColor(kind);
    Future<void> refresh() => refreshContent(ref, [kind.storageKey]);

    Widget body;
    String title = kind.title;
    String? subtitle;
    if (!enabled) {
      body = const SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Iconsax.lock_circle_copy,
          title: 'Temporarily unavailable',
          message: 'This library has been hidden by the admin.',
        ),
      );
    } else if (async.hasError && !async.hasValue) {
      body = SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorState(
          message:
              'Could not load ${kind.title}. Check your connection and access.',
          onRetry: refresh,
        ),
      );
    } else if (!async.hasValue) {
      body = const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(HSpace.screen),
          child: SkeletonList(count: 6),
        ),
      );
    } else {
      final loaded = async.value!;
      final r = _resolve(loaded.data);
      title = r.title ?? kind.title;
      subtitle = r.trail.isEmpty ? kind.blurb : r.trail.join(' \u203a ');
      final q = _q.toLowerCase();
      final items = q.isEmpty
          ? r.items
          : r.items.where((i) => i.title.toLowerCase().contains(q)).toList();
      body = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (loaded.fromCache)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: OfflineHint(),
                    ),
                  Text(
                    r.levelName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (r.stats.isNotEmpty)
                    Text(
                      r.stats.map((s) => '${s.$1} ${s.$2}').join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const Gap(HSpace.md),
                  if (r.items.length > 6) ...[
                    HSearchField(
                      hint: 'Search in ${r.levelName.toLowerCase()}',
                      onChanged: (v) => setState(() => _q = v),
                    ),
                    const Gap(HSpace.md),
                  ],
                ],
              ),
            ),
            if (r.notFound)
              const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Iconsax.search_status_copy,
                  title: 'Not found',
                  message: 'This item was moved or unpublished.',
                ),
              )
            else if (items.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: Iconsax.direct_inbox_copy,
                  title: q.isEmpty ? 'Nothing published yet' : 'No matches',
                  message: q.isEmpty
                      ? 'Check back soon \u2014 new material is added regularly.'
                      : 'Try a different word.',
                ),
              )
            else
              SliverList.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => items[i].build(context, color),
              ),
          ],
        ),
      );
    }
    return TabPage(
      title: title,
      subtitle: subtitle,
      onRefresh: refresh,
      slivers: [body],
    );
  }

  _Resolved _resolve(Library lib) {
    final p = widget.path;
    final k = widget.kind;
    final base = '/study/${k.name}';
    if (p.isEmpty) {
      return _Resolved(
        levelName: 'Professional years',
        stats: [
          ('${lib.years.length}', 'years'),
          ('${lib.fileCount}', 'files'),
        ],
        items: lib.years
            .map(
              (y) => _Item(
                y.label,
                (c, col) => ResourceTile(
                  icon: Iconsax.medal_star_copy,
                  color: col,
                  surfaceColor: Color.alphaBlend(
                    col.withValues(alpha: .12),
                    Colors.white,
                  ),
                  title: y.label,
                  subtitle:
                      '${y.semesters.length} semesters \u00b7 ${y.subjectCount} subjects \u00b7 ${y.fileCount} files',
                  onTap: () => c.push('$base/${y.id}'),
                ),
              ),
            )
            .toList(),
      );
    }
    final y = lib.year(p[0]);
    if (y == null) return _Resolved.missing();
    if (p.length == 1) {
      return _Resolved(
        title: y.label,
        trail: [k.shortTitle],
        levelName: 'Semesters',
        stats: [('${y.subjectCount}', 'subjects'), ('${y.fileCount}', 'files')],
        items: y.semesters
            .map(
              (s) => _Item(
                s.label,
                (c, col) => ResourceTile(
                  icon: Iconsax.calendar_1_copy,
                  color: col,
                  surfaceColor: Color.alphaBlend(
                    col.withValues(alpha: .12),
                    Colors.white,
                  ),
                  title: s.label,
                  subtitle:
                      '${s.subjects.length} subjects \u00b7 ${s.fileCount} files',
                  onTap: () => c.push('$base/${y.id}/${s.id}'),
                ),
              ),
            )
            .toList(),
      );
    }
    final se = y.semesters.where((s) => s.id == p[1]).firstOrNull;
    if (se == null) return _Resolved.missing();
    if (p.length == 2) {
      return _Resolved(
        title: se.label,
        trail: [k.shortTitle, y.label],
        levelName: 'Subjects',
        stats: [
          ('${se.subjects.length}', 'subjects'),
          ('${se.fileCount}', 'files'),
        ],
        items: se.subjects
            .map(
              (su) => _Item(
                su.label,
                (c, col) => ResourceTile(
                  icon: Iconsax.glass_copy,
                  color: col,
                  surfaceColor: Color.alphaBlend(
                    col.withValues(alpha: .12),
                    Colors.white,
                  ),
                  title: su.label,
                  subtitle:
                      '${su.sections.length} sections \u00b7 ${su.fileCount} files',
                  onTap: () => c.push('$base/${y.id}/${se.id}/${su.id}'),
                ),
              ),
            )
            .toList(),
      );
    }
    final su = se.subjects.where((s) => s.id == p[2]).firstOrNull;
    if (su == null) return _Resolved.missing();
    if (p.length == 3) {
      return _Resolved(
        title: su.label,
        trail: [y.label, se.label],
        levelName: 'Sections',
        stats: [('${su.topicCount}', 'topics'), ('${su.fileCount}', 'files')],
        items: su.sections
            .map(
              (sec) => _Item(
                sec.title,
                (c, col) => ResourceTile(
                  icon: Iconsax.folder_add_copy,
                  color: col,
                  surfaceColor: Color.alphaBlend(
                    col.withValues(alpha: .12),
                    Colors.white,
                  ),
                  title: sec.title,
                  subtitle:
                      '${sec.topics.length} topics \u00b7 ${sec.fileCount} files',
                  onTap: () =>
                      c.push('$base/${y.id}/${se.id}/${su.id}/${sec.id}'),
                ),
              ),
            )
            .toList(),
      );
    }
    final sec = su.sections.where((s) => s.id == p[3]).firstOrNull;
    if (sec == null) return _Resolved.missing();
    if (p.length == 4) {
      return _Resolved(
        title: sec.title,
        trail: [su.label],
        levelName: 'Topics',
        stats: [
          ('${sec.topics.length}', 'topics'),
          ('${sec.fileCount}', 'files'),
        ],
        items: sec.topics
            .map(
              (tp) => _Item(
                tp.title,
                (c, col) => ResourceTile(
                  icon: Iconsax.folder_2_copy,
                  color: col,
                  surfaceColor: Color.alphaBlend(
                    col.withValues(alpha: .12),
                    Colors.white,
                  ),
                  title: tp.title,
                  subtitle:
                      '${tp.files.length} file${tp.files.length == 1 ? '' : 's'}',
                  onTap: () => c.push(
                    '$base/${y.id}/${se.id}/${su.id}/${sec.id}/${tp.id}',
                  ),
                ),
              ),
            )
            .toList(),
      );
    }
    final tp = sec.topics.where((t) => t.id == p[4]).firstOrNull;
    if (tp == null) return _Resolved.missing();
    final trail = [y.label, se.label, su.label, sec.title, tp.title];
    return _Resolved(
      title: tp.title,
      trail: [su.label, sec.title],
      levelName: 'Files',
      stats: [('${tp.files.length}', 'files')],
      items: tp.files
          .where((f) => f.url.isNotEmpty)
          .map(
            (f) => _Item(
              f.displayTitle,
              (c, col) => FileTile(
                file: FileRef(
                  kind: k,
                  title: f.displayTitle,
                  url: f.url,
                  trail: trail,
                ),
                color: col,
              ),
            ),
          )
          .toList(),
    );
  }
}

class _Item {
  _Item(this.title, this.build);
  final String title;
  final Widget Function(BuildContext, Color) build;
}

class _Resolved {
  _Resolved({
    required this.levelName,
    required this.items,
    this.title,
    this.trail = const [],
    this.stats = const [],
  });
  factory _Resolved.missing() =>
      _Resolved(levelName: 'Not found', items: const [])..notFound = true;
  final String levelName;
  final String? title;
  final List<String> trail;
  final List<(String, String)> stats;
  final List<_Item> items;
  bool notFound = false;
}

/// File row with live offline status (watches only its own record).
class FileTile extends ConsumerWidget {
  const FileTile({
    super.key,
    required this.file,
    required this.color,
    this.compact = false,
  });
  final bool compact;
  final FileRef file;
  final Color color;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rec = ref.watch(downloadForUrlProvider(file.url));
    Widget? badge;
    if (rec?.isReady == true) {
      badge = const StatusPill(
        label: 'Saved offline',
        color: HColors.success,
        icon: Iconsax.archive_tick_copy,
      );
    } else if (rec?.status == DownloadStatus.downloading) {
      badge = const StatusPill(
        label: 'Downloading\u2026',
        color: HColors.info,
        icon: Iconsax.import_2_copy,
      );
    }
    return ResourceTile(
      icon: documentIconForName(file.title),
      color: documentColorForName(file.title),
      title: file.title,
      subtitle: !compact && file.trail.isNotEmpty ? file.trail.last : null,
      badge: compact ? null : badge,
      compact: compact,
      trailing: Icon(Iconsax.maximize_copy, size: 20, color: color),
      onTap: () => context.push('/viewer', extra: file),
    );
  }
}

/// Lectures (CONFIRMED pw_lectures_tree; YouTube videos play inside the app).
class LecturesScreen extends ConsumerWidget {
  const LecturesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(sectionEnabledProvider('lectures'));
    final async = ref.watch(lecturesProvider);
    Future<void> refresh() => refreshContent(ref, ['pw_lectures_tree']);
    Widget body;
    if (!enabled) {
      body = const SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyState(
          icon: Icons.play_disabled_rounded,
          title: 'Lectures are coming soon',
          message: 'The admin hasn\u2019t opened this section yet.',
        ),
      );
    } else if (async.hasError && !async.hasValue) {
      body = SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorState(
          message: 'Couldn\u2019t load lectures.',
          onRetry: refresh,
        ),
      );
    } else if (!async.hasValue) {
      body = const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(HSpace.screen),
          child: SkeletonList(),
        ),
      );
    } else {
      final years = async.value!.data;
      final rows = <Widget>[];
      for (final y in years) {
        for (final se in y.semesters) {
          for (final su in se.subjects) {
            if (su.lectures.isEmpty) continue;
            rows.add(
              Padding(
                padding: const EdgeInsets.only(
                  top: HSpace.md,
                  bottom: HSpace.xs,
                ),
                child: SectionHeader(title: '${su.label} \u00b7 ${y.label}'),
              ),
            );
            for (final l in su.lectures) {
              rows.add(
                ResourceTile(
                  icon: Iconsax.play_circle_copy,
                  color: HColors.lectures,
                  title: l.title,
                  subtitle: se.label,
                  trailing: const Icon(Iconsax.play_copy, size: 20),
                  onTap: () => l.uri == null
                      ? showHSnack(context, 'Link missing', error: true)
                      : context.push(
                          '/lecture-player',
                          extra: {'title': l.title, 'url': l.uri.toString()},
                        ),
                ),
              );
            }
          }
        }
      }
      body = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
        sliver: SliverList.list(
          children: [
            const HeroPanel(
              eyebrow: 'Video',
              title: 'Lectures',
              icon: Iconsax.play_circle_copy,
              color: HColors.lectures,
            ),
            ...rows.isEmpty
                ? [
                    const EmptyState(
                      icon: Iconsax.video_play_copy,
                      title: 'No lectures yet',
                    ),
                  ]
                : rows,
          ],
        ),
      );
    }
    return TabPage(title: 'Lectures', onRefresh: refresh, slivers: [body]);
  }
}
