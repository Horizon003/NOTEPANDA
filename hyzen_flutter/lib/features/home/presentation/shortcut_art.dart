import 'package:flutter/material.dart';
import '../../../core/theme/tokens.dart';

/// Small layered illustrations drawn in logical units for both display themes.
class ShortcutArt extends CustomPainter {
  const ShortcutArt(this.id);
  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    const gold = HColors.pandaYellow;
    const ink = HColors.pandaCharcoal;
    const paper = Color(0xfffff9e9);
    const steel = Color(0xff8a8d93);

    void plate(double x, double y, double w, double h, Color base, [double radius = 4]) {
      final bounds = Rect.fromLTWH(x, y, w, h);
      final shape = RRect.fromRectAndRadius(bounds, Radius.circular(radius));
      final edge = Color.lerp(base, Colors.black, .29)!;
      canvas.drawRRect(shape.shift(const Offset(0, 2)), Paint()..color = edge);
      canvas.drawRRect(shape, Paint()..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(base, Colors.white, .55)!, base,
          Color.lerp(base, edge, .45)!],
      ).createShader(bounds));
      canvas.drawRRect(shape, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6
        ..color = Colors.white38);
    }

    void line(double x, double y, double u, double v, Color color, [double width = 2]) {
      canvas.drawLine(Offset(x, y), Offset(u, v), Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = color);
    }

    canvas.drawOval(const Rect.fromLTWH(9, 53, 48, 6),
        Paint()..color = Colors.black26
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    switch (id) {
      case 'books':
        for (var i = 0; i < 3; i++) {
          final x = 6.0 + i * 17;
          final y = 7.0 + i * 4;
          plate(x, y, 16, 48 - i * 4.0, [ink, gold, paper][i]);
          plate(x + 3, y, 12, 2, paper, 1);
          for (final h in [y + 10, 48.0]) {
            line(x + 2, h, x + 13, h, i == 1 ? ink : gold);
          }
        }
      case 'scan':
        plate(7, 30, 50, 23, ink, 7);
        plate(10, 27, 44, 17, steel);
        plate(16, 28, 32, 14, paper);
        line(20, 35, 41, 35, gold, 3);
        line(27, 50, 37, 50, gold, 3);
        canvas.translate(11, 6);
        canvas.skew(.18, 0);
        plate(0, 0, 41, 17, gold);
        plate(3, 4, 35, 12, ink);
      case 'notes':
        canvas.translate(15, 3);
        canvas.rotate(.15);
        plate(1, 5, 40, 46, ink);
        plate(1, 3, 39, 46, paper);
        plate(0, 0, 40, 46, gold);
        plate(11, 8, 22, 10, paper, 2);
        line(15, 13, 28, 13, steel);
        for (double y = 6; y <= 42; y += 7) {
          line(-4, y, 4, y, ink, 4);
          line(-3, y - 1, 3, y - 1, steel, 1);
        }
      case 'mcqs':
      case 'papers':
        plate(10, 7, 41, 48, id == 'mcqs' ? gold : steel);
        plate(13, 8, 35, 43, paper);
        if (id == 'mcqs') plate(21, 3, 19, 9, ink);
        for (double y = 18; y < 47; y += 11) {
          line(18, y, 20, y + 2, ink);
          line(20, y + 2, 24, y - 3, ink);
          line(29, y, 41, y, steel);
        }
        if (id == 'papers') {
          canvas.translate(54, 20);
          canvas.rotate(.6);
          line(4, 27, 4, 35, ink, 3);
          plate(0, 0, 8, 29, gold);
          plate(0, 0, 8, 6, ink);
        }
      case 'pdf':
        plate(11, 5, 39, 49, paper);
        plate(7, 19, 37, 18, gold);
        final text = TextPainter(
          text: const TextSpan(text: 'PDF', style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w900, color: ink)),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(canvas, Offset(25 - text.width / 2, 28 - text.height / 2));
        text.dispose();
        line(36, 55, 53, 38, ink, 7);
        canvas.drawArc(const Rect.fromLTWH(44, 28, 16, 16), -.2, 5, false,
          Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 5);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShortcutArt oldDelegate) => id != oldDelegate.id;
}
