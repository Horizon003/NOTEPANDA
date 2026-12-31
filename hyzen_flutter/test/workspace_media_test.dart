// Native channel responses use fixture pages. Geometry, paint, hit testing,
// navigation, history and the editor requests come from the actual widgets.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/pdf_studio_repository.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_file_item.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/office_ui.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/scan_pdf_screen.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/studio_annotation_screen.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/studio_tools_screen.dart';
import 'package:hyzen_pharmd/features/study_progress/study_tracker.dart';

StudioFileItem _record(String name) => StudioFileItem(
  id: name,
  originalFileName: name,
  displayName: name,
  internalFilePath: '/workspace/$name',
  editStateJsonPath: '/state/$name.json',
  fileCategory: 'PDF',
  sourceType: 'PHONE',
  fileSizeBytes: 245270,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _Files extends PdfStudioRepository {
  @override
  List<StudioFileItem> build() => [_record('Practical.pdf')];
  @override
  Future<void> markEdited(String id) async {}
}

class _Study extends ChangeNotifier implements StudyTracker {
  @override
  void documentOpened(Object owner) {}
  @override
  void documentClosed(Object owner) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const capture = bool.fromEnvironment('PANDA_WORKSPACE_QA');
  const root = ValueKey('media-qa');
  const camera = MethodChannel('com.hyzen.pharmd/camera_pages');
  const pdf = MethodChannel('com.hyzen.pharmd/pdf_studio');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final sample = File('test/fixtures/scan-page.png');
  final pages = [
    sample.readAsBytesSync(),
    for (final name in ['report', 'proposal'])
      File('qa/workspace/exports/$name-preview.png').readAsBytesSync(),
  ];
  late String layer;
  late Directory folder;
  late List<String> scans;
  setUpAll(() async {
    final fonts = FontLoader('Manrope');
    for (final weight in [400, 500, 600, 700]) {
      fonts.addFont(rootBundle.load('assets/fonts/Manrope-$weight.ttf'));
    }
    await fonts.load();
    final headings = FontLoader('Unbounded')
      ..addFont(rootBundle.load('assets/fonts/Unbounded-700.ttf'));
    await headings.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    folder = await Directory.systemTemp.createTemp('panda-scan-');
    scans = [
      for (final n in [1, 2]) '${folder.path}/scan-$n.png',
    ];
    for (final path in scans) {
      await sample.copy(path);
      expect(await OfficeImageCache.image(path), isNotNull);
    }
  });
  tearDownAll(() => folder.delete(recursive: true));
  setUp(() {
    layer = '{}';
    messenger.setMockMethodCallHandler(
      camera,
      (call) async => switch (call.method) {
        'pageInfo' => {
          'original': scans.first,
          'filter': 'original',
          'quad': [.04, .035, .958, .02, .98, .97, .025, .98],
        },
        'preview' => pages.first,
        _ => scans,
      },
    );
    messenger.setMockMethodCallHandler(pdf, (call) async {
      switch (call.method) {
        case 'pageCount':
          return pages.length;
        case 'renderPage':
          final index = (call.arguments['index'] as int?) ?? 0;
          return {
            'bytes': pages[index],
            'width': 600,
            'height': index == 0 ? 820 : 848,
          };
        case 'getEditState':
          return layer;
        case 'setEditState':
          layer = call.arguments['json'] as String;
          return true;
        default:
          throw StateError('Unexpected method ${call.method}');
      }
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(camera, null);
    messenger.setMockMethodCallHandler(pdf, null);
  });
  void setupView(
    WidgetTester t, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> mount(WidgetTester t, Widget child, bool dark) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          pdfStudioHistoryProvider.overrideWith(_Files.new),
          studyTrackerProvider.overrideWith((ref) => _Study()),
        ],
        child: RepaintBoundary(
          key: root,
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            debugShowCheckedModeBanner: false,
            home: const SizedBox.shrink(),
            initialRoute: '/tool',
            routes: {'/tool': (_) => child},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> review(WidgetTester t, String name) async {
    await t.pumpAndSettle();
    if (!capture) return;
    for (int i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 95)),
      );
      await t.pumpAndSettle();
    }
    expect(
      find.byWidgetPredicate((w) => w is RawImage && w.image != null),
      findsWidgets,
    );
    await expectLater(
      find.byKey(root),
      matchesGoldenFile('../qa/workspace/$name.png'),
    );
    expect(t.takeException(), isNull);
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    if (capture) {
      testWidgets(
        'Workspace review captures for scanner and PDF tools $mode',
        (t) async {
          setupView(t);
          await mount(t, const ScanPdfScreen(), dark);
          await review(t, 'scan-$mode');
          await t.tap(find.text('Filters'));
          await review(t, 'filters-$mode');
          await t.tap(find.byTooltip('Cancel filters'));
          await t.pumpAndSettle();
          await t.tap(find.text('Crop'));
          await review(t, 'corners-$mode');
          for (final tool in [
            StudioTool.merge,
            StudioTool.split,
            StudioTool.organize,
          ]) {
            await mount(
              t,
              StudioToolsScreen(
                tool: tool,
                files: [
                  _record('Practical.pdf'),
                  if (tool == StudioTool.merge) _record('Report.pdf'),
                ],
              ),
              dark,
            );
            if (tool == StudioTool.split) {
              await t.enterText(find.byType(TextField).last, '1-2,3');
              await t.testTextInput.receiveAction(TextInputAction.done);
            }
            if (tool == StudioTool.organize) {
              await t.tap(find.text('Page 1'));
              await t.pumpAndSettle();
            }
            await review(t, '${tool.name}-$mode');
            if (tool == StudioTool.organize) {
              await t.tap(find.byTooltip('Crop / filter page 1'));
              await review(t, 'crop-$mode');
            }
          }
        },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
      );
    }
    testWidgets(
      'Highlight, undo, redo and reopen an annotation $mode',
      (t) async {
        setupView(t);
        final doc = StudioAnnotationScreen(
          file: _record('Practical.pdf'),
          start: AnnotationStart.highlight,
        );
        await mount(t, doc, dark);
        final page = find.byWidgetPredicate(
          (w) => w is Image && w.image is MemoryImage,
        );
        final bounds = t.getRect(page);
        await t.dragFrom(
          Offset(
            bounds.left + bounds.width * .065,
            bounds.top + bounds.height * .24,
          ),
          Offset(bounds.width * .54, 0),
          touchSlopX: 1,
        );
        await t.pumpAndSettle();
        List<dynamic> strokes() =>
            jsonDecode(layer)['annotations']['1'] as List<dynamic>;
        expect(strokes().single['tool'], 'highlight');
        final saved = layer;
        await review(t, 'annotate-$mode');
        await t.tap(find.byTooltip('Undo edit'));
        await t.pumpAndSettle();
        expect(strokes(), isEmpty);
        await t.tap(find.byTooltip('Redo edit'));
        await t.pumpAndSettle();
        expect(layer, saved);
        await mount(t, doc, dark);
        await t.tap(find.byTooltip('Next page'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Save edit layer'));
        await t.pumpAndSettle();
        expect(strokes().single['tool'], 'highlight');
        expect(t.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }
}
