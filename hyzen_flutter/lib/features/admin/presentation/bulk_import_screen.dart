import 'dart:convert';
import '../domain/import_formats.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import '../data/data_files.dart';
import '../domain/import_templates.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../academics/domain/models.dart';

import '../../shell/app_shell.dart';
import '../data/admin_repository.dart';
import '../data/csv_files.dart';
import '../domain/import_csv.dart';

class BulkImportScreen extends ConsumerStatefulWidget {
  const BulkImportScreen({super.key});
  @override
  ConsumerState<BulkImportScreen> createState() => _BulkImportScreenState();
}

class _BulkImportScreenState extends ConsumerState<BulkImportScreen> {
  List<SelectedCsv> _files = [];
  ImportPreview? _preview;
  int _added = 0, _skipped = 0;
  bool _busy = false;
  String? _error;
  String _defaultType = 'auto';

  Future<void> _template([String format = 'csv']) async {
    try {
      final saved = format == 'xlsx'
          ? await saveDataBytes(
              'NotePanda_resources.xlsx',
              importTemplateXlsx(blank: true),
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            )
          : await saveDataText(
              'NotePanda_resources.$format',
              format == 'json'
                  ? importTemplateJson()
                  : importTemplateRows.first.keys.join(','),
              format == 'json' ? 'application/json' : 'text/csv',
            );
      if (mounted && saved) {
        showHSnack(context, '${format.toUpperCase()} template saved');
      }
    } on MissingPluginException {
      if (mounted) {
        showHSnack(
          context,
          'File saving is available in the Android app and web version.',
          error: true,
        );
      }
    } catch (_) {
      if (mounted) {
        showHSnack(context, 'Could not save the template.', error: true);
      }
    }
  }

