import '../../core/widgets/notebook.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/streak_art.dart';
import '../../core/widgets/coach_pose.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/widgets/polish_ui.dart';
import '../../core/widgets/reward_art.dart';
import '../../core/widgets/surfaces.dart';
import 'reward_controller.dart';
import 'study_tracker.dart';
import 'campus_rank_screen.dart';

class StudyStreakScreen extends ConsumerWidget {
  const StudyStreakScreen({super.key});
  Future<void> _claim(
    BuildContext context,
    WidgetRef ref, {
    int? milestone,
  }) async {
    final reward = ref.read(rewardProvider);
    final success = await reward.claim(milestone: milestone);
    if (!context.mounted) return;
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(reward.error ?? 'Please try again.')),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        content: TweenAnimationBuilder<double>(
          duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : 420,
          ),
          tween: Tween(begin: .8, end: 1),
          curve: Curves.easeOutCubic,
          builder: (c, v, _) => CustomPaint(
            painter: _Celebration(v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: v,
                  child: milestone == null
                      ? const CoachPose(
                          4,
                          size: 148,
                          key: ValueKey('streak-celebration'),
                        )
                      : RewardArt(
                          10 + rewardMilestones.indexOf(milestone),
                          size: 148,
                        ),
                ),
                const SizedBox(height: 12),
                Text(
                  milestone == null
                      ? 'Today is yours!'
                      : '$milestone-day achievement',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: HType.heading,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  milestone == null
                      ? '+100 daily points · ${reward.streak} day streak'
                      : '+50 points · badge unlocked',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Lovely'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(rewardProvider),
        study = ref.watch(studyTrackerProvider);
    final rank = ref.watch(campusBoardProvider('semester')).valueOrNull?.mine;
    final claimedDays = r.days.toSet();
    final today = DateTime.parse(r.today);
    final first = r.days.isEmpty ? today : DateTime.parse(r.days.first);
    final elapsed = today.difference(first).inDays;
    final start = first.add(
      Duration(days: (elapsed < 0 ? 0 : elapsed ~/ 30) * 30),
    );
    Widget panel(Widget child) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
    return HBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Your daily streak'),
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Iconsax.arrow_left_2_copy),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: RefreshIndicator(
          onRefresh: r.refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Notebook(
                padding: const EdgeInsets.all(16),
                child: LayoutBuilder(
                  builder: (context, c) => Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'A little every day.',
                              style: TextStyle(
                                fontSize: HType.display,
                                fontWeight: FontWeight.w700,
                                height: 1.08,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Claim your daily streak.\nSmall steps add up.',
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                      HSoftArt(
                        loop: true,
                        enabled: ref.watch(
                          boolPrefProvider('pref_ambient_motion'),
                        ),
                        child: CoachPose(
                          r.claimedToday ? 4 : 1,
                          size: c.maxWidth < 300 ? 100 : 136,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _PandaBadge(
                      label: 'Day streak',
                      value: '${r.streak}',
                      icon: Icons.local_fire_department_rounded,
                      pose: 0,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PandaBadge(
                      label: 'My Points',
                      value: '${r.points}',
                      icon: Iconsax.coin_1_copy,
                      pose: 4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PandaBadge(
                      label: 'My Rank',
                      value: rank == null ? '—' : '#${rank.rank}',
                      icon: Iconsax.cup_copy,
                      pose: 3,
                      onTap: () => context.push('/campus-rank'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                child: FilledButton.icon(
                  key: const ValueKey('claim-daily-points'),
                  onPressed: r.busy || r.claimedToday
                      ? null
                      : () => _claim(context, ref),
                  icon: const StreakFlame(size: 24),
                  label: Text(
                    r.claimedToday
                        ? 'Today’s points claimed'
                        : r.busy
                        ? 'Confirming…'
                        : 'Claim Daily Points',
                  ),
                ),
              ),
              if (r.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(r.error!, textAlign: TextAlign.center),
                ),
              const SizedBox(height: 16),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your next 30 days',
                      style: TextStyle(
                        fontSize: HType.heading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${MaterialLocalizations.of(context).formatShortMonthDay(start)} – ${MaterialLocalizations.of(context).formatShortMonthDay(start.add(const Duration(days: 29)))}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '100 points a day. An extra 200 every full week.',
                      style: TextStyle(fontSize: HType.caption),
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, c) {
                        final scaler = MediaQuery.textScalerOf(context);
                        final columns =
                            (c.maxWidth / math.max(50, scaler.scale(42)))
                                .floor()
                                .clamp(1, 7);
                        final diameter = math.min(
                          74.0,
                          (c.maxWidth - 4 * (columns - 1)) / columns,
                        );
                        return GridView.builder(
                          shrinkWrap: true,
                          primary: false,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: 30,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                mainAxisExtent: diameter + scaler.scale(20) + 4,
                                crossAxisSpacing: 4,
                                mainAxisSpacing: 8,
                              ),
                          itemBuilder: (context, i) {
                            final date = start.add(Duration(days: i));
                            final key = studyDayKey(date);
                            return StreakDay(
                              key: ValueKey('streak-day-$key'),
                              date: date,
                              claimed: claimedDays.contains(key),
                              today: key == r.today,
                              diameter: diameter,
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Achievements',
                      style: TextStyle(
                        fontSize: HType.heading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Claim a badge and 50 extra points at each milestone.',
                      style: TextStyle(fontSize: HType.caption),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, c) => SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: 8,
                          children: [
                            for (var i = 0; i < rewardMilestones.length; i++)
                              SizedBox(
                                width: ((c.maxWidth - 16) / 3).clamp(112, 160),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: r.busy
                                      ? null
                                      : () =>
                                            r.badges.contains(
                                                  rewardMilestones[i],
                                                ) ||
                                                r.best < rewardMilestones[i]
                                            ? ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    r.badges.contains(
                                                          rewardMilestones[i],
                                                        )
                                                        ? 'Badge already claimed'
                                                        : 'Claim ${rewardMilestones[i]} consecutive days to unlock',
                                                  ),
                                                ),
                                              )
                                            : _claim(
                                                context,
                                                ref,
                                                milestone: rewardMilestones[i],
                                              ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Column(
                                      children: [
                                        Opacity(
                                          opacity: r.best >= rewardMilestones[i]
                                              ? 1
                                              : .65,
                                          child: RewardArt(10 + i, size: 80),
                                        ),
                                        Text(
                                          '${rewardMilestones[i]} days',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          [
                                            'Bronze',
                                            'Gold',
                                            'Diamond',
                                            'Ruby',
                                            'Ultimate',
                                            'Mythic',
                                          ][i],
                                          style: const TextStyle(
                                            fontSize: HType.caption,
                                          ),
                                        ),
                                        Text(
                                          r.badges.contains(rewardMilestones[i])
                                              ? 'Claimed'
                                              : r.best >= rewardMilestones[i]
                                              ? 'Claim +50'
                                              : 'Locked',
                                          style: const TextStyle(
                                            fontSize: HType.caption,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recent breaks',
                      style: TextStyle(
                        fontSize: HType.heading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (r.days.isEmpty)
                      const Text('Your first streak starts with today’s claim.')
                    else
                      ..._breaks(r.days).map(
                        (s) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Iconsax.calendar_1_copy),
                            title: Text(s),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      '${study.highestStreak} days is your best study streak (15+ active minutes/day).',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _breaks(List<String> days) {
    final out = <String>[];
    for (var i = days.length - 1; i > 0 && out.length < 3; i--) {
      final a = DateTime.parse('${days[i - 1]}T00:00:00Z'),
          b = DateTime.parse('${days[i]}T00:00:00Z');
      if (b.difference(a).inDays > 1) {
        out.add(
          '${b.difference(a).inDays - 1} days missed after ${a.day}/${a.month}/${a.year} · resumed ${b.day}/${b.month}/${b.year}',
        );
      }
    }
    return out.isEmpty ? ['No breaks between claimed days.'] : out;
  }
}

class _Celebration extends CustomPainter {
  _Celebration(this.value);
  final double value;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 20; i++) {
      final angle = i * math.pi * .77, radius = 30 + value * size.width * .38;
      final p = Offset(
        size.width / 2 + math.cos(angle) * radius,
        size.height * .38 + math.sin(angle) * radius * .8,
      );
      canvas.drawCircle(
        p,
        2.5,
        Paint()
          ..color = [
            const Color(0xffe2b65d),
            const Color(0xffac8ac6),
            const Color(0xff84af95),
          ][i % 3].withValues(alpha: .7),
      );
    }
  }

  @override
  bool shouldRepaint(_Celebration old) => old.value != value;
}

class _PandaBadge extends StatelessWidget {
  const _PandaBadge({
    required this.label,
    required this.value,
    required this.icon,
    required this.pose,
    this.onTap,
  });
  final String label, value;
  final IconData icon;
  final int pose;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: value == '—' ? 'Unavailable' : value,
    button: onTap != null,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final d = math.min(c.maxWidth, 128.0);
              return SizedBox.square(
                dimension: d,
                child: ClipOval(
                  child: Notebook(
                    radius: 0,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          top: d * .04,
                          child: CoachPose(pose, size: d * .84),
                        ),
                        Positioned(
                          top: d * .59,
                          child: Container(
                            width: d * .77,
                            height: d * .28,
                            padding: EdgeInsets.symmetric(horizontal: d * .065),
                            decoration: BoxDecoration(
                              color: HColors.background,
                              borderRadius: BorderRadius.circular(d * .085),
                              border: Border.all(
                                color: HColors.ink,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(icon, size: d * .19, color: HColors.ink),
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      value,
                                      style: TextStyle(
                                        fontSize: d * .205,
                                        fontWeight: FontWeight.w800,
                                        height: 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (final side in [-1, 1])
                          Align(
                            alignment: Alignment(side * .84, .42),
                            child: Transform.rotate(
                              angle: side * .48,
                              child: Container(
                                width: d * .135,
                                height: d * .18,
                                decoration: BoxDecoration(
                                  color: HColors.ink,
                                  borderRadius: BorderRadius.circular(d),
                                  border: Border.all(color: Colors.white24),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: HType.body,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
