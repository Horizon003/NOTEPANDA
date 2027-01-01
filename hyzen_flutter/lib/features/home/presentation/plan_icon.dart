import 'package:flutter/material.dart';
import '../../../core/theme/lumen.dart';
import '../../../core/theme/tokens.dart';

/// Two hand-drawn marks share the same 40-unit canvas and round stroke.
class PlanIcon extends StatelessWidget {
  const PlanIcon({super.key, required this.library});
  final bool library;
  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    padding: const EdgeInsets.all(4),
    decoration: glassLayer(HColors.background, 16),
    child: CustomPaint(painter: _PlanMark(library)),
  );
}

class _PlanMark extends CustomPainter {
  const _PlanMark(this.library);
  final bool library;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);
    final pen = Paint()
      ..color = HColors.ink
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void shape(Path p, Color c) {
      canvas.drawPath(p, Paint()..color = c);
      canvas.drawPath(p, pen);
    }

    if (library) {
      for (final flip in [false, true]) {
        canvas.save();
        if (flip) {
          canvas.translate(40, 0);
          canvas.scale(-1, 1);
        }
        shape(
          Path()
            ..moveTo(20, 33)
            ..quadraticBezierTo(13, 29, 3, 31)
            ..lineTo(3, 11)
            ..lineTo(20, 12)
            ..close(),
          HColors.notebookYellow,
        );
        shape(
          Path()
            ..moveTo(20, 31)
            ..quadraticBezierTo(14, 26, 6, 27)
            ..lineTo(6, 7)
            ..quadraticBezierTo(14, 6, 20, 11)
            ..close(),
          Colors.white,
        );
        canvas.drawLine(const Offset(10, 14), const Offset(16, 16), pen);
        canvas.drawLine(const Offset(10, 19), const Offset(14, 20), pen);
        canvas.restore();
      }
      shape(
        Path()
          ..moveTo(25, 8)
          ..lineTo(25, 20)
          ..lineTo(28, 17)
          ..lineTo(31, 19)
          ..lineTo(31, 7)
          ..close(),
        HColors.notebookYellow,
      );
    } else {
      shape(
        Path()
          ..moveTo(4, 28)
          ..lineTo(4, 10)
          ..quadraticBezierTo(4, 7, 7, 7)
          ..lineTo(15, 7)
          ..lineTo(19, 11)
          ..lineTo(32, 11)
          ..lineTo(32, 28)
          ..close(),
        HColors.notebookYellow,
      );
      shape(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(10, 5, 19, 22),
            const Radius.circular(3),
          ),
        ),
        Colors.white,
      );
      canvas.drawLine(const Offset(14, 10), const Offset(24, 10), pen);
      canvas.drawLine(const Offset(14, 14), const Offset(20, 14), pen);
      shape(
        Path()
          ..moveTo(4, 17)
          ..lineTo(35, 17)
          ..lineTo(32, 32)
          ..lineTo(7, 32)
          ..close(),
        HColors.notebookYellow,
      );
      shape(
        Path()
          ..moveTo(19, 33)
          ..lineTo(20, 28)
          ..lineTo(33, 15)
          ..lineTo(37, 19)
          ..lineTo(24, 32)
          ..close(),
        Colors.white,
      );
      canvas.drawLine(const Offset(30, 18), const Offset(34, 22), pen);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlanMark old) => library != old.library;
}
