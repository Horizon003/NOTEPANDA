import '../../../app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_store.dart';
import '../../academics/domain/drive.dart';
import '../../downloads/domain/download_record.dart';

/// Resume saved academic PDFs only for the account and download version
/// that produced this position. Older recent entries remain valid.
class PdfPosition {
  const PdfPosition(this.owner, this.version, this.page, this.total);
  final String owner;
  final int version, page, total;
  static PdfPosition? parse(Object? value) {
    if (value case {
      'owner': String owner,
      'version': int version,
      'page': int page,
      'total': int total,
    } when owner.isNotEmpty && page >= 1 && page <= total) {
      return PdfPosition(owner, version, page, total);
    }
    return null;
  }

  bool matches(String? uid, DateTime? savedAt) =>
      uid == owner && savedAt?.microsecondsSinceEpoch == version;
  Map<String, Object> toJson() => {
    'owner': owner,
    'version': version,
    'page': page,
    'total': total,
  };
}

/// Device-local "Continue studying" history (real data only — files the student opened).
class RecentItem {
  RecentItem(this.file, this.openedAt, {this.position});
  final PdfPosition? position;
  final FileRef file;
  final DateTime openedAt;
}

class RecentController extends Notifier<List<RecentItem>> {
  static const max = 20;
  JsonBox get _box => JsonBox(Boxes.recent);

  @override
  List<RecentItem> build() {
    final items = <RecentItem>[];
    for (final m in JsonBox(Boxes.recent).values()) {
      final f = FileRef.fromMap(m);
      final t = DateTime.tryParse('${m['openedAt']}');
      if (f != null && t != null) {
        items.add(RecentItem(f, t, position: PdfPosition.parse(m["position"])));
      }
    }
    items.sort((a, b) => b.openedAt.compareTo(a.openedAt));
    return items;
  }

  Future<void> touch(FileRef f) async {
    final key = DriveLinks.offlineKey(f.url);
    final now = DateTime.now();
    final previous = PdfPosition.parse(_box.get(key)?['position']);
    await _box.put(key, {
      ...f.toMap(),
      'openedAt': now.toIso8601String(),
      if (previous != null) 'position': previous.toJson(),
    });
    final next = [
      RecentItem(f, now, position: previous),
      ...state.where((r) => DriveLinks.offlineKey(r.file.url) != key),
    ];
    if (next.length > max) {
      for (final r in next.sublist(max)) {
        await _box.delete(DriveLinks.offlineKey(r.file.url));
      }
    }
    state = next.take(max).toList();
  }

  PdfPosition? position(FileRef file, String uid, DateTime savedAt) {
    final prior = PdfPosition.parse(
      _box.get(DriveLinks.offlineKey(file.url))?['position'],
    );
    return prior?.matches(uid, savedAt) == true ? prior : null;
  }

  Future<void> record(FileRef file, PdfPosition value) async {
    final key = DriveLinks.offlineKey(file.url);
    final raw = _box.get(key);
    if (raw == null ||
        value.page < 1 ||
        value.page > value.total ||
        value.owner.isEmpty) {
      return;
    }
    final old = PdfPosition.parse(raw['position']);
    if (old?.owner == value.owner &&
        old?.version == value.version &&
        old?.page == value.page &&
        old?.total == value.total) {
      return;
    }
    await _box.put(key, {...raw, 'position': value.toJson()});
    state = [
      for (final item in state)
        if (DriveLinks.offlineKey(item.file.url) == key)
          RecentItem(item.file, item.openedAt, position: value)
        else
          item,
    ];
  }

  Future<void> clear() async {
    await _box.clear();
    state = [];
  }
}

final recentProvider = NotifierProvider<RecentController, List<RecentItem>>(
  RecentController.new,
);

// Workspace files keep their own page positions even when Home history is cleared.
const resumeCutoffKey = 'home_resume_cleared_at';
Future<void> clearReadingHistory(WidgetRef ref) async {
  final recent = ref.read(recentProvider.notifier);
  await ref
      .read(sharedPrefsProvider)
      .setString(resumeCutoffKey, DateTime.now().toIso8601String());
  await recent.clear();
}
