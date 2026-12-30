import 'package:flutter/cupertino.dart'
    show
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        CupertinoTheme,
        CupertinoThemeData,
        CupertinoTextThemeData;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

typedef AlertSelection = ({DateTime at, bool live});

Future<AlertSelection?> pickAlert(
  BuildContext context,
  DateTime initial, {
  bool live = false,
}) {
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  DateTime at = DateTime(
    initial.year,
    initial.month,
    initial.day,
    initial.hour,
    initial.minute,
  );
  String? error;
  return showDialog<AlertSelection>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 24,
          ),
          title: const Text('Date & time'),
          contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          content: SizedBox(
            width: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                    MaterialLocalizations.of(ctx).formatShortDate(at),
                  ),
                  onPressed: () async {
                    final day = await showDatePicker(
                      context: ctx,
                      initialDate: at,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100, 12, 31),
                    );
                    if (day != null && ctx.mounted) {
                      update(() {
                        at = DateTime(
                          day.year,
                          day.month,
                          day.day,
                          at.hour,
                          at.minute,
                        );
                        error = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: ColoredBox(
                    color: scheme.surfaceContainer,
                    child: SizedBox(
                      height: 172,
                      child: CupertinoTheme(
                        data: CupertinoThemeData(
                          brightness: scheme.brightness,
                          textTheme: CupertinoTextThemeData(
                            dateTimePickerTextStyle: Theme.of(ctx)
                                .textTheme
                                .titleLarge!
                                .copyWith(
                                  color: scheme.onSurface,
                                  fontSize: 21,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                        child: CupertinoDatePicker(
                          mode: CupertinoDatePickerMode.time,
                          initialDateTime: at,
                          use24hFormat: MediaQuery.alwaysUse24HourFormatOf(ctx),
                          onDateTimeChanged: (time) => update(() {
                            at = DateTime(
                              at.year,
                              at.month,
                              at.day,
                              time.hour,
                              time.minute,
                            );
                            error = null;
                          }),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final timer in [false, if (android) true])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: live == timer
                          ? scheme.primaryContainer
                          : scheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        title: Text(
                          timer
                              ? 'Alert on time with live timer'
                              : 'Alert on time',
                          style: Theme.of(ctx).textTheme.titleMedium,
                        ),
                        subtitle: timer
                            ? const Text('Swipe the countdown away to hide it.')
                            : null,
                        trailing: Icon(
                          live == timer
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: scheme.primary,
                        ),
                        selected: live == timer,
                        onTap: () => update(() => live = timer),
                      ),
                    ),
                  ),
                if (error != null)
                  Text(error!, style: TextStyle(color: scheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!at.isAfter(DateTime.now())) {
                  update(() => error = 'Choose a future time.');
                  return;
                }
                Navigator.pop(ctx, (at: at, live: android && live));
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    ),
  );
}

class EventCountdown extends StatefulWidget {
  const EventCountdown(this.at, {super.key});
  final DateTime at;
  @override
  State<EventCountdown> createState() => _CountdownState();
}

class _CountdownState extends State<EventCountdown> {
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    stream: Stream.periodic(
      const Duration(seconds: 1),
      (i) => i,
    ).takeWhile((_) => widget.at.isAfter(DateTime.now())),
    builder: (context, _) {
      final remaining = widget.at.difference(DateTime.now());
      if (remaining.isNegative) return const SizedBox.shrink();
      String two(int n) => n.toString().padLeft(2, '0');
      return Text(
        '${remaining.inDays > 0 ? "${remaining.inDays}d " : ""}${two(remaining.inHours % 24)}:${two(remaining.inMinutes % 60)}:${two(remaining.inSeconds % 60)}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    },
  );
}
