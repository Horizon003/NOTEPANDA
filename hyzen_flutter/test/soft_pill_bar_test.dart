import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/widgets/soft_pill_bar.dart';

const _labels = ['Home', 'Study', 'Office Workspace', 'Shop', 'Downloads'];

Finder _item(int index) => find.byKey(ValueKey('pill-$index'));

Future<void> _pumpBar(
  WidgetTester tester, {
  int selected = 0,
  bool expanding = true,
  bool showAllLabels = false,
  bool reducedMotion = false,
  int disabled = -1,
  double width = 400,
  ValueChanged<int>? onSelected,
}) => tester.pumpWidget(
  MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reducedMotion),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: SoftPillBar(
              expandSelected: expanding,
              showAllLabels: showAllLabels,
              selectedIndex: selected,
              items: [
                for (var i = 0; i < _labels.length; i++)
                  SoftPillItem(
                    key: ValueKey('pill-$i'),
                    label: _labels[i],
                    shortLabel: i == 2 ? 'Office' : null,
                    icon: const Icon(Icons.description_outlined, size: 24),
                    onTap: i == disabled ? null : () => onSelected?.call(i),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  for (final showAll in [false, true]) {
    testWidgets('legacy fixed slots retain labels mode=$showAll', (
      tester,
    ) async {
      for (final selected in [0, 4]) {
        await _pumpBar(
          tester,
          selected: selected,
          expanding: false,
          showAllLabels: showAll,
        );
        await tester.pumpAndSettle();
        final width = tester.getSize(_item(0)).width;
        for (var i = 0; i < _labels.length; i++) {
          expect(tester.getSize(_item(i)).width, closeTo(width, .001));
          expect(tester.getSize(_item(i)).height, greaterThanOrEqualTo(48));
          expect(find.byTooltip(_labels[i]), findsOneWidget);
          final labelOpacity = tester.widget<AnimatedOpacity>(
            find.descendant(
              of: _item(i),
              matching: find.byType(AnimatedOpacity),
            ),
          );
          expect(labelOpacity.opacity, showAll || i == selected ? 1 : 0);
        }
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('disabled destination has a label but no activation action', (
    tester,
  ) async {
    final selections = <int>[];
    await _pumpBar(tester, disabled: 2, onSelected: selections.add);
    await tester.pumpAndSettle();

    final data = tester.getSemantics(_item(2)).getSemanticsData();
    expect(data.label, 'Office Workspace');
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.hasEnabledState, isTrue);
    expect(data.flagsCollection.isEnabled, isFalse);
    expect(data.hasAction(ui.SemanticsAction.tap), isFalse);
    await tester.tap(_item(2));
    await tester.pumpAndSettle();
    expect(selections, isEmpty);

    await tester.tap(_item(1));
    expect(selections, [1]);
    expect(tester.takeException(), isNull);
  });

  for (final selected in [-1, 99]) {
    testWidgets('invalid selection $selected leaves all destinations compact', (
      tester,
    ) async {
      await _pumpBar(tester, selected: selected);
      await tester.pumpAndSettle();
      for (var i = 0; i < _labels.length; i++) {
        expect(tester.getSize(_item(i)).width, 48);
        expect(
          tester
              .getSemantics(_item(i))
              .getSemanticsData()
              .flagsCollection
              .isSelected,
          isFalse,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'enabling reduced motion finishes an active expansion and keeps focus',
    (tester) async {
      await _pumpBar(tester);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(_item(0))
            .getSemanticsData()
            .flagsCollection
            .isFocused,
        isTrue,
      );
      final expandedWidth = tester.getSize(_item(0)).width;

      await _pumpBar(tester, selected: 4);
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getSize(_item(0)).width, greaterThan(48));
      expect(tester.getSize(_item(4)).width, lessThan(expandedWidth));

      await _pumpBar(tester, selected: 4, reducedMotion: true);
      await tester.pump();
      expect(tester.getSize(_item(0)).width, 48);
      expect(tester.getSize(_item(4)).width, closeTo(expandedWidth, .001));
      expect(
        tester
            .getSemantics(_item(0))
            .getSemanticsData()
            .flagsCollection
            .isFocused,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'constrained safe-area fallback keeps targets usable by scrolling',
    (tester) async {
      final selections = <int>[];
      await _pumpBar(tester, width: 240, onSelected: selections.add);
      await tester.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      for (var i = 0; i < _labels.length; i++) {
        final size = tester.getSize(_item(i));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(-200, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(_item(4));
      expect(selections, [4]);
      expect(tester.takeException(), isNull);
    },
  );
}
