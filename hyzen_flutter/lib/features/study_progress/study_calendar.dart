import 'alert_picker.dart';
import '../../core/theme/tokens.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/providers.dart';
import '../../core/widgets/surfaces.dart';
import 'study_cloud.dart';
import 'study_tracker.dart';
import 'study_notifications.dart';

String calendarDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class PlannerEvent {
  const PlannerEvent({
    required this.id,
    required this.title,
    required this.at,
    required this.color,
    this.kind = 'Test',
    this.leadMinutes = 30,
    this.liveTimer = false,
  });
  final bool liveTimer;
  final String id, title, kind;
  final DateTime at;
  final int color, leadMinutes;
  String get day => calendarDay(at);
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'day': day,
    'at': at.toUtc().toIso8601String(),
    'color': color,
    'kind': kind,
    'leadMinutes': leadMinutes,
    if (liveTimer) 'liveTimer': true,
  };
  factory PlannerEvent.fromJson(Map<String, dynamic> j) => PlannerEvent(
    id: j['id'],
    title: j['title'],
    at: DateTime.parse(j['at']).toLocal(),
    color: j['color'],
    kind: j['kind'] ?? 'Test',
    leadMinutes: j['leadMinutes'] ?? 30,
    liveTimer: j['liveTimer'] == true,
  );
}

