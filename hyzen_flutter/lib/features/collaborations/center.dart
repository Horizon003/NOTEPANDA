import 'package:hyzen_pharmd/core/widgets/spot.dart';
import 'dart:math';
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
                          "Version ${row['revision']} · ${row['state']}",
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
  bool advanced = false;
  bool replacing = false;
  Manifest? preview;
  String get newId =>
      'book-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${Random.secure().nextInt(1 << 30).toRadixString(36)}';
  String? partner;
  void selectFirstYear(Manifest data) {
    final collection = data['collaboration'];
    if (collection is! Map) return;
    final books = collection['books'];
    if (books is List && books.isNotEmpty && books.first is Map) {
      final first = books.first['year'];
      if (first is int && first >= 1 && first <= 5) year = first;
    }
  }

  List history = [], metadata = [];
  bool get archived => status == 'archived';
  @override
  void initState() {
    super.initState();
    slug.text = widget.id ?? newId;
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
    selectFirstYear(response['document']);
    partner = response['document']['collaboration']['name'];
    if (!archived) await validate();
  }

  void change() {
    setState(() {
      dirty = true;
      partner = null;
      preview = null;
      error = null;
    });
  }

  Future<void> replace(String input) async {
    if (input.isEmpty || !mounted) return;
    if (source.text.isNotEmpty &&
        !await confirmDialog(
          context,
          title: 'Replace this book?',
          message:
              'The saved version stays unchanged until you save a new draft.',
          confirm: 'Replace',
        )) {
      return;
    }
    if (!mounted) return;
    source.text = input;
    replacing = false;
    advanced = false;
    change();
    selectFirstYear(readManifest(input));
    await validate();
  }

  Future<void> validate() async {
    final result = await widget.request({
      'operation': 'preview',
      'document': readManifest(source.text),
      'year': year,
    });
    if (mounted) {
      setState(() {
        partner = readManifest(source.text)['collaboration']['name'];
        preview = result;
        advanced = false;
      });
    }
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

  Future<void> create(int mode) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _Sources(request: widget.request, year: year, initialMode: mode),
      ),
    );
    if (!mounted) return;
    if (result == 'paste') {
      final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
      final reply = clipboard?.text?.trim() ?? '';
      if (reply.isEmpty) {
        throw const FormatException(
          'Copy your JSON reply first, then tap Paste a reply.',
        );
      }
      try {
        readManifest(reply);
      } on FormatException {
        throw const FormatException(
          'Copy only the JSON reply, without added text or formatting.',
        );
      }
      await replace(reply);
      return;
    }
    if (result != null) await replace(result);
  }

  Future<void> editChapter(Manifest book, [int? index]) async {
    final data = readManifest(source.text);
    final books = data['collaboration']['books'] as List;
    final original = books.singleWhere(
      (b) => [
        'year',
        'subject',
        'title',
        'edition',
      ].every((key) => b[key] == book[key]),
    );
    final chapters = original['chapters'] as List;
    final chapter = index == null
        ? <String, dynamic>{
            'title': '',
            'number': chapters.last['number'] + 1,
            'driveFileId': null,
            'topics': <String>[],
            'startPage': null,
            'endPage': null,
          }
        : chapters[index] as Manifest;
    final updated = await showDialog<Manifest>(
      context: context,
      builder: (_) => _ChapterForm(chapter),
    );
    if (updated == null || !mounted) return;
    chapter.addAll(updated);
    if (index == null) chapters.add(chapter);
    final result = await widget.request({
      'operation': 'preview',
      'document': data,
      'year': year,
    });
    if (!mounted) return;
    setState(() {
      source.text = prettyManifest.convert(data);
      dirty = true;
      preview = result;
    });
  }

  Widget option(
    IconData icon,
    String title,
    String hint,
    VoidCallback action,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: SpotArt(switch (icon) {
          Icons.upload_file_rounded => Spot.importFiles,
          Icons.edit_outlined => Spot.workspace,
          _ => Spot.code,
        }, size: 36),
        title: Text(title),
        subtitle: Text(hint),
        trailing: const Icon(Icons.chevron_right),
        onTap: action,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final counts = preview?['counts'];
    final start =
        loaded &&
        !advanced &&
        (replacing || source.text.isEmpty && revision == 0);
    final review = !start && !advanced && loaded;
    return PopScope(
      canPop: !dirty && !busy && !advanced && !replacing,
      onPopInvokedWithResult: (popped, _) async {
        if (!popped && !busy && (advanced || replacing)) {
          setState(() {
            advanced = false;
            replacing = false;
          });
          return;
        }
        if (!popped &&
            !busy &&
            await confirmDialog(
              context,
              title: 'Discard changes?',
              message: 'Your unsaved changes will be lost.',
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
                    if (!loaded && !busy)
                      OutlinedButton(
                        onPressed: () => run(reload),
                        child: const Text('Reload draft'),
                      ),
                    if (start) ...[
                      Text('Add a book', style: t.textTheme.headlineMedium),
                      const SizedBox(height: 6),
                      const Text(
                        'Choose where to start. You can review every chapter before saving.',
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: () => run(() => create(1)),
                        icon: const SpotArt(Spot.cloud, size: 32),
                        label: const Text('From Google Drive'),
                      ),
                      const SizedBox(height: 16),
                      option(
                        Icons.upload_file_rounded,
                        'Import file',
                        'Excel, CSV or JSON',
                        () => run(choose),
                      ),
                      option(
                        Icons.edit_outlined,
                        'Enter manually',
                        'Start with one chapter',
                        () => run(() => create(0)),
                      ),
                      option(
                        Icons.auto_awesome_outlined,
                        'Import with Prompt',
                        'Prepare a prompt or paste a reply',
                        () => run(() => create(2)),
                      ),
                      TextButton.icon(
                        onPressed: () => _templates(context),
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('Download templates'),
                      ),
                      if (replacing)
                        OutlinedButton(
                          onPressed: () => setState(() => replacing = false),
                          child: const Text('Keep current book'),
                        ),
                    ],
                    if (review) ...[
                      Text(
                        partner ?? 'Review your book',
                        style: t.textTheme.headlineSmall,
                      ),
                      Text(
                        dirty ? 'Unsaved draft' : 'Version $revision · $status',
                      ),
                      if (archived)
                        const Text(
                          'Open version history to restore this book.',
                        ),
                    ],
                    if (advanced) ...[
                      Text('Advanced editor', style: t.textTheme.headlineSmall),
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 16),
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
                    ],
                    if (loaded &&
                        !start &&
                        !archived &&
                        (advanced || preview == null))
                      FilledButton(
                        onPressed: source.text.isEmpty
                            ? null
                            : () => run(validate),
                        child: const Text('Validate and preview'),
                      ),
                    if (busy && ModalRoute.isCurrentOf(context) != false)
                      const LinearProgressIndicator(),
                    if (error != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(color: t.colorScheme.error),
                        ),
                      ),
                    if (preview != null && !archived && review) ...[
                      const Divider(height: 32),
                      Text(
                        "${counts['books']} ${counts['books'] == 1 ? 'book' : 'books'} · ${counts['chapters']} ${counts['chapters'] == 1 ? 'chapter' : 'chapters'}",
                        style: t.textTheme.titleMedium,
                      ),
                      if (counts['years'] > 1 || preview!['books'].isEmpty)
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          initialValue: year,
                          items: [
                            for (var i = 1; i <= 5; i++)
                              DropdownMenuItem(
                                value: i,
                                child: Text('Year $i'),
                              ),
                          ],
                          onChanged: (v) => run(() async {
                            year = v!;
                            preview = null;
                            await validate();
                          }),
                        ),
                      for (final issue in preview!['pending'])
                        if (!(issue as String).endsWith(
                          '.driveFileId: file required',
                        ))
                          Text(
                            issue,
                            style: TextStyle(color: t.colorScheme.error),
                          ),
                      if ((preview!['pending'] as List).any(
                        (e) => e.toString().endsWith(
                          '.driveFileId: file required',
                        ),
                      ))
                        const Text(
                          'Some chapters need a PDF. You can add links now or save a draft and finish later.',
                        ),
                      if (preview!['books'].isEmpty)
                        const Text('No books for this year.'),
                      for (final b in preview!['books'])
                        ExpansionTile(
                          initiallyExpanded: preview!['books'].length == 1,
                          title: Text(b['title']),
                          subtitle: Text("Year $year · ${b['subject']}"),
                          children: [
                            for (final (index, c)
                                in (b['chapters'] as List).indexed)
                              ListTile(
                                onTap: () => run(() => editChapter(b, index)),
                                trailing: const Icon(Icons.edit_outlined),
                                title: Text("${c['number']}. ${c['title']}"),
                                subtitle: Text(
                                  [
                                    if (c['startPage'] != null)
                                      "Pages ${c['startPage']}–${c['endPage']}",
                                    if (c['hasFile'] != true)
                                      'Add PDF link'
                                    else
                                      'PDF linked',
                                    ...c['topics'],
                                  ].join(' · '),
                                ),
                              ),
                            if (counts['chapters'] < 100 &&
                                b['chapters'].last['number'] < 9999)
                              TextButton.icon(
                                onPressed: () => run(() => editChapter(b)),
                                icon: const Icon(Icons.add),
                                label: const Text('Add chapter'),
                              ),
                          ],
                        ),
                    ],
                    if (review && !archived) ...[
                      if (dirty && preview != null)
                        FilledButton(
                          onPressed: () => run(() => write('draft')),
                          child: const Text('Save draft'),
                        ),
                      if (revision > 0 && !dirty)
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () => run(() => write('verify')),
                              child: const Text('Check Drive metadata'),
                            ),
                            OutlinedButton(
                              onPressed: () => setState(() {
                                slug.text = newId;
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
                        ),
                      TextButton(
                        onPressed: () => setState(() => replacing = true),
                        child: const Text('Choose another source'),
                      ),
                    ],
                    if (loaded)
                      TextButton(
                        onPressed: () => setState(() {
                          advanced = !advanced;
                          replacing = false;
                        }),
                        child: Text(
                          advanced ? 'Close editor' : 'Advanced options',
                        ),
                      ),
                    if (review && !dirty && metadata.isNotEmpty) ...[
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
                      'Only admins can see drafts. Saving won’t publish your book.',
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
