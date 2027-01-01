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
import '../../../core/widgets/streak_art.dart';

import '../../study_progress/study_tracker.dart';
import '../../study_progress/reward_controller.dart';
import '../../study_progress/study_calendar.dart';
import 'home_screen.dart' show homeClockProvider, homeGreeting;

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
  const HomeDashboardTop({super.key, this.onResume, this.resumeTitle})
    : calendar = false;
  const HomeDashboardTop.calendar({super.key})
    : calendar = true,
      onResume = null,
      resumeTitle = null;
  final bool calendar;
  final VoidCallback? onResume;
  final String? resumeTitle;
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

    final theme = Theme.of(context);
    final progress = (p.todaySeconds / (p.dailyGoal * 60)).clamp(0.0, 1.0);
    final complete = progress == 1;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final now = ref.watch(homeClockProvider)();
    if (widget.calendar) {
      final reward = ref.watch(rewardProvider);
      final events = ref.watch(calendarProvider).events;
      final next = nextAppointment(
        events,
        DateTime(now.year, now.month, now.day, now.hour, now.minute),
      );
      _schedule(now, next);
      final local = MaterialLocalizations.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          StudyWeekRibbon(
            now: now,
            days: p.days,
            goalSeconds: p.dailyGoal * 60,
            events: events,
            claimed: reward.days.toSet(),
            showAddEvent: true,
          ),
          if (next != null) ...[
            const SizedBox(height: HSpace.xs),
            Material(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: const ValueKey('home-next-event'),
                leading: Icon(
                  Iconsax.calendar_1_copy,
                  color: Color(next.color),
                ),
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
    _schedule(now, null);
    const ink = HColors.primary;
    final minutes = p.todaySeconds ~/ 60;
    final elapsed = p.todaySeconds > 0 && minutes == 0
        ? '${p.todaySeconds} sec'
        : '$minutes min';

    return Material(
      key: const ValueKey('home-focus-card'),
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      color: HColors.notebookYellow,
      child: Semantics(
        button: true,
        hint: 'View study progress',
        child: InkWell(
          onTap: () => context.push('/study-progress'),
          child: CustomPaint(
            painter: const StreakGrid(),
            child: StudyCoach(
              greeting: homeGreeting(now),
              progress: progress,
              now: now,
              animate: ref.watch(boolPrefProvider('pref_ambient_motion')),
              compact: large,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    complete && large ? 'Goal reached' : 'Today’s study goal',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<int>(
                    tween: IntTween(
                      begin: 0,
                      end: minutes == 0 ? p.todaySeconds : minutes,
                    ),
                    duration: HMotion.duration(context, HMotion.slow),
                    curve: HMotion.curve,
                    builder: (context, value, _) => Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: p.todaySeconds > 0 && minutes == 0
                                ? '$value sec'
                                : '$value min',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: ink,
                              fontSize: 23,
                              height: 1.15,
                              letterSpacing: -.7,
                            ),
                          ),
                          TextSpan(
                            text: ' / ${p.dailyGoal} min',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      semanticsLabel: '$elapsed of ${p.dailyGoal} minutes',
                    ),
                  ),
                  const SizedBox(height: 9),
                  TweenAnimationBuilder<double>(
                    duration: HMotion.duration(context, HMotion.slow),
                    curve: HMotion.curve,
                    tween: Tween(begin: 0, end: progress),
                    builder: (_, fraction, _) => LinearProgressIndicator(
                      value: fraction,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: Colors.white70,
                      color: ink,
                      semanticsLabel: 'Daily goal',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Tooltip(
                    message: widget.resumeTitle ?? 'Study progress',
                    child: TextButton.icon(
                      key: ValueKey(
                        widget.onResume == null
                            ? 'home-progress'
                            : 'home-resume',
                      ),
                      onPressed:
                          widget.onResume ??
                          () => context.push('/study-progress'),
                      style: TextButton.styleFrom(
                        foregroundColor: HColors.background,
                        backgroundColor: ink,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 34),
                        shape: const StadiumBorder(),
                      ),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                      label: Text(
                        widget.onResume == null
                            ? 'View progress'
                            : 'Resume reading',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
    this.showAddEvent = false,
  });
  final List<PlannerEvent> events;
  final Set<String> claimed;
  final int goalSeconds;
  final bool showAddEvent;
  final DateTime now;
  final Map<String, int> days;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    return _WeekPager(
      extraDots: events.isNotEmpty,
      showAddEvent: showAddEvent,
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
                            top: 27 - 3 * (i - 3) * (i - 3).toDouble(),
                            bottom: 3 * (i - 3) * (i - 3).toDouble(),
                          ),
                          child: Container(
                            clipBehavior: Clip.antiAlias,
                            padding: const EdgeInsets.symmetric(
                              vertical: 4,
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
  const _WeekPager({
    required this.now,
    required this.builder,
    required this.extraDots,
    required this.showAddEvent,
  });
  final bool extraDots, showAddEvent;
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
    final theme = Theme.of(context);
    final visibleDate = DateUtils.addDaysToDate(widget.now, 7 * week);
    final large = scale.scale(16) > 21;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Study week',
      onIncrease: () => moveTo(261 + week),
      onDecrease: () => moveTo(259 + week),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: widget.showAddEvent ? (large ? 56 : 25) : 0,
                ),
                child: SizedBox(
                  height:
                      (widget.extraDots ? 57 : 51) +
                      scale.scale(HType.body) * 1.6 +
                      scale.scale(HType.caption) * 1.6,
                  child: PageView.builder(
                    controller: controller,
                    itemCount: 521,
                    onPageChanged: (i) => setState(() => week = i - 260),
                    itemBuilder: (_, i) =>
                        Center(child: widget.builder(i - 260)),
                  ),
                ),
              ),
              if (widget.showAddEvent)
                Center(
                  child: TextButton.icon(
                    key: const ValueKey('home-add-event'),
                    onPressed: () => context.push(
                      '/study-calendar?date=${calendarDay(visibleDate)}&add=1',
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: theme.colorScheme.surface,
                      foregroundColor: theme.colorScheme.onSurface,
                      side: BorderSide(color: theme.colorScheme.outlineVariant),
                      minimumSize: const Size(100, 32),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add event'),
                  ),
                ),
            ],
          ),
          if (week != 0)
            TextButton.icon(
              onPressed: () => moveTo(260),
              icon: const Icon(Icons.today_rounded, size: 18),
              label: Text(
                '${MaterialLocalizations.of(context).formatMonthYear(visibleDate)} · Back to today',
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
