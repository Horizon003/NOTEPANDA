import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/storage/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late PendingProfileStore store;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = PendingProfileStore(prefs);
  });
  test(
    'A late profile acknowledgement cannot erase newer account edits',
    () async {
      final first = Completer<void>();
      final writes = <int>[];
      Future<void> writer(Map<String, dynamic> data) async {
        writes.add(data['revision'] as int);
        if (writes.length == 1) await first.future;
      }

      await store.save('a', {'revision': 1});
      final one = store.flush('a', writer);
      await store.save('a', {'revision': 2});
      final two = store.flush('a', writer);
      expect(writes, [1]);
      first.complete();
      await Future.wait([one, two]);
      expect(writes, [1, 2]);
      expect(store.read('a'), isNull);
      expect(PendingProfileStore(prefs).cached('a'), {'revision': 2});
    },
  );
  test(
    'Offline edits survive restart and retries stay account scoped',
    () async {
      await store.save('a', {'name': 'Ali'});
      await store.save('b', {'name': 'Sara'});
      await expectLater(
        store.flush('a', (_) => Future.error(StateError('offline'))),
        throwsStateError,
      );
      final restarted = PendingProfileStore(prefs);
      await restarted.flush(
        'a',
        (profile) async => expect(profile['name'], 'Ali'),
      );
      expect(restarted.read('a'), isNull);
      expect(restarted.read('b'), {'name': 'Sara'});
    },
  );
}
