import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:async';
import 'dart:math' as math;
import '../../../core/widgets/rhythm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/tokens.dart';
import '../../study_progress/study_tracker.dart';
import '../../study_progress/reward_controller.dart';
import '../../study_progress/study_calendar.dart';
import '../data/reading_target.dart';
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
    final now = ref.watch(homeClockProvider)();
    final events = ref.watch(calendarProvider).events;
    final next = nextAppointment(
      events,
      DateTime(now.year, now.month, now.day, now.hour, now.minute),
    );
    _schedule(now, next);
    final local = MaterialLocalizations.of(context);
    return Column(
      children: [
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
            color: Theme.of(context).colorScheme.surface,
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 2),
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
                        ? HColors.pandaYellow
                        : scheme.surface;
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
                            top: 12 + 44 * math.cos((i - 3) * math.pi / 6),
                            bottom: 0,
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
  static const center = 260;
  final pages = PageController(initialPage: center, keepPage: false);
  int week = 0;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void move(int delta) {
    final page = (center + delta).clamp(0, center * 2).toInt();
    if (MediaQuery.disableAnimationsOf(context)) {
      pages.jumpToPage(page);
    } else {
      pages.animateToPage(page, duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = DateUtils.addDaysToDate(widget.now, week * 7);
    final month = MaterialLocalizations.of(context).formatMonthYear(date);
    final scale = MediaQuery.textScalerOf(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(month, style: Theme.of(context).textTheme.titleLarge)),
            if (week != 0)
              TextButton(onPressed: () => move(0), child: const Text('Today')),
          ],
        ),
        Semantics(
          label: 'Study week',
          onIncrease: () => move(week + 1),
          onDecrease: () => move(week - 1),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              SizedBox(
                height: 102 + scale.scale(38),
                child: PageView.builder(
                  key: const ValueKey('home-week-carousel'),
                  controller: pages,
                  itemCount: center * 2 + 1,
                  onPageChanged: (page) => setState(() => week = page - center),
                  itemBuilder: (_, page) => Align(
                    alignment: Alignment.topCenter,
                    child: widget.builder(page - center),
                  ),
                ),
              ),
              FractionallySizedBox(
                widthFactor: .39,
                child: Center(
                  heightFactor: 1,
                  child: TextButton(
                    key: const ValueKey('home-add-event'),
                    onPressed: () => context.push(
                      '/study-calendar?date=${calendarDay(date)}&add=1',
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: HColors.pandaCharcoal,
                      backgroundColor: HColors.pandaYellow,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(48, 36),
                    ),
                    child: const FittedBox(child: Text('+ Add event')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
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

class ReadingBanner extends ConsumerWidget {
  const ReadingBanner({super.key, required this.target});
  final ReadingTarget? target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(studyTrackerProvider);
    final minutes = p.todaySeconds ~/ 60;
    final fraction = (p.todaySeconds / math.max(60, p.dailyGoal * 60))
        .clamp(0.0, 1.0).toDouble();
    final item = target;
    const ink = HColors.pandaCharcoal;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    return Material(
      key: const ValueKey('home-focus-card'),
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      color: HColors.pandaYellow,
      child: InkWell(
        onTap: () => context.push('/study-progress'),
        child: Stack(
          alignment: Alignment.centerRight,
          children: [
            if (!large)
              const Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: FractionallySizedBox(
                    widthFactor: .41,
                    child: Image(
                      key: ValueKey('home-hero-art'),
                      image: AssetImage('assets/mascot/mascot_studying.png'),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: large ? 1 : .63,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
                  child: DefaultTextStyle(
                    style: Theme.of(context).textTheme.titleSmall!.copyWith(
                      color: ink, fontWeight: FontWeight.w600,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(fraction == 1 ? 'Daily goal reached' : 'Daily study goal'),
                        const SizedBox(height: 4),
                        Text.rich(TextSpan(children: [
                          TextSpan(text: '$minutes min ',
                            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
                          TextSpan(text: '/ ${p.dailyGoal} min'),
                        ])),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: fraction, minHeight: 8, color: ink,
                          backgroundColor: Colors.white60,
                          borderRadius: BorderRadius.circular(6),
                          semanticsLabel: 'Daily goal',
                        ),
                        const SizedBox(height: 12),
                        if (item != null)
                          Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        FilledButton(
                          key: const ValueKey('home-resume'),
                          style: FilledButton.styleFrom(
                            backgroundColor: ink, foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            minimumSize: const Size(48, 42),
                          ),
                          onPressed: () {
                            if (item == null) {
                              context.go('/study');
                            } else {
                              context.push(item.route, extra: item.extra);
                            }
                          },
                          child: Text(item == null ? 'Start studying' : 'Resume reading',
                              textAlign: TextAlign.center),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
