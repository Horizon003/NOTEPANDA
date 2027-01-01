import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/features/academics/domain/models.dart';
import 'package:hyzen_pharmd/features/downloads/domain/download_record.dart';
import 'package:hyzen_pharmd/features/home/data/recent_controller.dart';
import 'package:hyzen_pharmd/features/home/data/reading_target.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_file_item.dart';
import 'package:hyzen_pharmd/features/viewer/external_files.dart';

void main() {
  final start = DateTime.utc(2027);
  final later = start.add(const Duration(minutes: 15));
  StudioFileItem workspace(DateTime? time) => StudioFileItem.fromMap({
    'id': 'one',
    'internal_file_path': 'one.pdf',
    'created_at': start.toIso8601String(),
    'updated_at': later.toIso8601String(),
    'last_opened_at': time?.toIso8601String(),
    'last_opened_page': 12,
  })!;

  test('Unopened Workspace files do not create reading history', () {
    expect(latestReading([], [workspace(null)], []), isNull);
  });

  for (final kind in LibraryKind.values) {
    test('Most recent $kind wins over an edited Workspace file', () {
      final file = FileRef(kind: kind, title: 'Notes', url: 'https://example.org/a.pdf');
      final target = latestReading([RecentItem(file, later)], [workspace(start)], []);
      expect(target?.extra, same(file));
      expect(target?.route, '/viewer');
    });
  }

  test('Workspace and imported readers compete by open time', () {
    final doc = ExternalDocument('id', 'Paper', 'paper.pdf', start);
    expect(latestReading([], [workspace(later)], [doc])?.route,
        '/pdf-studio/viewer/one?page=12');
    expect(latestReading([], [workspace(null)], [doc])?.extra, same(doc));
  });
}
