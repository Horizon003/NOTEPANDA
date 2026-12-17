import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_file_item.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/pdf_studio_repository.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_storage.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/pdf_password.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/studio_tools_screen.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/studio_page_thumbnail.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/workspace_picker.dart';

StudioFileItem record(String name) => StudioFileItem(
  id: name,
  originalFileName: name,
  displayName: name,
  internalFilePath: '/workspace/$name',
  editStateJsonPath: '/state/$name.json',
  fileCategory: 'DOC',
  sourceType: 'PHONE',
  fileSizeBytes: 321,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _PickerHistory extends PdfStudioRepository {
  @override
  List<StudioFileItem> build() => [
    'Intro.pdf',
    'Paper.pdf',
    'Deck.pptx',
    'Scan.png',
    for (var i = 1; i <= 8; i++) 'Week $i.pdf',
  ].map(record).toList();
}

class _Storage extends Fake implements StudioStorage {
  @override
  Future<bool> exists(String path) async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const pdf = MethodChannel('com.hyzen.pharmd/pdf_studio');
  final image = File('test/fixtures/scan-page.png').readAsBytesSync();
  final save = find.byKey(const ValueKey('save-page-operation'));
  final plan = <dynamic>[];
  setUp(() {
    plan.clear();
    messenger.setMockMethodCallHandler(pdf, (call) async {
      switch (call.method) {
        case 'pageCount':
          return 5;
        case 'renderPage':
          if (call.arguments.containsKey('maxDimension')) {
            expect(call.arguments['maxDimension'], lessThan(500));
          }
          return {'bytes': image, 'width': 420, 'height': 560};
        case 'compose':
          plan.addAll(call.arguments['pages'] as List);
          // Verify the editor request and its visible failure path. Real PDF
          // generation and persistence have their own independent test suites.
          throw PlatformException(code: 'injected_writer_error');
        default:
          throw StateError('Unexpected method');
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(pdf, null));
  Future<void> mount(
    WidgetTester t,
    StudioTool tool, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: scale > 1 ? AppTheme.dark() : AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(scale),
            ),
            child: StudioToolsScreen(
              tool: tool,
              files: [
                record('Intro.pdf'),
                if (tool == StudioTool.merge) record('Paper.pdf'),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  bool enabled(WidgetTester t) =>
      t.widget<FilledButton>(save).onPressed != null;
  test('PDF password directions, byte limit and length', () {
    expect(validatePdfPassword('short'), isNotNull);
    expect(validatePdfPassword('123456'), isNull);
    expect(validatePdfPassword('میری 2026 دستاویز'), isNull);
    expect(validatePdfPassword('میری دستاویز 2026'), contains('direction'));
    expect(validatePdfPassword('ن' * 64), contains('127'));
    expect(validatePdfPassword(' ' * 8), isNotNull);
  });
  for (final narrow in [false, true]) {
    testWidgets(
      'source selection filters by type and preserves multi-select order (narrow $narrow)',
      (t) async {
        if (narrow) {
          t.view.physicalSize = const Size(280, 740);
          t.view.devicePixelRatio = 1;
          t.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(t.view.resetViewInsets);
        }
        List<StudioFileItem>? chosen;
        await t.pumpWidget(
          ProviderScope(
            overrides: [
              pdfStudioHistoryProvider.overrideWith(_PickerHistory.new),
              studioStorageProvider.overrideWithValue(_Storage()),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => FilledButton(
                    onPressed: () async {
                      chosen = await pickWorkspaceInputs(
                        context,
                        ref,
                        kind: StudioInput.pdf,
                        multiple: true,
                      );
                    },
                    child: const Text('Merge PDFs'),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Merge PDFs'));
        await t.pumpAndSettle();
        expect(find.text('From Phone'), findsOneWidget);
        await t.tap(find.text('From Workspace'));
        await t.pumpAndSettle();
        expect(find.text('Deck.pptx'), findsNothing);
        expect(find.text('Scan.png'), findsNothing);
        if (narrow) {
          await t.enterText(find.byType(TextField), 'paper');
          t.view.viewInsets = const FakeViewPadding(bottom: 276);
          await t.pump(const Duration(milliseconds: 300));
          await t.pumpAndSettle();
          expect(find.text('Intro.pdf'), findsNothing);
          t.view.resetViewInsets();
          await t.pumpAndSettle();
        }
        await Scrollable.ensureVisible(
          t.element(find.text('Paper.pdf')),
          alignment: .6,
        );
        await t.tap(find.text('Paper.pdf'));
        await t.pump();
        if (narrow) {
          await t.enterText(find.byType(TextField), 'intro');
          await t.pump(const Duration(milliseconds: 300));
          await t.pumpAndSettle();
          expect(find.text('Paper.pdf'), findsNothing);
        }
        await Scrollable.ensureVisible(
          t.element(find.text('Intro.pdf')),
          alignment: .2,
        );
        await t.tap(find.text('Intro.pdf'));
        await t.pump();
        await t.tap(find.text('Add (2)'));
        await t.pumpAndSettle();
        expect(chosen!.map((f) => f.displayName), ['Paper.pdf', 'Intro.pdf']);
      },
    );
  }
  testWidgets(
    'split ranges, ordered groups and invalid input on a narrow phone',
    (t) async {
      await mount(t, StudioTool.split, size: const Size(280, 680), scale: 1.6);
      final ranges = find.byType(TextField).last;
      expect(enabled(t), isFalse);
      await t.enterText(ranges, '2-7');
      await t.pumpAndSettle();
      expect(enabled(t), isFalse);
      await t.enterText(ranges, '4-5,1,2');
      await t.pumpAndSettle();
      expect(find.text('Save 3 PDFs'), findsOneWidget);
      expect(enabled(t), isTrue);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'organized page controls move, crop, rotate and remove the intended pages',
    (t) async {
      await mount(t, StudioTool.organize);
      await t.tap(find.byTooltip('Move page 1'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), '3');
      await t.tap(find.text('Move'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<StudioPageThumbnail>(find.byType(StudioPageThumbnail).first)
            .page
            .index,
        1,
      );
      await t.tap(find.byTooltip('Crop / filter page 1'));
      await t.pumpAndSettle();
      expect(find.text('Crop page'), findsOneWidget);
      await t.tap(find.text('Apply crop'));
      await t.pumpAndSettle();
      await t.tap(find.text('Page 1'));
      await t.pumpAndSettle();
      await t.tap(find.text('Page 2'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Rotate selected'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Remove page 2'));
      await t.pumpAndSettle();
      await t.tap(save);
      await t.pumpAndSettle();
      expect(plan.map((p) => p['page']), [1, 0, 3, 4]);
      expect(plan.first['rotation'], 90);
      expect(plan.first['crop'], [.05, .05, .95, .95]);
      expect(enabled(t), isTrue);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('long press and drop changes the requested page order', (
    t,
  ) async {
    await mount(t, StudioTool.reorder);
    final start = t.getCenter(find.byType(StudioPageThumbnail).first);
    final end = t.getCenter(find.byType(StudioPageThumbnail).at(1));
    final gesture = await t.startGesture(start);
    await t.pump(const Duration(milliseconds: 650));
    await gesture.moveTo(end);
    await t.pump(const Duration(milliseconds: 80));
    await gesture.up();
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pumpAndSettle();
    expect(plan.map((p) => p['page']), [1, 0, 2, 3, 4]);
    expect(t.takeException(), isNull);
  });
  testWidgets('merge on narrow screens requires multiple files', (t) async {
    await mount(t, StudioTool.merge, size: const Size(270, 670), scale: 2);
    expect(enabled(t), isTrue);
    await t.tap(find.byTooltip('Remove file').first);
    await t.pumpAndSettle();
    expect(enabled(t), isFalse);
    expect(t.takeException(), isNull);
  });
  testWidgets('select all and extract in landscape with large text', (t) async {
    await mount(t, StudioTool.extract, size: const Size(780, 320), scale: 2);
    await t.tap(find.byTooltip('Select all'));
    await t.pumpAndSettle();
    expect(enabled(t), isTrue);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(plan.map((p) => p['page']), [0, 1, 2, 3, 4]);
    expect(t.takeException(), isNull);
  });
}
