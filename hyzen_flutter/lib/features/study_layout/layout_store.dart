import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../notifications/push_api.dart';
import '../content/data/content_providers.dart';
import 'layout.dart';

typedef JsonMap = Map<String, dynamic>;
typedef LayoutRequest = Future<JsonMap> Function(String path, JsonMap? body);
typedef Audience = ({String uid, int? year});
typedef StudyPage = ({List<StudyBlock> blocks, bool canReview});

final layoutRequestProvider = Provider<LayoutRequest?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null ||
      !ref.watch(firebaseReadyProvider) ||
      pushApiBase.isEmpty) {
    return null;
  }
  return (path, body) =>
      PushApi.call(user, path, body: body).timeout(const Duration(seconds: 12));
});

StudyPage decodePage(JsonMap data, Audience account) {
  if (data['schema'] != 1 || data['revision'] is! int || data['revision'] < 0) {
    throw const FormatException();
  }
  if (data['revision'] == 0 && data['blocks'] == null) {
    return (blocks: const <StudyBlock>[], canReview: data['canReview'] == true);
  }
  final year = data['year'];
  if (year is! int ||
      year < 0 ||
      year > 5 ||
      (year != 0 && year != account.year) ||
      data['tag'] is! String ||
      data['next'] is! int) {
    throw const FormatException();
  }
  final blocks = StudyBlock.parse(data['blocks']);
  if (blocks.any(
    (item) => !item.visible || (item.year != 0 && item.year != year),
  )) {
    throw const FormatException();
  }
  return (blocks: blocks, canReview: data['canReview'] == true);
}

// Public presentation metadata only. A separate provider per account and year
// prevents Riverpod's previous async value from crossing an account boundary.
final publishedStudyProvider = StreamProvider.autoDispose
    .family<StudyPage, Audience>((ref, account) async* {
      final request = ref.watch(layoutRequestProvider);
      final prefs = ref.watch(sharedPrefsProvider);
      final key = 'study.layout.v1.${account.uid}.${account.year ?? 0}';
      var disposed = false;
      Timer? timer;
      ref.onDispose(() {
        disposed = true;
        timer?.cancel();
      });
      JsonMap? cached;
      var paused = false;
      ref.onCancel(() {
        paused = true;
        timer?.cancel();
      });
      ref.onResume(() {
        paused = false;
        if (!disposed) ref.invalidateSelf();
      });
      void schedule(JsonMap? data) {
        if (paused || disposed) return;
        timer?.cancel();
        final now = DateTime.now().millisecondsSinceEpoch;
        final next = data?['next'] as int? ?? 0;
        final wait = next > now
            ? (next - now + 100).clamp(1000, 300000)
            : 300000;
        timer = Timer(Duration(milliseconds: wait), () {
          if (!disposed) ref.invalidateSelf();
        });
      }

      try {
        final raw = prefs.getString(key);
        if (raw != null) {
          final data = jsonDecode(raw) as JsonMap;
          final page = decodePage(data, account);
          cached = data;
          yield page;
        }
      } catch (_) {
        /* A corrupt entry cannot become a conditional request. */
      }
      if (disposed || request == null) return;
      try {
        final data = {
          ...await request('/v1/study', {
            if (cached != null) 'known': cached['tag'],
          }),
        };
        if (disposed) return;
        if (data['unchanged'] == true &&
            cached != null &&
            data['tag'] == cached['tag']) {
          data['blocks'] = cached['blocks'];
        }
        final page = decodePage(data, account);
        if (cached != null && data['revision'] < cached['revision']) {
          schedule(cached);
          return;
        }
        schedule(data);
        yield page;
        if (!disposed &&
            (cached?['tag'] != data['tag'] ||
                cached?['canReview'] != data['canReview'])) {
          await prefs.setString(key, jsonEncode(data));
        }
      } catch (_) {
        if (!disposed && timer == null) schedule(cached);
      }
    });

StudyPage? watchStudyPage(WidgetRef ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return null;
  final audience = (uid: user.uid, year: ref.watch(professionalYearProvider));
  return ref.watch(publishedStudyProvider(audience)).valueOrNull;
}

final enabledActionsProvider = Provider<Set<StudyAction>>(
  (ref) => {
    for (final action in StudyAction.values)
      if (action == StudyAction.search ||
          action == StudyAction.downloads ||
          ref.watch(sectionEnabledProvider(action.name)))
        action,
  },
);
