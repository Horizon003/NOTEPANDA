import 'package:flutter/material.dart';
import 'display_preferences.dart';
import 'glass_glyph.dart';
import 'panda_icon.dart';

/// Vector glyphs, tinted by category and the active theme.
enum WorkspaceGlyph {
  notes,
  papers,
  books,
  mcqs,
  scan,
  gallery,
  pdf,
  word,
  slides,
  edit,
  crop,
  signature,
  settings,
  back,
  share,
  panda,
}

class WorkspaceIcon extends StatelessWidget {
  const WorkspaceIcon(this.glyph, {super.key, this.size = 28});
  final WorkspaceGlyph glyph;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (glyph == WorkspaceGlyph.panda) {
      final dimension = size * UiDensity.of(context);
      return Image.asset('assets/mascot/mascot_studying.png',
        width: dimension, height: dimension, fit: BoxFit.contain,
        semanticLabel: 'NotePanda panda');
    }
    final (mark, color) = switch (glyph) {
      WorkspaceGlyph.notes => (PandaMark.notebook, const Color(0xFF8063C6)),
      WorkspaceGlyph.papers => (PandaMark.papers, const Color(0xFFBB7145)),
      WorkspaceGlyph.books => (PandaMark.books, const Color(0xFF458B75)),
      WorkspaceGlyph.mcqs => (PandaMark.checklist, const Color(0xFF517EBE)),
      WorkspaceGlyph.scan => (PandaMark.scan, const Color(0xFF458B75)),
      WorkspaceGlyph.gallery => (PandaMark.images, const Color(0xFF517EBE)),
      WorkspaceGlyph.pdf => (PandaMark.pdf, const Color(0xFFBC5359)),
      WorkspaceGlyph.word => (PandaMark.word, const Color(0xFF517EBE)),
      WorkspaceGlyph.slides => (PandaMark.slides, const Color(0xFFBB7145)),
      WorkspaceGlyph.edit => (PandaMark.pen, const Color(0xFF8063C6)),
      WorkspaceGlyph.crop => (PandaMark.crop, const Color(0xFF458B75)),
      WorkspaceGlyph.signature => (PandaMark.signature, const Color(0xFF8063C6)),
      WorkspaceGlyph.settings => (PandaMark.filters, const Color(0xFF64748B)),
      WorkspaceGlyph.back => (PandaMark.back, const Color(0xFF64748B)),
      WorkspaceGlyph.share => (PandaMark.export, const Color(0xFF517EBE)),
      WorkspaceGlyph.panda => (PandaMark.home, const Color(0xFF64748B)),
    };
    return HGlassGlyph(mark: mark, color: color, size: size * UiDensity.of(context));
  }
}

WorkspaceGlyph? glyphForIcon(IconData icon) {
  if ([
    Icons.picture_as_pdf_rounded,
    Icons.picture_as_pdf_outlined,
    Icons.picture_as_pdf,
  ].contains(icon)) {
    return WorkspaceGlyph.pdf;
  }
  if ([Icons.article_rounded, Icons.description_outlined].contains(icon)) {
    return WorkspaceGlyph.word;
  }
  if (icon == Icons.slideshow_rounded) {
    return WorkspaceGlyph.slides;
  }
  if ([Icons.menu_book_rounded, Icons.auto_stories_rounded].contains(icon)) {
    return WorkspaceGlyph.books;
  }
  if (icon == Icons.quiz_rounded) {
    return WorkspaceGlyph.mcqs;
  }
  if (icon == Icons.history_edu_rounded) {
    return WorkspaceGlyph.papers;
  }
  return null;
}

/// Vector glyphs, tinted by category and the active theme.
enum ControlGlyph {
  rotate,
  delete,
  back,
  share,
  download,
  more,
  timer,
  goal,
  reminder,
  streak,
  chart,
  pause,
  play,
  notes,
  calendar,
  trophy,
}

class ControlIcon extends StatelessWidget {
  const ControlIcon(this.glyph, {super.key, this.size = 28, this.color});
  final ControlGlyph glyph;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => HGlassGlyph(
    icon: switch (glyph) {
      ControlGlyph.rotate => Icons.rotate_right_rounded,
      ControlGlyph.delete => Icons.delete_outline_rounded,
      ControlGlyph.back => Icons.arrow_back_rounded,
      ControlGlyph.share => Icons.ios_share_rounded,
      ControlGlyph.download => Icons.file_download_outlined,
      ControlGlyph.more => Icons.more_horiz_rounded,
      ControlGlyph.timer => Icons.timer_outlined,
      ControlGlyph.goal => Icons.track_changes_rounded,
      ControlGlyph.reminder => Icons.notifications_none_rounded,
      ControlGlyph.streak => Icons.local_fire_department_outlined,
      ControlGlyph.chart => Icons.bar_chart_rounded,
      ControlGlyph.pause => Icons.pause_rounded,
      ControlGlyph.play => Icons.play_arrow_rounded,
      ControlGlyph.notes => Icons.description_outlined,
      ControlGlyph.calendar => Icons.calendar_today_outlined,
      ControlGlyph.trophy => Icons.emoji_events_outlined,
    },
    color: color ?? Theme.of(context).colorScheme.onSurface,
    size: size * UiDensity.of(context), plain: true,
  );
}

ControlGlyph? controlGlyphForIcon(IconData icon) => switch (icon) {
  Icons.rotate_right_rounded => ControlGlyph.rotate,
  Icons.delete_outline_rounded => ControlGlyph.delete,
  _ => null,
};
