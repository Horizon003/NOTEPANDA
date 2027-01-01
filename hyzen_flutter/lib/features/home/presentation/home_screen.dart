import '../../viewer/external_files.dart';
import '../../pdf_studio/data/pdf_studio_repository.dart';
import '../../pdf_studio/presentation/office_file_actions.dart';
import 'dart:math' as math;
import '../../../core/widgets/rhythm.dart';
import '../../../core/widgets/main_dock.dart';
import 'package:hyzen_pharmd/core/widgets/spot.dart';

import '../../study_progress/achievement_badge.dart';
import '../../auth/presentation/privacy_policy.dart';
import '../../study_progress/reward_controller.dart';
import '../../../core/widgets/polish_ui.dart';
import '../../search/presentation/home_search.dart';
import '../../notifications/notifications_screen.dart';
import '../../notifications/image_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../academics/domain/models.dart';
import '../../academics/presentation/library_screens.dart';

import '../../content/data/content_providers.dart';
import '../../downloads/data/downloads_controller.dart';
import '../../downloads/domain/download_record.dart';
import '../../shell/app_shell.dart';
import '../../study_progress/study_tracker.dart';
import '../../study_progress/campus_rank_screen.dart';
import '../data/recent_controller.dart';
import 'home_dashboard_top.dart';

