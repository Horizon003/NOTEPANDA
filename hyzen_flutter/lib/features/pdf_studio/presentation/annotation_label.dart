import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The editing view, hit target and PDF appearance use the same shaped text.
/// The PDF also receives the original Unicode string as FreeText contents.
class AnnotationLabel {
  AnnotationLabel._(this.painter, this.bounds);

  final TextPainter painter;
  final Rect bounds;

  static AnnotationLabel layout(Map<String, dynamic> mark, Size page) {
    final point = (mark['points'] as List).first as List;
    final anchor = Offset(
      (point[0] as num) * page.width,
      (point[1] as num) * page.height,
    );
    final signature = mark['tool'] == 'signature';
    final text = mark['text'] as String? ?? '';
    final rtl = RegExp(
      r'^[^\p{Letter}]*[\u0590-\u08ff]',
      unicode: true,
    ).hasMatch(text);
    final designWidth = (mark['viewWidth'] as num?)?.toDouble() ?? 350;
    final fontSize =
        (signature ? 24.0 : 14.0) * page.width / math.max(1, designWidth);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Color(mark['color'] as int? ?? 0xff6d35d4),
          fontSize: fontSize,
          fontStyle: signature ? FontStyle.italic : FontStyle.normal,
          height: 1.24,
        ),
      ),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    );
    final padding = fontSize * .14;
    final available = math.max(page.width * .40, page.width - anchor.dx);
    painter.layout(maxWidth: math.max(1.0, available - 2 * padding));
    final width = math.min(page.width, painter.width + 2 * padding);
    final height = math.min(page.height, painter.height + 2 * padding);
    final left = anchor.dx.clamp(0.0, page.width - width);
    final top = anchor.dy.clamp(0.0, page.height - height);
    return AnnotationLabel._(painter, Rect.fromLTWH(left, top, width, height));
  }

  void paint(Canvas canvas) {
    final offset = math.max(0.0, (bounds.width - painter.width) / 2);
    painter.paint(canvas, bounds.topLeft + Offset(offset, offset));
  }

  void dispose() => painter.dispose();

  /// Only the annotation's transparent appearance is rasterized. The page,
  /// original text, other marks and editable FreeText are separate PDF objects.
  static Future<Map<String, dynamic>> forExport(
    Map<String, dynamic> mark, {
    bool flatten = false,
  }) async {
    if (mark['tool'] != 'text' &&
        mark['tool'] != 'signature' &&
        !(flatten && mark['tool'] == 'note')) {
      return mark;
    }
    final w = (mark['viewWidth'] as num?)?.toDouble() ?? 350.0;
    final h = (mark['viewHeight'] as num?)?.toDouble() ?? 495.0;
    final label = layout(mark, Size(w, h));
    final r = label.bounds;
    final scale = math.min(4.0, 2048 / math.max(r.width, r.height));
    final recording = ui.PictureRecorder();
    final canvas = Canvas(recording)
      ..scale(scale)
      ..translate(-r.left, -r.top);
    label.paint(canvas);
    label.dispose();
    final picture = recording.endRecording();
    try {
      final image = await picture.toImage(
        (r.width * scale).ceil().clamp(1, 2048),
        (r.height * scale).ceil().clamp(1, 2048),
      );
      try {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        if (png == null) {
          throw const FormatException('Could not draw this annotation.');
        }
        return {
          ...mark,
          'appearance': png.buffer.asUint8List(
            png.offsetInBytes,
            png.lengthInBytes,
          ),
          'labelBounds': [r.left / w, r.top / h, r.right / w, r.bottom / h],
        };
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}
