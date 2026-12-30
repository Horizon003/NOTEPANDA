import '../../core/theme/tokens.dart';
import 'alert_picker.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:hyzen_pharmd/core/widgets/glass_sheet.dart';
import 'package:flutter/material.dart';
import 'study_tracker.dart';
import 'study_session.dart';
import 'study_notifications.dart';

Future<void> showStudyForm(
  BuildContext context,
  StudyTracker tracker, {
  bool reminder = false,
  StudyTask? existing,
}) => showGlassSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      _StudyForm(tracker: tracker, reminder: reminder, existing: existing),
);

class _StudyForm extends StatefulWidget {
  const _StudyForm({
    required this.tracker,
    required this.reminder,
    this.existing,
  });
  final StudyTracker tracker;
  final bool reminder;
  final StudyTask? existing;
  @override
  State<_StudyForm> createState() => _StudyFormState();
}

class _StudyFormState extends State<_StudyForm> {
  final form = GlobalKey<FormState>();
  late final String taskId;
  late final TextEditingController title, category, duration;
  late String priority, repeat;
  late DateTime? due, until;
  late Set<int> weekdays;
  late int lead, extra;
  late bool quiet;
  late bool reminderOnly;
  bool live = false;
  bool saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    reminderOnly = widget.reminder;
    final task = widget.existing;
    taskId = task?.id ?? studyId();
    title = TextEditingController(text: task?.title ?? '');
    category = TextEditingController(
      text: task?.category ?? (reminderOnly ? 'Study' : 'General'),
    );
    duration = TextEditingController(text: '${task?.estimatedMinutes ?? 30}');
    priority = task?.priority ?? 'medium';
    repeat = task?.repeat ?? 'none';
    due =
        task?.due ??
        (reminderOnly ? DateTime.now().add(const Duration(hours: 1)) : null);
    until = task?.until;
    weekdays = {...?task?.weekdays};
    lead = task?.leadMinutes ?? 0;
    extra = task?.extraAlerts ?? 0;
    quiet = task?.quiet ?? false;
    live = task?.liveTimer ?? false;
  }

  @override
  void dispose() {
    title.dispose();
    category.dispose();
    duration.dispose();
    super.dispose();
  }

  Future<void> pickDue() async {
    final pick = await pickAlert(
      context,
      due ?? DateTime.now().add(const Duration(hours: 1)),
      live: live,
    );
    if (pick != null && mounted) {
      setState(() {
        due = pick.at;
        if (until != null && until!.isBefore(DateUtils.dateOnly(pick.at))) {
          until = null;
        }
        live = pick.live;
      });
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    if ((reminderOnly && due == null) ||
        (due != null && repeat == 'none' && !due!.isAfter(DateTime.now()))) {
      setState(() => error = 'Choose a future date and time.');
      return;
    }
    if (repeat == 'custom' && weekdays.isEmpty) {
      setState(() => error = 'Choose at least one repeat day.');
      return;
    }
    if (until != null &&
        due != null &&
        until!.isBefore(DateTime(due!.year, due!.month, due!.day))) {
      setState(
        () => error = 'The stop date must be on or after the first reminder.',
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final task = StudyTask(
      taskId,
      title.text.trim(),
      due: due,
      kind: reminderOnly ? 'reminder' : 'task',
      category: category.text.trim(),
      priority: priority,
      estimatedMinutes: int.tryParse(duration.text) ?? 30,
      repeat: repeat,
      liveTimer: due != null && live,
      leadMinutes: lead,
      extraAlerts: extra,
      weekdays: weekdays.toList()..sort(),
      quiet: quiet,
      until: until,
      enabled: widget.existing?.enabled ?? true,
      done: widget.existing?.done ?? false,
    );
    final allowed =
        due == null ||
        await StudyNotificationScheduler.instance.requestPermission(
          alarm: true,
        );
    await widget.tracker.saveTask(task);
    await widget.tracker.flush();
    if (!mounted) return;
    if (widget.tracker.saveError != null) {
      setState(() {
        error = widget.tracker.saveError;
        saving = false;
      });
      return;
    }
    if (!mounted) return;
    if (!allowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Reminder saved. Enable notification permission on your phone for system alerts.',
          ),
        ),
      );
    }
    final scheduleError = StudyNotificationScheduler.instance.lastError;
    if (due != null && allowed && scheduleError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reminder saved locally. $scheduleError')),
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.existing == null ? 'Add' : 'Edit';
    final kind = reminderOnly ? 'Reminder' : 'Task';
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.existing == null
                    ? 'New task & reminder'
                    : '$action $kind',
                style: const TextStyle(
                  fontSize: HType.heading,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: title,
                maxLength: 120,
                decoration: InputDecoration(labelText: '$kind Title *'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a title.' : null,
              ),
              if (widget.existing == null)
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reminder only'),
                  value: reminderOnly,
                  onChanged: (value) => setState(() {
                    reminderOnly = value;
                    if (value) {
                      due ??= DateTime.now().add(const Duration(hours: 1));
                    }
                  }),
                ),
              if (!reminderOnly) ...[
                ExpansionTile(
                  initiallyExpanded: widget.existing != null,
                  title: const Text('Task details'),
                  tilePadding: EdgeInsets.zero,
                  maintainState: true,
                  children: [
                    TextFormField(
                      controller: category,
                      maxLength: 60,
                      decoration: const InputDecoration(
                        labelText: 'Subject / Category',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter a category.'
                          : null,
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final name
                            in widget.tracker.tasks
                                .map((t) => t.category)
                                .toSet()
                                .take(8))
                          ActionChip(
                            label: Text(name),
                            onPressed: () =>
                                setState(() => category.text = name),
                          ),
                      ],
                    ),
                    const Text('Estimated Time'),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final value in [15, 30, 60, 90, 120])
                          ChoiceChip(
                            label: Text('${value}m'),
                            selected: duration.text == '$value',
                            onSelected: (_) =>
                                setState(() => duration.text = '$value'),
                          ),
                      ],
                    ),
                    TextFormField(
                      controller: duration,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Custom minutes (1–1440)',
                      ),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null || n < 1 || n > 1440
                            ? 'Enter 1 to 1440 minutes.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text('Priority'),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final value in ['low', 'medium', 'high'])
                          ChoiceChip(
                            label: Text(value),
                            selected: priority == value,
                            onSelected: (_) => setState(() => priority = value),
                          ),
                      ],
                    ),
                  ],
                ),
              ] else ...[
                const Text('Reminder Type'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final value in ['Study', 'Task', 'Goal', 'General'])
                      ChoiceChip(
                        label: Text(value),
                        selected: category.text == value,
                        onSelected: (_) =>
                            setState(() => category.text = value),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: pickDue,
                icon: const Icon(Iconsax.calendar_1_copy),
                label: Text(
                  due == null
                      ? 'Add date & reminder'
                      : '${due!.day}/${due!.month}/${due!.year} · ${TimeOfDay.fromDateTime(due!).format(context)}',
                ),
              ),
              if (!reminderOnly && due != null)
                TextButton(
                  onPressed: () => setState(() {
                    due = null;
                    repeat = 'none';
                    lead = 0;
                    extra = 0;
                    until = null;
                    live = false;
                  }),
                  child: const Text('Remove due date'),
                ),
              if (due != null) ...[
                const Text('Repeat'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final value in [
                      'none',
                      'daily',
                      'weekdays',
                      'weekly',
                      'custom',
                    ])
                      ChoiceChip(
                        label: Text(
                          value == 'none'
                              ? 'Once'
                              : value == 'weekdays'
                              ? 'Mon–Fri'
                              : value,
                        ),
                        selected: repeat == value,
                        onSelected: (_) => setState(() => repeat = value),
                      ),
                  ],
                ),
                if (repeat == 'custom')
                  Wrap(
                    spacing: 4,
                    children: [
                      for (var day = 1; day <= 7; day++)
                        FilterChip(
                          label: Text(
                            const [
                              'Mon',
                              'Tue',
                              'Wed',
                              'Thu',
                              'Fri',
                              'Sat',
                              'Sun',
                            ][day - 1],
                          ),
                          selected: weekdays.contains(day),
                          onSelected: (on) => setState(() {
                            if (on) {
                              weekdays.add(day);
                            } else {
                              weekdays.remove(day);
                            }
                          }),
                        ),
                    ],
                  ),
                const Text('Advance Alert'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final value in [0, 10, 30])
                      ChoiceChip(
                        label: Text(
                          value == 0 ? 'At time' : '${value}m before',
                        ),
                        selected: lead == value,
                        onSelected: (_) => setState(() => lead = value),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Two extra alerts, 15 minutes apart'),
                  value: extra > 0,
                  onChanged: (on) => setState(() => extra = on ? 2 : 0),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Quiet hours · 10pm–7am'),
                  subtitle: const Text(
                    'Alerts during quiet hours are skipped.',
                  ),
                  value: quiet,
                  onChanged: (on) => setState(() => quiet = on),
                ),
                if (repeat != 'none')
                  TextButton(
                    onPressed: () async {
                      final start = due ?? DateTime.now();
                      final date = await showDatePicker(
                        context: context,
                        initialDate: until ?? start,
                        firstDate: DateTime(start.year, start.month, start.day),
                        lastDate: start.add(const Duration(days: 30)),
                      );
                      if (date != null && mounted) setState(() => until = date);
                    },
                    child: Text(
                      until == null
                          ? 'Set stop date (within 30 days)'
                          : 'Stops ${until!.day}/${until!.month}/${until!.year}',
                    ),
                  ),
                if (until != null)
                  TextButton(
                    onPressed: () => setState(() => until = null),
                    child: const Text('Remove stop date'),
                  ),
              ],
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: saving ? null : save,
                  child: Text(
                    saving
                        ? 'Saving…'
                        : widget.existing == null
                        ? 'Add $kind'
                        : 'Save changes',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
