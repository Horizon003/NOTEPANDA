import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Note Panda line art. All marks share a 24-unit grid and rounded 1.85-unit pen.
/// The containing button supplies its accessible name.
enum PandaMark {
  notebook,
  books,
  home,
  study,
  workspace,
  shop,
  downloads,
  tools,
  files,
  plus,
  scan,
  word,
  slides,
  split,
  merge,
  organize,
  reorder,
  annotate,
  highlight,
  addText,
  compress,
  rotate,
  extract,
  trash,
  crop,
  protect,
  images,
  import,
  ocr,
  toImages,
  move,
  resize,
  text,
  shape,
  layers,
  format,
  undo,
  redo,
  export,
  close,
  back,
  layout,
  more,
  table,
  chart,
  play,
  fit,
  duplicate,
  save,
  search,
  line,
  link,
  design,
  pen,
  arrow,
  check,
  zoomIn,
  zoomOut,
  align,
  style,
  filters,
  signature,
  select,
  rectangle,
  circle,
  underline,
  strike,
  note,
}

class PandaIcon extends StatelessWidget {
  const PandaIcon(this.mark, {super.key, this.size = 24, this.color, this.filled = false});
  final bool filled;
  final PandaMark mark;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: filled ? Icon(
      switch (mark) {
        PandaMark.home => Icons.home_rounded,
        PandaMark.study => Icons.menu_book_rounded,
        PandaMark.workspace => Icons.folder_rounded,
        PandaMark.shop => Icons.shopping_bag_rounded,
        PandaMark.downloads => Icons.download_rounded,
        _ => Icons.circle,
      },
      size: size,
      color: color,
    ) : switch (mark) {
      PandaMark.home => Icon(Iconsax.home_2_copy, size: size, color: color),
      PandaMark.study => Icon(Iconsax.book_1_copy, size: size, color: color),
      PandaMark.workspace => Icon(
        Iconsax.folder_2_copy,
        size: size,
        color: color,
      ),
      PandaMark.shop => Icon(Iconsax.bag_2_copy, size: size, color: color),
      PandaMark.downloads => Icon(
        Iconsax.document_download_copy,
        size: size,
        color: color,
      ),
      PandaMark.tools => Icon(Iconsax.setting_4_copy, size: size, color: color),
      PandaMark.files => Icon(Iconsax.folder_copy, size: size, color: color),
      _ => CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
          mark,
          color ??
              IconTheme.of(context).color ??
              Theme.of(context).colorScheme.onSurface,
        ),
      ),
    },
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.mark, this.color);
  final PandaMark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final wash = Paint()..color = color.withValues(alpha: color.a * .13);
    void line(double a, double b, double c, double d) =>
        canvas.drawLine(Offset(a, b), Offset(c, d), pen);
    void poly(List<double> xy, {bool fill = false}) {
      final path = Path()..moveTo(xy[0], xy[1]);
      for (var i = 2; i < xy.length; i += 2) {
        path.lineTo(xy[i], xy[i + 1]);
      }
      if (fill) canvas.drawPath(path, wash);
      canvas.drawPath(path, pen);
    }

    void box(
      double x,
      double y,
      double w,
      double h, [
      double r = 2,
      bool fill = false,
    ]) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(r),
      );
      if (fill) canvas.drawRRect(rect, wash);
      canvas.drawRRect(rect, pen);
    }

    void dot(double x, double y, [double r = 1.3]) =>
        canvas.drawCircle(Offset(x, y), r, Paint()..color = color);
    void page() {
      poly([
        14,
        2.5,
        19.5,
        8,
        19.5,
        21.5,
        4.5,
        21.5,
        4.5,
        2.5,
        14,
        2.5,
      ], fill: true);
      poly([14, 3, 14, 8, 19, 8]);
    }

    void corners() {
      poly([3, 8, 3, 4, 7, 4]);
      poly([17, 4, 21, 4, 21, 8]);
      poly([3, 16, 3, 20, 7, 20]);
      poly([17, 20, 21, 20, 21, 16]);
    }

    switch (mark) {
      case PandaMark.notebook:
        box(5, 3, 15, 18, 2.8, true);
        for (final y in [7.0, 12.0, 17.0]) {
          line(3, y, 7, y);
        }
        line(10.5, 8, 16, 8);
        line(10.5, 12, 14, 12);
      case PandaMark.books:
      case PandaMark.study:
        final leaf = Path()
          ..moveTo(12, 6)
          ..quadraticBezierTo(8, 3, 2.5, 4.5)
          ..lineTo(2.5, 18)
          ..quadraticBezierTo(8, 16.5, 12, 20)
          ..quadraticBezierTo(16, 16.5, 21.5, 18)
          ..lineTo(21.5, 4.5)
          ..quadraticBezierTo(16, 3, 12, 6)
          ..close();
        canvas.drawPath(leaf, wash);
        canvas.drawPath(leaf, pen);
        line(12, 6, 12, 19);
        if (mark == PandaMark.books) {
          poly([15.5, 5, 15.5, 11, 17.25, 9.6, 19, 11, 19, 4.5]);
        }
      case PandaMark.home:
        final roof = Path()
          ..moveTo(3, 10.5)
          ..lineTo(10.5, 3.8)
          ..quadraticBezierTo(12, 2.5, 13.5, 3.8)
          ..lineTo(21, 10.5)
          ..lineTo(21, 18)
          ..quadraticBezierTo(21, 21, 18, 21)
          ..lineTo(6, 21)
          ..quadraticBezierTo(3, 21, 3, 18)
          ..close();
        canvas.drawPath(roof, pen);
        line(9.5, 16.5, 14.5, 16.5);
      case PandaMark.workspace:
        box(2.5, 6.5, 19, 14, 3);
        canvas.drawPath(
          Path()
            ..moveTo(8, 6)
            ..lineTo(8, 5)
            ..quadraticBezierTo(8, 3, 10, 3)
            ..lineTo(14, 3)
            ..quadraticBezierTo(16, 3, 16, 5)
            ..lineTo(16, 6),
          pen,
        );
        line(3, 12, 21, 12);
        line(12, 11.5, 12, 14.5);
      case PandaMark.shop:
        box(4, 7, 16, 14, 3);
        canvas.drawArc(
          const Rect.fromLTWH(8, 2.5, 8, 9),
          math.pi,
          math.pi,
          false,
          pen,
        );
        canvas.drawArc(const Rect.fromLTWH(9, 8, 6, 6), 0, math.pi, false, pen);
      case PandaMark.downloads:
        line(12, 3, 12, 15);
        poly([7.5, 11, 12, 15.5, 16.5, 11]);
        poly([3.5, 15.5, 3.5, 20.5, 20.5, 20.5, 20.5, 15.5]);
      case PandaMark.tools:
        box(3, 3, 7, 7, 2, true);
        box(3, 14, 7, 7);
        box(14, 14, 7, 7, 2, true);
        line(17.5, 3, 17.5, 10);
        line(14, 6.5, 21, 6.5);
      case PandaMark.files:
        final folder = Path()
          ..moveTo(3, 9)
          ..lineTo(3, 6)
          ..quadraticBezierTo(3, 4, 5, 4)
          ..lineTo(9, 4)
          ..lineTo(12, 7)
          ..lineTo(19, 7)
          ..quadraticBezierTo(21, 7, 21, 9)
          ..lineTo(21, 17.5)
          ..quadraticBezierTo(21, 20, 18.5, 20)
          ..lineTo(5.5, 20)
          ..quadraticBezierTo(3, 20, 3, 17.5)
          ..close();
        canvas.drawPath(folder, wash);
        canvas.drawPath(folder, pen);
        line(3, 10.5, 21, 10.5);
      case PandaMark.plus:
        pen.strokeWidth = 2.2;
        line(4, 12, 20, 12);
        line(12, 4, 12, 20);
      case PandaMark.scan:
        corners();
        line(4, 12, 20, 12);
        line(9, 8, 15, 8);
        line(9, 16, 15, 16);
      case PandaMark.word:
        page();
        poly([8, 11, 10, 17.5, 12, 13.5, 14, 17.5, 16, 11]);
      case PandaMark.slides:
        box(3, 4, 18, 13, 2, true);
        line(12, 17, 12, 21);
        line(8, 21, 16, 21);
        line(7, 8, 12, 8);
        line(7, 12, 16, 12);
      case PandaMark.split:
      case PandaMark.merge:
        if (mark == PandaMark.merge) {
          canvas.translate(0, 24);
          canvas.scale(1, -1);
        }
        poly([5, 8, 5, 4, 9, 4]);
        poly([15, 4, 19, 4, 19, 8]);
        poly([5, 4, 12, 11, 19, 4]);
        line(12, 11, 12, 21);
      case PandaMark.organize:
        for (final x in [3.0, 13.5]) {
          for (final y in [3.0, 13.5]) {
            box(x, y, 7.5, 7.5, 1.5, x == y);
          }
        }
      case PandaMark.reorder:
        poly([3, 7, 7, 3, 11, 7]);
        line(7, 3, 7, 20);
        poly([13, 17, 17, 21, 21, 17]);
        line(17, 4, 17, 21);
      case PandaMark.annotate:
      case PandaMark.pen:
        poly([4, 16, 16, 4, 20, 8, 8, 20, 3, 21, 4, 16], fill: true);
        line(13, 7, 17, 11);
        if (mark == PandaMark.annotate) line(12, 20, 21, 20);
      case PandaMark.highlight:
        poly([8, 11, 16, 3, 21, 8, 13, 16, 8, 11], fill: true);
        poly([8, 11, 5, 16, 8, 19, 13, 16]);
        line(3, 21, 21, 21);
      case PandaMark.addText:
      case PandaMark.text:
        poly([4, 8, 4, 5, 19, 5, 19, 8]);
        line(11.5, 5, 11.5, 19);
        line(8, 19, 14, 19);
        if (mark == PandaMark.addText) {
          line(19, 13, 19, 19);
          line(16, 16, 22, 16);
        }
      case PandaMark.compress:
      case PandaMark.resize:
        line(4, 4, 10, 10);
        line(14, 14, 20, 20);
        if (mark == PandaMark.compress) {
          poly([4, 10, 10, 10, 10, 4]);
          poly([14, 20, 14, 14, 20, 14]);
        } else {
          poly([4, 10, 4, 4, 10, 4]);
          poly([14, 20, 20, 20, 20, 14]);
        }
      case PandaMark.rotate:
        canvas.drawArc(
          const Rect.fromLTWH(3, 3, 18, 18),
          -1.98,
          math.pi * 1.75,
          false,
          pen,
        );
        poly([4, 3, 4, 9, 10, 9]);
        box(9, 9, 6, 6, 1);
      case PandaMark.extract:
        poly([11, 3, 4, 3, 4, 21, 16, 21, 16, 14]);
        poly([11, 13, 21, 3, 21, 10]);
        line(21, 3, 14, 3);
      case PandaMark.trash:
        line(3, 6, 21, 6);
        poly([6, 6, 7, 21, 17, 21, 18, 6]);
        poly([9, 6, 9, 3, 15, 3, 15, 6]);
        line(10, 10, 10.5, 17);
        line(14, 10, 13.5, 17);
      case PandaMark.crop:
        poly([3, 6, 18, 6, 18, 21]);
        poly([6, 3, 6, 18, 21, 18]);
      case PandaMark.protect:
        box(5, 10, 14, 11, 2, true);
        canvas.drawArc(
          const Rect.fromLTWH(8, 3, 8, 10),
          math.pi,
          math.pi,
          false,
          pen,
        );
        line(8, 8, 8, 10);
        line(16, 8, 16, 10);
        line(12, 14, 12, 17);
      case PandaMark.images:
      case PandaMark.toImages:
        box(3, 4, 18, 16);
        dot(8, 9, 1.55);
        poly([4, 17, 9, 13, 12, 15, 16, 10, 21, 15]);
        if (mark == PandaMark.toImages) {
          line(7, 22.5, 17, 22.5);
        }
      case PandaMark.import:
      case PandaMark.export:
        poly([7, 10, 4, 10, 4, 21, 20, 21, 20, 10, 17, 10]);
        line(12, 3, 12, 15);
        if (mark == PandaMark.export) {
          poly([8, 7, 12, 3, 16, 7]);
        } else {
          poly([8, 11, 12, 15, 16, 11]);
        }
      case PandaMark.ocr:
        corners();
        poly([8, 8, 16, 8]);
        line(12, 8, 12, 16);
        line(10, 16, 14, 16);
      case PandaMark.move:
        line(12, 2.5, 12, 21.5);
        line(2.5, 12, 21.5, 12);
        poly([9, 5.5, 12, 2.5, 15, 5.5]);
        poly([9, 18.5, 12, 21.5, 15, 18.5]);
        poly([5.5, 9, 2.5, 12, 5.5, 15]);
        poly([18.5, 9, 21.5, 12, 18.5, 15]);
      case PandaMark.shape:
        box(3, 3, 11, 11, 2);
        canvas.drawCircle(const Offset(15.5, 15.5), 5.8, pen);
      case PandaMark.layers:
        poly([2, 8, 12, 3, 22, 8, 12, 13, 2, 8], fill: true);
        poly([3, 12.5, 12, 17, 21, 12.5]);
        poly([3, 17, 12, 21.5, 21, 17]);
      case PandaMark.format:
        poly([3, 20, 10, 4, 17, 20]);
        line(5.5, 14, 14.5, 14);
        line(16, 6, 21, 6);
        line(18, 10, 21, 10);
      case PandaMark.undo:
      case PandaMark.redo:
        if (mark == PandaMark.redo) {
          canvas.translate(24, 0);
          canvas.scale(-1, 1);
        }
        poly([9, 4, 3.5, 9.5, 9, 15]);
        canvas.drawPath(
          Path()
            ..moveTo(4, 9.5)
            ..lineTo(14, 9.5)
            ..quadraticBezierTo(21, 9.5, 21, 17)
            ..lineTo(21, 19),
          pen,
        );
      case PandaMark.close:
        line(5.5, 5.5, 18.5, 18.5);
        line(5.5, 18.5, 18.5, 5.5);
      case PandaMark.back:
        poly([11, 5, 4, 12, 11, 19]);
        line(4, 12, 21, 12);
      case PandaMark.layout:
        box(3, 4, 18, 16);
        line(3, 9, 21, 9);
        line(10, 9, 10, 20);
      case PandaMark.filters:
        for (final (y, x) in const [(5.0, 8.0), (12.0, 16.0), (19.0, 10.0)]) {
          line(3, y, x - 2.5, y);
          line(x + 2.5, y, 21, y);
          canvas.drawCircle(Offset(x, y), 2.3, pen);
        }
      case PandaMark.signature:
        canvas.drawPath(
          Path()
            ..moveTo(3, 15.5)
            ..cubicTo(8, 12, 14, 2, 10, 3)
            ..cubicTo(5, 4, 4.5, 20, 11, 14)
            ..quadraticBezierTo(15, 9, 14, 13)
            ..cubicTo(14, 16, 19, 11, 21, 13),
          pen,
        );
        line(4, 20, 20, 20);
      case PandaMark.select:
        poly([4, 3, 20, 10, 13, 12.5, 10, 20, 4, 3], fill: true);
        line(14, 14, 20, 20);
      case PandaMark.rectangle:
        box(3, 5, 18, 14, 2);
      case PandaMark.circle:
        canvas.drawCircle(const Offset(12, 12), 8.5, pen);
      case PandaMark.underline:
        canvas.drawPath(
          Path()
            ..moveTo(6, 3)
            ..lineTo(6, 10)
            ..cubicTo(6, 18, 18, 18, 18, 10)
            ..lineTo(18, 3),
          pen,
        );
        line(4.5, 20.5, 19.5, 20.5);
      case PandaMark.strike:
        canvas.drawPath(
          Path()
            ..moveTo(17.5, 6)
            ..cubicTo(16, 2.5, 7, 2, 7, 7)
            ..quadraticBezierTo(7, 9, 10, 10),
          pen,
        );
        canvas.drawPath(
          Path()
            ..moveTo(14, 14)
            ..cubicTo(22, 17, 12, 24, 6, 18),
          pen,
        );
        line(3, 12, 21, 12);
      case PandaMark.note:
        poly([
          3.5,
          4,
          20.5,
          4,
          20.5,
          16,
          12,
          16,
          6,
          21,
          6,
          16,
          3.5,
          16,
          3.5,
          4,
        ], fill: true);
        line(8, 8.5, 16, 8.5);
        line(8, 12, 13, 12);
      case PandaMark.more:
        for (final x in [5.0, 12.0, 19.0]) {
          dot(x, 12, 1.65);
        }
      case PandaMark.table:
        box(3, 4, 18, 16);
        line(9, 4, 9, 20);
        line(15, 4, 15, 20);
        line(3, 9, 21, 9);
        line(3, 14.5, 21, 14.5);
      case PandaMark.chart:
        line(3, 21, 21, 21);
        pen.strokeWidth = 3.5;
        line(6, 16, 6, 12);
        line(12, 16, 12, 5);
        line(18, 16, 18, 9);
      case PandaMark.play:
        poly([7, 4, 20, 12, 7, 20, 7, 4], fill: true);
      case PandaMark.fit:
        corners();
        box(8, 8, 8, 8, 1);
      case PandaMark.duplicate:
        box(8, 8, 13, 13);
        poly([4, 16, 3, 16, 3, 3, 16, 3, 16, 4]);
      case PandaMark.save:
        box(3, 3, 18, 18, 3);
        poly([8, 3, 8, 9, 16, 9, 16, 3]);
        poly([7, 21, 7, 14, 17, 14, 17, 21]);
      case PandaMark.search:
      case PandaMark.zoomIn:
      case PandaMark.zoomOut:
        canvas.drawCircle(const Offset(10.5, 10.5), 7.5, pen);
        line(16, 16, 21, 21);
        if (mark != PandaMark.search) line(7.5, 10.5, 13.5, 10.5);
        if (mark == PandaMark.zoomIn) line(10.5, 7.5, 10.5, 13.5);
      case PandaMark.line:
      case PandaMark.arrow:
        line(4, 20, 20, 4);
        if (mark == PandaMark.arrow) poly([11, 4, 20, 4, 20, 13]);
      case PandaMark.link:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        canvas.drawArc(
          const Rect.fromLTWH(-11, -4, 8, 8),
          math.pi / 2,
          math.pi,
          false,
          pen,
        );
        canvas.drawArc(
          const Rect.fromLTWH(3, -4, 8, 8),
          -math.pi / 2,
          math.pi,
          false,
          pen,
        );
        for (final y in [-4.0, 4.0]) {
          line(-7, y, -2, y);
          line(2, y, 7, y);
        }
        line(-5, 0, 5, 0);
        canvas.restore();
      case PandaMark.design:
        box(3, 3, 7, 18, 2, true);
        poly([10, 9, 16, 3, 21, 8, 10, 19]);
        poly([17, 14, 21, 14, 21, 21, 8, 21]);
        dot(6.5, 17);
      case PandaMark.check:
        poly([4, 12, 9, 17, 20, 6]);
      case PandaMark.align:
        line(3, 5, 21, 5);
        line(3, 10, 15, 10);
        line(3, 15, 21, 15);
        line(3, 20, 12, 20);
      case PandaMark.style:
        line(5, 4, 5, 20);
        line(15, 4, 15, 20);
        line(5, 12, 15, 12);
        line(19, 15, 19, 20);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.mark != mark || oldDelegate.color != color;
}
