import 'dart:async';
import '../../../core/widgets/coach_pose.dart';
import '../../../core/widgets/notebook.dart';
import 'plan_icon.dart';
import '../../../core/widgets/streak_art.dart';
import '../../study_progress/achievement_badge.dart';
import '../../auth/presentation/privacy_policy.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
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
              const HEntrance(child: HomeDashboardTop()),
              const SizedBox(height: 16),
              const HomeSearch(),
              const SizedBox(height: 12),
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
              const SizedBox(height: 4),
              const HEntrance(order: 2, child: _PlanCards()),
              const SizedBox(height: 14),
              const HEntrance(order: 3, child: _StudyStats()),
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
              if (ref.watch(boolPrefProvider('pref_announcements')) &&
                  slides.isNotEmpty) ...[
                const SizedBox(height: 8),
                AnnouncementCarousel(slides: slides),
                const SizedBox(height: 8),
              ],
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
                      for (final item in recent.take(3))
                        FileTile(
                          file: item.file,
                          color: kindColor(item.file.kind),
                          compact: true,
                        ),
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

class _PlanCards extends StatelessWidget {
  const _PlanCards();
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final large = MediaQuery.textScalerOf(context).scale(22) > 22 * 1.3;
    Widget planCard({required bool library}) {
      final title = library ? 'Study library' : 'Office workspace';
      final semantic = library ? 'Study Library' : 'Office Workspace';
      final route = library ? '/study' : '/pdf-studio';
      const color = HColors.notebookYellow;
      return HCard(
        color: color,
        radius: 24,
        shadow: false,
        semanticLabel: semantic,
        padding: EdgeInsets.zero,
        onTap: () => context.go(route),
        onLongPress: () => showCardPreview(
          context,
          title: semantic,
          description: library
              ? 'Explore professional-year notes, practice MCQs, past papers and guide books. Continue with your subjects at your own pace.'
              : 'Scan pages, import PDFs, crop and organise documents, annotate files and search recognised text.',
          asset: library ? 'action-notes' : 'action-scan',
          color: t.colorScheme.surface,
          onOpen: () => context.go(route),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: CustomPaint(
            painter: const StreakGrid(),
            child: Padding(
              padding: const EdgeInsets.all(HSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      PlanIcon(library: library),
                      const CircleAvatar(
                        radius: 17,
                        backgroundColor: Colors.white60,
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: HColors.ink,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: HSpace.xs),
                  Text(
                    title,
                    style: t.textTheme.titleMedium?.copyWith(
                      fontSize: large ? HType.heading : 21,
                      color: HColors.ink,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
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
              const SizedBox(height: HSpace.md),
              planCard(library: false),
            ] else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: planCard(library: true)),
                    const SizedBox(width: HSpace.md),
                    Expanded(child: planCard(library: false)),
                  ],
                ),
              ),
            const SizedBox(height: HSpace.md),
            const _HomeQuickActions(),
          ],
        );
      },
    );
  }
}

class _HomeQuickActions extends ConsumerWidget {
  const _HomeQuickActions();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(
      sectionEnabledProvider(LibraryKind.notes.sectionId),
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          for (final action in [
            if (notes) ('notes', 'Open notes', 'Notes', '/study/notes'),
            ('scan', 'Scan a document', 'Scan', '/create-pdf?source=camera'),
            ('downloads', 'Open downloads', 'Downloads', '/downloads'),
          ])
            Expanded(
              child: Tooltip(
                message: action.$2,
                child: InkWell(
                  key: ValueKey('home-action-${action.$1}'),
                  onTap: () => context.push(action.$4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 2,
                    ),
                    child: Column(
                      children: [
                        _MiniMark(
                          action.$1 == 'notes'
                              ? 3
                              : action.$1 == 'scan'
                              ? 0
                              : 1,
                          switch (action.$1) {
                            'notes' => Iconsax.note_text_copy,
                            'scan' => Iconsax.scan_copy,
                            _ => Iconsax.document_download_copy,
                          },
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            action.$3,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniMark extends StatelessWidget {
  const _MiniMark(this.pose, this.icon);
  final int pose;
  final IconData icon;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Notebook(
      radius: 20,
      child: SizedBox(
        width: 68,
        height: 54,
        child: Stack(
          children: [
            Positioned(left: 3, bottom: 0, child: CoachPose(pose, size: 50)),
            Positioned(
              right: 2,
              bottom: 3,
              child: NotebookMark(icon, size: 28),
            ),
          ],
        ),
      ),
    ),
  );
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
    return LayoutBuilder(
      builder: (context, c) {
        final columns = MediaQuery.textScalerOf(context).scale(1) > 1.5 ? 1 : 3;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in entries)
              SizedBox(
                width: (c.maxWidth - (columns - 1) * 8) / columns,
                child: HCard(
                  radius: 22,
                  outlineColor: Theme.of(context).colorScheme.outlineVariant,
                  shadow: false,
                  onTap: () => context.push(e.$3),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MiniMark(
                        e.$4 == 'icon-streak'
                            ? 4
                            : e.$4 == 'icon-time'
                            ? 2
                            : 0,
                        switch (e.$4) {
                          'icon-streak' => Icons.local_fire_department_rounded,
                          'icon-time' => Iconsax.timer_1_copy,
                          _ => Iconsax.cup_copy,
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        e.$1,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(e.$2, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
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
  int pose = 0;
  Timer? timer;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    timer?.cancel();
    if (!MediaQuery.disableAnimationsOf(context) && TickerMode.of(context)) {
      timer = Timer.periodic(const Duration(seconds: 9), (_) {
        if (WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed &&
            ModalRoute.of(context)?.isCurrent == true &&
            ref.read(boolPrefProvider('pref_ambient_motion'))) {
          setState(() => pose = (pose + 1) % 20);
        }
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Tooltip(
                          message: widget.name,
                          child: Text(
                            large ? widget.name : 'Hello, ${widget.name}',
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
                  AnimatedSwitcher(
                    duration: HMotion.duration(context),
                    child: Transform.rotate(
                      key: ValueKey(pose),
                      angle: (pose % 5 - 2) * .09,
                      child: Transform.flip(
                        flipX: pose.isOdd,
                        child: CoachPose(pose % 6, size: 34),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            HGlassButton(
              icon: 'icon-search',
              label: 'Search academic resources',
              onTap: () => context.go('/search', extra: true),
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