  Future<void> _copy(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (mounted) showHSnack(context, 'Copied');
    } catch (_) {
      if (mounted) showHSnack(context, 'Clipboard unavailable', error: true);
    }
  }

  Future<void> _choose({bool reuse = false, bool paste = false}) async {
    setState(() {
      _busy = true;
      _error = null;
      _preview = null;
    });
    try {
      List<SelectedCsv> files;
      if (paste) {
        final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
        if (text == null || text.trim().isEmpty) {
          throw FriendlyException('Copy your table with its header first.');
        }
        files = [
          SelectedCsv('Clipboard', dataFileCsv('Clipboard', utf8.encode(text))),
        ];
      } else {
        files = reuse ? _files : await pickCsvFiles();
      }
      if (!mounted || files.isEmpty) return;
      setState(() {
        _preview = null;
        _files = files;
      });
      final rows = <ImportRow>[], errors = <String>[];
      for (final f in files) {
        if (f.error != null) {
          errors.add(f.error!);
          continue;
        }
        final p = validateImport(f.text, f.name, defaultType: _defaultType);
        rows.addAll(p.rows);
        errors.addAll(p.errors);
      }
      if (rows.length > 2000) {
        errors.add('Select at most 2,000 rows in one import.');
        rows.clear();
      }
      var added = 0, skipped = 0;
      if (rows.isNotEmpty) {
        for (final key in rows.map((r) => r.storageKey).toSet()) {
          final selected = rows.where((r) => r.storageKey == key);
          final kind = selected.first.kind;
          final raw = key == 'pw_lectures_tree'
              ? await ref.read(adminRepositoryProvider).read(key)
              : null;
          final tree = key == 'pw_lectures_tree'
              ? (raw is List ? raw : [])
                    .whereType<Map>()
                    .map((m) => Map<String, dynamic>.from(m))
                    .toList()
              : await ref.read(adminRepositoryProvider).tree(kind);
          var sequence = 0;
          final result = key == 'pw_lectures_tree'
              ? mergeLectureRows(tree, selected, () => 'preview-${sequence++}')
              : mergeRows(tree, selected, () => 'preview-${sequence++}');
          added += result.added;
          skipped += result.skipped;
          errors.addAll(result.conflicts);
        }
      }
      if (mounted) {
        setState(() {
          _files = files;
          _preview = ImportPreview(rows, errors);
          _added = added;
          _skipped = skipped;
        });
      }
    } on FriendlyException catch (e) {
      if (mounted) {
        setState(() {
          _preview = null;
          _error = e.message;
        });
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.message ?? 'Could not read CSV, JSON or XLSX files.',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _error =
              'File selection is available in the Android app and web version.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not prepare import. Check the file encoding, connection and admin access.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final preview = _preview;
    if (_busy || preview == null || !preview.valid || _added == 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .importRows(preview.rows, _files.map((f) => f.name).toList());
      for (final kind in preview.rows.map((r) => r.kind).toSet()) {
        ref.invalidate(adminTreeProvider(kind));
      }
      // The existing live Firestore subscriptions receive this transaction.
      ref.invalidate(adminValueProvider('pw_import_history'));
      if (mounted) {
        setState(() {
          _preview = null;
          _files = [];
        });
        showHSnack(
          context,
          '${result.added} files imported · ${result.skipped} duplicates skipped',
        );
      }
    } on FriendlyException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Import could not be saved. Your preview is still here; check connection and admin access before retrying.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAdminProvider)) {
      return const Scaffold(
        body: EmptyState(icon: Iconsax.lock_copy, title: 'Admins only'),
      );
    }
    final preview = _preview;
    return TabPage(
      title: 'Bulk import',
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: HSpace.screen),
          sliver: SliverList.list(
            children: [
              const HeroPanel(
                eyebrow: 'Library',
                title: 'Import study materials',
                subtitle:
                    'One file per row. Use an individual Drive link that students can open, or a YouTube link for lectures.',
                icon: Iconsax.document_upload_copy,
              ),
              const Gap(HSpace.md),
              const SectionHeader(title: '1. Prepare your sheet'),
              HButton(
                label: 'Download Excel template',
                icon: Iconsax.document_download_copy,
                onPressed: _busy ? null : () => _template('xlsx'),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton(
                    onPressed: _busy ? null : () => _copy(sheetHeader),
                    child: const Text('Copy sheet header'),
                  ),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _copy(sheetPrompt),
                    child: const Text('Copy ChatGPT prompt'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _template,
                    child: const Text('Blank CSV'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _template('json'),
                    child: const Text('JSON examples'),
                  ),
                ],
              ),
              const Text(
                'Paste the header into A1 in Google Sheets. Fill in year, semester, subject, file name and link. Add Type for precise placement. Blank published cells mean visible.',
              ),
              const Gap(HSpace.md),
              const SectionHeader(title: '2. Preview files'),
              const Text(
                'Upload XLSX, CSV, TSV or JSON, or copy rows including the header. Only links and details are published. Check student access in Drive first.',
              ),
              const Gap(HSpace.md),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _defaultType,
                decoration: const InputDecoration(labelText: 'Resource type'),
                items: [
                  for (final kind in [
                    'auto',
                    'notes',
                    'special',
                    'mcqs',
                    'papers',
                    'lectures',
                  ])
                    DropdownMenuItem(
                      value: kind,
                      child: Text(kind == 'auto' ? 'Auto-detect' : kind),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) {
                        setState(() {
                          _defaultType = value ?? 'auto';
                          _preview = null;
                        });
                        if (_files.isNotEmpty) _choose(reuse: true);
                      },
              ),
              const Gap(HSpace.md),
              HButton(
                label: 'Choose import files',
                icon: Iconsax.folder_open_copy,
                loading: _busy,
                onPressed: _busy ? null : _choose,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: HSpace.md),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: HColors.error),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _choose(paste: true),
                icon: const Icon(Icons.content_paste),
                label: const Text('Paste copied rows'),
              ),
              if (preview != null) ...[
                const Gap(HSpace.lg),
                SectionHeader(title: '${_files.length} sources selected'),
                for (final file in _files)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(file.name),
                  ),
                const Gap(HSpace.md),
                if (preview.errors.isNotEmpty) ...[
                  Text(
                    '${preview.errors.length} invalid rows will be skipped',
                    style: const TextStyle(
                      color: HColors.error,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (final error in preview.errors.take(30))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(error),
                    ),
                  if (preview.errors.length > 30)
                    const Text(
                      'More errors exist. Correct these and select the files again.',
                    ),
                ],
                if (preview.rows.isNotEmpty) ...[
                  HeroPanel(
                    eyebrow: 'Import preview',
                    title: _added == 1 ? '1 new file' : '$_added new files',
                    subtitle:
                        '$_skipped duplicate links will be skipped. Conflicting lecture links are excluded.',
                    icon: Iconsax.task_square_copy,
                  ),
                  const Gap(HSpace.md),
                  for (final row in preview.rows.take(8))
                    ResourceTile(
                      icon: Iconsax.document_1_copy,
                      color: HColors.primary,
                      title: row.title,
                      subtitle:
                          '${row.lecture ? 'Lectures' : row.kind.title} · ${row.labels.join(' › ')}',
                      trailing: const SizedBox.shrink(),
                    ),
                  if (preview.rows.length > 8)
                    Text('And ${preview.rows.length - 8} more rows.'),
                  const Gap(HSpace.md),
                  HButton(
                    label: _added == 0
                        ? 'All files already exist'
                        : _added == 1
                        ? 'Import 1 new file'
                        : 'Import $_added new files',
                    icon: Iconsax.cloud_add_copy,
                    onPressed: _busy || _added == 0 ? null : _import,
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}
