import 'package:hyzen_pharmd/features/pdf_studio/presentation/pdf_studio_screen.dart';
import 'package:hyzen_pharmd/features/viewer/viewer_screen.dart';
import 'package:hyzen_pharmd/core/widgets/spot.dart';
import 'package:hyzen_pharmd/core/widgets/streak_art.dart';
import 'package:hyzen_pharmd/features/study_progress/study_cloud.dart';
import 'package:hyzen_pharmd/core/widgets/coach_pose.dart';
import 'dart:convert';
import 'package:hyzen_pharmd/features/study_layout/layout_store.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'support/workspace_motion.dart';
import 'package:hyzen_pharmd/features/study_progress/study_calendar.dart';
import 'package:hyzen_pharmd/features/study_progress/reward_controller.dart';
import 'package:hyzen_pharmd/core/widgets/common.dart';
import 'package:hyzen_pharmd/core/widgets/display_preferences.dart';
import 'package:hyzen_pharmd/core/widgets/profile_avatar.dart';
import 'package:hyzen_pharmd/core/widgets/polish_ui.dart';
import 'package:hyzen_pharmd/features/search/presentation/search_screen.dart';
import 'package:hyzen_pharmd/core/widgets/ui_kit.dart';
import 'package:go_router/go_router.dart';
import 'package:hyzen_pharmd/features/academics/presentation/library_screens.dart';
import 'package:hyzen_pharmd/features/downloads/presentation/downloads_screen.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/pdf_studio_repository.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/office_ui.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/scan_pdf_screen.dart';
import 'package:hyzen_pharmd/features/study_progress/study_progress_screen.dart';
import 'dart:io';
import 'package:hyzen_pharmd/features/notifications/notifications_screen.dart';
import 'package:hyzen_pharmd/features/study_progress/study_forms.dart';
import 'package:hyzen_pharmd/features/study_progress/study_tracker.dart';
import 'package:hyzen_pharmd/features/home/presentation/home_screen.dart';
import 'package:hyzen_pharmd/features/home/presentation/home_background.dart';
import 'package:hyzen_pharmd/features/home/data/recent_controller.dart';
import 'package:hyzen_pharmd/features/viewer/offline_pdf.dart';
import 'package:hyzen_pharmd/features/academics/presentation/discovery_widgets.dart';
import 'package:hyzen_pharmd/core/theme/tokens.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/core/widgets/surfaces.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hyzen_pharmd/features/home/presentation/home_dashboard_top.dart';
import 'package:hyzen_pharmd/features/auth/domain/student_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hyzen_pharmd/app/app.dart';
import 'package:hyzen_pharmd/core/widgets/main_dock.dart';
import 'package:hyzen_pharmd/features/downloads/data/downloads_controller.dart';
import 'package:hyzen_pharmd/features/downloads/domain/download_record.dart';
import 'package:hyzen_pharmd/features/profile/presentation/profile_screens.dart';
import 'package:hyzen_pharmd/features/profile/presentation/widgets/account_widgets.dart';
import 'package:hyzen_pharmd/app/providers.dart';
import 'package:hyzen_pharmd/app/router.dart';
import 'package:hyzen_pharmd/core/storage/local_store.dart';
import 'package:hyzen_pharmd/features/admin/domain/import_csv.dart';
import 'package:hyzen_pharmd/features/admin/data/admin_repository.dart';
import 'package:hyzen_pharmd/features/content/data/content_source.dart';
import 'package:hyzen_pharmd/features/content/data/content_providers.dart';
import 'package:hyzen_pharmd/features/academics/domain/models.dart';
import 'package:hyzen_pharmd/features/viewer/external_files.dart';
import 'package:hyzen_pharmd/features/viewer/document_flow.dart';
import 'package:hyzen_pharmd/core/widgets/hyzen_art.dart';
import 'package:hyzen_pharmd/features/auth/presentation/splash_welcome_screens.dart';

class StudentUser extends Fake implements User {
  StudentUser({this.photoURL});

  @override
  String get uid => 'student-test';
  @override
  String? get displayName => 'Test Student';
  @override
  String? get email => 'student@example.org';
  @override
  final String? photoURL;
}

class _StreakCloud extends StudyCloud {
  _StreakCloud() : super(StudentUser());
  @override
  bool get supportsRealtime => false;
  final claimed = <String>{};
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> data,
  ) async {
    if (method == 'claimReward') claimed.add(data['day'] as String);
    return {
      'claimedDays': claimed.toList(),
      'streak': claimed.length,
      'points': claimed.length * 100,
    };
  }
}