final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
String homeGreeting(DateTime time) {
  if (time.hour < 5 || time.hour >= 23) return 'Good night';
  if (time.hour < 12) return 'Good morning';
  if (time.hour < 16) return 'Good afternoon';
  return 'Good evening';
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;
    final user = ref.watch(authStateProvider).valueOrNull;
    final firstName = profile?.firstName ?? '';
    final fallback = user?.displayName?.trim().split(' ').first ?? '';
    final name = firstName.isNotEmpty
        ? firstName
        : fallback.isNotEmpty
        ? fallback
        : 'Student';
    final settings = ref.watch(siteSettingsProvider);
    final recent = ref
        .watch(recentProvider)
        .where((item) => settings.sectionEnabled(item.file.kind.sectionId));

    final lastRead = recent.firstOrNull;
    final clearedAt = DateTime.tryParse(
      ref.watch(sharedPrefsProvider).getString(resumeCutoffKey) ?? '',
    );
    final workspace = ref.watch(pdfStudioHistoryProvider).where((file) {
      final opened = file.lastOpenedAt;
      return opened != null &&
          (clearedAt == null || opened.isAfter(clearedAt)) &&
          !file.internalFilePath.toLowerCase().endsWith('.zip');
    }).firstOrNull;
    final device = ref
        .watch(externalHistoryProvider)
        .where((file) => file.confirmed)
        .firstOrNull;
    String? resumeTitle;
    VoidCallback? resume;
    DateTime? latest = clearedAt;
    if (lastRead != null) {
      latest = lastRead.openedAt;
      resumeTitle = lastRead.file.title;
      resume = () => context.push('/viewer', extra: lastRead.file);
    }
    if (workspace != null &&
        (latest == null || workspace.lastOpenedAt!.isAfter(latest))) {
      latest = workspace.lastOpenedAt;
      resumeTitle = workspace.visibleTitle;
      resume = () => openStudioReader(context, workspace, resume: true);
    }
    if (device != null &&
        device.openedAt.millisecondsSinceEpoch > 0 &&
        (latest == null || device.openedAt.isAfter(latest))) {
      resumeTitle = device.title;
      resume = () => context.push(
        '/imported-viewer?id=${Uri.encodeQueryComponent(device.id)}',
        extra: device,
      );
    }

    final downloads = ref.watch(downloadsProvider).values;
    final saved = downloads.where((r) => r.isAvailableOffline).length;
    final fresh = downloads
        .where((r) => r.isAvailableOffline && r.unopened)
        .length;
    final active = downloads
        .where((r) => r.status == DownloadStatus.downloading)
        .length;
    final downloadLabels = [
      if (saved > 0) '$saved Saved',
      if (fresh > 0) '$fresh New',
      if (active > 0) '$active Downloading',
    ];
    return TabPage(
      title: 'Home',
      headerExtent: (24 + MediaQuery.textScalerOf(context).scale(44)).clamp(
        64.0,
        200.0,
      ),
      integratedHeader: true,
      header: _HomeHeader(
        name: name,
        photoUrl: ProfileAvatar.resolveUrl(profile?.photoUrl, user?.photoURL),
      ),
      onRefresh: () => refreshContent(ref, [
        'pw_settings',
        'pw_announcement',
        ...LibraryKind.values.map((k) => k.storageKey),
      ]),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.list(
            children: [
              HomeDashboardTop(resumeTitle: resumeTitle, onResume: resume),
              const SizedBox(height: 6),
              const HomeSearch(),
              const SizedBox(height: 10),
              const _StudyStats(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quick access',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('home-see-all'),
                    onPressed: () => context.go('/study'),
                    child: const Text('See all'),
                  ),
                ],
              ),
            ],
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            // Scroll offset must not affect card sizing while the user scrolls.
            final available =
                constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent -
                MainDock.contentInset(context) -
                124;
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _HomeQuickActions(available: available),
              ),
            );
          },
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.list(
            children: [
              const SizedBox(height: 8),
              const HomeDashboardTop.calendar(),
              if (downloadLabels.isNotEmpty)
                Wrap(
                  spacing: 4,
                  children: [
                    for (final label in downloadLabels)
                      TextButton(
                        onPressed: () => context.go('/downloads'),
                        child: Text(
                          label,
                          style: const TextStyle(fontSize: HType.caption),
                        ),
                      ),
                  ],
                ),
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 16),
                HCard(
                  shadow: false,
                  radius: 24,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      SectionHeader(
                        title: 'Continue reading',
                        action: 'Clear',
                        onAction: () async {
                          if (await confirmDialog(
                            context,
                            title: 'Clear recent history?',
                            message:
                                'Only recently opened history will be cleared. Your files stay saved.',
                            confirm: 'Clear history',
                          )) {
                            await clearReadingHistory(ref);
                          }
                        },
                      ),
                      _ReadingList(items: recent.toList(), owner: user?.uid),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadingList extends StatefulWidget {
  const _ReadingList({required this.items, required this.owner});
  final String? owner;
  final List<RecentItem> items;
  @override
  State<_ReadingList> createState() => _ReadingListState();
}

class _ReadingListState extends State<_ReadingList> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final item in widget.items.take(expanded ? widget.items.length : 3))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FileTile(
              file: item.file,
              color: kindColor(item.file.kind),
              compact: true,
            ),
            if (item.position case final PdfPosition pos)
              Consumer(
                builder: (context, ref, _) {
                  final record = ref.watch(
                    downloadForUrlProvider(item.file.url),
                  );
                  if (record?.isReady != true ||
                      !pos.matches(widget.owner, record?.savedAt)) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: pos.page / pos.total,
                            semanticsLabel: 'Reading position',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: TextButton(
                            onPressed: () =>
                                context.push('/viewer', extra: item.file),
                            child: Text('Resume · ${pos.page}/${pos.total}'),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                '${item.file.kind.title} · ${MaterialLocalizations.of(context).formatShortDate(item.openedAt.toLocal())}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      if (widget.items.length > 3)
        TextButton(
          onPressed: () => setState(() => expanded = !expanded),
          child: Text(
            expanded ? 'Show less' : 'View all (${widget.items.length})',
          ),
        ),
    ],
  );
}

class _HomeQuickActions extends ConsumerWidget {
  const _HomeQuickActions({required this.available});
  final double available;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(
      sectionEnabledProvider(LibraryKind.notes.sectionId),
    );
    final items = [
      if (notes) ('notes', 'Open notes', 'Notes', '/study/notes', Spot.notes),
      if (ref.watch(sectionEnabledProvider('special')))
        (
          'books',
          'Open special books and notes',
          'Books',
          '/study/special',
          Spot.books,
        ),
      if (ref.watch(sectionEnabledProvider('papers')))
        (
          'papers',
          'Open past papers',
          'Past papers',
          '/study/papers',
          Spot.papers,
        ),
      (
        'scan',
        'Scan a document',
        'Scan',
        '/create-pdf?source=camera',
        Spot.scan,
      ),
      (
        'downloads',
        'Open downloads',
        'Downloads',
        '/downloads',
        Spot.downloads,
      ),
      ('tools', 'Open workspace', 'Workspace', '/pdf-studio', Spot.workspace),
    ];
    final t = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final n =
            box.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(14) > 17
            ? 2
            : 3;
        const gap = 8.0;
        final width = (box.maxWidth - gap * (n - 1)) / n;
        final rows = (items.length / n).ceil();
        final height = ((available - gap * (rows - 1)) / rows)
            .clamp(94.0, math.max(94.0, math.min(width * 1.1, 160.0)))
            .toDouble();
        final iconSize = (height * .51).clamp(44.0, 76.0);
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final a in items)
              SizedBox(
                width: width,
                child: Tooltip(
                  message: a.$2,
                  child: Material(
                    color: t.colorScheme.surface,
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      key: ValueKey('home-action-${a.$1}'),
                      onLongPress: a.$1 == 'notes' || a.$1 == 'tools'
                          ? () {
                              final library = a.$1 == 'notes';
                              final semantic = library
                                  ? 'Study Library'
                                  : 'Office Workspace';
                              final route = library ? '/study' : '/pdf-studio';

                              showCardPreview(
                                context,
                                title: semantic,
                                description: library
                                    ? 'Explore professional-year notes, practice MCQs, past papers and guide books. Continue with your subjects at your own pace.'
                                    : 'Scan pages, import PDFs, crop and organise documents, annotate files and search recognised text.',
                                asset: library ? 'action-notes' : 'action-scan',
                                color: t.colorScheme.surface,
                                onOpen: () => context.go(route),
                              );
                            }
                          : null,
                      onTap: () => a.$1 == 'tools'
                          ? context.go(a.$4)
                          : context.push(a.$4),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: height),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 3,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SpotArt(a.$5, size: iconSize),
                              const SizedBox(height: 5),
                              Text(
                                a.$3,
                                textAlign: TextAlign.center,
                                style: t.textTheme.labelMedium?.copyWith(
                                  color: t.colorScheme.onSurface,
                                  fontSize: width < 98 ? 13 : 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StudyStats extends ConsumerWidget {
  const _StudyStats();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(studyTrackerProvider);
    final reward = ref.watch(rewardProvider);
    final streak = reward.streak;
    final board = ref.watch(campusBoardProvider('semester')).valueOrNull;
    final entries = [
      (
        "$streak ${streak == 1 ? "day" : "days"}",
        'Streak',
        '/study-streak',
        'icon-streak',
      ),
      (
        p.weekSeconds < 3600
            ? '${p.weekSeconds ~/ 60} min'
            : '${p.weekSeconds ~/ 3600}h ${(p.weekSeconds ~/ 60) % 60}m',
        'This week',
        '/study-progress',
        'icon-time',
      ),
      (
        board?.mine?.rank == null ? '—' : '#${board!.mine!.rank}',
        'Rank',
        '/campus-rank',
        'icon-rank',
      ),
    ];
    final theme = Theme.of(context);
    final claim = !reward.claimedToday;
    final animate = ref.watch(boolPrefProvider('pref_ambient_motion'));
    final large = MediaQuery.textScalerOf(context).scale(14) > 20;
    Widget metric(int i) {
      final item = entries[i];
      final pending = i == 0 && claim;
      final art = Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: pending
              ? HColors.notebookYellow
              : theme.scaffoldBackgroundColor,
          border: Border.all(
            color: pending
                ? HColors.deepYellow
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SpotArt(
              const [Spot.streak, Spot.progress, Spot.rank][i],
              size: pending ? 30 : 36,
            ),
            if (pending)
              SizedBox(
                height: 13,
                width: 34,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Claim',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: HColors.ink,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
      final mark = pending && animate
          ? Rhythm(
              effect: (phase, child) {
                final pulse = math.sin(math.pi * phase);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: HColors.notebookYellow.withValues(
                          alpha: .48 * pulse,
                        ),
                        blurRadius: 10 * pulse,
                        spreadRadius: 4 * pulse,
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: art,
            )
          : art;
      final labels = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            item.$1,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          Text(
            item.$2,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.25),
          ),
        ],
      );
      return Semantics(
        button: true,
        child: InkWell(
          key: ValueKey(pending ? 'home-claim-streak' : item.$4),
          onTap: () => context.push(item.$3),
          borderRadius: BorderRadius.circular(18),
          child: large
              ? Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      mark,
                      const SizedBox(width: 8),
                      Expanded(child: labels),
                    ],
                  ),
                )
              : Column(children: [mark, const SizedBox(height: 3), labels]),
        ),
      );
    }

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: large
            ? Column(
                children: [for (var i = 0; i < entries.length; i++) metric(i)],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < entries.length; i++)
                    Expanded(child: metric(i)),
                ],
              ),
      ),
    );
  }
}

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final String doc;
  @override
  Widget build(BuildContext context) {
    if (doc == 'privacy') {
      return const Scaffold(
        appBar: HTopBar(title: 'Privacy Policy'),
        body: SafeArea(child: PrivacyDetails()),
      );
    }
    const title = 'Terms of Use';
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: HTopBar(title: title),
      body: HBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              HSpace.screen,
              80,
              HSpace.screen,
              HSpace.screen,
            ),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final (heading, body) in const [
                  (
                    'Your account',
                    'Use accurate details and keep your sign-in information private. If you suspect someone else has access, reset your password and contact us.',
                  ),
                  (
                    'Learning materials',
                    'Use notes, books and lectures for study. Respect the rights of authors and teachers. Download or share material only when you have permission.',
                  ),
                  (
                    'Your work',
                    'You keep your rights to your own work. Keep a backup of important files before clearing app data or changing devices.',
                  ),
                  (
                    'Fair study and rankings',
                    'Earn points through your own study and activity. Do not automate claims, manipulate scores or impersonate another learner.',
                  ),
                  (
                    'Availability',
                    'Online resources can change or become unavailable. Verify important information with your institution.',
                  ),
                  (
                    'Support and account closure',
                    'Use Contact in the app to report a problem, request account closure or ask about these terms. See the Privacy Policy for how we handle information.',
                  ),
                ]) ...[
                  Text(heading, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(body, style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.name, this.photoUrl});
  final String name;
  final String? photoUrl;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reward = ref.watch(rewardProvider);
    final theme = Theme.of(context);
    final large =
        MediaQuery.textScalerOf(context).scale(14) > 20 &&
        MediaQuery.sizeOf(context).width < 480;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Tooltip(
              message: 'Profile & settings',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => showAccountMenu(context),
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: AvatarRing(
                      child: ProfileAvatar(
                        photoUrl: photoUrl,
                        radius: 20,
                        fallback: name,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!large)
                    Text(
                      'Assalamu Alaikum',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: MediaQuery.sizeOf(context).width < 350
                            ? 12
                            : 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  Flexible(
                    child: Row(
                      children: [
                        Flexible(
                          child: Tooltip(
                            message: name,
                            child: Text(
                              name,
                              key: const ValueKey('home-greeting'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                height: 1.25,
                              ),
                            ),
                          ),
                        ),
                        const AchievementBadge(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Tooltip(
              message: 'View points and rewards',
              child: InkWell(
                onTap: () => context.push('/study-streak'),
                borderRadius: BorderRadius.circular(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                    maxWidth: 92,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: HColors.notebookYellow,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: HColors.ink,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${reward.points} pts',
                                  semanticsLabel: '${reward.points} points',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: HColors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            HGlassButton(
              key: homeNoticeBellKey,
              icon: 'icon-bell',
              label: 'Notifications',
              badge: ref
                  .watch(notificationsProvider)
                  .where((m) => m['read'] != true)
                  .length,
              onTap: () => context.push('/notifications'),
            ),
          ],
        ),
      ),
    );
  }
}