class CalendarController extends ChangeNotifier with WidgetsBindingObserver {
  CalendarController(this.prefs, this.key, this.cloud, this.onEvent) {
    try {
      final raw = jsonDecode(prefs.getString(key) ?? '{}') as Map;
      for (final e in raw['events'] ?? []) {
        final event = PlannerEvent.fromJson(Map<String, dynamic>.from(e));
        _events[event.id] = event;
      }
      _pending.addAll(Map<String, dynamic>.from(raw['pending'] ?? {}));
    } catch (_) {
      error = 'Could not read saved calendar. Original data retained.';
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(sync());
    if (cloud?.supportsRealtime == true) {
      _subscription = cloud!
          .watch('calendar')
          .listen(
            (data) {
              if (busy) {
                _pendingRemote = data;
                return;
              }
              _queueRemote(data);
            },
            onError: (Object _) {
              if (!_dead) {
                error = 'Calendar sync unavailable · local changes are safe';
                notifyListeners();
              }
            },
          );
    }
    if (cloud != null) {
      _timer = Timer.periodic(const Duration(seconds: 60), (_) {
        if (_foreground &&
            (cloud?.supportsRealtime != true || _pending.isNotEmpty)) {
          unawaited(sync());
        }
      });
    }
  }
  final SharedPreferences prefs;
  final String key;
  final StudyCloud? cloud;
  final Future<void> Function(PlannerEvent?, String) onEvent;
  final Map<String, PlannerEvent> _events = {};
  final Map<String, dynamic> _pending = {};
  Timer? _timer;
  StreamSubscription<Map<String, dynamic>>? _subscription;
  Map<String, dynamic>? _pendingRemote;
  Future<void> _remoteWrites = Future.value();
  bool busy = false, _dead = false, _foreground = true;
  String? error;
  List<PlannerEvent> get events =>
      _events.values.toList()..sort((a, b) => a.at.compareTo(b.at));
  List<PlannerEvent> onDay(DateTime d) =>
      events.where((e) => e.day == calendarDay(d)).toList();
  Future<void> _save() async {
    await prefs.setString(
      key,
      jsonEncode({
        'events': _events.values.map((e) => e.toJson()).toList(),
        'pending': _pending,
      }),
    );
  }

  Future<void> put(PlannerEvent event) async {
    _events[event.id] = event;
    _pending[event.id] = {
      'action': 'save',
      'event': event.toJson()..remove('liveTimer'),
    };
    await _save();
    await onEvent(event, event.id);
    if (!_dead) notifyListeners();
    unawaited(sync());
  }

  Future<void> remove(String id) async {
    _events.remove(id);
    _pending[id] = {'action': 'delete', 'id': id};
    await _save();
    await onEvent(null, id);
    if (!_dead) notifyListeners();
    unawaited(sync());
  }

  Future<void> sync() async {
    if (_dead || busy || cloud == null || !_foreground) return;
    busy = true;
    try {
      while (_pending.isNotEmpty && !_dead) {
        final id = _pending.keys.first,
            request = Map<String, dynamic>.from(_pending[_pending.keys.first]);
        final encoded = jsonEncode(request);
        await cloud!.call('calendarEvents', request);
        if (jsonEncode(_pending[id]) == encoded) _pending.remove(id);
        await _save();
      }
      final result = await cloud!.call('calendarEvents', {'action': 'read'});
      if (_dead) return;
      await _mergeRemote(result);
    } catch (_) {
      error = 'Offline · calendar saved on this device';
    } finally {
      busy = false;
      if (_pendingRemote != null && !_dead) {
        final remote = _pendingRemote!;
        _pendingRemote = null;
        _queueRemote(remote);
      }
      if (!_dead) notifyListeners();
    }
  }

  Future<void> _mergeRemote(Map<String, dynamic> result) async {
    if (_dead) return;
    final server = {
      for (final e in (result['events'] as List? ?? []))
        e['id'] as String: PlannerEvent.fromJson({
          ...Map<String, dynamic>.from(e),
          'liveTimer': _events[e['id']]?.liveTimer ?? false,
        }),
    };
    for (final id in _pending.keys) {
      if (_events.containsKey(id)) {
        server[id] = _events[id]!;
      } else {
        server.remove(id);
      }
    }
    for (final id
        in _events.keys.where((id) => !server.containsKey(id)).toList()) {
      await onEvent(null, id);
    }
    for (final e in server.values) {
      if (jsonEncode(_events[e.id]?.toJson()) != jsonEncode(e.toJson())) {
        await onEvent(e, e.id);
      }
    }
    _events
      ..clear()
      ..addAll(server);
    await _save();
    error = null;
    if (!_dead) notifyListeners();
  }

  void _queueRemote(Map<String, dynamic> data) {
    _remoteWrites = _remoteWrites.then((_) => _mergeRemote(data)).catchError((
      Object _,
    ) {
      if (!_dead) {
        error = 'Calendar sync unavailable · local changes are safe';
        notifyListeners();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) unawaited(sync());
  }

  @override
  void dispose() {
    _dead = true;
    _timer?.cancel();
    _subscription?.cancel();
    cloud?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final calendarProvider = ChangeNotifierProvider<CalendarController>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final tracker = ref.read(studyTrackerProvider);
  return CalendarController(
    ref.read(sharedPrefsProvider),
    'hyzen_calendar_${user?.uid ?? 'guest'}',
    user != null && ref.watch(firebaseReadyProvider) && studyApiBase.isNotEmpty
        ? StudyCloud(user)
        : null,
    (event, id) async {
      final taskId = 'calendar_$id';
      if (event == null) {
        tracker.deleteTask(taskId);
        return;
      }
      await tracker.saveTask(
        StudyTask(
          taskId,
          '${event.kind}: ${event.title}',
          due: event.at,
          kind: 'reminder',
          category: 'Calendar',
          leadMinutes: event.leadMinutes,
          liveTimer: event.liveTimer,
          quiet: false,
        ),
      );
    },
  );
});

class StudyCalendarScreen extends ConsumerStatefulWidget {
  const StudyCalendarScreen({
    super.key,
    this.initialDate,
    this.addOnOpen = false,
  });
  final bool addOnOpen;
  final DateTime? initialDate;
  @override
  ConsumerState<StudyCalendarScreen> createState() =>
      _StudyCalendarScreenState();
}

class _StudyCalendarScreenState extends ConsumerState<StudyCalendarScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.addOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) edit();
      });
    }
  }

  late DateTime selected = widget.initialDate ?? DateTime.now();
  Future<void> edit([PlannerEvent? existing]) async {
    var title = existing?.title ?? '';
    var kind = existing?.kind ?? 'Event';
    var color = existing?.color ?? 0xffc38b3f;
    var lead = existing?.leadMinutes ?? 0;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          scrollable: true,
          title: Text(existing == null ? 'Add event' : 'Edit event'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                initialValue: title,
                autofocus: true,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Event name',
                  hintText: 'Pharmacology exam',
                ),
                onChanged: (v) => update(() => title = v),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final item in ['Event', 'Test', 'Exam'])
                    ChoiceChip(
                      label: Text(item),
                      selected: item == kind,
                      onSelected: (_) => update(() => kind = item),
                    ),
                ],
              ),
              ExpansionTile(
                title: const Text('More options'),
                tilePadding: EdgeInsets.zero,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: lead,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Extra reminder',
                    ),
                    items: [
                      for (final m in {0, 10, 30, 60, 1440, lead})
                        DropdownMenuItem(
                          value: m,
                          child: Text(
                            m == 0
                                ? 'None'
                                : m == 1440
                                ? '1 day before'
                                : '$m min before',
                          ),
                        ),
                    ],
                    onChanged: (v) => update(() => lead = v ?? 0),
                  ),
                  Wrap(
                    children: [
                      for (final v in [
                        0xffd46a61,
                        0xff568a73,
                        0xff668bc4,
                        0xff9574b8,
                        0xffc38b3f,
                      ])
                        IconButton(
                          tooltip: 'Event color ${v.toRadixString(16)}',
                          onPressed: () => update(() => color = v),
                          icon: Icon(
                            color == v ? Icons.check_circle : Icons.circle,
                            color: Color(v),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: title.trim().isEmpty
                  ? null
                  : () => Navigator.pop(c, true),
              child: const Text('Next'),
            ),
          ],
        ),
      ),
    );
    if (proceed != true || !mounted) return;
    final now = DateTime.now();
    final choice = await pickAlert(
      context,
      existing?.at ??
          (DateUtils.isSameDay(selected, now)
              ? now.add(const Duration(hours: 1))
              : DateTime(selected.year, selected.month, selected.day, 9)),
      live: existing?.liveTimer ?? false,
    );
    if (choice == null || !mounted) return;
    final result = PlannerEvent(
      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: title.trim(),
      at: choice.at,
      kind: kind,
      color: color,
      leadMinutes: lead,
      liveTimer: choice.live,
    );
    setState(() => selected = result.at);
    final allowed = await StudyNotificationScheduler.instance.requestPermission(
      alarm: true,
    );
    if (!mounted) return;
    await ref.read(calendarProvider).put(result);
    if (!mounted) return;
    final error = StudyNotificationScheduler.instance.lastError;
    if (!allowed || error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !allowed
                ? 'Event saved. Enable phone notifications for reminders.'
                : error!,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final planner = ref.watch(calendarProvider),
        items = planner.onDay(selected);
    return HBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Study calendar'),
          actions: [
            TextButton(
              onPressed: () => setState(() => selected = DateTime.now()),
              child: const Text('Today'),
            ),
          ],
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Iconsax.arrow_left_2_copy),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                boxShadow: HShadow.soft,
                borderRadius: BorderRadius.circular(24),
              ),
              child: _PlannerMonth(
                day: selected,
                count: (d) => planner.onDay(d).length,
                select: (d) => setState(() => selected = d),
                onDay: (d) {
                  setState(() => selected = d);
                  if (planner.onDay(d).isEmpty &&
                      !d.isBefore(DateUtils.dateOnly(DateTime.now()))) {
                    edit();
                  }
                },
              ),
            ),
            const SizedBox(height: 12),
            if (items.isNotEmpty)
              Center(
                child: Text(
                  MaterialLocalizations.of(context).formatMediumDate(selected),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: FilledButton.icon(
                  onPressed: () => edit(),
                  icon: const Icon(Iconsax.add_copy, size: 18),
                  label: const Text('Add event'),
                ),
              ),
            ),
            for (final e in items)
              Card(
                color: Color(e.color).withValues(alpha: .13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      onTap: () => edit(e),
                      leading: Icon(
                        e.kind == 'Exam'
                            ? Iconsax.teacher_copy
                            : Iconsax.calendar_tick_copy,
                        color: Color(e.color),
                      ),
                      title: Text(
                        e.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${e.kind} · ${TimeOfDay.fromDateTime(e.at).format(context)}',
                          ),
                        ],
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete event',
                        onPressed: () =>
                            ref.read(calendarProvider).remove(e.id),
                        icon: const Icon(Iconsax.trash_copy),
                      ),
                    ),
                    if (e.liveTimer && e.at.isAfter(DateTime.now()))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Center(child: EventCountdown(e.at)),
                      ),
                  ],
                ),
              ),
            if (planner.error != null) Text(planner.error!),
          ],
        ),
      ),
    );
  }
}

