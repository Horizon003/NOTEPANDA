enum StudyType {
  card,
  header,
  text,
  banner,
  button,
  divider,
  spacer,
  announcement,
}

enum StudyAction { notes, special, papers, mcqs, lectures, downloads, search }

enum StudyTone { surface, mint, lavender, blue, peach, yellow }

class StudyBlock {
  const StudyBlock({
    required this.id,
    required this.type,
    required this.title,
    this.subtitle = '',
    this.action,
    this.tone = StudyTone.surface,
    this.span = 2,
    this.widthPercent,
    this.minHeight,
    this.visible = true,
    this.year = 0,
    this.start,
    this.end,
  });
  final String id, title, subtitle;
  final StudyType type;
  final StudyAction? action;
  final StudyTone tone;
  final int span, year;
  final int? widthPercent, minHeight;
  final bool visible;
  final int? start, end;

  bool active(int? audience, int now) =>
      visible &&
      (year == 0 || year == audience) &&
      (start == null || start! <= now) &&
      (end == null || end! > now);
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'type': type.name,
    'action': action?.name,
    'tone': tone.name,
    'span': span,
    if (widthPercent != null) 'widthPercent': widthPercent,
    if (minHeight != null) 'minHeight': minHeight,
    'visible': visible,
    'year': year,
    'start': start,
    'end': end,
  };

  StudyBlock change(Map<String, dynamic> fields) {
    final next = {...toJson(), ...fields};
    if (fields.containsKey('span') &&
        fields['span'] != span &&
        !fields.containsKey('widthPercent')) {
      next.remove('widthPercent');
    }
    return parse([next]).single;
  }

  static List<StudyBlock> parse(Object? input) {
    if (input is! List || input.length > 48) {
      throw const FormatException('Invalid layout size');
    }
    final ids = <String>{};
    final result = <StudyBlock>[];
    for (final (index, b) in input.indexed) {
      try {
        final item = StudyBlock(
          id: b['id'],
          type: StudyType.values.byName(b['type']),
          title: b['title'],
          subtitle: b['subtitle'],
          action: b['action'] == null
              ? null
              : StudyAction.values.byName(b['action']),
          tone: StudyTone.values.byName(b['tone']),
          span: b['span'],
          widthPercent: b['widthPercent'],
          minHeight: b['minHeight'],
          year: b['year'],
          visible: b['visible'],
          start: b['start'],
          end: b['end'],
        );
        if (b is! Map ||
            b.length != item.toJson().length ||
            !b.keys.every(item.toJson().containsKey) ||
            !RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(item.id) ||
            !ids.add(item.id) ||
            item.title.length > 96 ||
            item.subtitle.length > 240 ||
            (item.title.trim().isEmpty &&
                ![StudyType.divider, StudyType.spacer].contains(item.type)) ||
            [StudyType.card, StudyType.button].contains(item.type) !=
                (item.action != null) ||
            (item.widthPercent != null &&
                (item.widthPercent! < 50 || item.widthPercent! > 100)) ||
            (item.minHeight != null &&
                (item.minHeight! < 96 || item.minHeight! > 480)) ||
            item.span < 1 ||
            item.span > 2 ||
            item.year < 0 ||
            item.year > 5 ||
            [
              item.start,
              item.end,
            ].whereType<int>().any((ms) => ms < 0 || ms > 4102444800000) ||
            (item.start != null &&
                item.end != null &&
                item.start! >= item.end!)) {
          throw const FormatException();
        }
        result.add(item);
      } catch (_) {
        throw FormatException('Invalid component at blocks[$index]');
      }
    }
    return List.unmodifiable(result);
  }
}
