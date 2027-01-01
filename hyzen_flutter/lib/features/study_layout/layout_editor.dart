import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/tokens.dart';
import 'block_form.dart';
import 'access_dialog.dart';
import '../academics/domain/models.dart';
import 'layout.dart';
import 'layout_store.dart';
import 'layout_view.dart';

class StudyDesigner extends ConsumerWidget {
  const StudyDesigner({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(layoutRequestProvider);
    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Visual page builder')),
        body: const Center(
          child: Text('Sign in with a configured Study server to edit pages.'),
        ),
      );
    }
    return ScaffoldMessenger(
      child: _Editor(
        key: ObjectKey(request),
        request: request,
        enabled: ref.watch(enabledActionsProvider),
      ),
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({super.key, required this.request, required this.enabled});
  final Set<StudyAction> enabled;
  final LayoutRequest request;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  static const path = '/v1/admin/study';
  int? revision;
  var busy = false, dirty = false, preview = false;
  var blocks = <StudyBlock>[];
  var history = <JsonMap>[];
  var permissions = <String>[];
  final undo = <List<StudyBlock>>[], redo = <List<StudyBlock>>[];
  String? selected, error;
  double width = 390;
  int audience = 1;
  bool get editable => permissions.contains('draft') && !preview;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<bool> confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> load() async {
    if (busy ||
        dirty &&
            !await confirm(
              'Reload layout?',
              'Local edits will be discarded.',
            )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await widget.request(path, null);
      if (!mounted) return;
      if (data['schema'] != 1) throw const FormatException();
      final items = StudyBlock.parse(data['blocks'] ?? []);
      final versions = (data['history'] as List).cast<JsonMap>().toList();
      final roles = (data['permissions'] as List).cast<String>().toList();
      setState(() {
        revision = data['revision'] as int;
        blocks = items;
        history = versions;
        permissions = roles;
        selected = null;
        dirty = false;
        undo.clear();
        redo.clear();
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Cannot load this page. Check your connection and layout permissions.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save(String operation, {int? source}) async {
    if (busy || revision == null || !permissions.contains(operation)) return;
    if (operation == 'publish' &&
        !blocks.any((b) => b.visible && b.action != null)) {
      setState(
        () => error = 'Add at least one visible destination before publishing.',
      );
      return;
    }
    if (operation == 'publish' &&
        !blocks.any((b) => b.visible && widget.enabled.contains(b.action))) {
      setState(
        () => error = 'Choose a destination enabled in Section visibility.',
      );
      return;
    }
    if (operation != 'draft' &&
        !await confirm(
          source == null ? 'Publish Study page?' : 'Restore version $source?',
          source == null
              ? 'This arrangement will become available to students.'
              : 'This will replace the current page and local edits with the selected version.',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.request(path, {
        'operation': operation,
        'base': revision,
        if (source == null)
          'blocks': blocks.map((b) => b.toJson()).toList()
        else
          'source': source,
      });
      if (!mounted) return;
      if (result['schema'] != 1 || result['revision'] != revision! + 1) {
        throw const FormatException();
      }
      final next = StudyBlock.parse(result['blocks']);
      setState(() {
        blocks = next;
        revision = result['revision'];
        dirty = false;
        history = [
          {'revision': revision, 'operation': operation},
          ...history.take(29),
        ];
        if (source != null) {
          undo.clear();
          redo.clear();
          selected = null;
        }
      });
      if (operation != 'draft') ref.invalidate(publishedStudyProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            operation == 'draft'
                ? 'Draft saved'
                : 'Study version $revision published',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError && e.message.contains('Reload')
              ? 'Another edit or permission change occurred. Reload before saving.'
              : 'Save could not be confirmed. Check the server version before retrying.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  void update(List<StudyBlock> next, {String? focus}) {
    if (!editable || busy) return;
    setState(() {
      undo.add(blocks);
      if (undo.length > 60) undo.removeAt(0);
      redo.clear();
      blocks = next;
      dirty = true;
      selected = focus;
      error = null;
    });
  }

  void travel(List<List<StudyBlock>> from, List<List<StudyBlock>> to) {
    setState(() {
      to.add(blocks);
      blocks = from.removeLast();
      selected = null;
      dirty = true;
      error = null;
    });
  }

  void move(int old, int target) {
    final next = [...blocks];
    next.insert(target, next.removeAt(old));
    update(next, focus: blocks[old].id);
  }

  Future<void> edit(StudyBlock item) async {
    if (!editable) return;
    setState(() => selected = item.id);
    final result = await showDialog<StudyBlock>(
      context: context,
      builder: (_) => BlockForm(item),
    );
    if (result == null || !mounted) return;
    final next = [...blocks];
    final index = next.indexWhere((b) => b.id == item.id);
    if (index < 0) {
      next.add(result);
    } else {
      next[index] = result;
    }
    update(next, focus: result.id);
  }

  Widget toolbar() => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    children: [
      if (editable) ...[
        PopupMenuButton<StudyType>(
          tooltip: 'Add component',
          enabled: blocks.length < 48,
          onSelected: (v) => edit(
            StudyBlock(
              id: newId(),
              type: v,
              title: '',
              action: [StudyType.card, StudyType.button].contains(v)
                  ? StudyAction.notes
                  : null,
            ),
          ),
          itemBuilder: (_) => [
            for (final type in StudyType.values)
              PopupMenuItem(value: type, child: Text(type.name)),
          ],
          child: const DecoratedBox(
            decoration: ShapeDecoration(
              color: HColors.notebookYellow,
              shape: StadiumBorder(),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Text(
                '+ Add card',
                style: TextStyle(
                  color: HColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Undo',
          onPressed: undo.isEmpty ? null : () => travel(undo, redo),
          icon: const Icon(Icons.undo),
        ),
        IconButton(
          tooltip: 'Redo',
          onPressed: redo.isEmpty ? null : () => travel(redo, undo),
          icon: const Icon(Icons.redo),
        ),
        OutlinedButton(
          onPressed: dirty ? () => save('draft') : null,
          child: const Text('Save draft'),
        ),
      ],
      TextButton(
        onPressed: () => setState(() => preview = !preview),
        child: Text(preview ? 'Layers' : 'Preview'),
      ),
      if (permissions.contains('publish'))
        FilledButton(
          onPressed: () => save('publish'),
          child: const Text('Publish'),
        ),
      PopupMenuButton<int>(
        tooltip: 'Version history',
        icon: const Icon(Icons.history),
        onSelected: (v) => save('restore', source: v),
        itemBuilder: (_) => [
          for (final v in history)
            PopupMenuItem<int>(
              value: v['revision'],
              enabled:
                  permissions.contains('restore') && v['operation'] != 'draft',
              child: Text("v${v['revision']} · ${v['operation']}"),
            ),
        ],
      ),
    ],
  );

  Widget layers() => Card(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      initiallyExpanded: true,
      leading: const Icon(Icons.layers_outlined),
      title: Text('Layers (${blocks.length})'),
      children: [const Divider(height: 1), layerList()],
    ),
  );
  Widget layerList() => ReorderableListView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    buildDefaultDragHandles: false,
    itemCount: blocks.length,
    onReorder: (old, next) => move(old, next > old ? next - 1 : next),
    itemBuilder: (ctx, i) {
      final b = blocks[i];
      return ListTile(
        key: ValueKey(b.id),
        selected: b.id == selected,
        leading: editable
            ? ReorderableDragStartListener(
                index: i,
                child: const SizedBox.square(
                  dimension: 48,
                  child: Icon(Icons.drag_handle),
                ),
              )
            : null,
        title: Text(b.title.isEmpty ? b.type.name : b.title),
        subtitle: Text(
          [
            b.type.name,
            if (!b.visible) 'Hidden',
            if (b.action != null && !widget.enabled.contains(b.action))
              'Section disabled',
            if (b.year != 0) 'Year ${b.year}',
            if (b.start != null || b.end != null) 'Scheduled',
          ].join(' · '),
        ),
        onTap: editable ? () => edit(b) : null,
        trailing: !editable
            ? null
            : PopupMenuButton<String>(
                tooltip: 'Layer options',
                itemBuilder: (_) => [
                  for (final label in [
                    if (i > 0) 'Move up',
                    if (i < blocks.length - 1) 'Move down',
                    if (blocks.length < 48) 'Duplicate',
                    b.span == 1 ? 'Full width' : 'Half width',
                    b.visible ? 'Hide' : 'Show',
                    'Delete',
                  ])
                    PopupMenuItem(value: label, child: Text(label)),
                ],
                onSelected: (choice) {
                  final next = [...blocks];
                  switch (choice) {
                    case 'Move up':
                      return move(i, i - 1);
                    case 'Move down':
                      return move(i, i + 1);
                    case 'Duplicate':
                      next.insert(i + 1, b.change({'id': newId()}));
                    case 'Delete':
                      next.removeAt(i);
                    case 'Hide' || 'Show':
                      next[i] = b.change({'visible': !b.visible});
                    default:
                      next[i] = b.change({'span': 3 - b.span});
                  }
                  update(next);
                },
              ),
      );
    },
  );

  Widget canvas() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final shown = blocks
        .where(
          (b) =>
              b.active(audience, now) &&
              (b.action == null || widget.enabled.contains(b.action)),
        )
        .toList();
    return Column(
      children: [
        if (blocks.isEmpty &&
            editable &&
            widget.enabled.any((a) => LibraryKindX.parse(a.name) != null))
          OutlinedButton.icon(
            icon: const Icon(Icons.auto_awesome_mosaic_outlined),
            label: const Text('Start with enabled libraries'),
            onPressed: () => update([
              for (final a in widget.enabled)
                if (LibraryKindX.parse(a.name) case final k?)
                  StudyBlock(
                    id: 'library_${a.name}',
                    type: StudyType.card,
                    title: k.title,
                    subtitle: k.blurb,
                    action: a,
                    span: a == StudyAction.special ? 2 : 1,
                    tone: switch (k) {
                      LibraryKind.notes => StudyTone.mint,
                      LibraryKind.papers => StudyTone.blue,
                      LibraryKind.mcqs => StudyTone.lavender,
                      LibraryKind.special => StudyTone.yellow,
                    },
                  ),
              if (widget.enabled.contains(StudyAction.lectures))
                const StudyBlock(
                  id: 'library_lectures',
                  type: StudyType.card,
                  title: 'Lectures',
                  action: StudyAction.lectures,
                  tone: StudyTone.peach,
                  span: 1,
                ),
            ]),
          ),
        Wrap(
          spacing: 16,
          children: [
            DropdownButton<double>(
              value: width,
              items: [
                for (final w in [320, 390, 430, 768])
                  DropdownMenuItem(value: w.toDouble(), child: Text('$w dp')),
              ],
              onChanged: (w) => setState(() => width = w!),
            ),
            DropdownButton<int>(
              value: audience,
              items: [
                for (var i = 1; i <= 5; i++)
                  DropdownMenuItem(value: i, child: Text('Year $i')),
              ],
              onChanged: (v) => setState(() => audience = v!),
            ),
          ],
        ),
        Container(
          width: width,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            borderRadius: HRadius.all(HRadius.lg),
          ),
          child: IgnorePointer(
            ignoring: !editable,
            child: preview && !shown.any((b) => b.action != null)
                ? const Text(
                    'Students will see the default library because no destinations are available.',
                  )
                : shown.isEmpty
                ? Text(
                    blocks.isEmpty
                        ? 'Add a component to start.'
                        : 'No enabled components for this year and time.',
                  )
                : StudyLayoutView(
                    blocks: shown,
                    selected: preview ? null : selected,
                    onSelect: editable ? edit : null,
                    onMove: editable
                        ? (from, to) =>
                              move(blocks.indexOf(from), blocks.indexOf(to))
                        : null,
                    onSize: editable
                        ? (b) {
                            final next = [...blocks];
                            next[next.indexWhere((e) => e.id == b.id)] = b;
                            update(next, focus: b.id);
                          }
                        : null,
                    onResize: editable
                        ? (b) {
                            final next = [...blocks];
                            next[next.indexOf(b)] = b.change({
                              'span': 3 - b.span,
                            });
                            update(next, focus: b.id);
                          }
                        : null,
                  ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty && !busy,
    onPopInvokedWithResult: (popped, _) async {
      if (!popped &&
          !busy &&
          await confirm(
            'Discard local edits?',
            'Save a draft to keep your changes.',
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
        title: const Text('Visual page builder'),
        actions: [
          if (permissions.contains('roles'))
            IconButton(
              tooltip: 'Manage layout access',
              style: IconButton.styleFrom(
                backgroundColor: HColors.notebookYellow,
                foregroundColor: HColors.primary,
              ),
              icon: const Icon(Icons.shield_outlined),
              onPressed: busy
                  ? null
                  : () async {
                      final saved = await showDialog<bool>(
                        context: context,
                        builder: (_) => LayoutAccessDialog(widget.request),
                      );
                      if (saved == true && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Study access updated')),
                        );
                      }
                    },
            ),
          IconButton(
            tooltip: 'Reload',
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (revision != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    'Study · v$revision${dirty ? ' · Unsaved' : ''}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(HSpace.md),
                  children: [
                    if (busy) const LinearProgressIndicator(),
                    if (error != null)
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (revision != null) ...[
                      toolbar(),
                      if (editable && blocks.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Move with the grip. Drag a yellow point to resize. Tap a card to edit.',
                          ),
                        ),
                      const Divider(),
                      LayoutBuilder(
                        builder: (ctx, c) {
                          if (preview) return canvas();
                          if (c.maxWidth < 820) {
                            return Column(children: [canvas(), layers()]);
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 340, child: layers()),
                              Expanded(child: canvas()),
                            ],
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
