import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/annotation_label.dart';

void main() {
  const mark = <String, dynamic>{
    'tool': 'text',
    'text': 'مریض کے لیے ہدایات  •  Ward 3',
    'color': 0xff594090,
    'viewWidth': 320.0,
    'viewHeight': 460.0,
    'points': [
      [.98, .99],
    ],
  };
  testWidgets('international text remains in view and scales with the page', (
    tester,
  ) async {
    final small = AnnotationLabel.layout(mark, const Size(320, 460));
    final large = AnnotationLabel.layout(mark, const Size(640, 920));
    try {
      expect(small.painter.textDirection, TextDirection.rtl);
      expect(small.bounds.right, lessThanOrEqualTo(320.0));
      expect(small.bounds.bottom, lessThanOrEqualTo(460.0));
      expect(small.bounds.left, greaterThan(0.0));
      expect(large.bounds.width, closeTo(small.bounds.width * 2, 2));
      expect(large.bounds.height, closeTo(small.bounds.height * 2, 5));
    } finally {
      small.dispose();
      large.dispose();
    }
    final output = await tester.runAsync(() => AnnotationLabel.forExport(mark));
    expect(output!['text'], mark['text']);
    final bytes = output['appearance'] as Uint8List;
    expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    expect(
      (output['labelBounds'] as List).cast<double>(),
      everyElement(inInclusiveRange(0.0, 1.0)),
    );
    expect(mark.containsKey('appearance'), isFalse);
  });
  test('other marks remain vector annotations', () async {
    final line = {'tool': 'line', 'stroke': 2};
    expect(await AnnotationLabel.forExport(line), same(line));
  });
}
