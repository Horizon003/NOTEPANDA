import 'studio_pdf_engine.dart';

/// Each comma-delimited group is one output. Keep the requested order and
/// allow the same page in different files (for instance a shared cover).
List<List<int>> splitPageGroups(String input, int pageCount) {
  final groups = <List<int>>[];
  for (final part in input.split(',')) {
    final match = RegExp(r'^\s*(\d+)\s*(?:-\s*(\d+)\s*)?$').firstMatch(part);
    if (match == null) {
      throw const FormatException('Use ranges such as 1-3, 4, 5-7.');
    }
    final start = int.tryParse(match[1]!);
    final end = int.tryParse(match[2] ?? match[1]!);
    if (start == null ||
        end == null ||
        start < 1 ||
        end > pageCount ||
        end < start) {
      throw const FormatException('Page range is outside this PDF.');
    }
    if (groups.length >= 150) {
      throw const FormatException('Split into up to 150 files at once.');
    }
    groups.add([for (int i = start; i <= end; i++) i - 1]);
  }
  return groups;
}

/// A repeated source represents a distinct choice, even when paths match.
class PageSource {
  PageSource(this.file, int count)
    : pages = [for (int i = 0; i < count; i++) StudioPage(file.path, i)];
  final PickedStudioFile file;
  final List<StudioPage> pages;
}
