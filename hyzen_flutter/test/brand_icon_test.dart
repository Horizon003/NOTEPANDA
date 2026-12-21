import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/config/brand.dart';
import 'package:hyzen_pharmd/core/widgets/common.dart';

class _BrokenLogo extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == Brand.logoAsset) return ByteData(8);
    return rootBundle.load(key);
  }
}

void main() {
  testWidgets('Unreadable splash logo keeps its size and accessible name', (
    tester,
  ) async {
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _BrokenLogo(),
        child: const MaterialApp(
          home: Center(child: HyzenBrandIcon(size: 110)),
        ),
      ),
    );
    for (
      var i = 0;
      i < 30 && find.byIcon(Icons.menu_book_rounded).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.bySemanticsLabel(Brand.appName), findsOneWidget);
    expect(tester.getSize(find.byType(HyzenBrandIcon)), const Size.square(110));
  });
}
