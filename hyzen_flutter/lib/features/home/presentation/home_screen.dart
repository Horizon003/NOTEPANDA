import 'dart:math' as math;
import '../../../core/widgets/rhythm.dart';
import 'package:hyzen_pharmd/core/widgets/spot.dart';
import '../../../core/widgets/streak_art.dart';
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
    final name =
        profile?.firstName ?? user?.displayName?.split(' ').first ?? 'there';
    final settings = ref.watch(siteSettingsProvider);
    final recent = ref
        .watch(recentProvider)
        .where((item) => settings.sectionEnabled(item.file.kind.sectionId));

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
      headerExtent: (58 + MediaQuery.textScalerOf(context).scale(42)).clamp(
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
              const HomeDashboardTop(),
              const SizedBox(height: 6),
              const HomeSearch(),
              const SizedBox(height: 6),
              const _StudyStats(),
              const SizedBox(height: 4),
              const _HomeQuickActions(),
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
                            await ref.read(recentProvider.notifier).clear();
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
  const _HomeQuickActions();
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
      ('tools', 'More tools', 'More tools', '/pdf-studio', Spot.pdf),
    ];
    final t = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final n =
            box.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(14) > 17
            ? 2
            : 3;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quick access', style: t.textTheme.titleLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final a in items)
                  SizedBox(
                    width: (box.maxWidth - 8 * (n - 1)) / n,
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
                                  final route = library
                                      ? '/study'
                                      : '/pdf-studio';

                                  showCardPreview(
                                    context,
                                    title: semantic,
                                    description: library
                                        ? 'Explore professional-year notes, practice MCQs, past papers and guide books. Continue with your subjects at your own pace.'
                                        : 'Scan pages, import PDFs, crop and organise documents, annotate files and search recognised text.',
                                    asset: library
                                        ? 'action-notes'
                                        : 'action-scan',
                                    color: t.colorScheme.surface,
                                    onOpen: () => context.go(route),
                                  );
                                }
                              : null,
                          onTap: () => a.$1 == 'tools'
                              ? context.go(a.$4)
                              : context.push(a.$4),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
                              horizontal: 3,
                            ),
                            child: Column(
                              children: [
                                SpotArt(a.$5, size: 28),
                                const SizedBox(height: 1),
                                Text(
                                  a.$3,
                                  textAlign: TextAlign.center,
                                  style: t.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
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
    final motion = ref.watch(boolPrefProvider('pref_ambient_motion'));
    return LayoutBuilder(
      builder: (context, c) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final size = math.min(66.0, c.maxWidth / 3 - 8);
        final enlarged = scale > 1.15;
        final columns = scale > 1.6 ? 1 : 3;
        final claim = !reward.claimedToday;
        Widget metric(int i) {
          final e = entries[i];
          final prompt = claim && i == 0;
          final value = Text(
            e.$1,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          );
          final face = Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.surface,
              border: Border.all(
                color: prompt
                    ? HColors.notebookYellow
                    : theme.colorScheme.outlineVariant,
                width: prompt ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SpotArt(
                  [Spot.streak, Spot.progress, Spot.rank][i],
                  size: enlarged ? 40 : size * .42,
                ),
                if (!enlarged)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(fit: BoxFit.scaleDown, child: value),
                  ),
              ],
            ),
          );
          Widget content(double phase, Widget child) {
            final wave = math.sin(math.pi * phase);
            return Column(
              children: [
                if ((claim && columns == 3) || prompt)
                  SizedBox(
                    height: enlarged ? 40 : 31,
                    child: prompt
                        ? Opacity(
                            alwaysIncludeSemantics: true,
                            opacity: (1 - 1.4 * wave).clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(0, -3 * wave),
                              child: Column(
                                children: [
                                  Flexible(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: HColors.notebookYellow,
                                        borderRadius: BorderRadius.circular(32),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 2,
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          'Claim streak',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: HColors.ink,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  const CircleAvatar(
                                    radius: 3,
                                    backgroundColor: HColors.notebookYellow,
                                  ),
                                  const SizedBox(height: 1),
                                  const CircleAvatar(
                                    radius: 1.5,
                                    backgroundColor: HColors.notebookYellow,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : null,
                  ),
                if (prompt)
                  CustomPaint(painter: _RewardWave(phase), child: child)
                else
                  child,
                if (enlarged) value,
                const SizedBox(height: 3),
                Text(
                  e.$2,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            );
          }

          return SizedBox(
            width: c.maxWidth / columns,
            child: Semantics(
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                key: ValueKey(prompt ? 'home-claim-streak' : e.$4),
                onTap: () => context.push(e.$3),
                child: prompt && motion
                    ? Rhythm(effect: content, child: face)
                    : content(0, face),
              ),
            ),
          );
        }

        return Wrap(
          runSpacing: 8,
          children: [for (int i = 0; i < entries.length; i++) metric(i)],
        );
      },
    );
  }
}

class _RewardWave extends CustomPainter {
  const _RewardWave(this.phase);
  final double phase;
  @override
  void paint(Canvas canvas, Size size) {
    if (phase == 0 || phase == 1) return;
    final center = size.center(Offset.zero);
    final path = Path();
    for (int i = 0; i <= 96; i++) {
      final angle = i * math.pi / 48;
      final radius =
          size.width / 2 +
          2 +
          math.sin(phase * math.pi) *
              (2 + 2 * math.sin(6 * angle - phase * 2 * math.pi));
      final point = center + Offset.fromDirection(angle, radius);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path..close(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = HColors.notebookYellow.withValues(
          alpha: math.sin(phase * math.pi),
        ),
    );
  }

  @override
  bool shouldRepaint(_RewardWave old) => old.phase != phase;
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
  @override
  Widget build(BuildContext context) {
    final reward = ref.watch(rewardProvider);
    final theme = Theme.of(context);
    final large =
        MediaQuery.textScalerOf(context).scale(14) > 20 &&
        MediaQuery.sizeOf(context).width < 480;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            SizedBox(
              width: 92,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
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
                              photoUrl: widget.photoUrl,
                              radius: 20,
                              fallback: widget.name,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'View points and rewards',
                    child: InkWell(
                      onTap: () => context.push('/study-streak'),
                      child: SizedBox(
                        height: 48,
                        child: Center(
                          child: CustomPaint(
                            painter: const _PointCloud(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 9,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'My Points ${reward.points}',
                                  style: const TextStyle(
                                    color: HColors.ink,
                                    fontWeight: FontWeight.w700,
                                    fontSize: HType.caption,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!large)
                    Text(
                      'Assalamu Alaikum',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  Flexible(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Tooltip(
                            message: widget.name,
                            child: Text(
                              large
                                  ? widget.name
                                  : '${homeGreeting(ref.watch(homeClockProvider)())}, ${widget.name}',
                              key: const ValueKey('home-greeting'),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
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
            SizedBox(
              width: MediaQuery.sizeOf(context).width > 370 ? 92 : 56,
              child: Center(
                child: HGlassButton(
                  key: homeNoticeBellKey,
                  icon: 'icon-bell',
                  label: 'Notifications',
                  badge: ref
                      .watch(notificationsProvider)
                      .where((m) => m['read'] != true)
                      .length,
                  onTap: () => context.push('/notifications'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PointCloud extends CustomPainter {
  const _PointCloud();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final shape = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, h * .17, w, h * .77),
          Radius.circular(h * .38),
        ),
      )
      ..addOval(Rect.fromLTWH(w * .14, h * .06, w * .3, h * .51))
      ..addOval(Rect.fromLTWH(w * .33, 0, w * .34, h * .5))
      ..addOval(Rect.fromLTWH(w * .59, h * .07, w * .28, h * .51));
    canvas.drawPath(shape, Paint()..color = HColors.notebookYellow);
    canvas.save();
    canvas.clipPath(shape);
    const StreakGrid().paint(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PointCloud oldDelegate) => false;
}
