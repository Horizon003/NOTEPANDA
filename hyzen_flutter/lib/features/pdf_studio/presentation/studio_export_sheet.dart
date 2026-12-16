import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:hyzen_pharmd/core/widgets/glass_sheet.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/media_upload.dart';
import '../../../core/widgets/common.dart';
import '../data/pdf_studio_repository.dart';
import '../data/studio_file_item.dart';
import '../data/studio_pdf_engine.dart';
import '../data/studio_text_export.dart';
import 'pdf_password.dart';
import '../data/project_files.dart';
import 'annotation_label.dart';
import '../../search/data/ocr_index.dart';

enum ExportGroup { all, images, ocr, text }

enum _Format {
  original,
  flat,
  layered,
  protected,
  compressed,
  ocrPdf,
  ocrText,
  text,
  md,
  docx,
  png,
  jpg,
}

enum _Destination { studio, device, share }

Future<void> showStudioExportSheet(
  BuildContext context,
  StudioFileItem file, {
  ExportGroup group = ExportGroup.all,
}) async {
  final pdf = file.internalFilePath.toLowerCase().endsWith('.pdf');
  final notes = pdf
      ? await StudioPdfEngine.readAnnotations(file.editStateJsonPath)
      : <String, List<Map<String, dynamic>>>{};
  if (!context.mounted) return;
  final marks = notes.values.any((p) => p.isNotEmpty);
  final options = <(_Format, IconData, String)>[
    (
      _Format.original,
      Iconsax.document_copy,
      pdf ? 'Original PDF' : 'Original file',
    ),
    if (pdf) ...[
      if (marks) ...[
        (_Format.layered, Iconsax.layer_copy, 'PDF with editable annotations'),
        (_Format.flat, Iconsax.pen_tool_copy, 'Flattened PDF copy'),
      ],
      (_Format.protected, Iconsax.lock_copy, 'Password-protected PDF'),
      (_Format.compressed, Icons.compress_rounded, 'Smaller PDF'),
      (_Format.ocrPdf, Iconsax.scan_copy, 'Make scanned PDF searchable · OCR'),
      (_Format.ocrText, Iconsax.text_copy, 'Recognize scanned text · OCR'),
      (_Format.text, Iconsax.document_normal_copy, 'Extract text · TXT'),
      (_Format.md, Iconsax.note_copy, 'Extract text · Markdown'),
      (_Format.docx, Iconsax.document_text_copy, 'Text document · DOCX'),
      (_Format.png, Iconsax.gallery_copy, 'PNG pages · ZIP'),
      (_Format.jpg, Iconsax.gallery_edit_copy, 'JPG pages · ZIP'),
    ],
  ];
  options.retainWhere(
    (entry) => switch (group) {
      ExportGroup.all => true,
      ExportGroup.images => {_Format.png, _Format.jpg}.contains(entry.$1),
      ExportGroup.ocr => {_Format.ocrPdf, _Format.ocrText}.contains(entry.$1),
      ExportGroup.text => {
        _Format.text,
        _Format.md,
        _Format.docx,
      }.contains(entry.$1),
    },
  );
  final format = await showGlassSheet<_Format>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(sheet).height * .75,
        child: ListView(
          children: [
            const ListTile(title: Text('Export document')),
            for (final option in options)
              ListTile(
                leading: Icon(option.$2),
                title: Text(option.$3),
                onTap: () => Navigator.pop(sheet, option.$1),
              ),
          ],
        ),
      ),
    ),
  );
  if (format == null || !context.mounted) return;
  String? password;
  var preset = 'balanced';
  if (format == _Format.protected) {
    password = await askPdfPassword(context, exporting: true);
    if (password == null || !context.mounted) return;
  }
  if (format == _Format.compressed) {
    final chosen = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('PDF size'),
        children: [
          for (final choice in [
            ('small', 'Smallest file'),
            ('balanced', 'Balanced'),
            ('quality', 'Higher quality'),
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, choice.$1),
              child: Text(choice.$2),
            ),
        ],
      ),
    );
    if (chosen == null || !context.mounted) return;
    preset = chosen;
  }
  final destination = await showGlassSheet<_Destination>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: const Text('Save your copy'),
            subtitle: format == _Format.original
                ? null
                : const Text(
                    'Processed files are saved in Workspace before sharing or copying to your device.',
                  ),
          ),
          for (final choice in [
            (_Destination.studio, Iconsax.folder_copy, 'Office Workspace'),
            (
              _Destination.device,
              Iconsax.document_download_copy,
              'Save As on device',
            ),
            (_Destination.share, Iconsax.share_copy, 'Share with an app'),
          ])
            ListTile(
              leading: Icon(choice.$2),
              title: Text(choice.$3),
              onTap: () => Navigator.pop(sheet, choice.$1),
            ),
        ],
      ),
    ),
  );
  if (destination == null || !context.mounted) return;
  final navigator = Navigator.of(context, rootNavigator: true);
  final container = ProviderScope.containerOf(context, listen: false);
  final repo = container.read(pdfStudioHistoryProvider.notifier);
  String? ocrOutput;
  final progress = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              format == _Format.ocrPdf || format == _Format.ocrText
                  ? 'Recognizing text on this device…'
                  : 'Preparing your copy…',
            ),
          ],
        ),
      ),
    ),
  );
  navigator.push(progress);
  void dismissProgress() {
    if (navigator.mounted && progress.isActive) navigator.removeRoute(progress);
  }

  bool saved = false;
  try {
    String? extracted;
    var path = file.internalFilePath;
    var name = file.displayName;
    var mime = pdf ? 'application/pdf' : 'application/octet-stream';
    final stem = name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    if (format == _Format.layered || format == _Format.flat) {
      final count = await StudioPdfEngine.pageCount(path);
      path = await StudioPdfEngine.compose([
        for (var i = 0; i < count; i++)
          StudioPage(
            file.internalFilePath,
            i,
            annotations: [
              for (final mark
                  in notes['${i + 1}'] ?? const <Map<String, dynamic>>[])
                await AnnotationLabel.forExport(
                  mark,
                  flatten: format == _Format.flat,
                ),
            ],
          ),
      ], flatten: format == _Format.flat);
      name = '${stem}_${format == _Format.flat ? 'flat' : 'annotated'}.pdf';
    } else if (format == _Format.protected) {
      path = await StudioPdfEngine.protect(path, password!);
      name = '${stem}_protected.pdf';
    } else if (format == _Format.compressed) {
      path = await StudioPdfEngine.compress(path, preset);
      if (path == file.internalFilePath) {
        throw const FormatException(
          'No smaller copy was produced. Try a different compression setting.',
        );
      }
      name = '${stem}_optimized.pdf';
    } else if (format == _Format.ocrPdf || format == _Format.ocrText) {
      final result = await StudioPdfEngine.ocr(path);
      ocrOutput = result.path;
      if (result.text.trim().isEmpty) {
        throw const FormatException('No readable Latin text was found.');
      }
      await container
          .read(ocrIndexProvider.notifier)
          .save(
            documentId: file.id,
            documentName: file.displayName,
            pages: result.pages.isEmpty ? [result.text] : result.pages,
          );
      if (format == _Format.ocrPdf) {
        path = result.path;
      } else {
        extracted = result.text;
      }
      name = '${stem}_ocr.${format == _Format.ocrPdf ? 'pdf' : 'txt'}';
      mime = format == _Format.ocrPdf ? 'application/pdf' : 'text/plain';
    } else if (format == _Format.text ||
        format == _Format.md ||
        format == _Format.docx) {
      final text = await extractStudioPdfText(
        path,
        markdown: format == _Format.md,
      );
      if (text.trim().isEmpty) {
        throw const FormatException('Use OCR for scanned pages.');
      }
      if (format == _Format.docx) {
        path = await StudioPdfEngine.textToDocx(text);
      } else {
        extracted = text;
      }
      name =
          '$stem.${format == _Format.docx
              ? 'docx'
              : format == _Format.md
              ? 'md'
              : 'txt'}';
      mime = format == _Format.docx
          ? 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
          : format == _Format.md
          ? 'text/markdown'
          : 'text/plain';
    } else if (format == _Format.png || format == _Format.jpg) {
      path = await StudioPdfEngine.pagesToImages(
        path,
        format == _Format.png ? 'png' : 'jpg',
      );
      name = '${stem}_pages.zip';
      mime = 'application/zip';
    }
    if (format != _Format.original) {
      final output = extracted != null
          ? await repo.saveGenerated(
              utf8.encode(extracted),
              name,
              format == _Format.md ? 'md' : 'txt',
            )
          : await repo.saveToolResult(
              path,
              originalFileName: name,
              operationBadge: switch (format) {
                _Format.protected => 'PROTECTED',
                _Format.compressed => 'COMPRESSED',
                _Format.layered || _Format.flat => 'EDITED',
                _ => 'EXPORTED',
              },
              expectedPages: path.endsWith('.pdf') && file.pageCount > 0
                  ? file.pageCount
                  : null,
              protected: format == _Format.protected,
            );
      saved = true;
      path = output.internalFilePath;
      name = output.displayName;
    } else if (destination == _Destination.studio) {
      name = (await repo.duplicate(file.id)).displayName;
      saved = true;
    }
    dismissProgress();
    if (!context.mounted) return;
    if (destination == _Destination.studio) {
      showHSnack(context, 'Saved “$name” in Workspace');
    } else {
      final ok = destination == _Destination.device
          ? await MediaUpload.exportDocument(path, name, mime)
          : await MediaUpload.shareDocument(path, name, mime);
      if (context.mounted) {
        showHSnack(
          context,
          ok
              ? (saved ? 'Copy ready and saved in Workspace' : 'Copy ready')
              : (saved
                    ? 'Cancelled. Your copy is in Workspace.'
                    : 'Export cancelled'),
        );
      }
    }
  } catch (error) {
    dismissProgress();
    if (context.mounted) {
      showHSnack(
        context,
        saved
            ? 'Copy saved in Workspace. Could not finish sharing or saving to device.'
            : error is FormatException
            ? error.message
            : 'Could not export this document. Try a different option.',
        error: true,
      );
    }
  } finally {
    password = null;
    dismissProgress();
    if (ocrOutput != null) await releaseWriterOutput(ocrOutput);
  }
}
