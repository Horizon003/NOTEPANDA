import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/workspace_actions.dart';

void main() {
  for (final size in [
    const Size(280, 600),
    const Size(390, 844),
    const Size(812, 340),
    const Size(900, 1024),
  ]) {
    testWidgets(
      'Curved Workspace hit areas, scroll, dismiss and reopen at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var scans = 0;
        WorkspaceAction? selected;
        await tester.pumpWidget(
          MaterialApp(
            theme: size.width > 400 ? AppTheme.dark() : AppTheme.light(),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(size.width <= 300 ? 2 : 1),
                disableAnimations: size.width == 280,
              ),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: WorkspaceActions(
                    onScan: () => scans++,
                    onAction: (a) => selected = a,
                  ),
                ),
              ),
            ),
          ),
        );
        final scan = find.byKey(const ValueKey('workspace-scan'));
        final left = find.byKey(const ValueKey('workspace-tools'));
        final right = find.byKey(const ValueKey('workspace-files'));
        final c = tester.getRect(scan),
            a = tester.getRect(left),
            b = tester.getRect(right);
        expect(c.width, c.height);
        expect(a.center.dx, lessThan(c.left));
        expect(b.center.dx, greaterThan(c.right));
        expect(a.width, closeTo(b.width, .01));
        expect(c.center.dx - a.left, closeTo(b.right - c.center.dx, .01));
        await tester.tapAt(Offset(c.left - 2, c.center.dy));
        await tester.pumpAndSettle();
        expect(scans, 0);
        expect(find.text('Document tools'), findsNothing);
        await tester.tap(scan);
        await tester.pumpAndSettle();
        expect(scans, 1);
        await tester.tap(left);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(BackdropFilter), findsWidgets);
        await tester.pumpAndSettle();
        expect(find.text('Document tools'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Recognize text'),
          160,
          scrollable: find.byType(Scrollable).last,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Recognize text')),
          alignment: .5,
        );
        await tester.pumpAndSettle();
        expect(find.text('Recognize text').hitTestable(), findsOneWidget);
        await tester.tap(find.text('Recognize text'));
        await tester.pumpAndSettle();
        expect(selected, WorkspaceAction.ocr);
        await tester.tap(right);
        await tester.pumpAndSettle();
        expect(find.text('PowerPoint Presentation'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Create a file'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
