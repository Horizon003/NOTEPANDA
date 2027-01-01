import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hyzen_pharmd/features/study_progress/alert_picker.dart';
import 'package:hyzen_pharmd/features/study_progress/study_calendar.dart';
import 'package:hyzen_pharmd/features/study_progress/study_tracker.dart';
import 'package:hyzen_pharmd/core/widgets/sliding_pills.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Live countdown stays on this device across calendar and task reloads',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final controller = CalendarController(
        prefs,
        'planner',
        null,
        (_, __) async {},
      );
      addTearDown(controller.dispose);
      final due = DateTime.now().add(const Duration(days: 1));
      await controller.put(
        PlannerEvent(
          id: 'exam',
          title: 'Exam',
          at: due,
          color: 0xffffda53,
          liveTimer: true,
        ),
      );
      final json = jsonDecode(prefs.getString('planner')!) as Map;
      expect(json['pending']['exam']['event'], isNot(contains('liveTimer')));
      final restored = CalendarController(
        prefs,
        'planner',
        null,
        (_, __) async {},
      );
      addTearDown(restored.dispose);
      expect(restored.events.single.liveTimer, isTrue);
      final task = StudyTask('1', 'Review', due: due, liveTimer: true);
      expect(
        StudyTask.fromJson(task.toJson()).change(done: true).liveTimer,
        isTrue,
      );
      expect(
        StudyTask.fromJson(task.toJson()..remove('liveTimer')).liveTimer,
        isFalse,
      );
    },
  );
  testWidgets(
    'Alert picker validates past times and keeps live timer opt-in at narrow width',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AlertSelection? result;
      var date = DateTime.now().subtract(const Duration(days: 1));
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await pickAlert(context, date);
                },
                child: const Text('Choose'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await tap('Choose');
      await tap('OK');
      expect(find.text('Choose a future time.'), findsOneWidget);
      await tap('Cancel');
      expect(result, isNull);
      date = DateTime.now().add(const Duration(days: 1));
      await tap('Choose');
      await tap('Alert on time with live timer');
      await tap('OK');
      expect(result?.live, true);
      expect(result?.at.day, date.day);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Rank pills support swipe as well as direct selection', (
    tester,
  ) async {
    String current = 'day';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => SlidingPills<String>(
              value: current,
              labels: const {
                'day': 'Day',
                'week': 'Week',
                'month': 'Month',
                'semester': 'All time',
              },
              onChanged: (value) => update(() => current = value),
            ),
          ),
        ),
      ),
    );
    await tester.fling(find.text('Week'), const Offset(-120, 0), 700);
    await tester.pumpAndSettle();
    expect(current, 'week');
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    expect(current, 'semester');
  });
}
