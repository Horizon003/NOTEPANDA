import '../../pdf_studio/data/studio_file_item.dart';
import '../../viewer/external_files.dart';
import 'recent_controller.dart';

class ReadingTarget {
  const ReadingTarget(this.title, this.openedAt, this.route, [this.extra]);

  final String title;
  final DateTime openedAt;
  final String route;
  final Object? extra;
}

// A rename, import or edit alone is not a reading session.
ReadingTarget? latestReading(
  Iterable<RecentItem> academic,
  Iterable<StudioFileItem> workspace,
  Iterable<ExternalDocument> imports,
) {
  ReadingTarget? latest;
  void consider(ReadingTarget item) {
    if (latest == null || item.openedAt.isAfter(latest!.openedAt)) {
      latest = item;
    }
  }

  for (final item in academic) {
    consider(ReadingTarget(item.file.title, item.openedAt, '/viewer', item.file));
  }
  for (final file in workspace) {
    final opened = file.lastOpenedAt;
    if (opened == null || file.internalFilePath.toLowerCase().endsWith('.zip')) {
      continue;
    }
    consider(ReadingTarget(
      file.visibleTitle,
      opened,
      '/pdf-studio/viewer/${Uri.encodeComponent(file.id)}?page=${file.lastOpenedPage}',
    ));
  }
  for (final doc in imports) {
    consider(ReadingTarget(doc.title, doc.openedAt, '/imported-viewer', doc));
  }
  return latest;
}
