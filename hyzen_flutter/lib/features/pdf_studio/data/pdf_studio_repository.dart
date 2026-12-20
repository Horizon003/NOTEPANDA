import 'dart:math';
import 'dart:typed_data';
import 'project_files.dart';
import '../../viewer/document_bytes.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_store.dart';
import 'studio_file_item.dart';
import 'studio_pdf_engine.dart';
import 'studio_storage.dart';
import '../../search/data/ocr_index.dart';

final studioStorageProvider = Provider<StudioStorage>(
  (_) => createStudioStorage(),
);

final pdfStudioHistoryProvider =
    NotifierProvider<PdfStudioRepository, List<StudioFileItem>>(
      PdfStudioRepository.new,
    );

class PdfStudioRepository extends Notifier<List<StudioFileItem>> {
  JsonBox get _box => JsonBox(Boxes.pdfStudioHistory);
  StudioStorage get _storage => ref.read(studioStorageProvider);

  Future<void> _syncOcr(
    Future<void> Function(OcrIndexNotifier index) action,
  ) async {
    try {
      ref.read(ocrIndexProvider);
      await action(ref.read(ocrIndexProvider.notifier));
    } on UnimplementedError {
      // Some repository tests intentionally use a minimal provider container;
      // OCR metadata is additive and must not block core file operations.
    }
  }

  @override
  List<StudioFileItem> build() => _sorted(
    _box
        .values()
        .map(StudioFileItem.fromMap)
        .whereType<StudioFileItem>()
        .toList(),
  );

  List<StudioFileItem> _sorted(List<StudioFileItem> items) {
    items.sort((a, b) {
      final aDate = a.lastOpenedAt ?? a.updatedAt;
      final bDate = b.lastOpenedAt ?? b.updatedAt;
      return bDate.compareTo(aDate);
    });
    return List.unmodifiable(items);
  }

  String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  String _category(String ext) => switch (ext) {
    'pdf' => 'PDF',
    'txt' || 'md' || 'rtf' => 'DOC',
    'jpg' || 'jpeg' || 'png' || 'webp' => 'IMAGE_SCAN',
    _ => 'DOC',
  };

  final _reservedNames = <String>{};

  String _availableName(String name, {String? except}) {
    final unique = {
      for (final file in state)
        if (file.id != except) file.displayName.toLowerCase(),
      ..._reservedNames,
    };
    final clean = name.replaceAll(RegExp(r'[\\/\x00-\x1f]'), '_').trim();
    final dot = clean.lastIndexOf('.');
    final stem = dot <= 0 ? clean : clean.substring(0, dot);
    final ext = dot <= 0 ? '' : clean.substring(dot);
    var candidate = clean;
    for (var n = 2; unique.contains(candidate.toLowerCase()); n++) {
      candidate = '$stem ($n)$ext';
    }
    return candidate;
  }

  Future<StudioFileItem> importFile(
    String sourcePath, {
    String? originalFileName,
    String? displayName,
    String sourceType = 'EXTERNAL_INTENT',
    String operationBadge = 'IMPORTED',
    int pageCount = 0,
  }) async {
    final id = _uuid();
    final stored = await _storage.importCopy(sourcePath, id);
    final name = originalFileName?.trim().isNotEmpty == true
        ? originalFileName!.trim()
        : sourcePath.split('/').last;
    final now = DateTime.now();
    final item = StudioFileItem(
      id: id,
      originalFileName: name,
      displayName: _availableName(
        displayName?.trim().isNotEmpty == true ? displayName!.trim() : name,
      ),
      internalFilePath: stored.path,
      editStateJsonPath: stored.editStatePath,
      sourceType: sourceType,
      fileCategory: _category(stored.extension),
      fileSizeBytes: stored.sizeBytes,
      pageCount: pageCount,
      createdAt: now,
      updatedAt: now,
      operationBadge: operationBadge,
    );
    _reservedNames.add(item.displayName.toLowerCase());
    try {
      if (stored.sizeBytes <= 0 ||
          !await _storage.exists(stored.path) ||
          !await _storage.exists(stored.editStatePath)) {
        throw const FormatException(
          'The Workspace copy could not be verified.',
        );
      }
      await _box.put(id, item.toMap());
      if (_box.get(id)?['internal_file_path'] != stored.path) {
        throw const FormatException('Workspace did not register this file.');
      }
      state = _sorted([item, ...state]);
      return item;
    } catch (_) {
      try {
        await _box.delete(id);
      } finally {
        await _storage.deleteStored(
          path: stored.path,
          editStatePath: stored.editStatePath,
        );
      }
      rethrow;
    } finally {
      _reservedNames.remove(item.displayName.toLowerCase());
    }
  }

