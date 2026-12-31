import 'package:hyzen_pharmd/core/widgets/spot.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:async';
import 'dart:math' as math;
import '../../../core/widgets/rhythm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers.dart';
import '../../../core/theme/tokens.dart';
import 'study_coach.dart';

import '../../study_progress/study_tracker.dart';
import '../../study_progress/reward_controller.dart';
import '../../study_progress/study_calendar.dart';
import 'home_screen.dart' show homeClockProvider;

/// Keep the next appointment visible even when its date is outside the ribbon.
PlannerEvent? nextAppointment(Iterable<PlannerEvent> events, DateTime now) {
  PlannerEvent? next;
  for (final event in events) {
    if (!event.at.isBefore(now) &&
        (next == null || event.at.isBefore(next.at))) {
      next = event;
    }
  }
  return next;
}

class HomeDashboardTop extends ConsumerStatefulWidget {
  const HomeDashboardTop({
    super.key,
    this.destinations = const SizedBox.shrink(),
  });
  final Widget destinations;
  @override
  ConsumerState<HomeDashboardTop> createState() => _HomeDashboardTopState();
}

class _HomeDashboardTopState extends ConsumerState<HomeDashboardTop> {
  Timer? _refresh;
  late final AppLifecycleListener _lifecycle;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onPause: () {
        _active = false;
        _refresh?.cancel();
      },
      onResume: () {
        setState(() => _active = true);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _refresh?.cancel();
    super.dispose();
  }

