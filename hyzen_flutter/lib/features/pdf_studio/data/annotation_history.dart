typedef Annotation = Map<String, dynamic>;
typedef PageMarks = List<Annotation>;
typedef _PageVersion = ({int page, PageMarks marks});

/// Store a page before one user action. An immutable point list can be shared
/// between versions because edits always replace marks and their geometry.
class AnnotationHistory {
  final List<_PageVersion> _past = [];
  final List<_PageVersion> _future = [];
  bool get canUndo => _past.isNotEmpty;
  bool get canRedo => _future.isNotEmpty;

  void remember(int page, PageMarks marks) {
    _past.add((page: page, marks: List.of(marks)));
    if (_past.length > 80) _past.removeAt(0);
    _future.clear();
  }

  /// Returns the page to reveal, including when undo crosses a page boundary.
  int? restore(Map<String, PageMarks> pages, {required bool redo}) {
    final from = redo ? _future : _past;
    final to = redo ? _past : _future;
    if (from.isEmpty) return null;
    final snapshot = from.removeLast();
    final key = snapshot.page.toString();
    to.add((page: snapshot.page, marks: List.of(pages[key] ?? [])));
    pages[key] = List.of(snapshot.marks);
    return snapshot.page;
  }
}

/// Clamp the translation once for the whole mark. Clamping each point
/// independently would squash strokes against the edge of the page.
Annotation translateAnnotation(Annotation source, double dx, double dy) {
  final points = (source['points'] as List).cast<List>();
  if (points.isEmpty) return source;
  double x = dx, y = dy;
  for (final p in points) {
    final left = (p[0] as num).toDouble(), top = (p[1] as num).toDouble();
    x = x.clamp(-left, 1 - left);
    y = y.clamp(-top, 1 - top);
  }
  return {
    ...source,
    'points': [
      for (final p in points)
        [(p[0] as num).toDouble() + x, (p[1] as num).toDouble() + y],
    ],
  };
}
