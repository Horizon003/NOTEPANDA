import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/core/widgets/display_preferences.dart';
import 'package:hyzen_pharmd/core/widgets/main_dock.dart';
import 'package:hyzen_pharmd/core/widgets/panda_icon.dart';
import 'package:hyzen_pharmd/core/widgets/soft_pill_bar.dart';
import 'package:hyzen_pharmd/features/content/data/content_providers.dart';

final _shopVisible = StateProvider<bool>((ref) => true);

Finder _tab(DockDestination destination) =>
    find.byKey(ValueKey('dock-${destination.name}'));

Future<ValueNotifier<String>> _pumpDock(
  WidgetTester tester, {
  double width = 320,
  double scale = 1,
  double density = 1,
  String path = '/home',
  bool shop = true,
  bool reducedMotion = false,
  bool dark = false,
  TextDirection direction = TextDirection.ltr,
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets viewInsets = EdgeInsets.zero,
  ValueChanged<DockDestination>? onSelected,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final route = ValueNotifier(path);
  addTearDown(route.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        _shopVisible.overrideWith((ref) => shop),
        sectionEnabledProvider(
          'shop',
        ).overrideWith((ref) => ref.watch(_shopVisible)),
      ],
      child: MaterialApp(
        theme: dark ? ThemeData.dark(useMaterial3: true) : AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reducedMotion,
            padding: padding,
            viewPadding: padding,
            viewInsets: viewInsets,
          ),
          child: Directionality(
            textDirection: direction,
            child: UiDensity(factor: density, child: child!),
          ),
        ),
        home: ValueListenableBuilder<String>(
          valueListenable: route,
          builder: (context, value, _) => Scaffold(
            bottomNavigationBar: MainDock(
              path: value,
              onSelected: (destination) {
                route.value = destination.route;
                onSelected?.call(destination);
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return route;
}

void _expectTargets(WidgetTester tester, {bool shop = true}) {
  final dock = tester.getRect(find.byKey(const ValueKey('main-dock')));
  final rectangles = <Rect>[];
  for (final destination in DockDestination.values) {
    if (!shop && destination == DockDestination.shop) continue;
    final rect = tester.getRect(_tab(destination));
    expect(rect.width, greaterThanOrEqualTo(48 - 1e-6));
    expect(rect.height, greaterThanOrEqualTo(48 - 1e-6));
    expect(rect.left, greaterThanOrEqualTo(dock.left - 1e-6));
    expect(rect.right, lessThanOrEqualTo(dock.right + 1e-6));
    expect(rect.top, greaterThanOrEqualTo(dock.top - 1e-6));
    expect(rect.bottom, lessThanOrEqualTo(dock.bottom + 1e-6));
    final icon = tester.getRect(
      find.descendant(of: _tab(destination), matching: find.byType(PandaIcon)),
    );
    expect(icon.left, greaterThanOrEqualTo(rect.left));
    expect(icon.right, lessThanOrEqualTo(rect.right));
    for (final previous in rectangles) {
      expect(
        rect.intersect(previous).width,
        lessThanOrEqualTo(1e-6),
        reason: 'Hit targets overlap: $rect and $previous',
      );
    }
    rectangles.add(rect);
  }
  expect(tester.takeException(), isNull);
}

void _expectExpanded(
  WidgetTester tester,
  DockDestination selected, {
  bool shop = true,
}) {
  final selectedWidth = tester.getSize(_tab(selected)).width;
  final inactiveWidths = <double>[];
  for (final destination in DockDestination.values) {
    if ((!shop && destination == DockDestination.shop) ||
        destination == selected) {
      continue;
    }
    final width = tester.getSize(_tab(destination)).width;
    expect(selectedWidth, greaterThan(width + 1));
    expect(width, lessThanOrEqualTo(56));
    inactiveWidths.add(width);
  }
  for (final width in inactiveWidths) {
    expect(width, closeTo(inactiveWidths.first, 1e-6));
  }
  _expectTargets(tester, shop: shop);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('Outfit');
    for (final weight in [400, 500, 600, 700]) {
      fonts.addFont(rootBundle.load('assets/fonts/Outfit-$weight.ttf'));
    }
    await fonts.load();
  });
  for (final width in [320.0, 360.0, 390.0, 430.0, 768.0, 1024.0]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('expands at $width logical px and ${scale}x text', (
        tester,
      ) async {
        final route = await _pumpDock(tester, width: width, scale: scale);
        for (final destination in DockDestination.values) {
          await tester.tap(_tab(destination));
          expect(route.value, destination.route);
          await tester.pump();
          for (final elapsed in [16, 48, 80]) {
            await tester.pump(Duration(milliseconds: elapsed));
            _expectTargets(tester);
          }
          await tester.pumpAndSettle();
          _expectExpanded(tester, destination);
          final selectedIcon = find.descendant(
            of: _tab(destination), matching: find.byType(PandaIcon),
          );
          expect(tester.widget<PandaIcon>(selectedIcon).filled, isTrue);
          expect(IconTheme.of(tester.element(selectedIcon)).color, const Color(0xFF242421));
          final label = find.descendant(
            of: _tab(destination),
            matching: find.byType(Text),
          );
          final labels = find.descendant(
            of: find.byType(SoftPillBar),
            matching: find.byType(Text),
          );
          // Long labels may collapse only on a constrained dock with large
          // text. Never clip, shrink, or truncate the user's chosen text size.
          expect(
            tester.getSemantics(_tab(destination)).label,
            destination.label,
          );
          if (label.evaluate().isEmpty) {
            expect(scale, greaterThan(1));
            expect(width, lessThan(430));
            expect(labels, findsNothing);
          } else {
            expect(labels, findsOneWidget);
            expect(
              tester.widget<Text>(label).data,
              isIn(switch (destination) {
                DockDestination.office => ['Workspace', 'Office'],
                DockDestination.downloads => ['Downloads', 'Saved'],
                _ => [destination.label],
              }),
            );
            final richText = find.descendant(
              of: label,
              matching: find.byType(RichText),
            );
            final paragraph = tester.renderObject<RenderParagraph>(richText);
            expect(paragraph.textScaler.scale(12), 12 * scale);
            expect(paragraph.didExceedMaxLines, isFalse);
            final bounds = tester.getRect(_tab(destination));
            final textRect = tester.getRect(richText);
            expect(bounds.contains(textRect.topLeft), isTrue);
            expect(bounds.contains(textRect.bottomRight), isTrue);
          }
          expect(
            tester.getSize(find.byType(SoftPillBar)).width,
            lessThanOrEqualTo(470),
          );
        }
      });
    }
  }

  testWidgets(
    'an extra narrow dock prioritizes complete icons and accessible names',
    (tester) async {
      final route = await _pumpDock(tester, width: 280);
      for (final destination in DockDestination.values) {
        await tester.tap(_tab(destination));
        await tester.pumpAndSettle();
        expect(route.value, destination.route);
        _expectExpanded(tester, destination);
        expect(tester.getSemantics(_tab(destination)).label, destination.label);
        expect(
          find.descendant(of: _tab(destination), matching: find.byType(Text)),
          findsNothing,
        );
      }
    },
  );

  for (final direction in TextDirection.values) {
    testWidgets(
      'folded viewport exposes the initial and next target in $direction',
      (tester) async {
        final route = await _pumpDock(
          tester,
          width: 224,
          direction: direction,
          path: '/downloads',
        );
        for (final selected in [
          DockDestination.downloads,
          DockDestination.home,
        ]) {
          route.value = selected.route;
          await tester.pumpAndSettle();
          final bounds = tester.getRect(find.byType(SoftPillBar));
          final item = tester.getRect(_tab(selected));
          expect(bounds.contains(item.topLeft), isTrue);
          expect(bounds.contains(item.bottomRight), isTrue);
          expect(item.width, greaterThanOrEqualTo(48));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('density extremes and rapid retargeting retain touch targets', (
    tester,
  ) async {
    for (final density in [.9, 1.15]) {
      await _pumpDock(tester, scale: 3, density: density);
      for (final destination in [
        ...DockDestination.values.reversed,
        ...DockDestination.values,
      ]) {
        await tester.tap(_tab(destination));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 35));
        _expectTargets(tester);
      }
      await tester.pumpAndSettle();
      _expectExpanded(tester, DockDestination.downloads);
    }
  });

  testWidgets('same dock can shrink from 470 to 320 during expansion', (
    tester,
  ) async {
    await _pumpDock(tester, width: 470, scale: 3);
    final element = tester.element(find.byType(MainDock));
    await tester.tap(_tab(DockDestination.downloads));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    tester.view.physicalSize = const Size(320, 800);
    await tester.pump();
    for (final elapsed in [16, 48, 80]) {
      await tester.pump(Duration(milliseconds: elapsed));
      _expectTargets(tester);
    }
    await tester.pumpAndSettle();
    expect(tester.element(find.byType(MainDock)), same(element));
    _expectExpanded(tester, DockDestination.downloads);
  });

  testWidgets('Shop can hide and return during an active selection animation', (
    tester,
  ) async {
    final route = await _pumpDock(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MainDock)),
      listen: false,
    );
    for (final _ in DockDestination.values) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 35));
    for (final visible in [false, true]) {
      container.read(_shopVisible.notifier).state = visible;
      await tester.pump();
      _expectTargets(tester, shop: visible);
      await tester.pumpAndSettle();
      expect(route.value, '/downloads');
      _expectExpanded(tester, DockDestination.downloads, shop: visible);
      expect(
        tester
            .getSemantics(_tab(DockDestination.downloads))
            .flagsCollection
            .isFocused,
        isTrue,
      );
    }
    await tester.tap(_tab(DockDestination.shop));
    await tester.pump();
    container.read(_shopVisible.notifier).state = false;
    await tester.pumpAndSettle();
    expect(_tab(DockDestination.shop), findsNothing);
    for (final destination in DockDestination.values) {
      if (destination == DockDestination.shop) continue;
      expect(
        tester.widget<Semantics>(_tab(destination)).properties.selected,
        isFalse,
      );
    }
    _expectTargets(tester, shop: false);
    container.read(_shopVisible.notifier).state = true;
    await tester.pumpAndSettle();
    _expectExpanded(tester, DockDestination.shop);
  });

  testWidgets('routes, branch indices, custom icons and nested paths survive', (
    tester,
  ) async {
    const expected = [
      ('/home', 0, PandaMark.home),
      ('/study', 1, PandaMark.study),
      ('/pdf-studio', 3, PandaMark.workspace),
      ('/shop', 6, PandaMark.shop),
      ('/downloads', 4, PandaMark.downloads),
    ];
    final callbacks = <DockDestination>[];
    final route = await _pumpDock(tester, onSelected: callbacks.add);
    for (var i = 0; i < DockDestination.values.length; i++) {
      final destination = DockDestination.values[i];
      expect(destination.route, expected[i].$1);
      expect(destination.branchIndex, expected[i].$2);
      final icon = tester.widget<PandaIcon>(
        find.descendant(
          of: _tab(destination),
          matching: find.byType(PandaIcon),
        ),
      );
      expect(icon.mark, expected[i].$3);
      final size = tester.getSize(find.byWidget(icon));
      expect(size.width, equals(28.0));
      expect(size.height, size.width);
      await tester.tap(_tab(destination));
      await tester.pumpAndSettle();
      expect(callbacks.last, destination);
      route.value = '${destination.route}/nested';
      await tester.pumpAndSettle();
      _expectExpanded(tester, destination);
    }
    expect(callbacks, DockDestination.values);
    route.value = '/search';
    await tester.pumpAndSettle();
    for (final destination in DockDestination.values) {
      expect(
        tester.widget<Semantics>(_tab(destination)).properties.selected,
        isFalse,
      );
    }
    _expectTargets(tester);
  });

  testWidgets('hidden Shop preserves Downloads selection and callback', (
    tester,
  ) async {
    final route = await _pumpDock(tester, shop: false, path: '/downloads/file');
    expect(_tab(DockDestination.shop), findsNothing);
    _expectExpanded(tester, DockDestination.downloads, shop: false);
    await tester.tap(_tab(DockDestination.study));
    await tester.pumpAndSettle();
    expect(route.value, '/study');
    _expectExpanded(tester, DockDestination.study, shop: false);
  });

  for (final dark in [false, true]) {
    testWidgets('accessible labels, actions and targets dark=$dark', (
      tester,
    ) async {
      final route = await _pumpDock(tester, scale: 3, dark: dark);
      for (final destination in DockDestination.values) {
        expect(find.bySemanticsLabel(destination.label), findsOneWidget);
        expect(find.byTooltip(destination.label), findsOneWidget);
        final node = tester.getSemantics(_tab(destination));
        final data = node.getSemanticsData();
        expect(data.label, destination.label);
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.flagsCollection.isEnabled, isTrue);
        expect(
          data.flagsCollection.isSelected,
          destination == DockDestination.home,
        );
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      }
      final downloads = tester.getSemantics(_tab(DockDestination.downloads));
      downloads.owner!.performAction(downloads.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(route.value, '/downloads');
      expect(downloads.flagsCollection.isSelected, isTrue);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
  }

  testWidgets('Tab traversal and Enter/Space activate each destination once', (
    tester,
  ) async {
    final callbacks = <DockDestination>[];
    await _pumpDock(tester, onSelected: callbacks.add);
    for (var i = 0; i < DockDestination.values.length; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(_tab(DockDestination.values[i]))
            .flagsCollection
            .isFocused,
        isTrue,
      );
      await tester.sendKeyEvent(
        i.isEven ? LogicalKeyboardKey.enter : LogicalKeyboardKey.space,
      );
      await tester.pumpAndSettle();
      expect(callbacks.length, i + 1);
      expect(callbacks.last, DockDestination.values[i]);
      _expectExpanded(tester, DockDestination.values[i]);
    }
  });

  testWidgets('RTL reverses physical order without changing destinations', (
    tester,
  ) async {
    await _pumpDock(tester, direction: TextDirection.rtl, scale: 2);
    for (var i = 1; i < DockDestination.values.length; i++) {
      expect(
        tester.getCenter(_tab(DockDestination.values[i])).dx,
        lessThan(tester.getCenter(_tab(DockDestination.values[i - 1])).dx),
      );
    }
    await tester.tap(_tab(DockDestination.office));
    await tester.pumpAndSettle();
    _expectExpanded(tester, DockDestination.office);
  });

  testWidgets('reduced motion changes geometry immediately', (tester) async {
    await _pumpDock(tester, reducedMotion: true);
    await tester.tap(_tab(DockDestination.downloads));
    await tester.pump();
    _expectExpanded(tester, DockDestination.downloads);
    final immediate = tester.getRect(_tab(DockDestination.downloads));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getRect(_tab(DockDestination.downloads)), immediate);
  });

  testWidgets(
    'floating dock respects safe insets, reports height and hides for IME',
    (tester) async {
      await _pumpDock(
        tester,
        width: 844,
        scale: 3,
        padding: const EdgeInsets.fromLTRB(44, 0, 20, 34),
      );
      final rect = tester.getRect(find.byType(SoftPillBar));
      expect(rect.left, greaterThanOrEqualTo(44));
      expect(rect.right, lessThanOrEqualTo(824));
      expect(rect.bottom, 766);
      final context = tester.element(find.byType(MainDock));
      expect(rect.height, closeTo(MainDock.height(context), 1e-6));
      expect(MainDock.contentInset(context), rect.height + 16 + 34);
      _expectTargets(tester);
      await _pumpDock(tester, viewInsets: const EdgeInsets.only(bottom: 280));
      expect(find.byType(SoftPillBar), findsNothing);
    },
  );
}