  /// Read back a native PDF before publishing it. Publish its page count with
  /// the file record and release the disposable writer output on every path.
  /// Protected files have already been reopened using the password by PDFBox.
  Future<StudioFileItem> saveToolResult(
    String path, {
    required String originalFileName,
    String sourceType = 'CREATED',
    required String operationBadge,
    int? expectedPages,
    bool protected = false,
  }) async {
    if (path.isEmpty) throw const FormatException('No file was generated.');
    try {
      final pdf = path.toLowerCase().endsWith('.pdf');
      final count = pdf && !protected
          ? await StudioPdfEngine.pageCount(path)
          : expectedPages ?? 0;
      if (pdf &&
          !protected &&
          (count < 1 || expectedPages != null && count != expectedPages)) {
        throw const FormatException(
          'The PDF page count could not be verified.',
        );
      }
      return await importFile(
        path,
        originalFileName: originalFileName,
        sourceType: sourceType,
        operationBadge: operationBadge,
        pageCount: count,
      );
    } finally {
      await releaseWriterOutput(path);
    }
  }

  Future<StudioFileItem> saveGenerated(
    Uint8List bytes,
    String name,
    String extension, {
    int pageCount = 0,
  }) async {
    if (bytes.isEmpty || bytes.length > 250 * 1024 * 1024) {
      throw const FormatException('The output is empty or exceeds 250 MB.');
    }
    final project = extension == 'npdoc' || extension == 'npslides';
    final stem = name.trim().replaceFirst(
      RegExp(
        r'\.(npdoc|npslides|pptx?|docx?|pdf|md|txt|png|jpg|webp)$',
        caseSensitive: false,
      ),
      '',
    );
    return withGeneratedFile(
      bytes,
      extension,
      (path) => importFile(
        path,
        originalFileName: '${stem.isEmpty ? 'Untitled' : stem}.$extension',
        pageCount: pageCount,
        sourceType: project ? 'PROJECT' : 'CREATED',
        operationBadge: project ? 'CREATED' : 'EXPORTED',
      ),
    );
  }

  Future<StudioFileItem> saveProject(
    String id,
    Uint8List data,
    String title,
    int pages,
  ) async {
    final file = _find(id);
    if (file == null || !file.isProject) {
      throw const FormatException('Project not found.');
    }
    if (data.isEmpty || data.length > 64 * 1024 * 1024) {
      throw const FormatException('Project exceeds the 64 MB editing limit.');
    }
    final extension = file.isPresentation ? 'npslides' : 'npdoc';
    final stem = title.trim().replaceFirst(
      RegExp(r'\.np(doc|slides)$', caseSensitive: false),
      '',
    );
    final name = stem.isEmpty
        ? file.displayName
        : _availableName('$stem.$extension', except: id);
    await replaceProjectFile(file.internalFilePath, data);
    final updated = file.copyWith(
      displayName: name,
      updatedAt: DateTime.now(),
      pageCount: pages,
      fileSizeBytes: data.length,
      operationBadge: 'EDITED',
    );
    await _save(updated);
    return updated;
  }