void main() {
  late Directory temp;
  late SharedPreferences prefs;
  late ProviderContainer container;
  late List<Map<String, dynamic>> fixtureTree;
  String? accountPhoto;
  LayoutRequest? layoutRequest;
  bool shopEnabled = true;
  final catalog = <Map<String, dynamic>>[];
  var qaClock = DateTime(2026, 1, 1, 18);
  setUpAll(() async {
    final fonts = FontLoader('Manrope');
    for (final weight in [400, 500, 600, 700]) {
      fonts.addFont(rootBundle.load('assets/fonts/Manrope-$weight.ttf'));
    }
    await fonts.load();
    final headings = FontLoader('Unbounded')
      ..addFont(rootBundle.load('assets/fonts/Unbounded-700.ttf'));
    await headings.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final sax = FontLoader('packages/iconsax_flutter/FlutterIconsax')
      ..addFont(
        rootBundle.load('packages/iconsax_flutter/fonts/FlutterIconsax.ttf'),
      );
    await sax.load();
  });
  Map<String, dynamic>? launchNotice;
  setUp(() async {
    accountPhoto = null;
    launchNotice = null;
    layoutRequest = null;
    shopEnabled = true;
    catalog.clear();
    qaClock = DateTime(2026, 1, 1, 18);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    temp = await Directory.systemTemp.createTemp('hyzen-widget-test-');
    Hive.init(temp.path);
    for (final box in [
      Boxes.contentCache,
      Boxes.downloads,
      Boxes.recent,
      Boxes.cart,
      Boxes.myOrders,
      Boxes.externalHistory,
      Boxes.pdfStudioHistory,
    ]) {
      await Hive.openBox<String>(box);
    }
    final tree = <Map<String, dynamic>>[];
    var id = 0;
    mergeRows(
      tree,
      validateImport(
        'kind,professional_year,semester,subject,section,topic,title,url,published\nnotes,2nd Professional,Semester 1,Pharmacology,Study Notes,Diabetes,Insulin Notes,https://example.org/a.pdf,true',
        'fixture.csv',
      ).rows,
      () => 'id-${id++}',
    );
    fixtureTree = tree;
    await prefs.setBool('pref_ambient_motion', false);
    container = ProviderContainer(
      overrides: [
        layoutRequestProvider.overrideWith((_) => layoutRequest),
        homeClockProvider.overrideWithValue(() => qaClock),
        sharedPrefsProvider.overrideWithValue(prefs),
        // Widget navigation verifies planner state; OS alarm delivery is a
        // separate native check, outside fake-async widget scheduling.
        calendarProvider.overrideWith(
          (ref) =>
              CalendarController(prefs, 'ui-calendar', null, (_, __) async {}),
        ),
        authStateProvider.overrideWith(
          (ref) => Stream.value(StudentUser(photoURL: accountPhoto)),
        ),
        profileProvider.overrideWith(
          (ref) => Stream.value(
            const StudentProfile(
              uid: 'student-test',
              fullName: 'Ali Raza',
              mobile: '+923001234567',
              gender: 'male',
              city: 'Lahore',
              professionalYear: 2,
              institutionName: 'College of Pharmacy',
              affiliationStatus: AffiliationStatus.nonAffiliated,
              email: 'student@example.org',
            ),
          ),
        ),
        adminTreeProvider.overrideWith(
          (ref, kind) async => copyTree(tree, kind),
        ),
        contentProvider.overrideWith(
          (ref, key) => Stream.value(
            ContentSnapshot(
              value: key == 'pw_notes_tree'
                  ? tree
                  : key == 'pw_settings'
                  ? {
                      'shopComingSoon': false,
                      'shopEnabled': shopEnabled,
                      if (launchNotice != null)
                        'fullScreenNotice': launchNotice,
                    }
                  : key == 'pw_products'
                  ? catalog
                  : key == 'pw_announcement'
                  ? {'enabled': true, 'text': 'Test academic announcement'}
                  : key == 'pw_about'
                  ? {'about': '<p>Welcome to Hyzen</p>'}
                  : key == 'pw_blogs'
                  ? [
                      {
                        'id': 'b1',
                        'title': 'Student tips',
                        'status': 'published',
                        'contentHtml': '<p>Study consistently.</p>',
                      },
                    ]
                  : [],
              fromCache: false,
            ),
          ),
        ),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    await Hive.close();
    await temp.delete(recursive: true);
  });
  Future<void> open(WidgetTester tester, String path) async {
    await tester.runAsync(
      () => Future.wait([
        for (final k in LibraryKind.values)
          container.read(parsedLibraryProvider(k).future),
      ]),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RepaintBoundary(
          key: ValueKey('qa-app'),
          child: HyzenApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container.read(routerProvider).go(path);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Workspace keeps its yellow open action and coach in both themes',
    (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        container.read(themeModeProvider.notifier).set(mode);
        await open(tester, '/home');
        expect(find.byType(CoachPose), findsWidgets);
        await open(tester, '/pdf-studio');
        expect(find.byType(CoachPose), findsWidgets);
        final button = tester.widget<FilledButton>(
          find.ancestor(
            of: find.text('Open a file'),
            matching: find.byWidgetPredicate((w) => w is FilledButton),
          ),
        );
        expect(
          button.style!.backgroundColor!.resolve({}),
          HColors.notebookYellow,
        );
        expect(button.onPressed, isNotNull);
      }
    },
  );

  if (const bool.fromEnvironment('STUDY_WORKER_TEST')) {
    testWidgets(
      'publish from Flutter through Worker and reopen Notes from Study offline',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var offline = false;
        var actor = 'owner';
        layoutRequest = (path, body) async {
          if (offline) throw StateError('Network offline');
          final result = Process.runSync('node', [
            '../push-worker/test/layout-bridge.js',
            '${temp.path}/layout.sqlite',
            actor,
            path,
            jsonEncode(body),
          ]);
          expect(
            result.exitCode,
            0,
            reason: '${result.stderr} ${result.stdout}',
          );
          return jsonDecode(result.stdout as String) as JsonMap;
        };
        await open(tester, '/admin/study-designer');
        // The fixture student has no general admin access.
        expect(find.text('Visual page builder'), findsNothing);
        container.read(routerProvider).go('/study-designer');
        await tester.pumpAndSettle();
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap(find.byTooltip('Add component'));
        await tap(find.text('card'));
        await tester.enterText(
          find.byType(TextFormField).first,
          'Read my notes',
        );
        await tap(find.text('Apply'));
        await tap(find.text('Save draft'));
        await tap(find.text('Publish'));
        await tap(find.text('Confirm'));
        expect(find.text('Study · v2'), findsOneWidget);
        actor = 'student';
        container.read(routerProvider).go('/study');
        await tester.pumpAndSettle();
        expect(find.text('Read my notes'), findsOneWidget);
        offline = true;
        container.invalidate(publishedStudyProvider);
        await tester.pumpAndSettle();
        await tap(find.text('Read my notes'));
        // Imperative pushes keep the shell's URL. Inspect the active child.
        final screen = find.byType(LibraryLevelScreen);
        expect(
          tester.widget<LibraryLevelScreen>(screen).kind,
          LibraryKind.notes,
        );
        expect(
          GoRouterState.of(tester.element(screen)).uri.path,
          '/study/notes',
        );
        container.read(routerProvider).pop();
        await tester.pumpAndSettle();
        expect(find.text('Read my notes'), findsOneWidget);
        // Keep Riverpod's frame scheduler alive while Study unmounts.
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const SizedBox.shrink(),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          container.exists(
            publishedStudyProvider((uid: 'student-test', year: 2)),
          ),
          isFalse,
        );
      },
    );
  }

  testWidgets('Hidden Shop keeps Downloads selected at its original route', (
    tester,
  ) async {
    shopEnabled = false;
    await open(tester, '/home');
    expect(find.byKey(const ValueKey('dock-shop')), findsNothing);
    final downloads = find.byKey(const ValueKey('dock-downloads'));
    await tester.tap(downloads);
    await tester.pumpAndSettle();
    expect(tester.widget<Semantics>(downloads).properties.selected, isTrue);
    expect(find.byType(DownloadsScreen), findsOneWidget);
  });

  testWidgets('Shop recovers from an empty query at large text sizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    catalog.add({
      'id': 'lab',
      'name': 'Pharmacy lab notebook',
      'category': 'Books',
      'stockCount': 0,
      'price': 1200,
      'compareAtPrice': 1450,
    });
    await open(tester, '/shop');
    expect(find.text('Pharmacy lab notebook'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'missing');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final reset = find.text('Reset search and filters');
    await Scrollable.ensureVisible(tester.element(reset), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.text('Pharmacy lab notebook'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'saved PDF position survives reopen and rejects other versions and users',
    () async {
      const file = FileRef(
        kind: LibraryKind.notes,
        title: 'Chapter',
        url: 'https://example.org/resource.pdf',
      );
      final history = container.read(recentProvider.notifier);
      final stamp = DateTime.utc(2026, 1, 2);
      final position = PdfPosition(
        'reader',
        stamp.microsecondsSinceEpoch,
        5,
        22,
      );
      await history.touch(file);
      expect(history.position(file, 'reader', stamp), isNull);
      await history.record(file, position);
      await history.touch(file);
      container.invalidate(recentProvider);
      final reopened = container.read(recentProvider.notifier);
      expect(reopened.position(file, 'reader', stamp)?.page, 5);
      expect(reopened.position(file, 'other', stamp), isNull);
      expect(reopened.position(file, 'reader', DateTime.utc(2026, 2)), isNull);
      expect(PdfPosition.parse({...position.toJson(), 'page': 30}), isNull);
      await reopened.clear();
      await reopened.record(file, position);
      expect(container.read(recentProvider), isEmpty);
      expect(reopened.position(file, 'reader', stamp), isNull);
    },
  );
  testWidgets(
    'Home places search and metrics above six shortcuts and calendar below',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await open(tester, '/home');
      final search = find.byKey(const ValueKey('home-search-input'));
      final goal = find.byKey(const ValueKey('home-focus-card'));
      expect(
        tester.getBottomLeft(goal).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey("home-add-event"))).dy,
        ),
      );
      final calendar = find.byType(StudyWeekRibbon);
      expect(
        tester.getBottomLeft(goal).dy,
        lessThan(tester.getTopLeft(search).dy),
      );
      final stats = find.byKey(const ValueKey('icon-time'));
      expect(
        tester.getBottomLeft(search).dy,
        lessThan(tester.getTopLeft(stats).dy),
      );
      for (final art in [Spot.streak, Spot.progress, Spot.rank, Spot.bell]) {
        expect(
          find.byWidgetPredicate(
            (widget) => widget is SpotArt && widget.art == art,
          ),
          findsOneWidget,
        );
      }
      final rows = <double>{};
      for (final id in [
        'notes',
        'books',
        'papers',
        'scan',
        'downloads',
        'tools',
      ]) {
        final tile = find.byKey(ValueKey('home-action-$id'));
        expect(
          tester.getBottomLeft(stats).dy,
          lessThan(tester.getTopLeft(tile).dy),
        );
        expect(
          tester.getBottomLeft(tile).dy,
          lessThan(tester.getTopLeft(calendar).dy),
        );
        rows.add(tester.getTopLeft(tile).dy);
        expect(tester.getSize(tile).height, greaterThanOrEqualTo(94));
        expect(tester.getSize(tile).shortestSide, greaterThanOrEqualTo(48));
        expect(
          tester.getBottomLeft(tile).dy,
          lessThan(
            tester.getTopLeft(find.byKey(const ValueKey('dock-home'))).dy,
          ),
        );
      }
      expect(rows, hasLength(2));
    },
  );
  testWidgets('Dashboard opens the nearest upcoming event and rolls forward', (
    tester,
  ) async {
    await open(tester, '/home');
    for (final minutes in [12, -30, 1]) {
      await container
          .read(calendarProvider)
          .put(
            PlannerEvent(
              id: 'class-$minutes',
              title: 'Session $minutes',
              at: qaClock.add(Duration(minutes: minutes)),
              color: 0xFF624BA0,
            ),
          );
    }
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-next-event')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Session 1'), findsOneWidget);
    expect(find.text('Session -30'), findsNothing);
    qaClock = qaClock.add(const Duration(minutes: 2));
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text('Session 12'), findsOneWidget);
    final nextEvent = find.byKey(const ValueKey('home-next-event'));
    await Scrollable.ensureVisible(tester.element(nextEvent), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(nextEvent);
    await tester.pumpAndSettle();
    expect(find.byType(StudyCalendarScreen), findsOneWidget);
    expect(
      GoRouterState.of(
        tester.element(find.byType(StudyCalendarScreen)),
      ).uri.queryParameters['date'],
      calendarDay(qaClock),
    );
  });

  testWidgets(
    'Home Resume reading compares real opens, skips imports and restores Workspace page',
    (tester) async {
      await tester.runAsync(() async {
        await container
            .read(recentProvider.notifier)
            .touch(
              const FileRef(
                kind: LibraryKind.notes,
                title: 'Earlier',
                url: 'https://example.org/notes.pdf',
              ),
            );
        for (final id in ['book', 'unread', 'archive']) {
          final now = DateTime.now()
              .add(Duration(minutes: id == 'book' ? 1 : 2))
              .toIso8601String();
          await JsonBox(Boxes.pdfStudioHistory).put(id, {
            'id': id,
            'display_name': id,
            'internal_file_path':
                '${temp.path}/$id.${id == "archive" ? "zip" : "pdf"}',
            'created_at': now,
            'updated_at': now,
            if (id != 'unread') 'last_opened_at': now,
            'last_opened_page': 7,
          });
        }
      });
      await open(tester, '/home');
      expect(find.text('Resume reading'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('home-resume')));
      await tester.pumpAndSettle();
      final screen = tester.widget<PdfStudioFileViewerScreen>(
        find.byType(PdfStudioFileViewerScreen),
      );
      expect(screen.fileId, 'book');
      expect(screen.initialPage, 7);
    },
  );

  testWidgets('Home Resume reading opens the latest library item', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final title in ['Earlier', 'Latest']) {
        await container
            .read(recentProvider.notifier)
            .touch(
              FileRef(
                kind: LibraryKind.notes,
                title: title,
                url: 'https://example.org/$title.pdf',
              ),
            );
      }
    });
    await open(tester, '/home');
    await tester.tap(find.byKey(const ValueKey('home-resume')));
    // The remote document can still be loading while the route is active.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.widget<ViewerScreen>(find.byType(ViewerScreen)).file?.title,
      'Latest',
    );
  });

  testWidgets(
    'Home Resume reading restores an incoming document and See all opens Study',
    (tester) async {
      await tester.runAsync(
        () => container
            .read(externalHistoryProvider.notifier)
            .add(
              ExternalDocument(
                'sample',
                'Device file.pdf',
                '${temp.path}/device.pdf',
                DateTime.now(),
                page: 3,
              ),
            ),
      );
      await open(tester, '/home');
      await tester.tap(find.byKey(const ValueKey('home-resume')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ImportedViewerScreen>(find.byType(ImportedViewerScreen))
            .document
            ?.page,
        3,
      );
      container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-see-all')));
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/study',
      );
    },
  );

  testWidgets('Study resumes the last file and responds to cleared history', (
    tester,
  ) async {
    await tester.runAsync(
      () => container
          .read(recentProvider.notifier)
          .touch(
            const FileRef(
              kind: LibraryKind.notes,
              title: 'Insulin overview',
              url: 'https://example.org/notes.pdf',
            ),
          ),
    );
    await open(tester, '/study');
    expect(find.text('Continue reading'), findsOneWidget);
    expect(find.text('Insulin overview'), findsOneWidget);
    await tester.runAsync(
      () => container.read(recentProvider.notifier).clear(),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue reading'), findsNothing);
    expect(find.text('Study library'), findsOneWidget);
  });

  testWidgets(
    'Search can broaden a zero-result scope without losing the query',
    (tester) async {
      await open(tester, '/search?q=Insulin&scope=downloads');
      await tester.ensureVisible(find.text('Search all resources'));
      await tester.tap(find.text('Search all resources'));
      await tester.pumpAndSettle();
      expect(find.text('Insulin Notes'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'Insulin',
      );
      await tester.tap(find.byTooltip('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('Browse categories'), findsOneWidget);
    },
  );

  testWidgets('Office resets both the document query and the selected filter', (
    tester,
  ) async {
    await tester.runAsync(
      () => JsonBox(Boxes.pdfStudioHistory).put('file', {
        'id': 'file',
        'display_name': 'Medicinal chemistry.pdf',
        'internal_file_path': '${temp.path}/chemistry.pdf',
        'created_at': qaClock.toIso8601String(),
        'updated_at': qaClock.toIso8601String(),
      }),
    );
    await open(tester, '/pdf-studio');
    await tester.ensureVisible(find.text('Starred'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Starred'));
    await tester.enterText(find.byType(TextField).first, 'xyz');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    final reset = find.text('Reset search and filters');
    await Scrollable.ensureVisible(tester.element(reset), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
    expect(find.text('Medicinal chemistry.pdf'), findsOneWidget);
  });

  testWidgets(
    'display sizes change, persist on rebuild, and reset to Android defaults',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, '/settings');
      final text = find.byKey(const ValueKey('ui_text_scale'));
      final elements = find.byKey(const ValueKey('ui_element_scale'));
      await tester.scrollUntilVisible(
        text,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();

      final reset = find.text('Reset sizes');
      expect(tester.widget<Slider>(text).value, 1);
      expect(tester.widget<Slider>(elements).value, 1);
      expect(
        MediaQuery.textScalerOf(tester.element(text)).scale(20),
        closeTo(32, .01),
      );
      expect(UiDensity.of(tester.element(elements)), 1);

      await tester.drag(text, const Offset(500, 0));
      await tester.pumpAndSettle();
      await tester.ensureVisible(elements);
      await tester.pumpAndSettle();
      await tester.drag(elements, const Offset(500, 0));
      await tester.pumpAndSettle();
      expect(prefs.getDouble('ui_text_scale'), 1.25);
      expect(prefs.getDouble('ui_element_scale'), 1.15);
      expect(
        MediaQuery.textScalerOf(tester.element(elements)).scale(20),
        closeTo(40, .01),
      );
      expect(UiDensity.of(tester.element(elements)), 1.15);

      final restarted = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      addTearDown(restarted.dispose);
      expect(restarted.read(displayScaleProvider('ui_text_scale')), 1.25);
      expect(restarted.read(displayScaleProvider('ui_element_scale')), 1.15);

      await tester.ensureVisible(reset);
      await tester.pumpAndSettle();
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(prefs.getDouble('ui_text_scale'), 1);
      expect(prefs.getDouble('ui_element_scale'), 1);
      expect(
        MediaQuery.textScalerOf(tester.element(elements)).scale(20),
        closeTo(32, .01),
      );
      expect(UiDensity.of(tester.element(elements)), 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home prioritizes the name and short search hint at 200% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, '/home');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('home-greeting'))).data,
      'Ali',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('home-search-input')))
          .decoration
          ?.hintText,
      'Search',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home quick access cards keep words intact at 320 and 360dp', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final width in [320.0, 360.0]) {
      tester.view.physicalSize = Size(width, 844);
      for (final scale in [1.0, 1.3, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        container
            .read(displayScaleProvider('ui_text_scale').notifier)
            .set(scale == 1 ? 1 : 1.25);
        container
            .read(displayScaleProvider('ui_element_scale').notifier)
            .set(1.15);
        await open(tester, '/home');
        expect(find.text('Notes, MCQs & past papers'), findsNothing);
        expect(find.text('Popular subjects'), findsNothing);
        final title = find.text('Quick access');
        await tester.scrollUntilVisible(
          title,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        for (final label in ['Past papers', 'Workspace']) {
          final finder = find.text(label);
          await tester.ensureVisible(finder);
          final paragraph = tester.renderObject<RenderParagraph>(finder);
          for (final match in RegExp(r'\S+').allMatches(label)) {
            final boxes = paragraph.getBoxesForSelection(
              TextSelection(baseOffset: match.start, extentOffset: match.end),
            );
            expect(
              boxes.length,
              1,
              reason: '${match.group(0)} at ${width}dp / $scale×',
            );
          }
        }
        if (const bool.fromEnvironment('HYZEN_CAPTURE_QA') &&
            width == 360 &&
            scale == 1.3) {
          await Scrollable.ensureVisible(tester.element(title), alignment: .25);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(HyzenApp),
            matchesGoldenFile('../qa/reference/after/home-note8-large.png'),
          );
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets(
    'core screens fit narrow phones with maximum app and Android sizes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      container.read(displayScaleProvider('ui_text_scale').notifier).set(1.25);
      container
          .read(displayScaleProvider('ui_element_scale').notifier)
          .set(1.15);

      for (final width in [320.0, 360.0]) {
        tester.view.physicalSize = Size(width, 844);
        for (final path in [
          '/settings',
          '/study',
          '/pdf-studio',
          '/downloads',
          '/study-progress',
          '/notifications',
          '/search',
        ]) {
          await open(tester, path);
          expect(tester.takeException(), isNull, reason: '$path at ${width}dp');
          final scrollable = find.byType(Scrollable).first;
          for (var i = 0; i < 3; i++) {
            await tester.drag(scrollable, const Offset(0, -580));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '$path at ${width}dp after scroll',
            );
          }
        }
      }
    },
  );

  testWidgets(
    'Home and shared account headers use the signed-in account photo',
    (tester) async {
      accountPhoto = 'https://example.org/avatar.png';
      for (final route in ['/home', '/study', '/downloads']) {
        await open(tester, route);
        final avatars = tester.widgetList<ProfileAvatar>(
          find.byType(ProfileAvatar),
        );
        expect(
          avatars.map((avatar) => avatar.photoUrl),
          contains(accountPhoto),
          reason: route,
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('push inbox deduplicates receipt and preserves read status', (
    tester,
  ) async {
    await open(tester, '/home');
    final inbox = container.read(notificationsProvider.notifier);
    const message = {
      'id': 'push_same-provider-id',
      'title': 'New material',
      'body': 'Notes ready',
      'url': '/study',
    };
    inbox.receivePush(message);
    inbox.receivePush(message);
    expect(
      container
          .read(notificationsProvider)
          .where((m) => m['id'] == message['id'])
          .length,
      1,
    );
    inbox.receivePush({...message, 'opened': true});
    inbox.receivePush(message);
    expect(
      container
          .read(notificationsProvider)
          .singleWhere((m) => m['id'] == message['id'])['read'],
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'date ribbon keeps two-digit dates on one line at 320dp and 200% text',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 288,
                child: StudyWeekRibbon(
                  now: DateTime(2026, 11, 17),
                  days: const {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var day = 16; day <= 22; day++) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text('$day'),
        );
        expect(
          paragraph
              .getBoxesForSelection(
                const TextSelection(baseOffset: 0, extentOffset: 2),
              )
              .map((box) => box.top)
              .toSet()
              .length,
          1,
          reason: '$day must remain a single readable date',
        );
      }
      expect(tester.takeException(), isNull);
    },
  );
  test('HOME-03 time greeting boundaries', () {
    expect(homeGreeting(DateTime(2026, 1, 1, 6)), 'Good morning');
    expect(homeGreeting(DateTime(2026, 1, 1, 12)), 'Good afternoon');
    expect(homeGreeting(DateTime(2026, 1, 1, 17)), 'Good evening');
  });
  testWidgets(
    'HOME-01 reference artwork, real date and personalized header follows appearance',
    (tester) async {
      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        container.read(themeModeProvider.notifier).set(mode);
        await open(tester, '/home');
        expect(find.byType(HomeAtmosphere), findsOneWidget);
        final greeting = tester.widget<Text>(
          find.byKey(const ValueKey('home-greeting')),
        );
        expect(greeting.data, 'Ali');
        expect(find.text('Today 1 Jan'), findsNothing);
        expect(greeting.style!.color, isNot(HColors.mint));
        expect(find.text('Good evening'), findsOneWidget);
        final accountAction = tester.getSize(
          find.byTooltip('Profile & settings'),
        );
        expect(accountAction.width, greaterThanOrEqualTo(48));
        expect(accountAction.height, greaterThanOrEqualTo(48));
        expect(find.byKey(const ValueKey('home-hero-art')), findsOneWidget);
        expect(find.text('More from Hyzen'), findsNothing);
        expect(find.text('About Hyzen'), findsNothing);
        expect(find.text('Contact us'), findsNothing);
        final search = find.byTooltip('Search academic resources');
        expect(
          Theme.of(tester.element(search)).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets('Avatar opens Profile and Settings returns to the same profile', (
    tester,
  ) async {
    container.read(themeModeProvider.notifier).set(ThemeMode.light);
    await open(tester, '/home');
    await tester.tap(find.byTooltip('Profile & settings'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('My orders'), findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(ProfileScreen))).brightness,
      Brightness.light,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('Home omits announcements with either preference', (
    tester,
  ) async {
    await open(tester, '/home');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Test academic announcement'), findsNothing);
    container.read(boolPrefProvider('pref_announcements').notifier).set(false);
    await tester.pumpAndSettle();
    expect(find.text('Test academic announcement'), findsNothing);
    expect(prefs.getBool('pref_announcements'), isFalse);
  });
  testWidgets(
    'Home Clear requires confirmation before changing recent history',
    (tester) async {
      final saved = File('${temp.path}/keep.pdf');
      await tester.runAsync(() async {
        await saved.writeAsString('%PDF-');
        await container
            .read(recentProvider.notifier)
            .touch(
              const FileRef(
                kind: LibraryKind.notes,
                title: 'Recent revision',
                url: 'https://example.org/recent.pdf',
              ),
            );
        await JsonBox(Boxes.downloads).put(
          'keep',
          DownloadRecord(
            key: 'keep',
            kind: LibraryKind.notes,
            title: 'Keep',
            sourceUrl: 'https://example.org/keep.pdf',
            status: DownloadStatus.ready,
            localPath: saved.path,
          ).toMap(),
        );
      });
      await open(tester, '/home');
      await tester.scrollUntilVisible(
        find.text('Continue reading'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Continue reading'), findsOneWidget);
      expect(find.text('Recent revision'), findsOneWidget);
      final clear = find.text('Clear');
      await tester.scrollUntilVisible(
        clear,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(clear), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.text('Clear recent history?'), findsOneWidget);
      expect(container.read(recentProvider), isNotEmpty);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(container.read(recentProvider), isNotEmpty);
      expect(container.read(downloadsProvider), contains('keep'));
      expect(await tester.runAsync(saved.exists), isTrue);
    },
  );
  testWidgets('HOME-07/08 real search and Quick Access routes', (tester) async {
    for (final entry in <String, String>{
      'Search academic resources': '/search',
      'Study Library': '/study',
      'Office Workspace': '/pdf-studio',
      'Downloads': '/downloads',
      'Shop': '/shop',
    }.entries) {
      await open(tester, '/home');
      final Finder target;
      if (entry.key == 'Search academic resources') {
        target = find.byTooltip(entry.key);
      } else {
        final dock = switch (entry.key) {
          'Study Library' => 'study',
          'Office Workspace' => 'office',
          _ => entry.key.toLowerCase(),
        };
        target = find.byKey(ValueKey('dock-$dock'));
      }
      if (entry.key == 'Search academic resources') {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            target,
            160,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await Scrollable.ensureVisible(tester.element(target), alignment: .5);
      }
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        entry.value,
      );
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
    'HOME-09/15/16 real persisted download and recent providers feed Home',
    (tester) async {
      await tester.runAsync(() async {
        for (final entry in [
          DownloadRecord(
            key: 'active',
            kind: LibraryKind.notes,
            title: 'Active',
            sourceUrl: 'https://example.org/active.pdf',
            status: DownloadStatus.downloading,
          ),
          DownloadRecord(
            key: 'saved',
            kind: LibraryKind.notes,
            title: 'Saved',
            sourceUrl: 'https://example.org/saved.pdf',
            status: DownloadStatus.ready,
            localPath: '${temp.path}/saved.pdf',
            unopened: true,
          ),
        ]) {
          if (entry.localPath != null) {
            await File(entry.localPath!).writeAsString('%PDF-');
          }
          await JsonBox(Boxes.downloads).put(entry.key, entry.toMap());
        }
        await container
            .read(recentProvider.notifier)
            .touch(
              const FileRef(
                kind: LibraryKind.notes,
                title: 'Actual recent notes',
                url: 'https://example.org/recent.pdf',
              ),
            );
      });
      await open(tester, '/home');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('1 Saved'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('1 Saved'), findsOneWidget);
      expect(find.text('1 New'), findsOneWidget);
      expect(
        find.text('1 Downloading'),
        findsNothing,
        reason: 'Interrupted transfers restore as paused',
      );
      await tester.scrollUntilVisible(
        find.text('Actual recent notes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Actual recent notes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'HOME-06/13/14/16 responsive Home supports long content and reduced motion',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(
        () => container
            .read(recentProvider.notifier)
            .touch(
              const FileRef(
                kind: LibraryKind.notes,
                title:
                    'A very long pharmaceutical chemistry examination revision filename for the second professional year',
                url: 'https://example.org/long.pdf',
              ),
            ),
      );
      await open(tester, '/home');
      await tester.scrollUntilVisible(
        find.text('Continue reading'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(SubjectDiscovery), findsNothing);
      expect(find.textContaining('A very long pharmaceutical'), findsOneWidget);
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.byType(HCard), findsWidgets);
    },
  );
  testWidgets('HOME-18 About, Contact and Blog routes remain available', (
    tester,
  ) async {
    for (final path in ['/about', '/contact', '/blog']) {
      await open(tester, path);
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        path,
      );
      expect(find.text('This page could not be found'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
    'HOME-11 renderer reports success once and never for a failed open',
    (tester) async {
      final file = File('${temp.path}/readable.txt');
      await tester.runAsync(
        () => file.writeAsString('Readable saved academic notes'),
      );
      var opened = 0;
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: OfflinePdf(path: file.path, onOpened: () => opened++),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();
      expect(find.text('Readable saved academic notes'), findsOneWidget);
      expect(opened, 1);
      await tester.pumpAndSettle();
      expect(opened, 1);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: OfflinePdf(
              key: const ValueKey('missing'),
              path: '${temp.path}/missing.txt',
              onOpened: () => opened++,
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();
      expect(find.text('Could not read this document.'), findsOneWidget);
      expect(opened, 1);
    },
  );
  testWidgets(
    'announcement toggle persists between settings and account info',
    (tester) async {
      await open(tester, '/settings');
      final announcements = find.byWidgetPredicate(
        (widget) =>
            widget is AccountToggle && widget.label == 'Show announcements',
      );
      await tester.scrollUntilVisible(
        announcements,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(announcements);
      await tester.pumpAndSettle();
      expect(prefs.getBool('pref_announcements'), isFalse);
      container.read(routerProvider).go('/profile/info');
      await tester.pumpAndSettle();
      expect(
        tester.widget<AccountToggle>(find.byType(AccountToggle)).value,
        isFalse,
      );
      final email = tester.widget<SettingsRow>(
        find.byWidgetPredicate((w) => w is SettingsRow && w.title == 'Email'),
      );
      expect(email.value, 'student@example.org');
      expect(email.onTap, isNull);
      await tester.ensureVisible(find.text('Change Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change Photo'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('account surfaces fit narrow screens at large text sizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.resetViewInsets);
    for (final path in [
      '/profile',
      '/profile/info',
      '/settings',
      '/profile/edit',
    ]) {
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      await open(tester, path);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: path);
      for (var scroll = 0; scroll < 4; scroll++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$path scroll $scroll');
      }
    }
  });

  testWidgets('Downloads uses a compact panda header with a saved-file count', (
    tester,
  ) async {
    await open(tester, '/downloads');
    expect(find.byType(HyzenBrandIcon), findsOneWidget);
    expect(find.text('Your offline library'), findsNothing);
    expect(find.text('0 saved · 0 B'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all app sections load real screens', (tester) async {
    for (final path in [
      '/home',
      '/study',
      '/search',
      '/pdf-studio',
      '/downloads',
      '/profile',
    ]) {
      await open(tester, path);
      expect(tester.takeException(), isNull, reason: path);
      expect(find.textContaining('Screen coming soon'), findsNothing);
    }
  });
  testWidgets(
    'NAV-01/02 compact pill dock keeps five accessible destinations',
    (tester) async {
      await open(tester, '/home');
      final dock = find.byKey(const ValueKey('main-dock'));
      expect(find.byType(NavigationBar), findsNothing);
      final buttons = find.descendant(of: dock, matching: find.byType(InkWell));
      expect(buttons, findsNWidgets(5));
      expect(DockDestination.values.map((d) => d.label).toList(), [
        'Home',
        'Study',
        'Office Workspace',
        'Shop',
        'Downloads',
      ]);
      double previous = -1;
      for (final destination in DockDestination.values) {
        final target = find.byKey(ValueKey('dock-${destination.name}'));
        final rect = tester.getRect(target);
        expect(rect.left, greaterThan(previous));
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
        previous = rect.left;
      }
      final surface = find.descendant(
        of: dock,
        matching: find.byType(Material),
      );
      expect(
        tester.widget<Material>(surface.first).shape,
        isA<StadiumBorder>(),
      );
      expect(
        find.descendant(of: dock, matching: find.text('Home')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dock, matching: find.text('Study')),
        findsNothing,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('dock-home'))).width,
        greaterThan(
          tester.getSize(find.byKey(const ValueKey('dock-study'))).width,
        ),
      );
    },
  );

  testWidgets(
    'NAV-03/04/05 Study hub, independent Downloads and center workspace',
    (tester) async {
      await open(tester, '/home');
      for (final destination in [
        DockDestination.study,
        DockDestination.downloads,
        DockDestination.office,
      ]) {
        await tester.tap(find.byTooltip(destination.label));
        await tester.pumpAndSettle();
        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          destination.route,
        );
        for (final item in DockDestination.values) {
          expect(
            tester
                .widget<Semantics>(find.byKey(ValueKey('dock-${item.name}')))
                .properties
                .selected,
            item == destination,
          );
        }
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byTooltip('Study'));
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsWidgets);
      expect(find.text('MCQs'), findsWidgets);
      for (final path in [
        '/study/notes',
        '/study/special',
        '/study/mcqs',
        '/study/papers',
      ]) {
        container.read(routerProvider).go(path);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Semantics>(find.byKey(const ValueKey('dock-study')))
              .properties
              .selected,
          isTrue,
        );
        expect(
          tester
              .widget<Semantics>(find.byKey(const ValueKey('dock-downloads')))
              .properties
              .selected,
          isFalse,
        );
      }
    },
  );

  testWidgets(
    'Downloads separates paused and failed files and resets filters',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final status in [DownloadStatus.paused, DownloadStatus.failed]) {
        final record = DownloadRecord(
          key: status.name,
          kind: LibraryKind.notes,
          title: status == DownloadStatus.paused
              ? 'Clinical pharmacy'
              : 'Biochemistry',
          sourceUrl: 'https://example.org/${status.name}.pdf',
          status: status,
          sizeBytes: status == DownloadStatus.paused ? 3145728 : 0,
          totalBytes: 8388608,
        );
        await tester.runAsync(
          () => JsonBox(Boxes.downloads).put(record.key, record.toMap()),
        );
      }
      await open(tester, '/downloads');
      expect(find.text('Paused · 37%'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      await tester.tap(find.text('Failed'));
      await tester.pumpAndSettle();
      expect(find.text('Clinical pharmacy'), findsNothing);
      expect(find.text('Biochemistry'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Delete all local copies'), findsNothing);
      await tester.tap(find.text('Saved'));
      await tester.pumpAndSettle();
      expect(find.text('No saved downloads yet'), findsOneWidget);
      await tester.ensureVisible(find.text('Reset search and filters'));
      await tester.tap(find.text('Reset search and filters'));
      await tester.pumpAndSettle();
      expect(find.text('Resume'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'NAV-06 Study child stack and Downloads filters survive tab switches',
    (tester) async {
      const child = '/study/notes/id-0/id-1/id-2/id-3/id-4';
      final record = DownloadRecord(
        key: 'retained',
        kind: LibraryKind.notes,
        title: 'Retained download',
        sourceUrl: 'https://example.org/retained.pdf',
        status: DownloadStatus.paused,
        progress: .4,
        sizeBytes: 400,
        totalBytes: 1000,
      );
      await tester.runAsync(
        () => JsonBox(Boxes.downloads).put(record.key, record.toMap()),
      );
      await open(tester, child);
      expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('dock-study')))
            .properties
            .selected,
        isTrue,
      );
      await tester.tap(find.byTooltip('Downloads'));
      await tester.pumpAndSettle();
      final controller = container.read(downloadsProvider.notifier);
      expect(container.read(downloadsProvider)['retained']?.progress, .4);
      await tester.enterText(find.byType(TextField).first, 'Retained');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byTooltip('Study'));
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        child,
      );
      expect(find.text('Insulin Notes'), findsOneWidget);
      await tester.tap(find.byTooltip('Downloads'));
      await tester.pumpAndSettle();
      expect(
        identical(controller, container.read(downloadsProvider.notifier)),
        isTrue,
      );
      expect(container.read(downloadsProvider)['retained']?.progress, .4);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        'Retained',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search starts empty after re-entry and a new session', (
    tester,
  ) async {
    await open(tester, '/search');
    await tester.enterText(find.byType(TextField).first, 'Insulin');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Insulin Notes'), findsWidgets);
    container.read(routerProvider).go('/home');
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/search');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
    await tester.enterText(find.byType(TextField).first, 'old query');
    container.read(sessionRevisionProvider.notifier).state++;
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  test('text size starts at 13 and restores the chosen numeric size', () async {
    expect(container.read(textSizeProvider), 13);
    await container.read(textSizeProvider.notifier).set(16);
    expect(prefs.getInt('app_text_size'), 16);
    container.invalidate(textSizeProvider);
    expect(container.read(textSizeProvider), 16);
  });

  testWidgets(
    'NAV-07 auxiliary routes retain access and account hides the dock',
    (tester) async {
      for (final path in [
        '/search',
        '/profile',
        '/profile/info',
        '/profile/edit',
        '/settings',
      ]) {
        await open(tester, path);
        expect(
          container
              .read(routerProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          path,
        );
        expect(
          find.byType(MainDock),
          path.startsWith('/profile') || path == '/settings'
              ? findsNothing
              : findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: path);
      }
    },
  );

  testWidgets(
    'NAV-08/09 narrow dock, large text, safe area and reduced motion',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      DockDestination selected = DockDestination.home;
      for (final reduce in [false, true]) {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(320, 900),
                  textScaler: TextScaler.linear(2),
                  padding: const EdgeInsets.only(bottom: 24),
                  disableAnimations: reduce,
                ),
                child: StatefulBuilder(
                  builder: (context, setState) => Scaffold(
                    bottomNavigationBar: MainDock(
                      path: selected.route,
                      onSelected: (value) => setState(() => selected = value),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final destination in [
          DockDestination.office,
          DockDestination.downloads,
        ]) {
          await tester.tap(find.byTooltip(destination.label));
          await tester.pump(const Duration(milliseconds: 10));
          expect(
            selected,
            destination,
            reason: 'Animation must not delay navigation',
          );
        }
        if (reduce) {
          for (final scale in tester.widgetList<AnimatedScale>(
            find.byType(AnimatedScale),
          )) {
            expect(scale.duration, Duration.zero);
            expect(scale.scale, 1);
          }
        }
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byKey(const ValueKey('main-dock'))).bottom,
          876,
        );
        for (final destination in DockDestination.values) {
          expect(
            tester
                .getSize(find.byKey(ValueKey('dock-${destination.name}')))
                .width,
            greaterThanOrEqualTo(48),
          );
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('Sign up validates credentials before student details', (
    tester,
  ) async {
    final guest = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        profileProvider.overrideWith((ref) => Stream.value(null)),
        contentProvider.overrideWith(
          (ref, key) =>
              Stream.value(const ContentSnapshot(value: {}, fromCache: false)),
        ),
      ],
    );
    addTearDown(guest.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: guest, child: const HyzenApp()),
    );
    await pumpAuth(tester);
    guest.read(routerProvider).go('/login');
    await pumpAuth(tester);

    await tester.ensureVisible(find.text('Sign up'));
    await tester.tap(find.text('Sign up'));
    await pumpAuth(tester);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    for (final entry in [
      'Student Example',
      'study@example.org',
      'Student1234',
      'Student1234',
    ].asMap().entries) {
      await tester.enterText(fields.at(entry.key), entry.value);
    }
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await pumpAuth(tester);
    await tester.ensureVisible(find.text('Sign up'));
    await tester.tap(find.text('Sign up'));
    await pumpAuth(tester);
    expect(find.text('Personal details'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'NAV-10 signed-out Login and password recovery routes remain usable',
    (tester) async {
      final guest = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          profileProvider.overrideWith((ref) => Stream.value(null)),
          contentProvider.overrideWith(
            (ref, key) => Stream.value(
              const ContentSnapshot(value: {}, fromCache: false),
            ),
          ),
        ],
      );
      addTearDown(guest.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: guest, child: const HyzenApp()),
      );
      await pumpAuth(tester);
      guest.read(routerProvider).go('/login');
      await pumpAuth(tester);
      expect(find.byType(TextFormField), findsNothing);
      await tester.ensureVisible(find.text('I already have an account'));
      await tester.tap(find.text('I already have an account'));
      await pumpAuth(tester);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.byKey(const ValueKey('login-panda-hero')), findsOneWidget);
      expect(find.byType(MainDock), findsNothing);
      await tester.enterText(
        find.byType(TextFormField).first,
        'student@example.org',
      );
      await tester.tap(find.byTooltip('Show password'));
      await pumpAuth(tester);
      expect(find.byTooltip('Hide password'), findsOneWidget);
      await tester.ensureVisible(find.text('Forgot password?'));
      await pumpAuth(tester);
      await tester.tap(find.text('Forgot password?'));
      await pumpAuth(tester);
      expect(find.text('Forgot your password?'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .initialValue,
        'student@example.org',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('account surfaces follow the selected light or dark appearance', (
    tester,
  ) async {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      container.read(themeModeProvider.notifier).set(mode);
      for (final path in ['/profile', '/profile/info', '/settings']) {
        await open(tester, path);
        final context = tester.element(find.byType(AccountPage));
        expect(
          Theme.of(context).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        if (path == '/profile') {
          expect(find.text('Focus this week'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.byType(SettingsCard),
            160,
            scrollable: find.byType(Scrollable).first,
          );
        }
        final cards = find.descendant(
          of: find.byType(SettingsCard).first,
          matching: find.byType(Material),
        );
        final raised = tester
            .widget<SettingsCard>(find.byType(SettingsCard).first)
            .raised;
        expect(
          tester.widget<Material>(cards.first).color,
          mode == ThemeMode.dark
              ? (raised ? AccountStyle.raised : AccountStyle.card)
              : HColors.surface,
        );
        expect(prefs.getString('theme_mode'), mode.name);
        expect(tester.takeException(), isNull);
      }
    }
  });
  testWidgets('narrow phone layouts and large text remain usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // Long Study titles intentionally marquee. Freeze motion for layout QA.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, '/home');
    await tester.runAsync(
      () => container.read(parsedLibraryProvider(LibraryKind.notes).future),
    );
    for (final path in [
      '/home',
      '/study',
      '/study/notes',
      '/pdf-studio',
      '/search',
      '/downloads',
      '/profile',
    ]) {
      await open(tester, path);
      expect(tester.takeException(), isNull, reason: path);
    }
  });
  testWidgets('every library level resolves through the router', (
    tester,
  ) async {
    await open(tester, '/study/notes/id-0/id-1/id-2/id-3/id-4');
    expect(find.text('Insulin Notes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('blog, about, contact and safe missing viewer render', (
    tester,
  ) async {
    for (final path in [
      '/blog',
      '/blog/b1',
      '/about',
      '/contact',
      '/viewer',
      '/settings',
      '/shop',
      '/cart',
      '/orders',
    ]) {
      await open(tester, path);
      expect(tester.takeException(), isNull, reason: path);
    }
  });
  testWidgets(
    'Android back returns to Home from a tab and pops one library level',
    (tester) async {
      await open(tester, '/study');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/home',
      );
      await open(tester, '/study/notes/id-0/id-1/id-2');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/study/notes/id-0/id-1',
      );
      await open(tester, '/home');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Keep studying'), findsOneWidget);
      await tester.tap(find.text('Keep studying'));
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/home',
      );
    },
  );
  testWidgets('Android back from Settings stays in the app and returns Home', (
    tester,
  ) async {
    await open(tester, '/settings');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      container.read(routerProvider).routeInformationProvider.value.uri.path,
      '/home',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('Android back from Create PDF returns to the workspace', (
    tester,
  ) async {
    const camera = MethodChannel('com.hyzen.pharmd/camera_pages');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(camera, (_) async => <String>[]);
    addTearDown(() => messenger.setMockMethodCallHandler(camera, null));
    await open(tester, '/pdf-studio');
    container.read(routerProvider).push('/create-pdf');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      container.read(routerProvider).routeInformationProvider.value.uri.path,
      '/pdf-studio',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'external history id resolves without route extras or a signed-in account',
    (tester) async {
      final guest = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          profileProvider.overrideWith((ref) => Stream.value(null)),
          contentProvider.overrideWith(
            (ref, key) => Stream.value(
              const ContentSnapshot(value: {}, fromCache: false),
            ),
          ),
        ],
      );
      addTearDown(guest.dispose);
      await tester.runAsync(
        () => guest
            .read(externalHistoryProvider.notifier)
            .add(
              ExternalDocument(
                'fixture-id',
                'External lecture.txt',
                '/tmp/external-lecture.txt',
                DateTime.now(),
              ),
            ),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(container: guest, child: const HyzenApp()),
      );
      await tester.pumpAndSettle();
      guest.read(routerProvider).go('/imported-viewer?id=fixture-id');
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('External lecture.txt'), findsOneWidget);
      expect(find.text('This page could not be found'), findsNothing);
      expect(
        guest.read(routerProvider).routeInformationProvider.value.uri.path,
        '/imported-viewer',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Home quick actions open notes camera scanner and downloads', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const camera = MethodChannel('com.hyzen.pharmd/camera_pages');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      camera,
      (_) async => <String>[],
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        camera,
        null,
      ),
    );
    for (final action in [
      ('notes', '/study/notes', LibraryLevelScreen),
      ('scan', '/create-pdf?source=camera', ScanPdfScreen),
      ('downloads', '/downloads', DownloadsScreen),
    ]) {
      await open(tester, '/home');
      final button = find.byKey(ValueKey('home-action-${action.$1}'));
      await Scrollable.ensureVisible(tester.element(button), alignment: .5);
      await tester.pumpAndSettle();
      final size = tester.getSize(button);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await tester.tap(button);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      final screen = find.byType(action.$3);
      expect(screen, findsOneWidget);
      expect(
        GoRouterState.of(tester.element(screen)).uri.toString(),
        action.$2,
      );
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
    'calendar and streak adapt to phone/tablet widths and large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final width in [320.0, 360.0, 390.0, 430.0, 800.0]) {
        for (final scale in [1.0, 2.0]) {
          tester.view.physicalSize = Size(width, 844);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          for (final route in [
            '/study-calendar',
            '/study-streak',
            '/study-progress',
          ]) {
            await open(tester, route);
            expect(
              tester.takeException(),
              isNull,
              reason: '$route at $width / $scale',
            );
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -580),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '$route after scroll at $width / $scale',
            );
          }
        }
      }
    },
  );
  testWidgets(
    'Empty calendar keeps a single centered action and only today filled',
    (tester) async {
      await open(tester, '/study-calendar');
      expect(find.textContaining('Nothing planned'), findsNothing);
      final add = find.ancestor(
        of: find.text('Add event'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      expect(add, findsOneWidget);
      expect(
        tester.getCenter(add).dx,
        closeTo(tester.getCenter(find.byType(StudyCalendarScreen)).dx, 1),
      );
      final today = find
          .ancestor(
            of: find.text('${DateTime.now().day}'),
            matching: find.byType(AnimatedContainer),
          )
          .first;
      expect(
        (tester.widget<AnimatedContainer>(today).decoration as BoxDecoration)
            .color,
        HColors.notebookYellow,
      );
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('Next'), findsOneWidget);
    },
  );

  testWidgets(
    'Home Add event opens the editor once and Cancel returns to calendar',
    (tester) async {
      await open(tester, '/home');
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('home-add-event')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('home-add-event'))),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-add-event')));
      await tester.pumpAndSettle();
      expect(find.text('Event name'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(StudyCalendarScreen), findsOneWidget);
      expect(find.text('Event name'), findsNothing);
    },
  );
  testWidgets('Home Add event stays centered and uses the swiped week', (
    tester,
  ) async {
    await open(tester, '/home');
    final ribbon = find.byType(StudyWeekRibbon);
    await tester.scrollUntilVisible(
      ribbon,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(ribbon), alignment: .5);
    await tester.pumpAndSettle();
    final add = find.byKey(const ValueKey('home-add-event'));
    final pager = find.descendant(of: ribbon, matching: find.byType(PageView));
    final center = tester.getCenter(add);
    expect(center.dx, closeTo(tester.getCenter(pager).dx, 1));
    await tester.drag(pager, Offset(-tester.getSize(pager).width * .8, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(add), center);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<StudyCalendarScreen>(
            find.byType(StudyCalendarScreen, skipOffstage: false),
          )
          .initialDate,
      DateTime(2026, 1, 8),
    );
    expect(find.text('Event name'), findsOneWidget);
  });

  testWidgets('calendar opens selected Home date and colors its event pill', (
    tester,
  ) async {
    qaClock = DateTime(2026, 11, 18);
    await open(tester, '/home');
    await tester.scrollUntilVisible(
      find.byType(StudyWeekRibbon),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.byType(StudyWeekRibbon)),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(StudyWeekRibbon),
        matching: find.text('18'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(StudyCalendarScreen), findsOneWidget);
    expect(
      GoRouterState.of(
        tester.element(find.byType(StudyCalendarScreen)),
      ).uri.queryParameters['date'],
      '2026-11-18',
    );
    await container
        .read(calendarProvider)
        .put(
          PlannerEvent(
            id: 'exam-fixture',
            title: 'Pharmacology paper',
            at: DateTime(2026, 11, 18, 9),
            color: 0xffd46a61,
            kind: 'Exam',
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('Pharmacology paper'), findsOneWidget);
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    final boxes = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(StudyWeekRibbon),
        matching: find.byType(Container),
      ),
    );
    expect(
      boxes.any(
        (c) =>
            c.decoration is BoxDecoration &&
            (c.decoration as BoxDecoration).color == const Color(0xffd46a61),
      ),
      isTrue,
    );
    expect(container.read(studyTrackerProvider).running, isFalse);
  });
  testWidgets('a confirmed daily claim puts the panda and date in a bubble', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final parent = container;
    final cloud = _StreakCloud();
    container = ProviderContainer(
      parent: parent,
      overrides: [
        rewardProvider.overrideWith(
          (ref) => RewardController(prefs, 'streak-test', cloud),
        ),
      ],
    );
    await open(tester, '/home');
    expect(find.text('Start a streak'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-claim-streak')),
        matching: find.text('Claim'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-claim-streak')));
    await tester.pumpAndSettle();
    final today = find.byKey(
      ValueKey('streak-day-${container.read(rewardProvider).today}'),
    );
    final labels = [
      'Day streak',
      'My Points',
      'My Rank',
    ].map((label) => tester.getTopLeft(find.text(label)).dy);
    expect(labels.toSet(), hasLength(1));
    expect(find.bySemanticsLabel('Day streak'), findsOneWidget);
    expect(tester.widget<StreakDay>(today).claimed, isFalse);
    final claim = find.byKey(const ValueKey('claim-daily-points'));
    await tester.ensureVisible(claim);
    await tester.pumpAndSettle();
    await tester.tap(claim);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('streak-celebration')), findsOneWidget);
    await tester.tap(find.text('Lovely'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(today);
    await tester.pumpAndSettle();
    expect(tester.widget<StreakDay>(today).claimed, isTrue);
    expect(cloud.claimed, hasLength(1));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 720));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.bySemanticsLabel('Day streak')).value, '1');
    expect(
      tester.getSemantics(find.bySemanticsLabel('My Points')).value,
      '100',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    container.dispose();
    container = parent;
  });

  testWidgets('points bubble opens rewards without changing confirmed wallet', (
    tester,
  ) async {
    await open(tester, '/home');
    container.read(rewardProvider).apply({
      'today': container.read(rewardProvider).today,
      'points': 950,
      'streak': 7,
      'bestStreak': 7,
      'claimedDays': [container.read(rewardProvider).today],
      'claimedMilestones': [5],
    });
    await tester.pumpAndSettle();
    expect(find.text('950 pts'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('home-claim-streak')),
        matching: find.text('Claim'),
      ),
      findsNothing,
    );
    await tester.tap(find.text('950 pts'));
    await tester.pumpAndSettle();
    expect(find.text('950 pts'), findsNothing);
    expect(find.text('Your daily streak'), findsOneWidget);
    expect(container.read(rewardProvider).points, 950);
  });
  testWidgets(
    'Daily Challenge opens progress without starting a manual session',
    (tester) async {
      await open(tester, '/home');
      await tester.tap(find.byKey(const ValueKey('home-focus-card')));
      await tester.pumpAndSettle();
      expect(container.read(studyTrackerProvider).running, isFalse);
      expect(
        GoRouterState.of(
          tester.element(find.byType(StudyProgressScreen)),
        ).uri.path,
        '/study-progress',
      );
      container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/home',
      );
      expect(container.read(studyTrackerProvider).running, isFalse);
      container.read(studyTrackerProvider).pause();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Home inline search filters and carries query to full search', (
    tester,
  ) async {
    await open(tester, '/home');
    final search = find.byKey(const ValueKey('home-search-input'));
    await tester.ensureVisible(search);
    await tester.enterText(search, 'Insulin');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    for (final scope in ['notes', 'books', 'lectures', 'downloads']) {
      expect(find.byKey(ValueKey('search-scope-$scope')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('search-scope-notes')));
    await tester.pumpAndSettle();
    expect(find.text('Insulin Notes'), findsOneWidget);
    await tester.ensureVisible(find.text('View all results'));
    await tester.tap(find.text('View all results'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);
    final field = tester.widget<TextField>(
      find.descendant(
        of: find.byType(HSearchField),
        matching: find.byType(TextField),
      ),
    );
    expect(field.controller?.text, 'Insulin');
    expect(find.text('Insulin Notes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('keyboard search submission retains the selected category', (
    tester,
  ) async {
    await open(tester, '/home');
    final input = find.byKey(const ValueKey('home-search-input'));
    await Scrollable.ensureVisible(tester.element(input), alignment: .35);
    await tester.pumpAndSettle();
    await tester.enterText(input, 'Pharmacology');
    await tester.pump(const Duration(milliseconds: 250));
    final books = find.byKey(const ValueKey('search-scope-books'));
    await Scrollable.ensureVisible(tester.element(books), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(books);
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(input), alignment: .35);
    await tester.pumpAndSettle();
    await tester.tap(input);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SearchScreen>(find.byType(SearchScreen)).initialScope.name,
      'books',
    );
    expect(
      tester.widget<SearchScreen>(find.byType(SearchScreen)).initialQuery,
      'Pharmacology',
    );
  });
  testWidgets('hold previews preserve Home until explicitly opened', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final name in ['Study Library', 'Office Workspace']) {
      await open(tester, '/home');
      final card = find.byKey(
        ValueKey(
          name == 'Study Library' ? 'home-action-notes' : 'home-action-tools',
        ),
      );
      await Scrollable.ensureVisible(tester.element(card), alignment: .5);
      await tester.pumpAndSettle();
      await tester.longPress(card);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('card-hold-preview')), findsOneWidget);
      expect(find.text(name), findsOneWidget);
      expect(
        container.read(routerProvider).routeInformationProvider.value.uri.path,
        '/home',
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      if (const bool.fromEnvironment('HYZEN_CAPTURE_QA')) {
        await expectLater(
          find.byType(HyzenApp),
          matchesGoldenFile(
            '../qa/reference/after/hold-${name.startsWith('Study') ? 'study' : 'office'}.png',
          ),
        );
      }
      await tester.tap(find.byTooltip('Close preview'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('card-hold-preview')), findsNothing);
    }
  });
  testWidgets('display sliders retain Android text scaling', (tester) async {
    await container.read(textSizeProvider.notifier).set(6);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, '/home');
    expect(
      MediaQuery.textScalerOf(
        tester.element(find.byType(HomeScreen)),
      ).scale(14),
      21,
    );
    await open(tester, '/settings');
    expect(find.byKey(const ValueKey('ui_text_scale')), findsOneWidget);
    expect(find.byKey(const ValueKey('ui_element_scale')), findsOneWidget);
  });
  testWidgets('notification unread filter and read-all update real inbox', (
    tester,
  ) async {
    await open(tester, '/notifications');
    final inbox = container.read(notificationsProvider.notifier);
    inbox.readAll();
    inbox.receivePush({
      'id': 'test-polish-new',
      'title': 'New lecture',
      'body': 'A new class is available',
      'url': '',
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unread · 1'));
    await tester.pumpAndSettle();
    expect(find.text('New lecture'), findsOneWidget);
    await tester.tap(find.text('Read all'));
    await tester.pumpAndSettle();
    expect(find.text('New lecture'), findsNothing);
    expect(find.text('You’re up to date'), findsOneWidget);
  });
  testWidgets(
    'hero motion settles and reduced motion uses a static transform',
    (tester) async {
      for (final reduced in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: const HSoftArt(child: Text('Art')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.binding.transientCallbackCount, 0);
        final translate = tester
            .widgetList<Transform>(find.byType(Transform))
            .first;
        expect(translate.transform.getTranslation().y.abs(), lessThan(.001));
      }
    },
  );
  testWidgets('reference Home hero and positioned profile fit a 360px phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await open(tester, '/home');
    expect(find.byKey(const ValueKey('home-hero-art')), findsOneWidget);
    expect(find.text('Your plan'), findsNothing);
    expect(find.text('Assalamu Alaikum'), findsOneWidget);
    expect(
      tester.getRect(find.byTooltip('Profile & settings')).left,
      lessThan(40),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('splash uses the launcher brand', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.byWidgetPredicate((w) => w is HyzenBrandIcon), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('onboarding supports swipe-only navigation through privacy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const WelcomeScreen()),
    );
    expect(find.text('What is\nNotePanda?'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    expect(find.text('Next'), findsNothing);
    await tester.drag(
      find.byType(PageView),
      Offset(-tester.getSize(find.byType(PageView)).width * .8, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('LinkedIn'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-630, 0));
    await tester.pumpAndSettle();
    expect(find.text('Scan paper notes'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    await tester.drag(
      find.byType(PageView),
      Offset(-tester.getSize(find.byType(PageView)).width * .8, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Read privacy policy'), findsOneWidget);
    await tester.ensureVisible(find.text('Read privacy policy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read privacy policy'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.textContaining('Firebase Authentication'), findsNothing);
    expect(find.text('Your account and password'), findsOneWidget);
    await tester.tap(find.byTooltip('Close privacy policy'));
    await tester.pumpAndSettle();
    expect(find.text('Read privacy policy'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  for (final mode in ['once', 'session']) {
    testWidgets('Home notice $mode survives resume without a second popup', (
      tester,
    ) async {
      launchNotice = {
        'enabled': true,
        'id': 'review-$mode',
        'title': 'New resources',
        'body': 'Open Study for new resources.',
        'dismissText': 'Dismiss notice',
        'repeat': mode,
      };
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const HyzenApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(siteSettingsProvider).notice?.id, 'review-$mode');
      // The native app clears this flag after draining the launch-intent queue.
      container.read(documentHandoffProvider.notifier).state = false;
      await tester.pumpAndSettle();
      expect(find.text('New resources'), findsOneWidget);
      expect(
        prefs.getBool('hyzen_notice_student-test:review-$mode') ?? false,
        mode == 'once',
      );
      await tester.tap(find.text('Dismiss notice'));
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await open(tester, '/pdf-studio');
      await open(tester, '/home');
      expect(find.text('New resources'), findsNothing);
    });
  }
  testWidgets('four original story illustrations lead directly to login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final guest = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        profileProvider.overrideWith((ref) => Stream.value(null)),
        contentProvider.overrideWith(
          (ref, key) =>
              Stream.value(const ContentSnapshot(value: {}, fromCache: true)),
        ),
      ],
    );
    addTearDown(guest.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: guest, child: const HyzenApp()),
    );
    await pumpAuth(tester);
    for (var page = 0; page < 4; page++) {
      expect(
        find.image(AssetImage('assets/auth/story$page.webp')),
        findsOneWidget,
      );
      expect(find.text('Continue'), page == 3 ? findsOneWidget : findsNothing);
      if (page == 3) {
        await tester.tap(find.text('Continue'));
      } else {
        expect(find.text('Skip'), findsNothing);
        await tester.drag(
          find.byType(PageView),
          Offset(-tester.getSize(find.byType(PageView)).width * .8, 0),
        );
      }
      await pumpAuth(tester);
    }
    expect(
      guest.read(routerProvider).routeInformationProvider.value.uri.path,
      '/login',
    );
    expect(prefs.getBool(WelcomeScreen.completionKey), isTrue);
  });

  testWidgets('legacy partner configuration cannot intercept login', (
    tester,
  ) async {
    final guest = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        profileProvider.overrideWith((ref) => Stream.value(null)),
        contentProvider.overrideWith(
          (ref, key) => Stream.value(
            ContentSnapshot(
              value: key == 'pw_settings'
                  ? {
                      'welcomePartnerEnabled': true,
                      'welcomePartnerName': 'Mr. Medico Program',
                      'welcomePartnerLogo': 'https://example.org/official.png',
                    }
                  : {},
              fromCache: true,
            ),
          ),
        ),
      ],
    );
    // The removed slide no longer subscribes to settings on the sign-in route.
    guest.read(welcomePartnerProvider);
    addTearDown(guest.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: guest, child: const HyzenApp()),
    );
    await pumpAuth(tester);
    expect(
      guest.read(welcomePartnerProvider)?.name,
      'Mr. Medico Program',
      reason: guest.read(siteSettingsProvider).raw.toString(),
    );
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    for (var i = 0; i < 3; i++) {
      await tester.drag(
        find.byType(PageView),
        Offset(-tester.getSize(find.byType(PageView)).width * .8, 0),
      );
      await pumpAuth(tester);
    }
    await tester.tap(find.text('Continue'));
    await pumpAuth(tester);
    expect(find.text('NotePanda × Mr. Medico Program'), findsNothing);
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(prefs.getBool(WelcomeScreen.completionKey), isTrue);
    final router = guest.read(routerProvider);
    expect(router.routeInformationProvider.value.uri.path, '/login');
    router.go('/welcome');
    await pumpAuth(tester);
    expect(router.routeInformationProvider.value.uri.path, '/login');
  });

  testWidgets(
    'Login remains usable at 320px with large text, both themes and keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final guest = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          profileProvider.overrideWith((ref) => Stream.value(null)),
          contentProvider.overrideWith(
            (ref, key) => Stream.value(
              const ContentSnapshot(value: {}, fromCache: false),
            ),
          ),
        ],
      );
      addTearDown(guest.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: guest, child: const HyzenApp()),
      );
      await pumpAuth(tester);
      guest.read(routerProvider).go('/login');
      await pumpAuth(tester);
      expect(find.byType(TextFormField), findsNothing);
      await tester.ensureVisible(find.text('I already have an account'));
      await tester.tap(find.text('I already have an account'));
      await pumpAuth(tester);
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        guest.read(themeModeProvider.notifier).set(mode);
        await pumpAuth(tester);
        expect(find.text('Welcome back'), findsOneWidget);
        expect(find.byKey(const ValueKey('login-panda-hero')), findsOneWidget);
        await tester.ensureVisible(find.text('Log in'));
        await tester.tap(find.text('Log in'));
        await pumpAuth(tester);
        expect(find.text('Email is required'), findsOneWidget);
        expect(find.text('Password is required'), findsOneWidget);
        await tester.ensureVisible(find.byType(TextFormField).first);
        await tester.enterText(
          find.byType(TextFormField).first,
          'student@example.org',
        );
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await pumpAuth(tester);
        final showPassword = find.byTooltip('Show password');
        await tester.ensureVisible(showPassword);
        final eye = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Iconsax.eye_copy),
        );
        expect(eye.style!.side!.resolve({}), BorderSide.none);
        expect(eye.style!.backgroundColor!.resolve({}), Colors.transparent);
        await tester.tap(showPassword);
        await pumpAuth(tester);
        expect(find.byTooltip('Hide password'), findsOneWidget);
        expect(
          tester
              .widgetList<EditableText>(find.byType(EditableText))
              .last
              .obscureText,
          isFalse,
        );
        await tester.tap(find.byTooltip('Hide password'));
        await pumpAuth(tester);
        expect(tester.takeException(), isNull);
        tester.view.resetViewInsets();
        await tester.enterText(find.byType(TextFormField).first, '');
      }
    },
  );
  testWidgets(
    'Study, Notes, Office and Downloads share compact hierarchy in both themes',
    (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        container.read(themeModeProvider.notifier).set(mode);
        for (final path in [
          '/study',
          '/study/notes',
          '/pdf-studio',
          '/downloads',
        ]) {
          await open(tester, path);
          expect(find.byType(HyzenBanner), findsNothing);
          if (path == '/pdf-studio') {
            expect(find.text('Your Workspace'), findsOneWidget);
            expect(find.text('Office Workspace'), findsNothing);
            expect(
              find.byKey(const ValueKey('workspace-tools')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('workspace-files')),
              findsOneWidget,
            );
            expect(find.byTooltip('Scan document'), findsOneWidget);
          }
          expect(find.byType(HomeAtmosphere), findsWidgets);
          expect(
            find.byTooltip('Profile & settings'),
            path == '/pdf-studio' ? findsNothing : findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
  test(
    'academic content switches when a student changes professional year',
    () async {
      final selectedYear = StateProvider<int>((ref) => 2);
      final academic = ProviderContainer(
        overrides: [
          profileProvider.overrideWith((ref) => Stream.value(null)),
          professionalYearProvider.overrideWith(
            (ref) => ref.watch(selectedYear),
          ),
          isAdminProvider.overrideWithValue(false),
          contentProvider.overrideWith(
            (ref, key) => Stream.value(
              ContentSnapshot(
                value: key == 'pw_lectures_tree'
                    ? [
                        {
                          'id': 'year1',
                          'label': '1st Professional',
                          'semesters': [],
                        },
                        {
                          'id': 'year2',
                          'label': '2nd Professional',
                          'semesters': [],
                        },
                      ]
                    : [
                        {
                          'id': 'year1',
                          'label': '1st Professional',
                          'semesters': [],
                        },
                        {
                          'id': 'year2',
                          'label': '2nd Professional',
                          'semesters': [],
                        },
                      ],
                fromCache: false,
              ),
            ),
          ),
        ],
      );
      addTearDown(academic.dispose);
      final subscription = academic.listen(
        libraryProvider(LibraryKind.notes),
        (_, __) {},
      );
      addTearDown(subscription.close);
      await academic.read(parsedLibraryProvider(LibraryKind.notes).future);
      expect(
        academic
            .read(libraryProvider(LibraryKind.notes))
            .value!
            .data
            .years
            .single
            .id,
        'year2',
      );
      await academic.read(contentProvider('pw_lectures_tree').future);
      expect(academic.read(lecturesProvider).value!.data.single.id, 'year2');
      academic.read(selectedYear.notifier).state = 1;
      expect(
        academic
            .read(libraryProvider(LibraryKind.notes))
            .value!
            .data
            .years
            .single
            .id,
        'year1',
      );
    },
  );
  testWidgets(
    'completed student profile is retained without a repeat completion prompt',
    (tester) async {
      await open(tester, '/profile');
      expect(find.text('Ali Raza'), findsWidgets);
      expect(find.text('Complete your profile'), findsNothing);
      expect(find.textContaining('synced on this device'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('student cannot enter admin routes', (tester) async {
    await open(tester, '/admin/import');
    expect(
      container.read(routerProvider).routeInformationProvider.value.uri.path,
      '/home',
    );
  });
  testWidgets('small phone home layout supports larger text', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RepaintBoundary(
          key: ValueKey('qa-app'),
          child: HyzenApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/home');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('admin settings, import template and content editor render', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final admin = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(StudentUser())),
        profileProvider.overrideWith((ref) => Stream.value(null)),
        isAdminProvider.overrideWithValue(true),
        adminValueProvider.overrideWith(
          (ref, key) => Stream.value(
            key == 'pw_credits'
                ? {'cards': [], 'layout': 'stack'}
                : key == 'pw_settings'
                ? {'shopComingSoon': false}
                : key == 'pw_lectures_tree'
                ? fixtureTree
                : key == 'pw_products' ||
                      key == 'pw_orders' ||
                      key == 'pw_messages' ||
                      key == 'pw_blogs' ||
                      key == 'pw_social' ||
                      key == 'pw_import_history'
                ? []
                : {},
          ),
        ),
        contentProvider.overrideWith(
          (ref, key) => Stream.value(
            ContentSnapshot(
              value: key == 'pw_settings' ? {'shopComingSoon': false} : [],
              fromCache: false,
            ),
          ),
        ),
        adminTreeProvider.overrideWith(
          (ref, kind) async => copyTree(fixtureTree, kind),
        ),
      ],
    );
    addTearDown(admin.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: admin, child: const HyzenApp()),
    );
    await tester.pumpAndSettle();
    for (final path in [
      '/admin',
      '/admin/stats',
      '/admin/manage/products',
      '/admin/manage/orders',
      '/admin/manage/messages',
      '/admin/manage/credits',
      '/admin/manage/social',
      '/admin/manage/blogs',
      '/admin/manage/lectures',
      '/admin/manage/settings',
      '/admin/manage/announcement',
      '/admin/manage/notice',
      '/admin/manage/catalog',
      '/admin/manage/delivery',
      '/admin/manage/data',
      '/admin/manage/history',
      '/admin/manage/theme',
      '/admin/manage/connection',
      '/admin/sections',
      '/admin/import',
      '/admin/content/notes',
    ]) {
      admin.read(routerProvider).go(path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: path);
      if (path == '/admin' && const bool.fromEnvironment('HYZEN_CAPTURE_QA')) {
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          admin.read(themeModeProvider.notifier).set(mode);
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(HyzenApp),
            matchesGoldenFile('../qa/reference/after/${mode.name}_admin.png'),
          );
        }
        admin.read(themeModeProvider.notifier).set(ThemeMode.system);
        await tester.pumpAndSettle();
      }
    }
    expect(find.text('2nd Professional'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 844);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    admin.read(routerProvider).go('/admin/import');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byWidgetPredicate((w) => w is DropdownButtonFormField<String>),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Admin import at 320dp / 200%',
    );
  });
  if (const bool.fromEnvironment('HYZEN_CAPTURE_QA')) {
    testWidgets('onboarding reference visual QA', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final guest = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          profileProvider.overrideWith((ref) => Stream.value(null)),
          contentProvider.overrideWith(
            (ref, key) => Stream.value(
              const ContentSnapshot(value: {}, fromCache: false),
            ),
          ),
        ],
      );
      addTearDown(guest.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: guest, child: const HyzenApp()),
      );
      await pumpAuth(tester);
      for (final route in ['/welcome', '/login', '/register/personal']) {
        guest.read(routerProvider).go(route);
        await pumpAuth(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await pumpAuth(tester);
        await expectLater(
          find.byType(HyzenApp),
          matchesGoldenFile(
            '../qa/reference/after/light${route.replaceAll('/', '_')}.png',
          ),
        );
        if (route == '/login') {
          final login = find.text('I already have an account');
          await tester.ensureVisible(login);
          await tester.tap(login);
          await pumpAuth(tester);
          await expectLater(
            find.byType(HyzenApp),
            matchesGoldenFile('../qa/reference/after/light_login_form.png'),
          );
        }
        expect(tester.takeException(), isNull);
      }
    });
  }
  if (const bool.fromEnvironment('HYZEN_CAPTURE_QA')) {
    testWidgets('representative screens visual QA', (tester) async {
      qaClock = DateTime(2026, 11, 18);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final mode in [ThemeMode.light]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        container.read(themeModeProvider.notifier).set(mode);
        for (final path in [
          '/home',
          '/study',
          '/pdf-studio',
          '/study-goals',
          '/study-progress',
          '/study-streak',
          '/study-calendar',
          '/study/notes/id-0/id-1/id-2/id-3/id-4',
          '/downloads',
          '/profile',
          '/contact',
          '/settings',
          '/about',
          '/notifications',
        ]) {
          await open(tester, path);
          if (path == '/notifications') {
            final inbox = container.read(notificationsProvider.notifier);
            inbox.receivePush({
              'id': 'preview-material',
              'title': 'New pharmacology notes',
              'body':
                  'Your next revision session is ready. Explore the latest academic resources.',
              'url': '/study/notes',
            });
            inbox.addLocalReminder(
              'A little focus goes a long way',
              'Take 25 minutes for your daily study goal.',
              'preview-goal',
            );
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump(const Duration(milliseconds: 500));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 120)),
          );
          await tester.pump();
          await expectLater(
            find.byType(HyzenApp),
            matchesGoldenFile(
              '../qa/reference/after/${mode.name}${path.replaceAll('/', '_')}.png',
            ),
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
  if (const bool.fromEnvironment('PANDA_WORKSPACE_QA')) {
    testWidgets('Workspace review captures', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const samples = [
        ('Community pharmacy access.npdoc', 'report', 1),
        ('Pharmacology revision notes.pdf', null, 14),
        ('Study Desk.npslides', 'startup', 10),
        ('Peer study circles.docx', 'proposal', 1),
        ('Clinical case review.pdf', null, 7),
        ('Weekly revision plan.pdf', null, 3),
      ];
      Future<void> seed() async {
        for (final (index, (name, cover, pages)) in samples.indexed) {
          final ext = name.split('.').last;
          final id = 'sample-$index';
          await tester.runAsync(() async {
            String? thumbnail;
            if (cover != null) {
              final preview = File('qa/workspace/exports/$cover-preview.png');
              thumbnail = (await preview.copy(
                '${temp.path}/${id}_preview.png',
              )).path;
            }
            await JsonBox(Boxes.pdfStudioHistory).put(id, {
              'id': id,
              'display_name': name,
              'file_category': ext == 'pdf' ? 'PDF' : 'DOC',
              'internal_file_path': '${temp.path}/$id.$ext',
              'thumbnail_path': thumbnail,
              'is_starred': index == 2,
              'page_count': pages,
              'file_size_bytes': (index + 2) * 120312,
              'created_at': qaClock
                  .subtract(Duration(days: index))
                  .toIso8601String(),
              'updated_at': qaClock
                  .subtract(Duration(days: index))
                  .toIso8601String(),
            });
          });
        }
        container.invalidate(pdfStudioHistoryProvider);
      }

      Future<void> capture(String name) async {
        await tester.pumpAndSettle();
        // File reads, decoding, and the next image frame cross the test clock.
        final decoded = find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is OfficeFileThumbnail && w.contain,
          ),
          matching: find.byWidgetPredicate(
            (w) => w is RawImage && w.image != null,
          ),
        );
        final waitForPreviews =
            name == 'workspace-light' || name == 'workspace-dark';
        for (var i = 0; i < (waitForPreviews ? 24 : 3); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 95)),
          );
          await tester.pumpAndSettle();
          if (waitForPreviews && decoded.evaluate().length == 3) break;
        }
        if (waitForPreviews) expect(decoded, findsNWidgets(3));
        await expectLater(
          find.byKey(const ValueKey('qa-app')),
          matchesGoldenFile('../qa/workspace/$name.png'),
        );
        expect(tester.takeException(), isNull);
      }

      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        container.read(themeModeProvider.notifier).set(mode);
        await open(tester, '/pdf-studio');
        await capture('workspace-empty-${mode.name}');
      }
      await seed();
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        container.read(themeModeProvider.notifier).set(mode);
        await open(tester, '/pdf-studio');
        await capture('workspace-${mode.name}');
        if (mode == ThemeMode.light &&
            const bool.fromEnvironment('PANDA_MOTION_QA')) {
          try {
            await recordWorkspaceMotion(tester);
          } finally {
            debugDisableShadows = true;
          }
          return;
        }
        for (final panel in ['tools', 'files']) {
          await tester.tap(find.byKey(ValueKey('workspace-$panel')));
          await capture('$panel-${mode.name}');
          if (panel == 'tools') {
            await tester.tap(find.text('Split PDF'));
            await capture('sources-${mode.name}');
            await tester.tap(find.text('From Workspace'));
            await capture('select-pdf-${mode.name}');
            expect(find.text('Study Desk.npslides'), findsNothing);
            await tester.tapAt(const Offset(20, 20));
          } else {
            await tester.tap(find.byTooltip('Close'));
          }
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Projects'));
        await capture('projects-${mode.name}');
        expect(find.text('Workspace files (2)'), findsOneWidget);
        await tester.tap(find.text('All'));
        await tester.pumpAndSettle();
        for (final page in ['search', 'home', 'study', 'downloads', 'shop']) {
          await open(tester, '/$page');
          await capture('$page-${mode.name}');
        }
      }
      container.read(themeModeProvider.notifier).set(ThemeMode.light);
      await open(tester, '/pdf-studio');
      for (final (label, size, scale) in [
        ('landscape', const Size(844, 390), 1.0),
        ('tablet', const Size(768, 1024), 1.0),
        ('narrow', const Size(280, 844), 2.0),
      ]) {
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await capture('workspace-$label');
        final heading = find.text('Your Workspace');
        final headingRect = tester.getRect(heading);
        expect(
          headingRect.bottom,
          lessThan(
            tester.getRect(find.byKey(const ValueKey('workspace-scan'))).top,
          ),
        );
        if (label == 'narrow') {
          expect(find.text('Tools'), findsOneWidget);
          expect(find.text('Create'), findsOneWidget);
          final scrollable = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
          await tester.pumpAndSettle();
          final lastTitle = find.text('Weekly revision plan.pdf');
          await tester.ensureVisible(lastTitle);
          scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(
            tester.getRect(lastTitle).bottom,
            lessThan(
              tester.getRect(find.byKey(const ValueKey('dock-home'))).top,
            ),
          );
        }
      }
      debugDisableShadows = true;
    });
  }
  testWidgets('reference responsive matrix', (tester) async {
    final errorHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      debugPrint(details.toString());
      errorHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = errorHandler);
    tester.view.devicePixelRatio = 1;
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final width in [320.0, 360.0, 390.0, 430.0, 768.0, 844.0]) {
      for (final scale in [1.0, 2.0]) {
        tester.view.physicalSize = Size(width, width == 844 ? 390 : 844);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          container.read(themeModeProvider.notifier).set(mode);
          for (final path in [
            '/home',
            '/study-goals',
            '/study-progress',
            '/study-streak',
            '/campus-rank',
            '/study',
            '/study/notes',
            '/pdf-studio',
            '/downloads',
            '/profile',
            '/settings',
            '/shop',
            '/search',
            '/notifications',
          ]) {
            await open(tester, path);
            final scrollable = tester.state<ScrollableState>(
              find.byType(Scrollable).first,
            );
            scrollable.position.jumpTo(scrollable.position.minScrollExtent);
            await tester.pumpAndSettle();
            if (path == '/home') {
              final button = tester.getRect(
                find.byKey(const ValueKey('home-focus-card')),
              );
              final documentBottom = button.bottom + scrollable.position.pixels;

              final claim = find.byKey(const ValueKey('home-claim-streak'));
              if (claim.evaluate().isEmpty) {
                await tester.scrollUntilVisible(
                  claim,
                  200,
                  scrollable: find.byType(Scrollable).first,
                );
              }
              final rewardBottom =
                  tester.getRect(claim).bottom + scrollable.position.pixels;
              final add = find.byKey(const ValueKey('home-add-event'));
              await tester.scrollUntilVisible(
                add,
                180,
                scrollable: find.byType(Scrollable).first,
              );
              final eventTop =
                  tester.getRect(add).top + scrollable.position.pixels;
              scrollable.position.jumpTo(scrollable.position.minScrollExtent);
              await tester.pumpAndSettle();
              expect(
                rewardBottom,
                lessThanOrEqualTo(eventTop),
                reason: 'Claim and Add Event overlap at $width / $scale',
              );
              await tester.scrollUntilVisible(
                find.byKey(const ValueKey('home-action-notes')),
                250,
                scrollable: find.byType(Scrollable).first,
              );
              final badge = tester.getRect(
                find.byKey(const ValueKey('home-action-notes')),
              );
              final documentTop = badge.top + scrollable.position.pixels;
              expect(
                documentBottom,
                lessThan(documentTop),
                reason: 'Home actions must not overlap at $width / $scale',
              );
              scrollable.position.jumpTo(scrollable.position.minScrollExtent);
              await tester.pumpAndSettle();
            }
            if (const bool.fromEnvironment('HYZEN_CAPTURE_QA')) {
              await tester.pumpAndSettle();
              await expectLater(
                find.byKey(const ValueKey('qa-app')),
                matchesGoldenFile(
                  '../qa/reference/matrix/${path.substring(1)}-${mode.name}-${width.toInt()}-${scale.toInt()}.png',
                ),
              );
            }
            expect(
              tester.takeException(),
              isNull,
              reason: '$path at $width text $scale ${mode.name}',
            );
            for (var scroll = 0; scroll < 10; scroll++) {
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, -600),
              );
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason:
                    '$path scroll $scroll at $width text $scale ${mode.name}',
              );
            }
          }
        }
      }
    }
    if (const bool.fromEnvironment('HYZEN_CAPTURE_QA')) {
      tester.view.physicalSize = const Size(360, 844);
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        container.read(themeModeProvider.notifier).set(mode);
        for (final reminder in [false, true]) {
          await open(tester, '/study-goals');
          final context = tester.element(find.byType(Scaffold).last);
          showStudyForm(
            context,
            container.read(studyTrackerProvider),
            reminder: reminder,
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byKey(const ValueKey('qa-app')),
            matchesGoldenFile(
              '../qa/reference/matrix/form-${reminder ? 'reminder' : 'task'}-${mode.name}.png',
            ),
          );
          Navigator.pop(tester.element(find.byType(TextFormField).first));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    debugDisableShadows = true;
  });
}

// The curved image strip moves continuously, so the route never settles.
Future<void> pumpAuth(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}