  // Event times are minute-precision. Only wake at a calendar boundary.
  void _schedule(DateTime now, PlannerEvent? event) {
    _refresh?.cancel();
    if (!_active || !TickerMode.of(context)) return;
    final boundary = [5, 12, 17, 21, 24].firstWhere((h) => h > now.hour);
    final greetingChange = DateTime(now.year, now.month, now.day, boundary);
    final deadline = event != null && event.at.isBefore(greetingChange)
        ? event.at.add(const Duration(minutes: 1))
        : greetingChange;
    _refresh = Timer(deadline.difference(now), () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(studyTrackerProvider);
    final reward = ref.watch(rewardProvider);
    final theme = Theme.of(context);
    final progress = (p.todaySeconds / (p.dailyGoal * 60)).clamp(0.0, 1.0);
    final complete = progress == 1;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final now = ref.watch(homeClockProvider)();
    final events = ref.watch(calendarProvider).events;
    final next = nextAppointment(
      events,
      DateTime(now.year, now.month, now.day, now.hour, now.minute),
    );
    _schedule(now, next);
    final local = MaterialLocalizations.of(context);
    const ink = HColors.primary;
    final name =
        ref.watch(profileProvider).valueOrNull?.firstName ??
        ref
            .watch(authStateProvider)
            .valueOrNull
            ?.displayName
            ?.split(' ')
            .first ??
        '';
    final minutes = p.todaySeconds ~/ 60;
    final elapsed = p.todaySeconds > 0 && minutes == 0
        ? '${p.todaySeconds} sec'
        : '$minutes min';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          key: const ValueKey('home-focus-card'),
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          color: HColors.notebookYellow,
          child: Semantics(
            button: true,
            hint: 'View study progress',
            child: InkWell(
              onTap: () => context.push('/study-progress'),
              child: Ink(
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: ResizeImage(
                      AssetImage('assets/mascot/notebook.png'),
                      width: 860,
                    ),
                    fit: BoxFit.cover,
                    opacity: .22,
                  ),
                ),
                child: StudyCoach(
                  name: name,
                  progress: progress,
                  now: now,
                  animate: ref.watch(boolPrefProvider('pref_ambient_motion')),
                  compact: large,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(right: large ? 0 : 104),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                complete
                                    ? 'Daily goal reached'
                                    : 'Daily study goal',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: large ? HType.body : HType.heading,
                                  color: ink,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 5),
                              TweenAnimationBuilder<int>(
                                tween: IntTween(
                                  begin: 0,
                                  end: minutes == 0 ? p.todaySeconds : minutes,
                                ),
                                duration: HMotion.duration(
                                  context,
                                  HMotion.slow,
                                ),
                                curve: HMotion.curve,
                                builder: (context, value, _) => Text(
                                  p.todaySeconds > 0 && minutes == 0
                                      ? '$value sec'
                                      : '$value min',
                                  semanticsLabel: elapsed,
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(
                                        color: ink,
                                        fontSize: HType.display,
                                        height: 1.1,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -1,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'of ${p.dailyGoal} min  ·  ${(progress * 100).floor()}%',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: HSpace.md),
                        TweenAnimationBuilder<double>(
                          duration: HMotion.duration(context, HMotion.slow),
                          curve: HMotion.curve,
                          tween: Tween(begin: 0, end: progress),
                          builder: (_, fraction, _) => LinearProgressIndicator(
                            value: fraction,
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(8),
                            backgroundColor: Colors.white70,
                            color: ink,
                            semanticsLabel: 'Daily goal',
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
        const SizedBox(height: HSpace.xs),
        Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: reward.claimedToday
                ? null
                : const ValueKey('home-claim-streak'),
            onTap: () => context.push('/study-streak'),
            child: CustomPaint(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    const SpotArt(Spot.streak, size: 36),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final title = Text(
                            reward.streak == 0
                                ? 'Start a streak'
                                : '${reward.streak}-day streak',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: large ? HType.body : HType.heading,
                              color: theme.colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                          final action = Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: const ShapeDecoration(
                              color: ink,
                              shape: StadiumBorder(),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    reward.claimedToday
                                        ? 'Claimed today'
                                        : 'Claim reward',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: HColors.notebookYellow,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  reward.claimedToday
                                      ? Icons.check_rounded
                                      : Iconsax.arrow_right_3_copy,
                                  size: 16,
                                  color: HColors.notebookYellow,
                                ),
                              ],
                            ),
                          );
                          if (large ||
                              box.maxWidth <
                                  MediaQuery.textScalerOf(context).scale(235)) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                title,
                                const SizedBox(height: 5),
                                action,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: title),
                              const SizedBox(width: 4),
                              action,
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: HSpace.xs),
        widget.destinations,
        Row(
          children: [
            Expanded(
              child: Text('This week', style: theme.textTheme.titleLarge),
            ),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('home-add-event'),
                  onPressed: () =>
                      context.push('/study-calendar?date=${calendarDay(now)}'),
                  style: TextButton.styleFrom(
                    backgroundColor: theme.colorScheme.primaryFixed,
                    foregroundColor: theme.colorScheme.onPrimaryFixed,
                    shape: const StadiumBorder(),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Iconsax.calendar_1_copy, size: 19),
                  label: const FittedBox(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Add Event'),
                        Rhythm(
                          shift: true,
                          child: Icon(Iconsax.arrow_right_3_copy, size: 15),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: HSpace.xs),
        StudyWeekRibbon(
          now: now,
          days: p.days,
          goalSeconds: p.dailyGoal * 60,
          events: events,
          claimed: reward.days.toSet(),
        ),
        if (next != null) ...[
          const SizedBox(height: HSpace.xs),
          Material(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              key: const ValueKey('home-next-event'),
              leading: Icon(Iconsax.calendar_1_copy, color: Color(next.color)),
              title: Text(
                next.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                'Next · ${local.formatShortMonthDay(next.at)} · ${TimeOfDay.fromDateTime(next.at).format(context)}',
              ),
              trailing: const Icon(Iconsax.arrow_right_3_copy),
              onTap: () => context.push('/study-calendar?date=${next.day}'),
            ),
          ),
        ],
      ],
    );
  }
}

class StudyWeekRibbon extends StatelessWidget {
  const StudyWeekRibbon({
    super.key,
    required this.now,
    required this.days,
    this.events = const [],
    this.claimed = const {},
    this.goalSeconds = 3600,
  });
  final List<PlannerEvent> events;
  final Set<String> claimed;
  final int goalSeconds;
  final DateTime now;
  final Map<String, int> days;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    return _WeekPager(
      now: now,
      builder: (delta) {
        final monday = DateTime(
          now.year,
          now.month,
          now.day - now.weekday + 1 + 7 * delta,
        );
        return Row(
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final date = DateTime(
                          monday.year,
                          monday.month,
                          monday.day + i,
                        ),
                        today = delta == 0 && i + 1 == now.weekday,
                        dayEvents = events
                            .where((e) => e.day == calendarDay(date))
                            .toList();
                    final scheme = Theme.of(context).colorScheme;
                    final color = dayEvents.isNotEmpty
                        ? Color(dayEvents.first.color)
                        : today
                        ? scheme.primaryFixed
                        : scheme.brightness == Brightness.dark
                        ? scheme.surface
                        : Colors.white.withValues(alpha: .6);
                    final ink = color.computeLuminance() < .18
                        ? Colors.white
                        : HColors.ink;
                    final earned = claimed.contains(studyDayKey(date));
                    final seconds = days[studyDayKey(date)] ?? 0;
                    final recorded = seconds >= 900;
                    final portion = goalSeconds > 0
                        ? (seconds / goalSeconds).clamp(0.0, 1.0)
                        : 0.0;
                    return Semantics(
                      label:
                          '${date.day}/${date.month}, ${dayEvents.length} events. ${seconds ~/ 60} minutes. ${earned ? 'Reward claimed. ' : ''}Open calendar',
                      button: true,
                      child: InkWell(
                        onTap: () => context.push(
                          '/study-calendar?date=${calendarDay(date)}',
                        ),
                        borderRadius: BorderRadius.circular(24),
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: 9 - (i - 3) * (i - 3).toDouble(),
                            bottom: (i - 3) * (i - 3).toDouble(),
                          ),
                          child: Container(
                            clipBehavior: Clip.antiAlias,
                            padding: const EdgeInsets.symmetric(
                              vertical: 7,
                              horizontal: 1,
                            ),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: today
                                    ? scheme.onSurface
                                    : scheme.outlineVariant,
                                width: today ? 1.5 : .8,
                              ),
                            ),
                            child: Rhythm(
                              effect: (phase, child) => CustomPaint(
                                painter: _Water(portion, phase, ink),
                                child: child,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: earned
                                          ? const Color(0xFFE37824)
                                          : today || recorded
                                          ? ink
                                          : Colors.transparent,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    (MediaQuery.textScalerOf(context).scale(1) >
                                            1.3
                                        ? [
                                            'Mo',
                                            'Tu',
                                            'We',
                                            'Th',
                                            'Fr',
                                            'Sa',
                                            'Su',
                                          ]
                                        : [
                                            'Mon',
                                            'Tue',
                                            'Wed',
                                            'Thu',
                                            'Fri',
                                            'Sat',
                                            'Sun',
                                          ])[i],
                                    maxLines: 1,
                                    style: t.textTheme.labelSmall?.copyWith(
                                      color: ink,
                                      fontSize: HType.caption,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${date.day}',
                                      style: t.textTheme.titleMedium?.copyWith(
                                        color: ink,
                                        fontSize: HType.body,
                                      ),
                                    ),
                                  ),
                                  if (dayEvents.length > 1)
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        for (final e in dayEvents.take(3))
                                          Padding(
                                            padding: const EdgeInsets.all(1),
                                            child: Container(
                                              width: 4,
                                              height: 4,
                                              decoration: BoxDecoration(
                                                color: Color(e.color),
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: ink,
                                                  width: .5,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _WeekPager extends StatefulWidget {
  const _WeekPager({required this.now, required this.builder});
  final DateTime now;
  final Widget Function(int) builder;
  @override
  State<_WeekPager> createState() => _WeekPagerState();
}

class _WeekPagerState extends State<_WeekPager> {
  final controller = PageController(initialPage: 260);
  int week = 0;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void moveTo(int page) {
    final target = page.clamp(0, 520);
    if (MediaQuery.disableAnimationsOf(context) ||
        (target - 260 - week).abs() > 3) {
      controller.jumpToPage(target);
      return;
    }
    controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    return Semantics(
      label: 'Study week',
      onIncrease: () => moveTo(261 + week),
      onDecrease: () => moveTo(259 + week),
      child: Column(
        children: [
          if (week != 0)
            TextButton(
              onPressed: () => moveTo(260),
              child: Text(
                '${MaterialLocalizations.of(context).formatMonthYear(DateUtils.addDaysToDate(widget.now, 7 * week))} · Today',
              ),
            ),
          SizedBox(
            height:
                48 +
                scale.scale(HType.body) * 1.6 +
                scale.scale(HType.caption) * 1.6,
            child: PageView.builder(
              controller: controller,
              itemCount: 521,
              onPageChanged: (i) => setState(() => week = i - 260),
              itemBuilder: (_, i) => Center(child: widget.builder(i - 260)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Water extends CustomPainter {
  _Water(this.level, this.phase, this.ink);
  final double level, phase;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    if (level <= 0) return;
    final w = size.width + 8, h = size.height + 20, y = h * (1 - level);
    canvas.translate(-4, -10);
    final path = Path()..moveTo(0, h);
    for (double x = 0; x <= w + 2; x += 2) {
      path.lineTo(x, y + 2 * math.sin(2 * math.pi * (phase + x / w)));
    }
    path.lineTo(w, h);
    path.close();
    canvas.clipPath(path);
    canvas.drawPaint(Paint()..color = const Color(0xff48a6ff));
    for (int i = 0; i < 10; i++) {
      final progress = (phase + i * .137) % 1;
      canvas.drawCircle(
        Offset(
          w * (.18 + .63 * ((i * .381) % 1)) + math.sin(progress * 7 + i) * 1.4,
          h - (h - y) * progress,
        ),
        .8 + i % 3 * .35,
        Paint()..color = Colors.white.withValues(alpha: .9 - progress * .45),
      );
    }
  }

  @override
  bool shouldRepaint(_Water old) =>
      level != old.level || phase != old.phase || ink != old.ink;
}
