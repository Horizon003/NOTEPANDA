import '../../study_progress/achievement_badge.dart';
import '../../auth/presentation/privacy_policy.dart';
import '../../pdf_studio/data/pdf_studio_repository.dart';
import '../../viewer/external_files.dart';
import '../data/reading_target.dart';
import 'shortcut_art.dart';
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
import '../../academics/presentation/discovery_widgets.dart';
import '../../content/data/content_providers.dart';
import '../../downloads/data/downloads_controller.dart';
import '../../downloads/domain/download_record.dart';
import '../../shell/app_shell.dart';
import '../../study_progress/study_tracker.dart';
import '../../study_progress/campus_rank_screen.dart';
import '../data/recent_controller.dart';
import 'home_dashboard_top.dart';
import 'announcement_carousel.dart';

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
    final name =
        profile?.firstName ?? user?.displayName?.split(' ').first ?? 'there';
    final settings = ref.watch(siteSettingsProvider);
    final recent = ref
        .watch(recentProvider)
        .where((item) => settings.sectionEnabled(item.file.kind.sectionId));
    final slides = ref.watch(announcementSlidesProvider);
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
      headerExtent: (26 + MediaQuery.textScalerOf(context).scale(42)).clamp(
        68.0,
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
              const HomeSearch(),
              const SizedBox(height: 12),
              ReadingBanner(target: latestReading(
                recent,
                ref.watch(pdfStudioHistoryProvider),
                ref.watch(externalHistoryProvider),
              )),
              const SizedBox(height: 12),
              const _StudyStats(),
              const SizedBox(height: 8),
              const _HomeQuickActions(),
              const SizedBox(height: 16),
              const HomeDashboardTop(),
              if (downloadLabels.isNotEmpty)
                Wrap(
                  spacing: 4,
                  children: [
                    for (final label in downloadLabels)
                      TextButton(
                        onPressed: () => context.go('/downloads'),
                        child: Text(
                          label,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              if (ref.watch(boolPrefProvider('pref_announcements')) &&
                  slides.isNotEmpty) ...[
                const SizedBox(height: 8),
                AnnouncementCarousel(slides: slides),
                const SizedBox(height: 8),
              ],
              if (recent.isNotEmpty) ...[
                SectionHeader(
                  title: 'Recently opened',
                  action: 'Clear',
                  onAction: () async {
                    if (await confirmDialog(
                      context,
                      title: 'Clear recent history?',
                      message:
                          'Only recently opened history will be cleared. Your files stay saved.',
                      confirm: 'Clear history',
                    )) {
                      await ref.read(recentProvider.notifier).clear();
                    }
                  },
                ),
                for (final item in recent.take(3))
                  FileTile(
                    file: item.file,
                    color: HColors.notes,
                    compact: true,
                  ),
              ],
              const SizedBox(height: 14),
              const SubjectDiscovery(compact: true),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlanCards extends StatelessWidget {
  const _PlanCards();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final large = MediaQuery.textScalerOf(context).scale(22) > 22 * 1.3;
    Widget planCard({required bool library, bool paired = false}) {
      final title = library ? 'Study library' : 'Office workspace';
      final semantic = library ? 'Study Library' : 'Office Workspace';
      final route = library ? '/study' : '/pdf-studio';
      final color = library ? HColors.apricot : HColors.blue;
      return HCard(
        color: color,
        radius: 24,
        shadow: false,
        semanticLabel: semantic,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: t.brightness == Brightness.dark
              ? (library
                    ? const [Color(0xff473429), Color(0xff352c2c)]
                    : const [Color(0xff303b56), Color(0xff272c3b)])
              : library
              ? [const Color(0xffd9d1ff), const Color(0xffeee6fc)]
              : [const Color(0xffc5e8df), const Color(0xffe7f5f1)],
        ),
        padding: const EdgeInsets.all(14),
        onTap: () => context.go(route),
        onLongPress: () => showCardPreview(
          context,
          title: semantic,
          description: library
              ? 'Explore professional-year notes, practice MCQs, past papers and guide books. Continue with your subjects at your own pace.'
              : 'Scan pages, import PDFs, crop and organise documents, annotate files and search recognised text.',
          asset: library ? 'action-notes' : 'action-scan',
          color: color,
          onOpen: () => context.go(route),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: t.textTheme.headlineSmall?.copyWith(
                fontSize: 17,
                height: 1.18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              library
                  ? 'Notes, MCQs & past papers'
                  : 'Scan, edit & create PDFs',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            if (paired) const Spacer(),
            Align(
              alignment: Alignment.centerRight,
              child: HAssetIcon(library ? 'study-kit' : 'office-kit', size: 70),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final stack =
            large || box.maxWidth < MediaQuery.textScalerOf(context).scale(326);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stack) ...[
              planCard(library: true),
              const SizedBox(height: 12),
              planCard(library: false),
            ] else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: planCard(library: true, paired: true)),
                    const SizedBox(width: 12),
                    Expanded(child: planCard(library: false, paired: true)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HomeQuickActions extends ConsumerStatefulWidget {
  const _HomeQuickActions();

  @override
  ConsumerState<_HomeQuickActions> createState() => _QuickState();
}

class _QuickState extends ConsumerState<_HomeQuickActions> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(siteSettingsProvider);
    final profile = ref.watch(profileProvider).valueOrNull;
    final actions = [
      if (settings.sectionEnabled('notes')) ('notes', 'Notes', '/study/notes'),
      if (settings.sectionEnabled('special')) ('books', 'Books', '/study/special'),
      if (settings.sectionEnabled('papers')) ('papers', 'Past papers', '/study/papers'),
      ('scan', 'Scan', '/create-pdf?source=camera'),
      if (settings.sectionEnabled('mcqs')) ('mcqs', 'MCQs', '/study/mcqs'),
      ('pdf', 'PDF tools', '/pdf-studio'),
      if (expanded) ('downloads', 'Downloads', '/downloads'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('Quick access', style: Theme.of(context).textTheme.titleLarge)),
          TextButton(
            key: const ValueKey('home-see-all'),
            onPressed: () => setState(() => expanded = !expanded),
            child: Text(expanded ? 'Show less' : 'See all'),
          ),
        ]),
        LayoutBuilder(builder: (context, box) {
          final min = MediaQuery.textScalerOf(context).scale(88);
          final columns = (box.maxWidth / min).floor().clamp(1, 3);
          final width = (box.maxWidth - 8 * (columns - 1)) / columns;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (id, label, route) in actions)
              SizedBox(
                width: width,
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  elevation: 2,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('home-action-$id'),
                    onTap: () => context.push(route),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(children: [
                        if (id == 'downloads')
                          const Icon(Icons.download_rounded, size: 54)
                        else
                          CustomPaint(size: const Size.square(54), painter: ShortcutArt(id)),
                        const SizedBox(height: 4),
                        Text(label, style: Theme.of(context).textTheme.labelLarge,
                            textAlign: TextAlign.center),
                      ]),
                    ),
                  ),
                ),
              ),
          ]);
        }),
        if (expanded) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your plan',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('home-professional-badge'),
                    onPressed: () => context.push('/profile'),
                    child: Text(
                      profile?.professionalYear == null
                          ? 'Your year'
                          : 'Year ${profile!.professionalYear}',
                    ),
                  ),
                ],
              ),
          const _PlanCards(),
        ],
      ],
    );
  }
}

