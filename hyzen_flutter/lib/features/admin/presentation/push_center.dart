import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../notifications/push_api.dart';
import '../../notifications/push_service.dart';
import '../../study_progress/study_session.dart';

class PushCenter extends ConsumerStatefulWidget {
  const PushCenter({super.key});
  @override
  ConsumerState<PushCenter> createState() => _PushCenterState();
}

class _PushCenterState extends ConsumerState<PushCenter> {
  final title = TextEditingController(), body = TextEditingController();
  String target = 'self', category = 'announcement', route = '/notifications';
  String? college, error, result;
  int year = 1;
  bool busy = false;
  List<String> colleges = [];
  List<Map<String, dynamic>> history = [];
  String? attemptId, attemptContent;
  @override
  void initState() {
    super.initState();
    Future.microtask(load);
  }

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> load({bool refreshAudience = true}) async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null || !ref.read(isAdminProvider)) return;
    try {
      final audiences = refreshAudience && target == 'college'
          ? await PushApi.read(user, '/audiences')
          : null;
      final sent = await PushApi.read(user, '/history');
      if (mounted &&
          ref.read(isAdminProvider) &&
          ref.read(authStateProvider).valueOrNull?.uid == user.uid) {
        setState(() {
          if (audiences != null) {
            colleges = (audiences['colleges'] as List).cast<String>();
            if (!colleges.contains(college)) college = null;
          }
          history = (sent['results'] as List)
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> send() async {
    if (title.text.trim().isEmpty || body.text.trim().isEmpty) {
      setState(() => error = 'Enter a title and message.');
      return;
    }
    if (target == 'college' && college == null) {
      setState(() => error = 'Select a verified college.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title.text),
        content: Text(
          '${body.text}\n\nAudience: $target${target == 'professional'
              ? ' · Prof $year'
              : target == 'college'
              ? ' · $college'
              : ''}\nDestination: $route',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Send notification'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (!ref.read(isAdminProvider)) return;
    final content =
        '${title.text}|${body.text}|$target|$college|$year|$route|$category';
    if (content != attemptContent) {
      final hex = studyId();
      attemptId =
          '${hex.substring(0, 8)}-${hex.substring(8, 12)}-4${hex.substring(13, 16)}-8${hex.substring(17, 20)}-${hex.substring(20)}';
      attemptContent = content;
    }
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final response = await PushApi.call(
        ref.read(authStateProvider).valueOrNull!,
        '/send',
        body: {
          'id': attemptId,
          'title': title.text,
          'body': body.text,
          'target': target,
          'college': college,
          'year': year,
          'route': route,
          'category': category,
        },
      );
      if (mounted) {
        setState(
          () => result = response['reused'] == true
              ? 'Already accepted. No duplicate sent.'
              : 'Accepted by OneSignal. Check the Android panel or use Check provider status below.',
        );
      }
      if (mounted) await load(refreshAudience: false);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e.toString().contains('No eligible verified recipients')
              ? 'No verified students match this audience. Check the year, college and verified membership records. No notification was sent.'
              : '$e\nRetry uses the same message ID to prevent duplicate sends.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAdminProvider)) {
      return const Scaffold(
        body: Center(child: Text('Administrator access required')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Push Notification Center'),
        actions: [
          IconButton(
            onPressed: busy ? null : load,
            icon: const Icon(Iconsax.refresh_copy),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'First enable Phone alerts in Notifications on your Android phone. Send a test to your account and check the notification panel.\n\n'
            'Send public study announcements only. Do not include private student '
            'details, health information or confidential messages in push alerts.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: title,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          TextField(
            controller: body,
            maxLength: 1000,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Message'),
          ),
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(labelText: 'Notification type'),
            items: [
              for (final v in [
                'announcement',
                'material',
                'rank',
                'update',
                'task',
              ])
                DropdownMenuItem(value: v, child: Text(v)),
            ],
            onChanged: (v) => setState(() => category = v!),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: target,
            decoration: const InputDecoration(labelText: 'Recipients'),
            items: const [
              DropdownMenuItem(
                value: 'self',
                child: Text('Test · my account only'),
              ),
              DropdownMenuItem(
                value: 'all',
                child: Text('All verified students'),
              ),
              DropdownMenuItem(
                value: 'college',
                child: Text('Specific college'),
              ),
              DropdownMenuItem(
                value: 'professional',
                child: Text('Specific professional year'),
              ),
            ],
            onChanged: busy
                ? null
                : (v) {
                    setState(() => target = v!);
                    if (target == 'college' && colleges.isEmpty) load();
                  },
          ),
          if (target == 'professional')
            DropdownButtonFormField<int>(
              initialValue: year,
              items: [
                for (var v = 1; v <= 5; v++)
                  DropdownMenuItem(value: v, child: Text('Professional $v')),
              ],
              onChanged: (v) => setState(() => year = v!),
            ),
          if (target == 'college' && colleges.isEmpty)
            const Text(
              'Assign a college ID in Student verification, then refresh this page.',
            ),
          if (target == 'college')
            DropdownButtonFormField<String>(
              key: ValueKey(colleges.join(',')),
              initialValue: college,
              decoration: const InputDecoration(labelText: 'Verified college'),
              items: [
                for (final v in colleges)
                  DropdownMenuItem(value: v, child: Text(v)),
              ],
              onChanged: (v) => setState(() => college = v),
            ),
          DropdownButtonFormField<String>(
            initialValue: route,
            decoration: const InputDecoration(labelText: 'Open screen'),
            items: [
              for (final v in [
                '/home',
                '/study',
                '/downloads',
                '/pdf-studio',
                '/study-goals',
                '/study-streak',
                '/campus-rank',
                '/notifications',
              ])
                DropdownMenuItem(value: v, child: Text(safePushRoute(v))),
            ],
            onChanged: (v) => setState(() => route = v!),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy || pushApiBase.isEmpty ? null : send,
            icon: const Icon(Iconsax.send_2_copy),
            label: Text(busy ? 'Sending…' : 'Preview and send'),
          ),
          if (pushApiBase.isEmpty)
            const Text(
              'This build has no push server configured. Configure PUSH_API_BASE before sending.',
            )
          else if (error != null)
            SelectableText(error!),
          if (result != null) SelectableText(result!),
          const Divider(height: 32),
          const Text('Send history'),
          for (final item in history)
            ListTile(
              title: Text(item['title'] ?? ''),
              subtitle: Text(
                "${item['state']} · ${DateTime.fromMillisecondsSinceEpoch(item['created_at'] as int).toLocal().toString().split('.').first}",
              ),
              trailing: IconButton(
                tooltip: 'Check provider status',
                icon: const Icon(Iconsax.info_circle_copy),
                onPressed: () async {
                  try {
                    final status = await PushApi.read(
                      ref.read(authStateProvider).valueOrNull!,
                      '/status/${item['id']}',
                    );
                    if (context.mounted) {
                      showDialog<void>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('OneSignal status'),
                          content: Text(
                            "Dispatched  ${status['successful'] ?? '—'}\nReceived  ${status['received'] ?? '—'}\nOpened  ${status['converted'] ?? '—'}\nFailed  ${status['failed'] ?? '—'}\n\nCheck the phone to confirm display.",
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) setState(() => error = e.toString());
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
