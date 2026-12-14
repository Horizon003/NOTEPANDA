import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/widgets/branch_motion.dart';
import 'package:hyzen_pharmd/core/widgets/glass_glyph.dart';
import 'package:hyzen_pharmd/core/widgets/panda_icon.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets('rapid tab changes preserve branch keys and text reduced=$reduced', (tester) async {
      var index = 0;
      final first = GlobalKey<NavigatorState>();
      final second = GlobalKey<NavigatorState>();
      final branches = [for (final key in [first, second]) Navigator(key: key,
        onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const Scaffold(body: TextField())))];
      late StateSetter update;
      await tester.pumpWidget(MaterialApp(home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: StatefulBuilder(builder: (_, setState) { update = setState;
          return HBranchMotion(index: index, children: branches); }),
      )));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Saved draft');
      for (final next in [1, 0, 1, 0]) {
        update(() => index = next);
        await tester.pump(const Duration(milliseconds: 35));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(find.text('Saved draft'), findsOneWidget);
      expect(first.currentState, isNotNull);
      expect(second.currentState, isNotNull);
    });
  }
  testWidgets('glass badges work in high contrast and dark mode', (tester) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(MaterialApp(theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: const MediaQuery(data: MediaQueryData(highContrast: true),
          child: Scaffold(body: Center(child: HGlassGlyph(mark: PandaMark.pdf,
            size: 42, color: Color(0xFFBC5359)))))));
      expect(tester.getSize(find.byType(HGlassGlyph)), const Size(42, 42));
      expect(tester.takeException(), isNull);
    }
  });
}
