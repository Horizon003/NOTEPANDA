import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/features/study_progress/study_cloud.dart';
import 'package:hyzen_pharmd/features/study_progress/study_session.dart';

class _User extends Fake implements User {}

class _Cloud extends StudyCloud {
  _Cloud() : super(_User());
  int calls = 0;
  final batches = <List<String>>[];
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> data,
  ) async {
    calls++;
    final ids = (data['events'] as List).map((e) => e['id'] as String).toList();
    batches.add(ids);
    if (calls == 1) throw StateError('offline');
    return {'accepted': calls == 2 ? ids.take(50).toList() : ids};
  }
}

class _PulseCloud extends StudyCloud {
  _PulseCloud() : super(_User());
  final actions = <String>[];
  final durations = <int?>[];
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> data,
  ) async {
    if (method == 'syncStudy') {
      actions.add('upload');
      return {
        'accepted': (data['events'] as List).map((e) => e['id']).toList(),
      };
    }
    if (method != 'rewardPulse') throw StateError('Unexpected call');
    actions.add(data['action'] as String);
    durations.add(data['recordedMs'] as int?);
    return <String, dynamic>{};
  }
}

void main() {
  testWidgets(
    'one study hour produces one check, one upload and one rank signal',
    (tester) async {
      final cloud = _PulseCloud();
      var ms = 0, refreshes = 0;
      final now = DateTime.utc(2026, 1, 5, 6);
      final pending = <StudyEvent>[];
      final worker = StudySyncWorker(
        cloud: cloud,
        events: () => pending,
        acknowledge: (ids) async =>
            pending.removeWhere((e) => ids.contains(e.id)),
        running: () => true,
        session: () => 'a' * 32,
        recordedMs: (_) => ms,
        onRank: () => refreshes++,
        onStatus: (_) {},
        now: () => now,
      );

      await tester.pump(const Duration(milliseconds: 1));
      pending.add(
        StudyEvent(
          'b' * 32,
          'a' * 32,
          now,
          now.add(const Duration(seconds: 1)),
          '2026-01-05',
        ),
      );
      ms = 3599000;
      await tester.pump(const Duration(seconds: 3599));
      expect(cloud.actions, ['start']);
      expect(refreshes, 0);
      ms = 3600000;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      expect(cloud.actions.where((e) => e == 'heartbeat').length, 1);
      expect(cloud.actions.where((e) => e == 'upload').length, 1);
      expect(cloud.durations.last, 3600000);
      worker.dispose();
      expect(refreshes, 1);
      expect(pending, isEmpty);
    },
  );

  testWidgets(
    'a paused rank lease is stopped when automatic close grace ends',
    (tester) async {
      final cloud = _PulseCloud();
      var running = true;
      String? session = 'a' * 32;
      final worker = StudySyncWorker(
        cloud: cloud,
        events: () => [],
        acknowledge: (_) async {},
        running: () => running,
        session: () => session,
        onStatus: (_) {},
      );
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(cloud.actions, ['start']);
      running = false;
      worker.changed();
      await tester.pump(const Duration(seconds: 1));
      expect(cloud.actions, ['start', 'pause']);
      session = null;
      worker.changed();
      await tester.pump(const Duration(seconds: 1));
      expect(cloud.actions, ['start', 'pause', 'stop']);
      worker.dispose();
    },
  );
  testWidgets('200 queued events retry and only acknowledged IDs are removed', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 7, 12);
    final pending = List.generate(
      200,
      (i) => StudyEvent(
        i.toRadixString(16).padLeft(32, '0'),
        List.filled(32, 'a').join(),
        now.add(Duration(seconds: i)),
        now.add(Duration(seconds: i + 1)),
        '2026-11-07',
      ),
    );
    final cloud = _Cloud();
    final worker = StudySyncWorker(
      cloud: cloud,
      events: () => pending,
      acknowledge: (ids) async {
        pending.removeWhere((e) => ids.contains(e.id));
      },
      running: () => false,
      session: () => null,
      onStatus: (_) {},
    );
    await tester.pump();
    expect(pending.length, 200);
    await tester.pump(const Duration(seconds: 10));
    expect(pending.length, 150);
    expect(cloud.batches[0], cloud.batches[1]);
    await tester.pump(const Duration(seconds: 1));
    expect(pending.length, 50);
    await tester.pump(const Duration(seconds: 1));
    expect(pending, isEmpty);
    worker.dispose();
  });
}
