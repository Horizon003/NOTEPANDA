import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/app/providers.dart';
import 'package:hyzen_pharmd/features/study_layout/layout.dart';
import 'package:hyzen_pharmd/features/study_layout/layout_store.dart';
import 'package:hyzen_pharmd/features/study_layout/layout_editor.dart';
import 'package:hyzen_pharmd/features/study_layout/layout_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

const card = StudyBlock(
  id: 'notes',
  type: StudyType.card,
  action: StudyAction.notes,
  title: 'Academic resources',
  tone: StudyTone.mint,
  span: 1,
);
const account = (uid: 'a', year: 2);
JsonMap published() => {
  'schema': 1,
  'revision': 4,
  'year': 2,
  'tag': '4-2-0',
  'next': 0,
  'blocks': [
    card.change({'year': 2}).toJson(),
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'reject unknown actions, invalid geometry, duplicates and unexpected keys',
    () {
      for (final change in [
        {'action': '/viewer'},
        {'type': 'html'},
        {'year': 6},
        {'span': 0},
        {'start': 30, 'end': 0},
        {'title': '  '},
        {'allowShare': true},
        {'id': 'a/b'},
        {'visible': null},
      ]) {
        expect(() => card.change(change), throwsFormatException);
      }
      expect(
        () => StudyBlock.parse([card.toJson(), card.toJson()]),
        throwsFormatException,
      );
      expect(
        () => decodePage(published(), (uid: 'a', year: 1)),
        throwsFormatException,
      );
      expect(
        () => decodePage({...published(), 'schema': 2}, account),
        throwsFormatException,
      );
      final scheduled = card.change({'year': 2, 'start': 20, 'end': 30});
      expect([19, 20, 29, 30].map((t) => scheduled.active(2, t)), [
        false,
        true,
        true,
        false,
      ]);
      expect(scheduled.active(null, 25), false);
    },
  );

  test(
    'cache is partitioned, recovers from corruption and survives a bad revision',
    () async {
      const key = 'study.layout.v1.a.2';
      SharedPreferences.setMockInitialValues({key: '{'});
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      final container = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          layoutRequestProvider.overrideWithValue((path, body) async {
            calls++;
            if (calls == 1) {
              expect(body, isEmpty);
              return published();
            }
            if (calls == 2) {
              expect(body!['known'], '4-2-0');
              return {
                ...published(),
                'revision': 5,
                'blocks': [{}],
              };
            }
            throw StateError('Offline');
          }),
        ],
      );
      addTearDown(container.dispose);
      final provider = publishedStudyProvider(account);
      final sub = container.listen(provider, (_, __) {});
      expect(
        (await container.read(provider.future)).blocks.single.title,
        card.title,
      );
      await Future<void>.delayed(Duration.zero);
      expect(jsonDecode(prefs.getString(key)!)['revision'], 4);
      container.invalidate(provider);
      await container.pump();
      await Future<void>.delayed(Duration.zero);
      expect(calls, 2);
      expect(jsonDecode(prefs.getString(key)!)['revision'], 4);
      expect(sub.read().value!.blocks.single.title, card.title);
      final other = container.listen(
        publishedStudyProvider((uid: 'someone', year: 2)),
        (_, __) {},
      );
      await container.pump();
      expect(other.read().valueOrNull, null);
    },
  );

  testWidgets('Study cards reflow at narrow widths and accessible text sizes', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final w in [320, 360, 375, 390, 412, 430, 600, 768, 1024]) {
      tester.view.physicalSize = Size(w.toDouble(), 800);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SingleChildScrollView(
                child: StudyLayoutView(
                  blocks: [
                    card,
                    card.change({'id': 'second'}),
                    card.change({'id': 'third', 'type': 'button'}),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      if (w == 320) {
        expect(
          tester.getSize(find.byKey(const ValueKey('study-notes'))).width,
          320,
        );
      }
    }
  });

  testWidgets(
    'designer respects disabled sections, moves a tile and adjusts its span',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final items = [
        card,
        card.change({'id': 'mcq', 'title': 'Quiz', 'action': 'mcqs'}),
        card.change({'id': 'video', 'title': 'Clips', 'action': 'lectures'}),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            enabledActionsProvider.overrideWithValue({
              StudyAction.notes,
              StudyAction.mcqs,
            }),
            layoutRequestProvider.overrideWithValue(
              (_, body) async => {
                'revision': 1,
                'schema': 1,
                'blocks': items.map((b) => b.toJson()).toList(),
                'history': [],
                'permissions': ['view', 'draft'],
              },
            ),
          ],
          child: const MaterialApp(home: StudyDesigner()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Section disabled'), findsOneWidget);
      expect(find.byKey(const ValueKey('study-video')), findsNothing);
      final a = find.byKey(const ValueKey('study-notes'));
      final b = find.byKey(const ValueKey('study-mcq'));
      final before = tester.getSize(a).width;
      final gesture = await tester.startGesture(tester.getCenter(a));
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveTo(tester.getCenter(b));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getCenter(a).dx, greaterThan(tester.getCenter(b).dx));
      await tester.drag(
        find.byTooltip('Expand to full width'),
        const Offset(90, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(a).width, greaterThan(before));
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Clips'), findsNothing);
      expect(find.text('Publish'), findsNothing);
    },
  );

  testWidgets('role changes require lookup and explicit confirmation', (
    tester,
  ) async {
    final actions = <JsonMap>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          enabledActionsProvider.overrideWithValue({StudyAction.notes}),
          layoutRequestProvider.overrideWithValue((path, body) async {
            if (body == null) {
              return {
                'revision': 0,
                'schema': 1,
                'blocks': null,
                'history': [],
                'permissions': ['view', 'draft', 'publish', 'restore', 'roles'],
              };
            }
            actions.add(body);
            return {
              'schema': 1,
              'role': body['role'] ?? 'reviewer',
              'version': actions.length,
            };
          }),
        ],
        child: const MaterialApp(home: StudyDesigner()),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Manage layout access'));
    await tester.enterText(find.byType(TextField), 'member');
    await tap(find.text('Look up access'));
    await tap(find.text('Designer · edit drafts'));
    await tap(find.text('Save access'));
    expect(actions.single['operation'], 'lookup');
    await tap(find.text('Confirm'));
    expect(actions.last, {
      'operation': 'assign',
      'uid': 'member',
      'role': 'designer',
      'base': 1,
    });
    expect(find.text('Study access updated'), findsOneWidget);
  });

  testWidgets(
    'editor adds a destination, undoes, redoes, saves and publishes with revision guards',
    (tester) async {
      final writes = <JsonMap>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            enabledActionsProvider.overrideWithValue({StudyAction.notes}),
            layoutRequestProvider.overrideWithValue((path, body) async {
              expect(path, '/v1/admin/study');
              if (body == null) {
                return {
                  'revision': 0,
                  'schema': 1,
                  'blocks': null,
                  'history': [],
                  'permissions': ['view', 'draft', 'publish', 'restore'],
                };
              }
              writes.add(body);
              return {
                'revision': writes.length,
                'schema': 1,
                'blocks': body['blocks'],
              };
            }),
          ],
          child: const MaterialApp(home: StudyDesigner()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.byTooltip('Add component'));
      await tap(find.text('card'));
      await tester.enterText(find.byType(TextFormField).first, 'Open notes');
      await tap(find.text('Apply'));
      expect(find.text('Open notes'), findsNWidgets(2));
      await tap(find.byTooltip('Undo'));
      expect(find.text('Open notes'), findsNothing);
      await tap(find.byTooltip('Redo'));
      await tap(find.text('Save draft'));
      await tap(find.text('Publish'));
      await tap(find.text('Confirm'));
      expect(writes.map((b) => b['base']), [0, 1]);
      expect(writes.map((b) => b['operation']), ['draft', 'publish']);
      expect(
        StudyBlock.parse(writes.last['blocks']).single.action,
        StudyAction.notes,
      );
      expect(find.text('Study · v2'), findsOneWidget);
    },
  );
}
