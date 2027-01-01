part of 'center.dart';

Future<void> _templates(BuildContext context) => showDialog<void>(
  context: context,
  builder: (ctx) {
    var example = false;
    return StatefulBuilder(
      builder: (context, refresh) {
        final table = [chapterColumns, if (example) exampleRow];
        Future<void> save(String format) async {
          try {
            final name = 'NotePanda_chapters_v1.$format';
            final saved = switch (format) {
              'xlsx' => await saveDataBytes(
                name,
                chapterTemplateXlsx(table),
                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              ),
              'csv' => await saveDataText(name, tableCsv(table), 'text/csv'),
              _ => await saveDataText(
                name,
                prettyManifest.convert(
                  example
                      ? readChapterTable(table)
                      : collaborationDocument('', []),
                ),
                'application/json',
              ),
            };
            if (saved && ctx.mounted) Navigator.pop(ctx);
          } catch (_) {
            if (ctx.mounted) {
              showHSnack(ctx, 'Could not save the template.', error: true);
            }
          }
        }

        return AlertDialog(
          scrollable: true,
          title: const Text('Chapter list · v1.0'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Use one partner per file and one row per chapter. Include partner, year (1–5), subject, book, chapter number and title. Keep numbers in increasing order.',
              ),
              const SizedBox(height: HSpace.sm),
              const Text(
                'Author, edition, page pairs and topics are optional. Separate topics with |. Use an approved file ID or a Drive file link in spreadsheets. Missing IDs require review.',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: example,
                onChanged: (v) => refresh(() => example = v),
                title: const Text('Include example row'),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final format in ['json', 'csv', 'xlsx'])
                    OutlinedButton(
                      onPressed: () => save(format),
                      child: Text(format.toUpperCase()),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  },
);

class _Sources extends StatefulWidget {
  const _Sources({
    required this.request,
    required this.year,
    required this.initialMode,
  });
  final int initialMode;
  final CollaborationRequest request;
  final int year;
  @override
  State<_Sources> createState() => _SourcesState();
}

class _SourcesState extends State<_Sources> {
  final fields = List.generate(9, (_) => TextEditingController());
  String value(int index) => fields[index].text.trim();
  late int year = widget.year;
  late int mode = widget.initialMode;
  bool busy = false;
  String? error;
  List files = [], warnings = [];
  final selected = <String>{};
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  Widget input(
    int i,
    String label, {
    int lines = 1,
    ValueChanged<String>? onChanged,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: TextField(
      controller: fields[i],
      autocorrect: false,
      enableSuggestions: false,
      onChanged: onChanged,
      minLines: lines,
      maxLines: lines,
      decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
    ),
  );

  Future<void> act(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } on StateError catch (e) {
      error = e.message;
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Check your server connection and retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> scan() async {
    selected.clear();
    files = [];
    warnings = [];
    final data = await widget.request({
      'operation': 'scan',
      'folder': value(5),
    });
    files = data['files'];
    warnings = data['warnings'];
    if (files.isEmpty) error = 'No accessible chapter PDFs in this folder.';
  }

  Future<void> prompt() async {
    if (value(0).isEmpty || value(1).isEmpty) {
      throw const FormatException('Enter the partner and subject.');
    }
    final response = await widget.request({'operation': 'schema'});
    final text = buildImportPrompt(
      partner: value(0),
      year: year,
      subject: value(1),
      department: value(6),
      metadata: value(7),
      schema: response['schema'],
    );
    if (!mounted) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Review before copying'),
        scrollable: true,
        content: SizedBox(width: 520, child: SelectableText(text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Edit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Copy prompt'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      showHSnack(
        context,
        'Prompt copied. Copy the reply, then tap Paste a reply.',
      );
    }
  }

  Future<void> assemble() async {
    if (value(0).isEmpty || value(1).isEmpty || value(2).isEmpty) {
      throw const FormatException('Enter the partner, subject and book title.');
    }
    final entries = mode == 0
        ? [(value(3), chapterId(value(4)))]
        : [
            for (final f in files)
              if (selected.contains(f['id']))
                (
                  (f['name'] as String).replaceFirst(
                    RegExp(r'\.pdf$', caseSensitive: false),
                    '',
                  ),
                  f['id'] as String?,
                ),
          ];
    if (entries.isEmpty || entries.any((e) => e.$1.isEmpty)) {
      throw const FormatException('Choose at least one titled chapter.');
    }
    final data = collaborationDocument(value(0), [
      {
        'year': year,
        'subject': value(1),
        'title': value(2),
        'author': null,
        'edition': value(8).isEmpty ? null : value(8),
        'chapters': [
          for (final (i, entry) in entries.indexed)
            {
              'number': i + 1,
              'title': entry.$1,
              'driveFileId': entry.$2,
              'startPage': null,
              'endPage': null,
              'topics': <String>[],
            },
        ],
      },
    ]);
    Navigator.pop(context, prettyManifest.convert(data));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(['Book details', 'Google Drive', 'Import with Prompt'][mode]),
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.all(HSpace.md),
              children: [
                if (mode == 2)
                  TextButton(
                    onPressed: () => Navigator.pop(context, 'paste'),
                    child: const Text('Paste a reply'),
                  ),
                if (mode == 1) ...[
                  input(
                    5,
                    'Paste a folder link',
                    onChanged: (_) => setState(() {
                      files = [];
                      warnings = [];
                      selected.clear();
                    }),
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.folder_open),
                    onPressed: () => act(scan),
                    label: const Text('Scan folder'),
                  ),
                  if (files.isNotEmpty) ...[
                    Text('${files.length} PDFs · ${selected.length} selected'),
                    TextButton(
                      onPressed: () => setState(() {
                        if (selected.length == files.length) {
                          selected.clear();
                        } else {
                          selected.addAll(files.map((f) => f['id'] as String));
                        }
                      }),
                      child: Text(
                        selected.length == files.length
                            ? 'Deselect all'
                            : 'Select all',
                      ),
                    ),
                  ],
                  for (final f in files)
                    CheckboxListTile(
                      value: selected.contains(f['id']),
                      title: Text(f['name']),
                      subtitle: Text(
                        '${((f['size'] as num) / 1024).ceil()} KB',
                      ),
                      onChanged: (yes) => setState(() {
                        if (yes == true) {
                          selected.add(f['id']);
                        } else {
                          selected.remove(f['id']);
                        }
                      }),
                    ),
                  if (selected.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() => mode = 2),
                      child: const Text('Use filenames in a prompt'),
                    ),
                  for (final warning in warnings) Text(warning),
                ],
                if (mode != 1 || selected.isNotEmpty) ...[
                  input(0, 'Partner name'),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: year,
                    decoration: const InputDecoration(
                      labelText: 'Professional year',
                    ),
                    items: [
                      for (var i = 1; i <= 5; i++)
                        DropdownMenuItem(value: i, child: Text('Year $i')),
                    ],
                    onChanged: (v) => setState(() => year = v!),
                  ),
                  input(1, 'Subject'),
                  if (mode != 2) ...[
                    input(2, 'Book title'),
                    input(8, 'Edition (optional)'),
                  ],
                  if (mode == 0) ...[
                    input(3, 'Chapter title'),
                    input(4, 'Drive file link or ID (optional)'),
                  ],
                  if (mode == 2) ...[
                    input(6, 'Department (optional)'),
                    const Text(
                      'Only include authorized metadata. Remove personal details, private links, credentials and book contents. Review the prompt before sharing it with an external assistant.',
                    ),
                    if (selected.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          fields[7].text = [
                            for (final f in files)
                              if (selected.contains(f['id'])) f['name'],
                          ].join('\n');
                        },
                        child: const Text('Use selected filenames for review'),
                      ),
                    input(7, 'Reviewed source metadata', lines: 5),
                    FilledButton(
                      onPressed: () => act(prompt),
                      child: const Text('Review prompt'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => mode = 1),
                      child: const Text('Use a Drive folder'),
                    ),
                  ] else ...[
                    const Text(
                      'You can add more chapters or edit titles on the next screen.',
                    ),
                    const SizedBox(height: HSpace.sm),
                    FilledButton(
                      onPressed: () => act(assemble),
                      child: const Text('Review chapters'),
                    ),
                  ],
                ],
                if (busy && ModalRoute.isCurrentOf(context) != false)
                  const LinearProgressIndicator(),
                if (error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ChapterForm extends StatefulWidget {
  const _ChapterForm(this.chapter);
  final Manifest chapter;
  @override
  State<_ChapterForm> createState() => _ChapterFormState();
}

class _ChapterFormState extends State<_ChapterForm> {
  final form = GlobalKey<FormState>();
  late String title = widget.chapter['title'];
  late String file = widget.chapter['driveFileId'] ?? '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.chapter['title'] == '' ? 'Add chapter' : 'Edit chapter'),
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: title,
            maxLength: 160,
            decoration: const InputDecoration(labelText: 'Chapter title'),
            onChanged: (v) => title = v.trim(),
            validator: (v) => v!.trim().isEmpty ? 'Enter a title' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: file,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Drive link or file ID',
              errorMaxLines: 3,
            ),
            onChanged: (v) => file = v,
            validator: (v) {
              try {
                chapterId(v!);
                return null;
              } on FormatException catch (e) {
                return e.message;
              }
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, <String, dynamic>{
              'title': title,
              'driveFileId': chapterId(file),
            });
          }
        },
        child: const Text('Done'),
      ),
    ],
  );
}
