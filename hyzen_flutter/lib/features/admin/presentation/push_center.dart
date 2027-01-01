import 'dart:async';
import '../../content/data/content_providers.dart';
import '../../../core/utils/media_upload.dart';
import '../../../core/widgets/sliding_pills.dart';
import '../../notifications/image_notice.dart';
import '../../notifications/notice_canvas.dart';
import '../../content/data/content_source.dart';
import '../data/admin_repository.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../notifications/push_api.dart';
import '../../notifications/push_service.dart';
import '../../study_progress/study_session.dart';

class PushCenter extends ConsumerStatefulWidget {
  const PushCenter({super.key, this.onHome = false});
  final bool onHome;
  @override
  ConsumerState<PushCenter> createState() => _PushCenterState();
}

class _PushCenterState extends ConsumerState<PushCenter> {
  late int channel;
  bool get home => channel != 0;
  bool get panel => channel != 1;
  final image = TextEditingController(), alt = TextEditingController();
  String frequency = 'once', previewUrl = '';
  String? acceptedPanel, homeId;
  Timer? debounce;
  bool uploading = false;
  Map<String, dynamic> design = {'ratio': '4:3'};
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
    channel = widget.onHome ? 1 : 0;
    if (panel) Future.microtask(load);
  }

  @override
  void dispose() {
    debounce?.cancel();
    image.dispose();
    alt.dispose();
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
      if (mounted && panel && pushApiBase.isNotEmpty) {
        setState(() => error = 'Could not refresh push history.');
      }
    }
  }

  Widget panelPreview() => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(child: Text('NotePanda · Notification panel')),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title.text.trim().isEmpty ? 'Title preview' : title.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            body.text.trim().isEmpty ? 'Message preview' : body.text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );

  void changeImage(String raw) {
    debounce?.cancel();
    setState(() {
      error = null;
      previewUrl = '';
    });
    debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final url = raw.trim(), uri = Uri.tryParse(raw.trim());
      setState(() {
        if (url.isEmpty) return;
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty ||
            url.length > 2048) {
          error = 'Use a public HTTPS image URL or Drive file link.';
          return;
        }
        previewUrl = url;
      });
    });
  }

  Future<void> uploadImage() async {
    setState(() => uploading = true);
    try {
      final url = await MediaUpload.pickAndUpload();
      if (url != null && mounted) {
        image.text = url;
        changeImage(url);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Upload failed. Retry or paste a public image link.',
        );
      }
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> editText(int index) async {
    final source = index == 0 ? title : body;
    var value = source.text;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(index == 0 ? 'Main heading' : 'Subheading'),
        content: TextFormField(
          autofocus: true,
          initialValue: value,
          maxLength: index == 0 ? 100 : 1000,
          maxLines: index == 0 ? 2 : 5,
          onChanged: (v) => value = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (result != null && mounted) setState(() => source.text = result);
  }

  void editCurrent() {
    final current = ref.read(siteSettingsProvider).notice;
    if (current == null || current.image.isEmpty || current.type != 'image') {
      setState(() => error = 'No current image announcement available.');
      return;
    }
    final saved = current.raw['canvas'];
    final restored = <String, dynamic>{'ratio': '4:3'};
    if (saved is Map) {
      if (NoticeCanvas.ratios.containsKey(saved['ratio'])) {
        restored['ratio'] = saved['ratio'];
      }
      for (final key in [
        'zoom',
        'x',
        'y',
        'x0',
        'y0',
        'x1',
        'y1',
        'size0',
        'size1',
      ]) {
        final value = saved[key];
        if (value is! num || !value.isFinite) continue;
        restored[key] = switch (key) {
          'zoom' => value.clamp(1, 4),
          'size0' || 'size1' => value.clamp(.032, .13),
          'x' || 'y' => value.clamp(-1, 1),
          _ => value.clamp(0, 1),
        };
      }
    }
    design = restored;
    frequency = current.repeat == 'session' ? 'session' : 'once';
    title.text = saved is Map ? current.title : '';
    body.text = saved is Map ? current.body : '';
    alt.text = '${current.raw['imageAlt'] ?? ''}';
    image.text = current.image;
    changeImage(current.image);
  }

  List<Widget> canvasFields() {
    final scheme = Theme.of(context).colorScheme;
    double getValue(String key, double fallback) =>
        (design[key] as num?)?.toDouble() ?? fallback;
    return [
      Text('Home preview', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540, maxHeight: 390),
          child: NoticeCanvas(
            picture: previewUrl.isEmpty
                ? ColoredBox(
                    color: scheme.surfaceContainerHighest,
                    child: const Center(
                      child: Icon(Icons.add_photo_alternate_outlined, size: 42),
                    ),
                  )
                : Image.network(
                    noticeSource(previewUrl),
                    cacheWidth: 1440,
                    fit: BoxFit.cover,
                    alignment: Alignment(getValue('x', 0), getValue('y', 0)),
                    errorBuilder: (_, __, ___) => ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: const Center(child: Text('Check image access')),
                    ),
                  ),
            design: design,
            title: title.text,
            subtitle: body.text,
            edit: editText,
            update: (values) => setState(() => design.addAll(values)),
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Text('Drag to position. Tap text to edit.'),
      Wrap(
        spacing: 6,
        children: [
          for (final ratio in NoticeCanvas.ratios.keys)
            ChoiceChip(
              label: Text(ratio),
              selected: design['ratio'] == ratio,
              onSelected: (_) => setState(() => design['ratio'] = ratio),
            ),
        ],
      ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Crop & text size'),
        children: [
          for (final (label, key, initial) in [
            ('Image zoom', 'zoom', 1.0),
            ('Heading size', 'size0', .076),
            ('Subheading size', 'size1', .049),
          ]) ...[
            Text(label),
            Slider(
              value: getValue(key, initial),
              min: key == 'zoom' ? 1 : .032,
              max: key == 'zoom' ? 4 : .13,
              onChanged: (v) => setState(() => design[key] = v),
            ),
          ],
          TextField(
            controller: alt,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Image description for screen readers',
            ),
          ),
          TextButton(
            onPressed: () => setState(() => design = {'ratio': '4:3'}),
            child: const Text('Reset layout'),
          ),
        ],
      ),
      FilledButton.tonalIcon(
        onPressed: uploading ? null : uploadImage,
        icon: const Icon(Icons.file_upload_outlined),
        label: Text(uploading ? 'Uploading…' : 'Upload image'),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('notice-source'),
        controller: image,
        keyboardType: TextInputType.url,
        maxLength: 2048,
        onChanged: changeImage,
        decoration: const InputDecoration(
          labelText: 'Drive link or image URL',
          prefixIcon: Icon(Icons.link),
          counterText: '',
        ),
      ),
    ];
  }

  List<Widget> frequencyFields() => [
    SlidingPills<String>(
      labels: const {'once': 'Once', 'session': 'Every launch'},
      value: frequency,
      onChanged: (v) => setState(() => frequency = v),
    ),
    const SizedBox(height: 8),
    Text(
      frequency == 'session'
          ? 'Shown after a fresh app launch, never on resume.'
          : 'Shown once per signed-in account on this device.',
    ),
    if (channel == 1)
      const Text(
        'Leave both text fields blank for an image-only announcement.',
      ),
  ];
  Future<void> disableNotice() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hide the current Home announcement?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Hide'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || !ref.read(isAdminProvider)) return;
    setState(() => busy = true);
    try {
      await ref.read(adminRepositoryProvider).patch('pw_settings', {
        'fullScreenNotice.enabled': false,
      });
      if (mounted) setState(() => result = 'Home announcement hidden.');
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not hide announcement. Try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send() async {
    if (panel && (title.text.trim().isEmpty || body.text.trim().isEmpty)) {
      setState(() => error = 'Enter a title and message.');
      return;
    }
    if (home && (previewUrl.isEmpty || previewUrl != image.text.trim())) {
      setState(
        () => error = 'Upload an image or paste a public HTTPS image link.',
      );
      return;
    }
    if (channel == 0 && target == 'college' && college == null) {
      setState(() => error = 'Select a verified college.');
      return;
    }
    FocusScope.of(context).unfocus();
    final recipient = channel == 2 ? 'all' : target;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(home ? "Publish announcement?" : title.text),
        content: Text(
          home
              ? (panel
                    ? 'Send to all verified students and replace the Home announcement for all students?'
                    : 'Replace the Home announcement for all students?')
              : '${body.text}\n\nAudience: $target${target == 'professional'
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
            child: Text(home ? 'Publish' : 'Send notification'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (!ref.read(isAdminProvider)) return;
    final content =
        '${title.text}|${body.text}|$recipient|$college|$year|$route|$category|$channel';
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
      if (home) {
        Object? failure;
        await precacheImage(
          ResizeImage(NetworkImage(noticeSource(previewUrl)), width: 1440),
          context,
          onError: (e, st) => failure = e,
        ).timeout(const Duration(seconds: 20));
        if (failure != null) {
          throw const FormatException(
            'Image unavailable. Check public access and retry.',
          );
        }
        if (!mounted || !ref.read(isAdminProvider)) return;
      }
      if (panel && acceptedPanel != attemptId) {
        final response = await PushApi.call(
          ref.read(authStateProvider).valueOrNull!,
          '/send',
          body: {
            'id': attemptId,
            'title': title.text,
            'body': body.text,
            'target': recipient,
            'college': recipient == 'college' ? college : null,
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
        if (home) acceptedPanel = attemptId;
      }
      if (home && mounted && ref.read(isAdminProvider)) {
        homeId ??= studyId();
        await ref.read(adminRepositoryProvider).patch('pw_settings', {
          'fullScreenNotice': {
            'type': 'image',
            'enabled': true,
            'id': homeId,
            'title': title.text.trim(),
            'body': body.text.trim(),
            'image': previewUrl,
            'imageAlt': alt.text.trim().isNotEmpty
                ? alt.text.trim()
                : [
                    title.text.trim(),
                    body.text.trim(),
                  ].where((t) => t.isNotEmpty).join('. '),
            'canvas': {
              'zoom': 1.0,
              'x': 0.0,
              'y': 0.0,
              'x0': .5,
              'y0': .58,
              'x1': .5,
              'y1': .87,
              'size0': .076,
              'size1': .049,
              ...design,
            },
            'repeat': frequency,
            'expires': null,
            'primaryUrl': '',
            'publishedAt': DateTime.now().toUtc().toIso8601String(),
          },
        });
        if (!mounted) return;
        homeId = null;
        ref.invalidate(contentProvider('pw_settings'));
        setState(
          () => result = panel
              ? 'Phone alert accepted and Home notice published.'
              : 'Home notice published.',
        );
      }
      if (mounted && panel) await load(refreshAudience: false);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = home
              ? (acceptedPanel == attemptId
                    ? 'Phone alert accepted. Retry to finish publishing Home only.'
                    : e is FormatException
                    ? e.message
                    : 'Could not publish. Check connectivity and permissions, then retry.')
              : e.toString().contains('No eligible verified recipients')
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
        title: const Text('Notifications'),
        actions: [
          IconButton(
            onPressed: busy ? null : load,
            icon: const Icon(Iconsax.refresh_copy),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: busy || uploading,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SlidingPills<int>(
                  labels: const {0: 'Panel', 1: 'Home screen', 2: 'Both'},
                  value: channel,
                  onChanged: (v) => setState(() {
                    channel = v;
                    error = result = null;
                    if (panel && history.isEmpty) Future.microtask(load);
                  }),
                ),
                const SizedBox(height: 14),
                if (panel) panelPreview(),
                if (home) ...canvasFields(),
                if (!home)
                  const Text(
                    'Enable phone alerts to test. Use public study information only.',
                  ),
                const SizedBox(height: 12),
                for (final i in [0, 1])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      key: ValueKey('notice-input-$i'),
                      controller: i == 0 ? title : body,
                      maxLength: i == 0 ? 100 : 1000,
                      maxLines: i == 0 ? 1 : 3,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: i == 0
                            ? (home ? 'Main heading' : 'Title')
                            : (home ? 'Subheading' : 'Message'),
                      ),
                    ),
                  ),
                if (home) ...frequencyFields(),
                if (channel == 2)
                  const Text(
                    'Home reaches all students with announcements enabled. Panel alerts go to all verified students.',
                  ),
                if (channel == 0) ...[
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(
                      labelText: 'Notification type',
                    ),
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
                          DropdownMenuItem(
                            value: v,
                            child: Text('Professional $v'),
                          ),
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
                      decoration: const InputDecoration(
                        labelText: 'Verified college',
                      ),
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
                        DropdownMenuItem(
                          value: v,
                          child: Text(safePushRoute(v)),
                        ),
                    ],
                    onChanged: (v) => setState(() => route = v!),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: busy || (panel && pushApiBase.isEmpty)
                      ? null
                      : send,
                  icon: const Icon(Iconsax.send_2_copy),
                  label: Text(
                    busy
                        ? 'Sending…'
                        : home
                        ? 'Publish'
                        : 'Preview and send',
                  ),
                ),
                if (panel && pushApiBase.isEmpty)
                  const Text(
                    'This build has no push server configured. Configure PUSH_API_BASE before sending.',
                  )
                else if (error != null)
                  SelectableText(error!),
                if (result != null) SelectableText(result!),
                if (home &&
                    image.text.isEmpty &&
                    title.text.isEmpty &&
                    body.text.isEmpty)
                  TextButton(
                    onPressed: editCurrent,
                    child: const Text('Edit current Home announcement'),
                  ),
                if (home)
                  TextButton(
                    onPressed: disableNotice,
                    child: const Text('Hide current Home announcement'),
                  ),
              ],
            ),
            if (panel) ...[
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
                        if (mounted && panel && pushApiBase.isNotEmpty) {
                          setState(
                            () => error = 'Could not refresh push history.',
                          );
                        }
                      }
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
