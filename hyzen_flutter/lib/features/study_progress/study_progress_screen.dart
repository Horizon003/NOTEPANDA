import 'package:hyzen_pharmd/core/widgets/spot.dart';
// ignore_for_file: prefer_interpolation_to_compose_strings
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/notebook.dart';
import '../../core/widgets/surfaces.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'study_tracker.dart';
import '../../core/theme/tokens.dart';
import 'study_forms.dart';
import 'reward_controller.dart';
import 'campus_rank_screen.dart';

class HomeStudyTracker extends ConsumerWidget {
  const HomeStudyTracker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(studyTrackerProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/study-progress'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Iconsax.timer_1_copy, size: 21),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'STUDY TIME',
                      style: TextStyle(
                        fontSize: HType.caption,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Iconsax.export_3_copy, size: 18),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                formatStudyTime(progress.todaySeconds),
                style: const TextStyle(
                  fontSize: HType.display,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 9),
              LinearProgressIndicator(
                value: (progress.todaySeconds / (progress.dailyGoal * 60))
                    .clamp(0.0, 1.0)
                    .toDouble(),
                color: Theme.of(context).colorScheme.primary,
                backgroundColor: dark ? Colors.white12 : Colors.black12,
                minHeight: 5,
                borderRadius: BorderRadius.circular(9),
              ),
              const SizedBox(height: 9),
              Text(
                'Goal ' +
                    progress.dailyGoal.toString() +
                    ' min  ·  ' +
                    progress.currentStreak.toString() +
                    ' day streak  ·  ' +
                    progress.pendingCount.toString() +
                    ' tasks',
                style: TextStyle(
                  fontSize: HType.caption,
                  color: dark ? Colors.white70 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StudyProgressScreen extends ConsumerWidget {
  const StudyProgressScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(studyTrackerProvider),
        reward = ref.watch(rewardProvider);
    final board = ref.watch(campusBoardProvider('semester')).valueOrNull;
    final rank = board?.mine;
    Widget bar(int seconds, int minutes) => LinearProgressIndicator(
      value: (seconds / (minutes * 60)).clamp(0.0, 1.0),
      minHeight: 7,
      color: Theme.of(context).colorScheme.primary,
      backgroundColor: Theme.of(context).colorScheme.outlineVariant,
      borderRadius: BorderRadius.circular(4),
    );
    Widget section(String title, String summary, IconData icon, Widget body) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: HCard(
            shadow: false,
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              key: PageStorageKey(title),
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 2,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              leading: SpotArt(
                icon == Iconsax.flag_copy
                    ? Spot.medal
                    : title.startsWith("Study")
                    ? Spot.progress
                    : Spot.calendar,
                size: 40,
              ),
              title: Text(
                title,
                style: const TextStyle(
                  fontSize: HType.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                summary,
                style: const TextStyle(fontSize: HType.caption),
              ),
              children: [body],
            ),
          ),
        );
    return HBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Study progress'),
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Iconsax.arrow_left_2_copy),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            Notebook(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const NotebookMark(Iconsax.timer_1_copy),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Focus timer',
                              style: TextStyle(
                                fontSize: HType.heading,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              p.running
                                  ? 'Reading · tracking automatically'
                                  : p.awaitingClose
                                  ? 'File closed · ending session in 30 seconds'
                                  : 'Open a file to start studying',
                              style: const TextStyle(fontSize: HType.caption),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    formatStudyTime(p.todaySeconds),
                    key: const ValueKey('study-time'),
                    style: const TextStyle(
                      fontSize: HType.display,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  bar(p.todaySeconds, p.dailyGoal),
                  const SizedBox(height: 8),
                  const Text(
                    'Tracking starts after 10 seconds of reading. Close the file to pause. Your session ends after 30 seconds.',
                    style: TextStyle(fontSize: HType.caption),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.cloudStatus,
                    style: const TextStyle(fontSize: HType.caption),
                  ),
                  if (p.saveError != null) Text(p.saveError!),
                ],
              ),
            ),
            const SizedBox(height: 12),
            HCard(
              shadow: false,
              padding: EdgeInsets.zero,
              child: ListTile(
                onTap: () => context.push('/campus-rank'),
                leading: const SpotArt(Spot.rank, size: 40),
                title: const Text(
                  'Professional Rank',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  rank == null
                      ? board?.status ?? 'Checking overall ranking…'
                      : '#${rank.rank} · ${rank.minutes} study min · ${rank.points} rank points',
                ),
                trailing: const Icon(Iconsax.arrow_right_3_copy, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            section(
              'Daily & weekly goals',
              '${p.todaySeconds ~/ 60}/${p.dailyGoal} min today',
              Iconsax.flag_copy,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Daily · ${p.todaySeconds ~/ 60} / ${p.dailyGoal} min'),
                  const SizedBox(height: 8),
                  bar(p.todaySeconds, p.dailyGoal),
                  const SizedBox(height: 12),
                  Text('Weekly · ${p.weekSeconds ~/ 60} / ${p.weeklyGoal} min'),
                  const SizedBox(height: 8),
                  bar(p.weekSeconds, p.weeklyGoal),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => _editGoals(context, p),
                        child: const Text('Edit goals'),
                      ),
                      TextButton(
                        onPressed: () => context.push('/study-goals'),
                        child: const Text('Custom goals'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            section(
              'Study progress',
              '${reward.streak} claimed days · ${p.weekSeconds ~/ 60} min this week',
              Iconsax.chart_copy,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Best study streak · ${p.highestStreak} days'),
                  const SizedBox(height: 6),
                  const Text(
                    'Study streaks require 15 active minutes. Daily reward claims are tracked separately.',
                    style: TextStyle(fontSize: HType.caption),
                  ),
                  TextButton(
                    onPressed: () => context.push('/study-streak'),
                    child: const Text('Daily streak & rewards'),
                  ),
                  const Text(
                    'Recent study breaks',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  if (p.recentBreaks.isEmpty)
                    const Text('No breaks between recorded study days.')
                  else
                    ...p.recentBreaks.map((s) => Text(s)),
                ],
              ),
            ),
            section(
              'Tasks & reminders',
              '${p.pendingCount} tasks pending · ${p.reminders.length} reminders',
              Iconsax.calendar_tick_copy,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Scheduled alerts appear in your phone’s notification panel when permission is enabled.',
                    style: TextStyle(fontSize: HType.caption),
                  ),
                  for (final task in [...p.tasks, ...p.reminders])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      onTap: () => showStudyForm(
                        context,
                        p,
                        reminder: task.kind == 'reminder',
                        existing: task,
                      ),
                      leading: task.kind == 'reminder'
                          ? Switch(
                              value: task.enabled,
                              onChanged: (_) => p.toggleReminder(task.id),
                            )
                          : Checkbox(
                              value: task.done,
                              onChanged: (_) => p.toggleTask(task.id),
                            ),
                      title: Text(
                        task.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          decoration: task.done
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: task.due == null
                          ? null
                          : Text(
                              '${task.due!.day}/${task.due!.month} · ${TimeOfDay.fromDateTime(task.due!).format(context)}',
                            ),
                      trailing: IconButton(
                        tooltip: 'Delete',
                        onPressed: () => p.deleteTask(task.id),
                        icon: const Icon(Iconsax.close_circle_copy, size: 18),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => showStudyForm(context, p),
                        icon: const Icon(Iconsax.add_copy, size: 18),
                        label: const Text('Add task'),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            showStudyForm(context, p, reminder: true),
                        icon: const Icon(Iconsax.notification_copy, size: 18),
                        label: const Text('Reminder'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editGoals(BuildContext context, StudyTracker tracker) async {
    final daily = TextEditingController(text: tracker.dailyGoal.toString());
    final weekly = TextEditingController(text: tracker.weeklyGoal.toString());
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Set study goals'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: daily,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Daily minutes'),
              ),
              TextField(
                controller: weekly,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Weekly minutes'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final d = int.tryParse(daily.text);
                final w = int.tryParse(weekly.text);
                if (d != null && w != null && d > 0 && w > 0) {
                  tracker.setGoals(d, w);
                  Navigator.pop(dialog);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } finally {
      daily.dispose();
      weekly.dispose();
    }
  }
}