  Future<void> setProjectPreview(String id, Uint8List png) async {
    final file = _find(id);
    if (file == null ||
        (!file.isProject && !file.isEditableOffice) ||
        !file.editStateJsonPath.endsWith('_preview.png') ||
        png.length < 8 ||
        !const [
          137,
          80,
          78,
          71,
          13,
          10,
          26,
          10,
        ].asMap().entries.every((entry) => png[entry.key] == entry.value) ||
        png.length > 512 * 1024) {
      return;
    }
    // The document lives in the primary file. Its private sidecar is free
    // for the derived thumbnail and is removed by the existing delete path.
    await replaceProjectFile(file.editStateJsonPath, png);
    final current = _find(id);
    if (current != null) {
      await _save(current.copyWith(thumbnailPath: file.editStateJsonPath));
    }
  }

  Future<StudioFileItem> duplicate(String id) async {
    final file = _find(id);
    if (file == null) throw const FormatException('File no longer available.');
    final ext = file.internalFilePath.split('.').last;
    final stem = file.displayName.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final copy = await importFile(
      file.internalFilePath,
      originalFileName: '$stem copy.$ext',
      sourceType: file.sourceType,
      operationBadge: file.operationBadge,
    );
    try {
      if (await _storage.exists(file.editStateJsonPath)) {
        final stateData = await documentBytes(file.editStateJsonPath);
        if (stateData.isNotEmpty) {
          await replaceProjectFile(copy.editStateJsonPath, stateData);
        }
      }
      final updated = copy.copyWith(
        pageCount: file.pageCount,
        thumbnailPath: file.thumbnailPath == null
            ? null
            : copy.editStateJsonPath,
      );
      await _save(updated);
      return updated;
    } catch (_) {
      await delete(copy.id);
      rethrow;
    }
  }

  Future<void> rename(String id, String name) async {
    final item = _find(id);
    if (item == null) return;
    var cleaned = name.trim();
    if (cleaned.isEmpty) return;
    final extension = item.internalFilePath.split('.').last.toLowerCase();
    if (!cleaned.toLowerCase().endsWith('.$extension')) {
      cleaned = '$cleaned.$extension';
    }
    cleaned = _availableName(cleaned, except: id);
    final updated = item.copyWith(
      displayName: cleaned,
      updatedAt: DateTime.now(),
    );
    await _save(updated);
    await _syncOcr((index) => index.rename(id, cleaned));
  }

  Future<void> setStarred(String id, bool starred) async {
    final item = _find(id);
    if (item == null) return;
    await _save(item.copyWith(isStarred: starred, updatedAt: DateTime.now()));
  }

  Future<void> markEdited(String id) async {
    final item = _find(id);
    if (item == null) return;
    await _save(
      item.copyWith(operationBadge: 'EDITED', updatedAt: DateTime.now()),
    );
  }

  Future<void> recordOpen(String id, {int? page}) async {
    final item = _find(id);
    if (item == null) return;
    final updated = item.copyWith(
      lastOpenedAt: DateTime.now(),
      lastOpenedPage: page == null || page < 1 ? item.lastOpenedPage : page,
    );
    await _save(updated);
  }

  Future<void> updatePageCount(String id, int pageCount) async {
    final item = _find(id);
    if (item == null || pageCount < 0) return;
    if (item.pageCount != pageCount) {
      await _syncOcr((index) => index.invalidate(id));
    }
    await _save(item.copyWith(pageCount: pageCount));
  }

  Future<void> delete(String id) async {
    final item = _find(id);
    if (item == null) return;
    await _storage.deleteStored(
      path: item.internalFilePath,
      editStatePath: item.editStateJsonPath,
    );
    await _box.delete(id);
    await _syncOcr((index) => index.invalidate(id));
    state = state.where((file) => file.id != id).toList(growable: false);
  }

  Future<void> _save(StudioFileItem item) async {
    await _box.put(item.id, item.toMap());
    state = _sorted([
      for (final old in state)
        if (old.id == item.id) item else old,
    ]);
  }

  StudioFileItem? _find(String id) {
    for (final item in state) {
      if (item.id == id) return item;
    }
    return null;
  }
}
