import 'dart:async';
import 'package:firebase_core/firebase_core.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hyzen_pharmd/app/providers.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/features/study_progress/campus_rank_screen.dart';

import 'package:hyzen_pharmd/features/study_progress/study_cloud.dart';

class LiveRankingCloud extends Fake implements StudyCloud {
  final changes = StreamController<Map<String, dynamic>>.broadcast();
  final requests = <int>[];
  String? failure;
  var learners = List.generate(61, (i) => 'learner$i');

  @override
  bool get supportsRealtime => true;

  @override
  Stream<Map<String, dynamic>> watch(String topic) => changes.stream;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> data,
  ) async {
    if (failure != null) {
      throw FirebaseException(plugin: 'cloud_firestore', code: failure!);
    }
    final limit = data['limit'] as int;
    requests.add(limit);
    return {
      'entries': [
        for (var i = 0; i < learners.length && i < limit; i++)
          {
            'uid': learners[i],
            'rank': i + 1,
            'alias': learners[i],
            'score': 100 - i,
          },
      ],
      'next': learners.length > limit ? limit : null,
    };
  }

  @override
  void dispose() => unawaited(changes.close());
}

class SetupController extends CampusController {
  SetupController(SharedPreferences prefs)
    : super(null, prefs, 'setup-test', 'week') {
    state = const AsyncData(
      CampusBoard(
        'Choose your name.',
        [],
        null,
        null,
        academicYear: 2,
        setupRequired: true,
        verificationRequired: true,
        statusCode: 'setup',
      ),
    );
  }
  String? savedName;
  bool? hidden;
  @override
  Future<void> privacy(
    String alias,
    bool optOut, {
    int? academicYear,
    String? photo,
  }) async {
    savedName = alias;
    hidden = optOut;
    state = AsyncData(
      CampusBoard(
        'Your ranking profile is private.',
        [],
        null,
        null,
        academicYear: 2,
        alias: alias,
        optOut: optOut,
        verificationRequired: false,
        statusCode: 'private',
      ),
    );
  }

  @override
  Future<void> load({bool more = false}) async {}
}

void main() {
  testWidgets('rank access errors hide stale rows and allow recovery', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final cloud = LiveRankingCloud();
    final controller = CampusController(
      cloud,
      await SharedPreferences.getInstance(),
      'account-day',
      'day',
    );
    try {
      await tester.pump();
      expect(controller.state.requireValue.entries, isNotEmpty);
      for (final code in [
        'permission-denied',
        'unauthenticated',
        'failed-precondition',
      ]) {
        cloud.failure = code;
        await controller.load();
        expect(controller.state.requireValue.statusCode, 'unavailable');
        expect(controller.state.requireValue.entries, isEmpty);
      }
      cloud.failure = 'unavailable';
      await controller.load();
      expect(controller.state.requireValue.entries, isEmpty);
      cloud.failure = null;
      await controller.load();
      expect(controller.state.requireValue.entries.length, 30);
    } finally {
      controller.dispose();
    }
  });

  testWidgets('expanded ranking ignores live changes and refreshes hourly', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final cloud = LiveRankingCloud();
    final controller = CampusController(
      cloud,
      await SharedPreferences.getInstance(),
      'pages',
      'semester',
    );
    try {
      await tester.pump();
      expect(controller.state.requireValue.entries.length, 30);
      cloud.learners.insert(0, cloud.learners.removeAt(40));
      await controller.load(more: true);
      expect(controller.state.requireValue.entries.first.uid, 'learner40');
      expect(controller.state.requireValue.entries.length, 60);
      cloud.learners.removeAt(0);
      final before = cloud.requests.length;
      cloud.changes.add({});
      await tester.pump(const Duration(minutes: 59, seconds: 59));
      expect(cloud.requests.length, before);
      expect(cloud.changes.hasListener, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(cloud.requests.length, before + 1);
      expect(cloud.requests.last, 60);
      expect(controller.state.requireValue.entries.last.uid, 'learner60');
      expect(controller.state.requireValue.entries.last.rank, 60);
    } finally {
      controller.dispose();
    }
  });
  for (final narrow in [false, true]) {
    testWidgets(
      'first visit saves explicit overall-rank privacy, narrow=$narrow',
      (tester) async {
        if (narrow) {
          tester.view.physicalSize = const Size(320, 800);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        late SetupController controller;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPrefsProvider.overrideWithValue(prefs),
              campusBoardProvider.overrideWith(
                (ref, period) => controller = SetupController(prefs),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const CampusRankScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Join the overall rank'), findsOneWidget);
        expect(find.textContaining('Firebase'), findsNothing);
        final confirm = find.widgetWithText(FilledButton, 'Confirm choices');
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
        await tester.enterText(find.byType(TextFormField), 'Haris');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Keep it private'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keep it private'));
        await tester.pump();
        await tester.ensureVisible(confirm);
        await tester.pumpAndSettle();
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(controller.savedName, 'Haris');
        expect(controller.hidden, true);
        expect(find.textContaining('unavailable. No privacy'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
