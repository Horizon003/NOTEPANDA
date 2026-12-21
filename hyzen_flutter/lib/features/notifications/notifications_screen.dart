import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'notification_inbox_view.dart';
import 'image_notice.dart';
import '../../core/widgets/polish_ui.dart';
import '../../core/widgets/surfaces.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/utils/links.dart';
import '../academics/domain/drive.dart';
import '../content/data/content_providers.dart';
import 'push_service.dart';
import '../study_progress/study_tracker.dart';
import '../study_progress/study_notifications.dart';

class NotificationsController extends Notifier<List<Map<String, dynamic>>> {
  int _generation = 0;
  bool _disposed = false;
  String get key =>
      'notifications_${ref.read(authStateProvider).valueOrNull?.uid ?? 'guest'}';
  @override
  List<Map<String, dynamic>> build() {
    ref.watch(authStateProvider.select((a) => a.valueOrNull?.uid));
    _generation++;
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    List<Map<String, dynamic>> list = [];
    try {
      list =
          (jsonDecode(ref.read(sharedPrefsProvider).getString(key) ?? '[]')
                  as List)
              .cast<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
    } catch (_) {}
    ref.listen(announcementProvider, (_, a) {
      if (a != null) {
        _receive({
          'id': 'ann_${DriveLinks.fnv1a36('${a.text}|${a.linkUrl}')}',
          'title': 'From NotePanda',
          'body': a.text,
          'url': a.linkUrl,
        });
      }
    }, fireImmediately: true);
    ref.listen(siteSettingsProvider, (_, s) {
      final n = s.notice;
      if (n != null &&
          n.enabled &&
          (n.expires == null || n.expires!.isAfter(DateTime.now()))) {
        _receive({
          'id': n.id,
          'title': n.title,
          'body': n.body,
          'url': n.primaryUrl,
          'image': n.image,
          'imageOnly': n.type == 'image',
        });
      }
    }, fireImmediately: true);
    return list;
  }

  void _receive(Map<String, dynamic> item) {
    // Build listeners can fire before Notifier.state is initialized.
    final generation = _generation;
    final accountKey = key;
    Future.microtask(() {
      if (_disposed || generation != _generation || accountKey != key) return;
      if (state.any((m) => m['id'] == item['id'])) return;
      state = [
        {
          ...item,
          'receivedAt': DateTime.now().toIso8601String(),
          'read': false,
        },
        ...state,
      ].take(100).toList();
      _persist();
    });
  }

  void _persist() => unawaited(
    ref.read(sharedPrefsProvider).setString(key, jsonEncode(state)),
  );
  void receivePush(Map<String, dynamic> item) {
    final id = item['id'];
    if (state.any((entry) => entry['id'] == id)) {
      if (item['opened'] == true) read(id.toString());
      return;
    }
    state = [
      {
        ...item,
        'read': item['opened'] == true,
        'receivedAt': item['receivedAt'] ?? DateTime.now().toIso8601String(),
      },
      ...state,
    ].take(100).toList();
    _persist();
  }

  /// Device-local study reminders; delivered to the in-app inbox on next open.
  /// This does not claim Android OS push/background scheduling.
  void addLocalReminder(String title, String body, String taskId) {
    if (state.any((m) => m['id'] == 'study_$taskId')) return;
    state = [
      {
        'id': 'study_$taskId',
        'title': title,
        'body': body,
        'url': '/study-progress',
        'receivedAt': DateTime.now().toIso8601String(),
        'read': false,
      },
      ...state,
    ].take(100).toList();
    _persist();
  }

  void read(String id) {
    state = [
      for (final m in state) m['id'] == id ? {...m, 'read': true} : m,
    ];
    _persist();
  }

