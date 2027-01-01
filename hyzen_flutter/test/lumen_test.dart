import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/core/theme/lumen.dart';
import 'package:hyzen_pharmd/core/theme/tokens.dart';

void main() {
  for (final theme in [AppTheme.light(), AppTheme.dark()]) {
    testWidgets('Lumen range and type scale in ${theme.brightness}', (
      tester,
    ) async {
      final t = theme.textTheme;
      expect(
        {
          for (final text in [
            t.displayLarge,
            t.displayMedium,
            t.displaySmall,
            t.headlineLarge,
            t.headlineMedium,
            t.headlineSmall,
            t.titleLarge,
            t.titleMedium,
            t.titleSmall,
            t.bodyLarge,
            t.bodyMedium,
            t.bodySmall,
            t.labelLarge,
            t.labelMedium,
            t.labelSmall,
          ])
            text!.fontSize,
        },
        {14, 16, 20, 28},
      );
      expect(theme.sliderTheme.trackHeight, 7);
      expect(theme.sliderTheme.activeTrackColor, HColors.notebookYellow);
      expect(theme.sliderTheme.thumbShape, isA<LumenThumb>());
      expect(
        theme.sliderTheme.thumbShape!.getPreferredSize(true, true),
        const Size(44, 32),
      );
      var value = 0.5;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 100,
                child: StatefulBuilder(
                  builder: (context, change) => Slider(
                    divisions: 10,
                    value: value,
                    onChanged: (v) => change(() => value = v),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final slider = find.byType(Slider);
      expect(tester.getSize(slider).height, greaterThanOrEqualTo(48));
      await tester.drag(slider, const Offset(100, 0));
      await tester.pumpAndSettle();
      expect(value, 1);
      await tester.tapAt(tester.getTopLeft(slider) + const Offset(4, 24));
      await tester.pumpAndSettle();
      expect(value, 0);
    });
  }
}
