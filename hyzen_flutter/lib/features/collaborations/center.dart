import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/ui_kit.dart';
import '../admin/data/data_files.dart';
import '../admin/domain/import_formats.dart';
import '../admin/domain/import_templates.dart';
import '../notifications/push_api.dart';
import 'manifest.dart';
part 'sources.dart';

typedef CollaborationRequest = Future<Manifest> Function(Manifest body);
final collaborationRequestProvider = Provider<CollaborationRequest?>((ref) {
  if (!ref.watch(isAdminProvider) ||
      !ref.watch(firebaseReadyProvider) ||
      pushApiBase.isEmpty) {
    return null;
  }
  final user = ref.watch(authStateProvider).valueOrNull;
  return user == null
      ? null
      : (body) => PushApi.call(user, '/v1/admin/collaborations', body: body);
});

final draftsProvider = FutureProvider.autoDispose.family<Manifest, int>((
  ref,
  offset,
) async {
  final request = ref.watch(collaborationRequestProvider);
  if (request == null) {
    throw StateError('Configure the Study server to load drafts.');
  }
  return request({'operation': 'list', 'offset': offset});
});

class CollaborationCenter extends ConsumerStatefulWidget {
  const CollaborationCenter({super.key});
  @override
  ConsumerState<CollaborationCenter> createState() => _CenterState();
}