  void readAll() {
    state = [
      for (final m in state) {...m, 'read': true},
    ];
    _persist();
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsController, List<Map<String, dynamic>>>(
      NotificationsController.new,
    );

class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(
      notificationsProvider.select(
        (l) => l.where((m) => m['read'] != true).length,
      ),
    );
    return HGlassButton(
      icon: 'icon-bell',
      label: 'Notifications',
      badge: n,
      onTap: () => context.push('/notifications'),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(notificationsProvider);
    final account = ref.watch(authStateProvider).valueOrNull?.uid;
    return HBackground(
      child: Scaffold(
        appBar: HTopBar(
          title: 'Notifications',
          actions: [
            IconButton(
              tooltip: 'Push notification preferences',
              icon: const Icon(Iconsax.notification_copy),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (dialog) => Consumer(
                  builder: (_, preferencesRef, child) {
                    final tracker = preferencesRef.watch(studyTrackerProvider);
                    Future<void> update({bool? goals, bool? streaks}) async {
                      final allowed = await tracker.setEngagementReminders(
                        goals: goals,
                        streaks: streaks,
                      );
                      if (context.mounted &&
                          (!allowed ||
                              StudyNotificationScheduler.instance.lastError !=
                                  null)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              !allowed
                                  ? 'Permission unavailable. Check Android notification settings.'
                                  : StudyNotificationScheduler
                                        .instance
                                        .lastError!,
                            ),
                          ),
                        );
                      }
                    }

                    return AlertDialog(
                      title: const Text('Android push notifications'),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ValueListenableBuilder<String>(
                              valueListenable:
                                  PushService.instance.subscriptionState,
                              builder: (_, status, child) => Text(
                                '$status\n\nEnable announcements, new material, rank and app updates. Study reminders use local device schedules.',
                              ),
                            ),
                            if (account != null)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Student account ID'),
                                subtitle: SelectableText(account),
                              ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Daily goal reminders'),
                              subtitle: const Text(
                                '6 PM · refreshes a week of device alerts',
                              ),
                              value: tracker.goalAlerts,
                              onChanged: (value) => update(goals: value),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Streak reminders'),
                              subtitle: const Text(
                                '8 PM · only when a streak needs study',
                              ),
                              value: tracker.streakAlerts,
                              onChanged: (value) => update(streaks: value),
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () async {
                            await PushService.instance.enable(false);
                            if (dialog.mounted) Navigator.pop(dialog);
                          },
                          child: const Text('Disable'),
                        ),
                        FilledButton(
                          onPressed: () async {
                            final allowed = await PushService.instance.enable(
                              true,
                            );
                            if (!dialog.mounted) return;
                            Navigator.pop(dialog);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    allowed
                                        ? 'Push permission enabled'
                                        : 'Permission unavailable. Check Android notification settings.',
                                  ),
                                ),
                              );
                            }
                          },
                          child: const Text('Enable'),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).readAll(),
              child: const Text('Read all'),
            ),
          ],
        ),
        body: NotificationInboxView(
          items: list,
          pushStatus: PushService.instance.initialized
              ? ValueListenableBuilder<String>(
                  valueListenable: PushService.instance.subscriptionState,
                  builder: (context, status, _) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Phone alerts'),
                    subtitle: Text(status),
                    trailing: status.contains('push enabled')
                        ? null
                        : TextButton(
                            onPressed: () async {
                              await PushService.instance.enable(true);
                            },
                            child: const Text('Enable'),
                          ),
                  ),
                )
              : null,
          onOpen: (m) {
            ref.read(notificationsProvider.notifier).read('${m['id']}');
            if (m['imageOnly'] == true) {
              showDialog<void>(
                context: context,
                builder: (_) =>
                    ImageNotice(url: m['image'], description: m['title']),
              );
              return;
            }
            if ('${m['url'] ?? ''}'.isNotEmpty) {
              if ('${m['id']}'.startsWith('push_')) {
                final route = safePushRoute(m['url']);
                if (route != '/notifications') context.go(route);
              } else if (m['url'] == '/study-progress') {
                context.push('/study-progress');
              } else {
                openLink(context, '${m['url']}');
              }
            }
          },
        ),
      ),
    );
  }
}