class _StudyStats extends ConsumerWidget {
  const _StudyStats();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(studyTrackerProvider);
    final streak = ref.watch(rewardProvider).streak;
    final board = ref.watch(campusBoardProvider('semester')).valueOrNull;
    final entries = [
      (
        "$streak ${streak == 1 ? "day" : "days"}",
        'Streak',
        '/study-streak',
        'icon-streak',
      ),
      (
        '${p.weekSeconds ~/ 3600}h ${(p.weekSeconds ~/ 60) % 60}m',
        'This week',
        '/study-progress',
        'icon-time',
      ),
      (
        board?.mine?.rank == null ? '—' : '#${board!.mine!.rank}',
        'Overall rank',
        '/campus-rank',
        'icon-rank',
      ),
    ];
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final stacked = scale > 1.35;
    final compact = MediaQuery.sizeOf(context).width < 390 * scale;
    Widget metric((String, String, String, String) e) {
      final icon = switch (e.$4) {
        'icon-streak' => const Icon(Icons.local_fire_department_rounded, color: Colors.deepOrange),
        'icon-time' => const Icon(Icons.bar_chart_rounded, color: Colors.blue),
        _ => const Icon(Icons.emoji_events_rounded, color: Colors.amber),
      };
      final text = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(e.$1, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        Text(e.$2, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
      ]);
      return InkWell(
        key: e.$2 == 'Streak' && !ref.watch(rewardProvider).claimedToday
            ? const ValueKey('home-claim-streak') : null,
        onTap: () => context.push(e.$3),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: compact && !stacked
              ? Column(children: [icon, text])
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  icon, const SizedBox(width: 4), Flexible(child: text),
                ]),
        ),
      );
    }

    return Material(
      key: const ValueKey('home-statistics'),
      color: theme.colorScheme.surfaceContainerLow,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: stacked
          ? Column(children: [
              for (final entry in entries) ...[
                if (entry != entries.first) const Divider(height: 1),
                metric(entry),
              ],
            ])
          : IntrinsicHeight(child: Row(children: [
              for (final entry in entries) ...[
                if (entry != entries.first)
                  const VerticalDivider(width: 1, indent: 12, endIndent: 12),
                Expanded(child: metric(entry)),
              ],
            ])),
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

class _HomeHeader extends ConsumerStatefulWidget {
  const _HomeHeader({required this.name, this.photoUrl});
  final String name;
  final String? photoUrl;
  @override
  ConsumerState<_HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends ConsumerState<_HomeHeader> {
  bool showPoints = true;
  @override
  Widget build(BuildContext context) {
    final reward = ref.watch(rewardProvider);
    final theme = Theme.of(context);
    final large = MediaQuery.textScalerOf(context).scale(14) > 20;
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
                    child: ProfileAvatar(
                      photoUrl: widget.photoUrl,
                      radius: 21,
                      fallback: widget.name,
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
                    const Text('Assalamu Alaikum', maxLines: 1,
                        overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12)),
                  Row(children: [
                    Flexible(child: Text(
                      widget.name,
                      key: const ValueKey('home-greeting'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700, height: 1.1,
                      ),
                    )),
                    const AchievementBadge(),
                  ]),
                ],
              ),
            ),
            if (showPoints)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .23),
                child: TextButton(
                  onPressed: () => setState(() => showPoints = false),
                  child: FittedBox(
                    child: Text('★ ${reward.points} pts',
                        semanticsLabel: 'My Points ${reward.points}',
                        style: theme.textTheme.labelLarge),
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