class _CenterState extends ConsumerState<CollaborationCenter> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final page = ref.watch(draftsProvider(offset));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Collaborations'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(draftsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(HSpace.md),
              children: [
                Text(
                  'Book collections',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: HSpace.xs),
                const Text(
                  'Manage partner drafts and check chapter references. Students cannot see drafts.',
                ),
                const SizedBox(height: HSpace.lg),
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New collaboration'),
                  onPressed: () => context.push('/admin/import-center'),
                ),
                const SizedBox(height: HSpace.lg),
                ...page.when<List<Widget>>(
                  loading: () => [const LinearProgressIndicator()],
                  error: (_, __) => [
                    const Text(
                      'Could not load drafts. Check your connection, server setup and owner access.',
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(draftsProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                  data: (data) => [
                    if ((data['items'] as List).isEmpty)
                      const Text('No saved drafts yet.'),
                    for (final row in data['items'])
                      ListTile(
                        title: Text(row['name']),
                        subtitle: Text(
                          "${row['id']} · v${row['revision']} · ${row['state']}",
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(
                          '/admin/import-center?id=${row['id']}',
                        ),
                      ),
                    Wrap(
                      children: [
                        if (offset > 0)
                          TextButton(
                            onPressed: () => setState(() => offset -= 20),
                            child: const Text('Previous'),
                          ),
                        if (data['more'] == true)
                          TextButton(
                            onPressed: () => setState(() => offset += 20),
                            child: const Text('Next'),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ImportCenter extends ConsumerWidget {
  const ImportCenter({super.key, this.id});
  final String? id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(collaborationRequestProvider);
    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Import Center')),
        body: const Center(
          child: Text(
            'Owner sign-in and a configured Study server are required.',
          ),
        ),
      );
    }
    return _Editor(key: ValueKey((request, id)), request: request, id: id);
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({super.key, required this.request, this.id});
  final CollaborationRequest request;
  final String? id;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final slug = TextEditingController(), source = TextEditingController();
  int revision = 0, year = 1;
  bool busy = false, dirty = false, loaded = false;
  String status = 'draft';
  String? error;
  Manifest? preview;
  List history = [], metadata = [];
  bool get archived => status == 'archived';
  @override
  void initState() {
    super.initState();
    slug.text = widget.id ?? '';
    loaded = widget.id == null;
    if (!loaded) run(reload);
  }

  @override
  void dispose() {
    source.dispose();
    slug.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } on FormatException catch (e) {
      if (mounted) error = e.message;
    } on StateError catch (e) {
      if (mounted) error = e.message;
    } catch (_) {
      if (mounted) {
        error =
            'Could not finish. Check your connection and import file, then retry.';
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reload() async {
    final response = await widget.request({
      'operation': 'read',
      'id': slug.text.trim(),
    });
    if (!mounted) return;
    source.text = prettyManifest.convert(response['document']);
    revision = response['revision'];
    status = response['state'];
    history = response['history'];
    metadata = response['metadata'];
    loaded = true;
    dirty = false;
    preview = null;
  }

  void change() {
    setState(() {
      dirty = true;
      preview = null;
      error = null;
    });
  }

  Future<void> replace(String input) async {
    if (input.isEmpty || !mounted) return;
    if (source.text.isNotEmpty &&
        !await confirmDialog(
          context,
          title: 'Replace editor contents?',
          message:
              'The saved version stays unchanged until you save a new draft.',
          confirm: 'Replace',
        )) {
      return;
    }
    if (!mounted) return;
    source.text = input;
    change();
  }

  Future<void> validate() async {
    final result = await widget.request({
      'operation': 'preview',
      'document': readManifest(source.text),
      'year': year,
    });
    if (mounted) setState(() => preview = result);
  }

  Future<void> write(String operation, {int? previous}) async {
    final id = slug.text.trim();
    if (!RegExp(r'^[a-z0-9][a-z0-9-]{2,63}$').hasMatch(id)) {
      throw const FormatException(
        'Use 3–64 lowercase letters, digits or hyphens for your ID.',
      );
    }
    if (previous != null || operation == 'archive') {
      if (!await confirmDialog(
        context,
        title: previous == null
            ? 'Archive this collaboration?'
            : 'Restore version $previous?',
        message:
            'This creates a new version. Earlier drafts remain in history.',
      )) {
        return;
      }
    }
    if (!mounted) return;
    final result = await widget.request({
      'id': id,
      'operation': operation,
      'base': revision,
      if (operation == 'draft') 'document': readManifest(source.text),
      if (previous != null) 'source': previous,
    });
    if (!mounted) return;
    revision = result['revision'];
    status = result['state'];
    dirty = false;
    ref.invalidate(draftsProvider);
    if (previous != null) {
      loaded = false;
      await reload();
    } else {
      metadata = result['metadata'] ?? metadata;
      history = [
        {'revision': revision, 'state': status},
        ...history.where((h) => h['revision'] != revision).take(29),
      ];
    }
    if (mounted) showHSnack(context, 'Saved version $revision · $status');
  }

  Future<void> choose() async {
    final files = await pickDataFiles();
    if (files.isEmpty) return;
    if (files.length != 1) {
      throw const FormatException('Select one collaboration file at a time.');
    }
    final file = files.single;
    await replace(
      await compute(decodeImport, (name: file.name, bytes: file.bytes)),
    );
  }

  Future<void> create({bool prompt = false}) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _Sources(request: widget.request, year: year, promptMode: prompt),
      ),
    );
    if (result != null && mounted) {
      await replace(result);
      if (mounted && source.text == result) {
        year = readManifest(result)['collaboration']['books'][0]['year'];
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final counts = preview?['counts'];
    return PopScope(
      canPop: !dirty && !busy,
      onPopInvokedWithResult: (popped, _) async {
        if (!popped &&
            !busy &&
            await confirmDialog(
              context,
              title: 'Discard changes?',
              message: 'Unsaved text will be lost.',
              confirm: 'Discard',
            ) &&
            context.mounted) {
          setState(() => dirty = false);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.pop(context);
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Import Center'),
          actions: [
            if (revision > 0)
              PopupMenuButton<int>(
                enabled: !busy && !dirty,
                tooltip: 'Version history',
                onSelected: (v) => run(() => write('restore', previous: v)),
                itemBuilder: (_) => [
                  for (final h in history)
                    PopupMenuItem<int>(
                      value: h['revision'],
                      child: Text("Restore v${h['revision']} · ${h['state']}"),
                    ),
                ],
              ),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: AbsorbPointer(
                absorbing: busy,
                child: ListView(
                  padding: const EdgeInsets.all(HSpace.md),
                  children: [
                    Text(
                      'Collaboration books',
                      style: t.textTheme.headlineSmall,
                    ),
                    Text(
                      revision == 0
                          ? 'New draft · Metadata only'
                          : 'Version $revision · $status${dirty ? ' · Unsaved changes' : ''}',
                    ),
                    const SizedBox(height: HSpace.md),
                    if (!loaded && !busy)
                      OutlinedButton(
                        onPressed: () => run(reload),
                        child: const Text('Reload draft'),
                      ),
                    if (loaded) ...[
                      TextField(
                        controller: slug,
                        enabled: revision == 0,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(
                          labelText: 'Collaboration ID',
                          helperText: 'Lowercase letters, digits and hyphens',
                        ),
                      ),
                      if (!archived) ...[
                        const SizedBox(height: HSpace.md),
                        Wrap(
                          spacing: HSpace.xs,
                          runSpacing: HSpace.xs,
                          children: [
                            FilledButton.icon(
                              onPressed: () => run(() => create()),
                              icon: const Icon(Icons.add),
                              label: const Text('Create or scan Drive'),
                            ),
                            OutlinedButton(
                              onPressed: () => run(() => create(prompt: true)),
                              child: const Text('Import with Prompt'),
                            ),
                            OutlinedButton(
                              onPressed: () => run(choose),
                              child: const Text('Import file'),
                            ),
                            OutlinedButton(
                              onPressed: () => _templates(context),
                              child: const Text('Template library'),
                            ),
                          ],
                        ),
                        const SizedBox(height: HSpace.md),
                      ],
                      TextField(
                        controller: source,
                        onChanged: (_) => change(),
                        readOnly: archived,
                        autocorrect: false,
                        enableSuggestions: false,
                        minLines: 6,
                        maxLines: 14,
                        smartQuotesType: SmartQuotesType.disabled,
                        smartDashesType: SmartDashesType.disabled,
                        style: t.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Import JSON',
                          alignLabelWithHint: true,
                        ),
                      ),
                      if (!archived)
                        Wrap(
                          spacing: HSpace.xs,
                          children: [
                            TextButton(
                              onPressed: () => run(() async {
                                final data = await Clipboard.getData(
                                  Clipboard.kTextPlain,
                                );
                                await replace(data?.text ?? '');
                              }),
                              child: const Text('Paste'),
                            ),
                            TextButton(
                              onPressed: () => run(() async {
                                if (await confirmDialog(
                                      context,
                                      title: 'Clear editor?',
                                      message:
                                          'Your saved draft stays available.',
                                      confirm: 'Clear',
                                    ) &&
                                    mounted) {
                                  source.clear();
                                  change();
                                }
                              }),
                              child: const Text('Clear'),
                            ),
                            TextButton(
                              onPressed: () => run(() async {
                                if (!await confirmDialog(
                                  context,
                                  title: 'Copy administrative metadata?',
                                  message:
                                      'This includes any Drive IDs in the editor. Keep it private.',
                                  confirm: 'Copy',
                                )) {
                                  return;
                                }
                                await Clipboard.setData(
                                  ClipboardData(text: source.text),
                                );
                              }),
                              child: const Text('Copy JSON'),
                            ),
                          ],
                        ),
                      if (archived)
                        const Text(
                          'Choose a version from history to restore this collaboration.',
                        ),
                      if (!archived) ...[
                        const SizedBox(height: HSpace.sm),
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          key: ValueKey(year),
                          initialValue: year,
                          decoration: const InputDecoration(
                            labelText: 'Preview as',
                          ),
                          items: [
                            for (var i = 1; i <= 5; i++)
                              DropdownMenuItem(
                                value: i,
                                child: Text('Year $i'),
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            year = v!;
                            preview = null;
                          }),
                        ),
                        const SizedBox(height: HSpace.sm),
                        Wrap(
                          spacing: HSpace.sm,
                          runSpacing: HSpace.xs,
                          children: [
                            FilledButton(
                              onPressed: () => run(validate),
                              child: const Text('Validate and preview'),
                            ),
                            OutlinedButton(
                              onPressed: preview != null && dirty
                                  ? () => run(() => write('draft'))
                                  : null,
                              child: const Text('Save draft'),
                            ),
                            if (revision > 0 && !dirty) ...[
                              OutlinedButton(
                                onPressed: () => run(() => write('verify')),
                                child: const Text('Check Drive metadata'),
                              ),
                              OutlinedButton(
                                onPressed: () => setState(() {
                                  slug.clear();
                                  revision = 0;
                                  history = [];
                                  metadata = [];
                                  status = 'draft';
                                  dirty = true;
                                  preview = null;
                                  error = null;
                                }),
                                child: const Text('Duplicate as new draft'),
                              ),
                              TextButton(
                                onPressed: () => run(() => write('archive')),
                                child: const Text('Archive'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                    if (busy) const LinearProgressIndicator(),
                    if (error != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(color: t.colorScheme.error),
                        ),
                      ),
                    if (preview != null && !archived) ...[
                      const Divider(height: 32),
                      Text(
                        "${counts['years']} years · ${counts['subjects']} subjects · ${counts['books']} books · ${counts['chapters']} chapters",
                        style: t.textTheme.titleMedium,
                      ),
                      for (final issue in preview!['pending'])
                        Text(
                          issue,
                          style: TextStyle(color: t.colorScheme.error),
                        ),
                      const SizedBox(height: HSpace.sm),
                      Text('Year $year preview', style: t.textTheme.titleLarge),
                      if (preview!['books'].isEmpty)
                        const Text('No books for this year.'),
                      for (final b in preview!['books'])
                        ExpansionTile(
                          title: Text(b['title']),
                          subtitle: Text(b['subject']),
                          children: [
                            for (final c in b['chapters'])
                              ListTile(
                                title: Text("${c['number']}. ${c['title']}"),
                                subtitle: Text(
                                  [
                                    if (c['startPage'] != null)
                                      "Pages ${c['startPage']}–${c['endPage']}",
                                    if (c['hasFile'] != true) 'File needed',
                                    ...c['topics'],
                                  ].join(' · '),
                                ),
                              ),
                          ],
                        ),
                    ],
                    if (!dirty && metadata.isNotEmpty) ...[
                      const Divider(height: 32),
                      Text('Last Drive check', style: t.textTheme.titleMedium),
                      for (final file in metadata)
                        ListTile(
                          title: Text(file['name']),
                          subtitle: Text(
                            "${file['size']} bytes · v${file['version']}",
                          ),
                        ),
                    ],
                    const SizedBox(height: HSpace.md),
                    const Text(
                      'Drafts stay private. A metadata check does not verify PDF contents or publish any files.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
