import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:async';
import 'dart:math' as math;
import '../../../core/widgets/rhythm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/polish_ui.dart';
import '../../../core/widgets/reward_art.dart';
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
  const HomeDashboardTop({super.key});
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
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final deadline = event != null && event.at.isBefore(midnight)
        ? event.at.add(const Duration(minutes: 1))
        : midnight;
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
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? const Color(0xFFE4DCFF) : const Color(0xff473967);
    final ink = dark ? Colors.white : HColors.focusInk;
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
          color: HColors.focusInk,
          child: Semantics(
            button: true,
            hint: 'View study progress',
            child: InkWell(
              onTap: () => context.push('/study-progress'),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: dark
                        ? const [Color(0xff342922), Color(0xff564234)]
                        : const [
                            Color(0xffffdfae),
                            Color(0xffffebcd),
                            Color(0xfff8dbca),
                          ],
                    begin: Alignment.centerLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Stack(
                  children: [
                    if (!large)
                      const Positioned(
                        top: -30,
                        right: -26,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0x22E8DAFF),
                          ),
                          child: SizedBox.square(dimension: 176),
                        ),
                      ),
                    Positioned.fill(
                      child: Align(
                        alignment: const Alignment(.95, -.44),
                        child: HSoftArt(
                          key: const ValueKey('home-hero-art'),
                          loop: true,
                          enabled:
                              !large &&
                              ref.watch(
                                boolPrefProvider('pref_ambient_motion'),
                              ),
                          child: large
                              ? const SizedBox.shrink()
                              : Rhythm(
                                  effect: (t, child) => CustomPaint(
                                    painter: _StudyBurst(t),
                                    child: child,
                                  ),
                                  child: RewardArt(complete ? 2 : 0, size: 119),
                                ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(right: large ? 0 : 102),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  complete
                                      ? 'Daily goal reached'
                                      : 'Daily study goal',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: accent,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                TweenAnimationBuilder<int>(
                                  tween: IntTween(
                                    begin: 0,
                                    end: minutes == 0
                                        ? p.todaySeconds
                                        : minutes,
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
                                          fontSize: 34,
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
                          const SizedBox(height: 19),
                          TweenAnimationBuilder<double>(
                            duration: HMotion.duration(context, HMotion.slow),
                            curve: HMotion.curve,
                            tween: Tween(begin: 0, end: progress),
                            builder: (_, fraction, _) =>
                                LinearProgressIndicator(
                                  value: fraction,
                                  minHeight: 7,
                                  borderRadius: BorderRadius.circular(8),
                                  backgroundColor: dark
                                      ? Colors.white24
                                      : Colors.white70,
                                  color: dark
                                      ? const Color(0xFFACF1CE)
                                      : const Color(0xff59429c),
                                  semanticsLabel: 'Daily goal',
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: theme.brightness == Brightness.dark
              ? const Color(0xff3d2d29)
              : const Color(0xFFFFEADA),
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: reward.claimedToday
                ? null
                : const ValueKey('home-claim-streak'),
            onTap: () => context.push('/study-streak'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  const RewardArt(3, size: 32),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      reward.streak == 0
                          ? 'Start a streak'
                          : '${reward.streak}-day streak',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        reward.claimedToday ? 'Claimed today' : 'Claim reward',
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.brightness == Brightness.dark
                              ? HColors.nudePeach
                              : const Color(0xFF823D19),
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Iconsax.arrow_right_3_copy,
                    size: 20,
                    color: theme.brightness == Brightness.dark
                        ? HColors.nudePeach
                        : const Color(0xFF823D19),
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text('This week', style: theme.textTheme.titleLarge),
            ),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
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
        StudyWeekRibbon(
          now: now,
          days: p.days,
          goalSeconds: p.dailyGoal * 60,
          events: events,
          claimed: reward.days.toSet(),
        ),
        if (next != null) ...[
          const SizedBox(height: 10),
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
                                      fontSize: 10,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${date.day}',
                                      style: t.textTheme.titleMedium?.copyWith(
                                        color: ink,
                                        fontSize: 15,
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
  int week = 0;
  double drag = 0;
  void move(int step) => setState(() => week = (week + step).clamp(-260, 260));
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Study week',
    onIncrease: () => move(1),
    onDecrease: () => move(-1),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => drag = 0,
      onHorizontalDragUpdate: (e) => drag += e.delta.dx,
      onHorizontalDragEnd: (e) {
        if (drag.abs() > 34 || e.velocity.pixelsPerSecond.dx.abs() > 230) {
          move(drag < 0 ? 1 : -1);
        }
      },
      child: Column(
        children: [
          if (week != 0)
            TextButton(
              onPressed: () => setState(() => week = 0),
              child: Text(
                '${MaterialLocalizations.of(context).formatMonthYear(DateUtils.addDaysToDate(widget.now, 7 * week))} · Today',
              ),
            ),
          AnimatedSwitcher(
            duration: HMotion.duration(context, HMotion.medium),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(.09, 0),
                  end: Offset.zero,
                ).animate(a),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(week),
              child: widget.builder(week),
            ),
          ),
        ],
      ),
    ),
  );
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
    canvas.drawPaint(
      Paint()
        ..color =
            (ink == Colors.white
                    ? const Color(0xffffd267)
                    : const Color(0xff149f93))
                .withValues(alpha: .30),
    );
    for (int i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(w * (.14 + i * .22), h - (h - y) * ((phase + i * .27) % 1)),
        1.6,
        Paint()..color = ink.withValues(alpha: .32),
      );
    }
  }

  @override
  bool shouldRepaint(_Water old) =>
      level != old.level || phase != old.phase || ink != old.ink;
}

class _StudyBurst extends CustomPainter {
  _StudyBurst(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    for (int i = 0; i < 17; i++) {
      final a = i * 2 * math.pi / 17;
      final d = size.shortestSide * (.24 + .42 * Curves.easeOut.transform(t));
      final p =
          size.center(Offset.zero) +
          Offset(math.cos(a) * d, math.sin(a) * d + 14 * t * t);
      canvas.drawLine(
        p,
        p + Offset(4 * math.sin(a), 5 * math.cos(a)),
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const [
            Color(0xff26927e),
            Color(0xffec703f),
            Color(0xffffbd24),
          ][i % 3].withValues(alpha: math.sin(math.pi * t)),
      );
    }
  }

  @override
  bool shouldRepaint(_StudyBurst old) => old.t != t;
}
