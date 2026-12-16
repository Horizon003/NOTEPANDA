import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'display_preferences.dart';

/// Equal-cell generated artwork; one cached sheet, no per-icon file decoding.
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
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size * UiDensity.of(context),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: -(glyph.index % 4) * size * UiDensity.of(context),
            top: -(glyph.index ~/ 4) * size * UiDensity.of(context),
            width: size * 4 * UiDensity.of(context),
            height: size * 4 * UiDensity.of(context),
            child: Image.asset(
              'assets/reference/workspace-icons.png',
              fit: BoxFit.fill,
              cacheWidth: 1024,
            ),
          ),
        ],
      ),
    ),
  );
}

WorkspaceGlyph? glyphForIcon(IconData icon) {
  if (icon == Iconsax.document_1_copy) {
    return WorkspaceGlyph.pdf;
  }
  if ([Iconsax.note_text_copy, Iconsax.document_text_copy].contains(icon)) {
    return WorkspaceGlyph.word;
  }
  if (icon == Iconsax.monitor_copy) {
    return WorkspaceGlyph.slides;
  }
  if ([Iconsax.book_1_copy, Iconsax.book_1_copy].contains(icon)) {
    return WorkspaceGlyph.books;
  }
  if (icon == Iconsax.task_square_copy) {
    return WorkspaceGlyph.mcqs;
  }
  if (icon == Iconsax.teacher_copy) {
    return WorkspaceGlyph.papers;
  }
  return null;
}

/// Equal-cell generated artwork; one cached sheet, no per-icon file decoding.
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
  Widget build(BuildContext context) => Icon(
    switch (glyph) {
      ControlGlyph.rotate => Iconsax.rotate_right_copy,
      ControlGlyph.delete => Iconsax.trash_copy,
      ControlGlyph.back => Iconsax.arrow_left_2_copy,
      ControlGlyph.share => Iconsax.share_copy,
      ControlGlyph.download => Iconsax.document_download_copy,
      ControlGlyph.more => Iconsax.more_copy,
      ControlGlyph.timer => Iconsax.timer_1_copy,
      ControlGlyph.goal => Iconsax.flag_copy,
      ControlGlyph.reminder => Iconsax.notification_copy,
      ControlGlyph.streak => Iconsax.flash_copy,
      ControlGlyph.chart => Iconsax.chart_2_copy,
      ControlGlyph.pause => Iconsax.pause_copy,
      ControlGlyph.play => Iconsax.play_copy,
      ControlGlyph.notes => Iconsax.note_text_copy,
      ControlGlyph.calendar => Iconsax.calendar_1_copy,
      ControlGlyph.trophy => Iconsax.cup_copy,
    },
    color: color,
    size: size * UiDensity.of(context),
  );
}

ControlGlyph? controlGlyphForIcon(IconData icon) => switch (icon) {
  Iconsax.rotate_right_copy => ControlGlyph.rotate,
  Iconsax.trash_copy => ControlGlyph.delete,
  _ => null,
};
