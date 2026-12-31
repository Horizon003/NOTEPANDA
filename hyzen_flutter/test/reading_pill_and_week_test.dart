import 'dart:ui' show DisplayFeature, DisplayFeatureType, DisplayFeatureState;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/features/home/presentation/home_dashboard_top.dart';
import 'package:hyzen_pharmd/features/study_progress/live_pill.dart';

void main() {
  test('Reading pill requires one centered top cutout in portrait', () {
    const media = MediaQueryData(
      size: Size(390, 844),
      viewPadding: EdgeInsets.only(top: 40),
    );
    DisplayFeature hole(double x) => DisplayFeature(
      bounds: Rect.fromLTWH(x, 0, 20, 32),
      type: DisplayFeatureType.cutout,
      state: DisplayFeatureState.unknown,
    );
    expect(supportsReadingPill(media), isFalse);
    expect(
      supportsReadingPill(media.copyWith(displayFeatures: [hole(30)])),
      isFalse,
    );
    expect(
      supportsReadingPill(
        media.copyWith(displayFeatures: [hole(185), hole(15)]),
      ),
      isFalse,
    );
    expect(
      supportsReadingPill(
        media.copyWith(
          size: const Size(844, 390),
          displayFeatures: [hole(412)],
        ),
      ),
      isFalse,
    );
    expect(
      supportsReadingPill(media.copyWith(displayFeatures: [hole(185)])),
      isTrue,
    );
  });
  testWidgets('Week follows the finger before release', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudyWeekRibbon(now: DateTime(2026, 11, 18), days: const {}),
        ),
      ),
    );
    final today = find.text('18');
    final start = tester.getCenter(today);
    final finger = await tester.startGesture(start);
    await finger.moveBy(const Offset(-40, 0));
    await tester.pump();
    await finger.moveBy(const Offset(-70, 0));
    await tester.pump();
    expect(tester.getCenter(today).dx, lessThan(start.dx - 50));
    await finger.up();
    await tester.pumpAndSettle();
  });
}
