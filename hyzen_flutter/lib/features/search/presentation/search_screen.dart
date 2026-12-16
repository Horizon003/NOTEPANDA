import 'package:iconsax_flutter/iconsax_flutter.dart';
import '../../downloads/data/downloads_controller.dart';
import '../data/search_scope.dart';
import 'home_search.dart';
import 'package:flutter/material.dart';
import '../../../app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/utils/links.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../home/data/recent_controller.dart';
import '../../academics/presentation/discovery_widgets.dart';
import '../../academics/presentation/library_screens.dart';
import '../../academics/domain/models.dart';
import '../../content/data/content_providers.dart';
import '../../content/data/content_source.dart';
import '../../downloads/domain/download_record.dart';
import '../../shell/app_shell.dart';
import '../data/search_index.dart';
import '../data/ocr_index.dart';
import '../../../app/safe_nav.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    this.focusSearch = false,
    this.initialQuery = '',
    this.initialScope = SearchScope.all,
  });
  final bool focusSearch;
  final String initialQuery;
  final SearchScope initialScope;
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late String _q = widget.initialQuery;
  late SearchScope _scope = widget.initialScope;
  HitType? _only;

  static const _filters = <(HitType?, String)>[
    (null, 'All'),
    (HitType.file, 'Files'),
    (HitType.subject, 'Subjects'),
    (HitType.topic, 'Topics'),
    (HitType.section, 'Sections'),
    (HitType.lecture, 'Lectures'),
    (HitType.product, 'Shop'),
    (HitType.blog, 'Blog'),
  ];

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery ||
        oldWidget.initialScope != widget.initialScope) {
      _q = widget.initialQuery;
      _scope = widget.initialScope;
      _only = null;
    }
  }

  IconData _icon(HitType t) => switch (t) {
    HitType.subject => Iconsax.glass_copy,
    HitType.section => Iconsax.folder_add_copy,
    HitType.topic => Iconsax.folder_2_copy,
    HitType.file => Iconsax.document_1_copy,
    HitType.lecture => Iconsax.play_circle_copy,
    HitType.product => Iconsax.bag_2_copy,
    HitType.blog => Iconsax.note_text_copy,
  };

  @override
  Widget build(BuildContext context) {
    final session =
        '${ref.watch(sessionRevisionProvider)}:${ref.watch(searchRevisionProvider)}';
    ref.listen(sessionRevisionProvider, (_, __) {
      setState(() {
        _q = '';
        _scope = SearchScope.all;
        _only = null;
      });
    });
    ref.listen(searchRevisionProvider, (_, __) {
      setState(() {
        _q = '';
        _scope = SearchScope.all;
        _only = null;
      });
    });
    final index = ref.watch(searchIndexProvider);
    ref.watch(ocrIndexProvider);
    final hits = [
      ...runSearch(
        scopedIndex(index, ref.watch(downloadsProvider).values, _scope),
        _q,
        only: _only,
      ),
      if (_scope == SearchScope.all &&
          _q.trim().isNotEmpty &&
          (_only == null || _only == HitType.file))
        for (final result in ref.read(ocrIndexProvider.notifier).search(_q))
          SearchHit(
            type: HitType.file,
            title: result.documentName,
            subtitle: 'Page ${result.page} · OCR · ${result.snippet}',
            route: '/pdf-studio/viewer/${result.documentId}',
            studioFileId: result.documentId,
            page: result.page,
          ),
    ];
    final settings = ref.watch(siteSettingsProvider);
    final recent = _q.isEmpty
        ? ref
              .watch(recentProvider)
              .where((r) => settings.sectionEnabled(r.file.kind.sectionId))
              .take(3)
        : const <RecentItem>[];
    bool available(HitType? type) => switch (type) {
      HitType.product =>
        _scope == SearchScope.all &&
            settings.sectionEnabled('shop') &&
            !settings.shopComingSoon,
      HitType.blog =>
        _scope == SearchScope.all && settings.sectionEnabled('blog'),
      HitType.lecture =>
        _scope == SearchScope.all && settings.sectionEnabled('lectures'),
      _ => true,
    };
    final keys = switch (_scope) {
      SearchScope.downloads => const <String>[],
      SearchScope.notes => [
        if (settings.sectionEnabled('notes')) LibraryKind.notes.storageKey,
      ],
      SearchScope.books => [
        if (settings.sectionEnabled('special')) LibraryKind.special.storageKey,
      ],
      SearchScope.lectures => [
        if (settings.sectionEnabled('lectures')) 'pw_lectures_tree',
      ],
      SearchScope.all => [
        for (final k in LibraryKind.values)
          if (settings.sectionEnabled(k.sectionId)) k.storageKey,
        if (available(HitType.lecture)) 'pw_lectures_tree',
        if (available(HitType.blog)) 'pw_blogs',
        if (available(HitType.product)) 'pw_products',
      ],
    };
    final sources = keys.map((k) => ref.watch(contentProvider(k))).toList();
    final loading = sources.any((s) => s.isLoading && !s.hasValue);
    final failed = sources.any((s) => s.hasError && !s.hasValue);
    return TabPage(
      title: 'Search',
      subtitle: 'Find notes, topics and files',
      onRefresh: keys.isEmpty ? null : () => refreshContent(ref, keys),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HSearchField(
                  key: ValueKey(
                    '$session:${widget.initialQuery}:${widget.initialScope}',
                  ),
                  hint: 'Notes, books, lectures, downloads…',
                  initial: _q,
                  autofocus: widget.focusSearch,
                  onChanged: (v) => setState(() {
                    _q = v;
                    if (v.isEmpty) {
                      _only = null;
                      _scope = SearchScope.all;
                    }
                  }),
                ),
                const Gap(HSpace.sm),
                if (_q.isNotEmpty) ...[
                  SearchScopePills(
                    value: _scope,
                    onChanged: (scope) => setState(() {
                      _scope = scope;
                      _only = null;
                    }),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            loading
                                ? 'Searching…'
                                : hits.length == 1
                                ? '1 result'
                                : '${hits.length} results',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                      if (_scope != SearchScope.downloads &&
                          _scope != SearchScope.lectures)
                        Flexible(
                          child: PopupMenuButton<int>(
                            tooltip: 'More search filters',
                            onSelected: (index) =>
                                setState(() => _only = _filters[index].$1),
                            itemBuilder: (_) => [
                              for (var i = 0; i < _filters.length; i++)
                                if (available(_filters[i].$1))
                                  CheckedPopupMenuItem(
                                    value: i,
                                    checked: _filters[i].$1 == _only,
                                    child: Text(_filters[i].$2),
                                  ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Iconsax.setting_4_copy, size: 18),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _only == null
                                          ? 'Filter'
                                          : _filters
                                                .firstWhere(
                                                  (e) => e.$1 == _only,
                                                )
                                                .$2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const Gap(HSpace.sm),
              ],
            ),
          ),
        ),
        if (_q.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
            sliver: SliverList.list(
              children: [
                if (recent.isNotEmpty) ...[
                  const SectionHeader(title: 'Recently opened'),
                  for (final item in recent)
                    FileTile(
                      file: item.file,
                      color: kindColor(item.file.kind),
                      compact: true,
                    ),
                  const Gap(12),
                ],
                if (LibraryKind.values.any(
                  (k) => settings.sectionEnabled(k.sectionId),
                )) ...[
                  const SectionHeader(title: 'Browse categories'),
                  const Gap(6),
                  const LibraryShortcuts(),
                  const Gap(16),
                ],
                const SubjectDiscovery(),
              ],
            ),
          )
        else if (hits.isEmpty && loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(HSpace.screen),
              child: SkeletonList(),
            ),
          )
        else if (hits.isEmpty && failed)
          SliverToBoxAdapter(
            child: ErrorState(
              message:
                  'Some resources could not load. Connect and refresh to search them.',
              onRetry: () => refreshContent(ref, keys),
            ),
          )
        else if (hits.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: Iconsax.search_status_copy,
              title: 'No results',
              message: _scope == SearchScope.all && _only == null
                  ? 'Try fewer or different words.'
                  : 'Try the same words across all resources.',
              action: _scope == SearchScope.all && _only == null
                  ? null
                  : TextButton.icon(
                      icon: const Icon(Iconsax.search_normal_1_copy),
                      label: const Text('Search all resources'),
                      onPressed: () => setState(() {
                        _scope = SearchScope.all;
                        _only = null;
                      }),
                    ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
            sliver: SliverList.builder(
              itemCount: hits.length,
              itemBuilder: (c, i) {
                final h = hits[i];
                final color = h.kind != null
                    ? kindColor(h.kind!)
                    : (h.type == HitType.lecture
                          ? HColors.lectures
                          : HColors.primary);
                return ResourceTile(
                  icon: _icon(h.type),
                  color: color,
                  eyebrow: h.type.name,
                  title: h.title,
                  subtitle: h.subtitle,
                  onTap: () {
                    if (h.studioFileId != null) {
                      final page = h.page;
                      c.push(
                        '/pdf-studio/viewer/${h.studioFileId}'
                        '${page != null ? '?page=$page' : ''}',
                      );
                    } else if (h.type == HitType.file &&
                        h.url != null &&
                        h.kind != null) {
                      c.push(
                        '/viewer',
                        extra: FileRef(
                          kind: h.kind!,
                          title: h.title,
                          url: h.url!,
                          trail: h.trail,
                        ),
                      );
                    } else if (h.type == HitType.lecture && h.url != null) {
                      openLink(c, h.url!);
                    } else {
                      c.open(h.route);
                    }
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}