class _PlannerMonth extends StatelessWidget {
  const _PlannerMonth({
    required this.day,
    required this.count,
    required this.select,
    required this.onDay,
  });
  final DateTime day;
  final int Function(DateTime) count;
  final ValueChanged<DateTime> select, onDay;

  @override
  Widget build(BuildContext context) {
    final labels = MaterialLocalizations.of(context);
    final palette = Theme.of(context).colorScheme;
    final first = DateTime(day.year, day.month);
    final start = (first.weekday - labels.firstDayOfWeekIndex) % 7;
    final days = DateUtils.getDaysInMonth(day.year, day.month);
    void shift(int delta) {
      final date = DateTime(day.year, day.month + delta);
      if (date.year >= 2020 && date.year <= 2100) select(date);
    }

    Widget cell(int index) {
      if (index < 1 || index > days) return const SizedBox();
      final date = DateTime(day.year, day.month, index);
      final active = day.day == index;
      final today = DateUtils.isSameDay(date, DateTime.now());
      final events = count(date);
      final ink = today ? HColors.ink : palette.onSurface;
      return Semantics(
        selected: active,
        button: true,
        label:
            '${labels.formatFullDate(date)}${today ? ", today" : ""}, $events ${events == 1 ? "event" : "events"}',
        onTap: () => onDay(date),
        excludeSemantics: true,
        child: InkWell(
          onTap: () => onDay(date),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: HMotion.duration(context),
            height: 48,
            decoration: BoxDecoration(
              color: today
                  ? HColors.notebookYellow
                  : events > 0
                  ? palette.secondaryContainer.withValues(alpha: .48)
                  : null,
              borderRadius: BorderRadius.circular(16),
              boxShadow: today
                  ? [
                      BoxShadow(
                        color: HColors.notebookYellow.withValues(alpha: .25),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
              border: active && !today
                  ? Border.all(color: palette.onSurface, width: 1.5)
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                FittedBox(
                  child: Text(
                    '$index',
                    style: TextStyle(
                      color: ink,
                      fontWeight: events > 0 || active
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
                if (events > 0)
                  Positioned(
                    bottom: 4,
                    child: Row(
                      children: List.generate(
                        events.clamp(1, 3),
                        (_) => Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: today ? ink : palette.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final speed = details.primaryVelocity ?? 0;
        if (speed.abs() > 80) {
          shift(
            (speed < 0) == (Directionality.of(context) == TextDirection.ltr)
                ? 1
                : -1,
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: labels.previousMonthTooltip,
                  onPressed: first.isAfter(DateTime(2020))
                      ? () => shift(-1)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: day,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100, 12, 31),
                      );
                      if (context.mounted && picked != null) select(picked);
                    },
                    child: Text(
                      labels.formatMonthYear(day),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: labels.nextMonthTooltip,
                  onPressed: first.isBefore(DateTime(2100, 12))
                      ? () => shift(1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Row(
              children: List.generate(
                7,
                (i) => Expanded(
                  child: Center(
                    child: Text(
                      labels.narrowWeekdays[(labels.firstDayOfWeekIndex + i) %
                          7],
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            AnimatedSwitcher(
              duration: HMotion.duration(context, HMotion.medium),
              child: Column(
                key: ValueKey(first),
                children: [
                  for (int i = 0; i < days + start; i += 7)
                    Row(
                      children: List.generate(
                        7,
                        (j) => Expanded(child: cell(i + j - start + 1)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
