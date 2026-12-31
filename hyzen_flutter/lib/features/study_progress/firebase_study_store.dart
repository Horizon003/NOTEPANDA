import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'study_session.dart';

/// Only the app's upload service may supply shared ranking images.
String? rankPhoto(Object? raw) {
  if (raw is! String ||
      raw.length > 2048 ||
      !raw.startsWith('https://res.cloudinary.com/djlt2chgd/image/upload/')) {
    return null;
  }
  final uri = Uri.tryParse(raw);
  return uri != null &&
          uri.path.startsWith('/djlt2chgd/image/upload/') &&
          !uri.hasQuery &&
          !uri.hasFragment
      ? raw
      : null;
}

/// Firebase Auth identifies the owner; Firestore rules validate every credit
/// against immutable, server-stamped pulse intervals. No Worker or Functions.
class FirebaseStudyStore {
  FirebaseStudyStore(this.db, this.uid);
  final FirebaseFirestore db;
  final String uid;
  Duration _offset = Duration.zero;
  bool _clockReady = false;
  final Map<String, Map<int, DocumentSnapshot<Map<String, dynamic>>>> _cursors =
      {};
  CollectionReference<Map<String, dynamic>> get _state =>
      db.collection('studyUsers').doc(uid).collection('state');
  DocumentReference<Map<String, dynamic>> get _member =>
      db.collection('campusMemberships').doc(uid);
  DocumentReference<Map<String, dynamic>> get _public =>
      db.collection('professionalRanks').doc(uid);
  static int number(Object? value) => (value as num?)?.toInt() ?? 0;
  static int epochDay(DateTime date) =>
      (date.toUtc().millisecondsSinceEpoch + 18000000) ~/ 86400000;
  static String dateForDay(int day) => DateTime.fromMillisecondsSinceEpoch(
    day * 86400000,
    isUtc: true,
  ).toIso8601String().substring(0, 10);
  static int weekForDay(int day) => (day + 3) ~/ 7;
  static int monthForDay(int day) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      day * 86400000,
      isUtc: true,
    );
    return date.year * 12 + date.month;
  }

  /// Ranking is an overall study league.  A learner never needs to prove a
  /// professional year to participate; the only gate is their own privacy
  /// choice and a display name.  Legacy `verified`/`academicYear` fields are
  /// intentionally ignored so older accounts are migrated into the same
  /// league on their next pulse.
  static bool eligible(Map<String, dynamic>? member) =>
      member?['firebaseRankConsent'] == true &&
      member?['optOut'] == false &&
      '${member?['alias'] ?? ''}'.trim().isNotEmpty;
  Future<DateTime> _serverTime() async {
    final ref = _state.doc('clock');
    await ref.set({'at': FieldValue.serverTimestamp()});
    final stamp =
        (await ref.get(const GetOptions(source: Source.server))).data()?['at']
            as Timestamp;
    _offset = stamp.toDate().difference(DateTime.now());
    _clockReady = true;
    return stamp.toDate();
  }

  DateTime get _now => DateTime.now().add(_offset);
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> data,
  ) async => switch (method) {
    'syncStudy' => _syncEvents(data),
    'rewardState' => rewardState(),
    'claimReward' => _claim(data),
    'rewardPulse' => _pulse(data),
    'studyPulse' => data['action'] == 'stop' ? _pulse(data) : _studyStatus(),
    'calendarEvents' => _calendar(data),
    'readCampusBoard' => _board(data),
    'setRankPrivacy' => _privacy(data),
    _ => throw StateError('This study action is not available.'),
  };
  Stream<Map<String, dynamic>> watch(String topic) {
    if (topic == 'rewards') {
      return _state
          .where(FieldPath.documentId, whereIn: ['wallet', 'activity'])
          .snapshots(includeMetadataChanges: true)
          .where((s) => !s.metadata.hasPendingWrites)
          .map((s) => _rewardData({for (final d in s.docs) d.id: d.data()}));
    }
    if (topic == 'calendar') {
      return db
          .collection('studyUsers')
          .doc(uid)
          .collection('calendar')
          .snapshots(includeMetadataChanges: true)
          .map(
            (s) => {
              'events': [
                for (final d in s.docs)
                  {...d.data()..remove('updatedAt'), 'id': d.id},
              ],
            },
          );
    }
    if (topic == 'history') {
      return db
          .collection('studyUsers')
          .doc(uid)
          .collection('eventBatches')
          .snapshots(includeMetadataChanges: true)
          .where((s) => !s.metadata.hasPendingWrites)
          .map(
            (s) => {
              'events': [
                for (final change in s.docChanges)
                  if (change.type != DocumentChangeType.removed)
                    ...change.doc.data()?['events'] as List? ?? [],
              ],
            },
          );
    }
    final controller = StreamController<Map<String, dynamic>>();
    StreamSubscription? memberSubscription, rankSubscription;
    controller.onListen = () {
      memberSubscription = _member
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
            rankSubscription?.cancel();
            controller.add({});
            final m = snapshot.data();
            if (!eligible(m)) return;
            final parts = topic.split(':');
            final count = parts.length > 2
                ? int.tryParse(parts.last) ?? 30
                : 30;
            final period = parts[1], day = epochDay(_now);
            Query<Map<String, dynamic>> query = db
                .collection('professionalRanks')
                .where('rankScope', isEqualTo: 'overall')
                .where('optOut', isEqualTo: false);
            final prefix = period == 'semester' ? 'total' : period;
            if (prefix != 'total') {
              query = query.where(
                '${prefix}Key',
                isEqualTo: _periodKey(period, day),
              );
            }
            rankSubscription = query
                .where(
                  '${prefix}Points',
                  isGreaterThanOrEqualTo: period == 'semester' ? 0 : 1,
                )
                .orderBy('${prefix}Points', descending: true)
                .orderBy('${prefix}Minutes', descending: true)
                .orderBy('uid')
                .limit(math.max(30, count))
                .snapshots(includeMetadataChanges: true)
                .where((s) => !s.metadata.hasPendingWrites)
                .listen(
                  (_) => controller.add({}),
                  onError: controller.addError,
                );
          }, onError: controller.addError);
    };
    controller.onCancel = () async {
      await memberSubscription?.cancel();
      await rankSubscription?.cancel();
    };
    return controller.stream;
  }

  Future<Map<String, dynamic>> _syncEvents(Map<String, dynamic> input) async {
    final events = (input['events'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (events.length > 100) throw StateError('Sync at most 100 intervals.');
    // One immutable batch rather than a document/write for every single second.
    final encoded = events.map((e) => StudyEvent.fromJson(e)).toList();
    if (encoded.isEmpty) return {'accepted': <String>[]};
    final id = encoded.first.id;
    final ref = db
        .collection('studyUsers')
        .doc(uid)
        .collection('eventBatches')
        .doc(id);
    final accepted = await db.runTransaction<List<String>>((tx) async {
      final prior = (await tx.get(ref)).data();
      if (prior != null) {
        final existing = (prior['events'] as List).map((e) => e['id']).toSet();
        return encoded
            .where((e) => existing.contains(e.id))
            .map((e) => e.id)
            .toList();
      }
      tx.set(ref, {
        'events': [for (final e in encoded) e.toJson()],
        'receivedAt': FieldValue.serverTimestamp(),
      });
      return encoded.map((e) => e.id).toList();
    });
    return {'accepted': accepted};
  }

  Map<String, dynamic> _rewardData(Map<String, Map<String, dynamic>> docs) {
    final wallet = docs['wallet'] ?? {}, activity = docs['activity'] ?? {};
    final last = number(wallet['lastDay']),
        today = epochDay(_now),
        streak = number(wallet['streak']);
    final studyMs = number(activity['totalMs']);
    final stamps = [
      wallet['updatedAt'],
      activity['at'],
    ].whereType<Timestamp>().map((s) => s.millisecondsSinceEpoch);
    return {
      'today': dateForDay(today),
      'updatedAt': stamps.fold<int>(0, math.max),
      'points': number(wallet['points']) + studyMs * 100 ~/ 3600000,
      'studyPoints': studyMs * 100 ~/ 3600000,
      'studySeconds': studyMs ~/ 1000,
      'claimedDays': [
        for (final d in wallet['days'] as List? ?? []) dateForDay(number(d)),
      ],
      'claimedMilestones': wallet['badges'] ?? [],
      'streak': last >= today - 1 ? streak : 0,
      'bestStreak': number(wallet['best']),
      'todayClaimed': last == today,
      'timezone': 'Asia/Karachi',
    };
  }

  Future<Map<String, dynamic>> rewardState() async {
    if (!_clockReady) await _serverTime();
    final docs = await Future.wait([
      _state.doc('wallet').get(const GetOptions(source: Source.server)),
      _state.doc('activity').get(const GetOptions(source: Source.server)),
    ]);
    return _rewardData({
      for (final d in docs)
        if (d.exists) d.id: d.data()!,
    });
  }

  // Roll out the app independently of the Firestore rule change. Old rules
  // reject a wallet projection, but should never block a study pulse or claim.
  bool _legacyRanks = false;
  Future<void> _rankWrite(
    Future<void> Function(Transaction, bool) update,
  ) async {
    try {
      await db.runTransaction<void>((tx) => update(tx, !_legacyRanks));
    } on FirebaseException catch (error) {
      if (_legacyRanks || error.code != 'permission-denied') rethrow;
      await db.runTransaction<void>((tx) => update(tx, false));
      _legacyRanks = true;
    }
  }

  Future<int> _accountPoints(
    Transaction tx, {
    int? wallet,
    int? milliseconds,
  }) async {
    wallet ??= number((await tx.get(_state.doc('wallet'))).data()?['points']);
    milliseconds ??= number(
      (await tx.get(_state.doc('activity'))).data()?['totalMs'],
    );
    return wallet + milliseconds ~/ 36000;
  }

  Future<Map<String, dynamic>> _claim(Map<String, dynamic> input) async {
    final now = await _serverTime(), day = epochDay(now);
    if (input['day'] != dateForDay(day)) {
      throw StateError('Refresh and claim today’s points.');
    }
    final ref = _state.doc('wallet');
    await _rankWrite((tx, account) async {
      final old =
          (await tx.get(ref)).data() ??
          {
            'points': 0,
            'lastDay': -1,
            'streak': 0,
            'best': 0,
            'days': <int>[],
            'badges': <int>[],
          };
      final next = Map<String, dynamic>.from(old);
      if (input['kind'] == 'daily') {
        if (number(old['lastDay']) == day) return;
        final streak = number(old['lastDay']) == day - 1
            ? number(old['streak']) + 1
            : 1;
        next.addAll({
          'action': 'daily',
          'points': number(old['points']) + 100 + (streak % 7 == 0 ? 200 : 0),
          'lastDay': day,
          'streak': streak,
          'best': math.max(number(old['best']), streak),
          'days': [...old['days'] as List, day],
          'milestone': 0,
        });
      } else {
        final milestone = number(input['milestone']);
        if (![5, 7, 14, 30, 60, 100].contains(milestone) ||
            number(old['best']) < milestone) {
          throw StateError('Achievement is still locked.');
        }
        if ((old['badges'] as List).contains(milestone)) return;
        next.addAll({
          'action': 'achievement',
          'milestone': milestone,
          'points': number(old['points']) + 50,
          'badges': [...old['badges'] as List, milestone],
        });
      }
      next['updatedAt'] = FieldValue.serverTimestamp();
      if (account) {
        final member = (await tx.get(_member)).data();
        if (eligible(member)) {
          final ledger =
              (await tx.get(_state.doc('rank_overall'))).data() ??
              _emptyRank(0);
          final score = await _accountPoints(
            tx,
            wallet: number(next['points']),
          );
          tx.set(_public, {
            ...ledger,
            'uid': uid,
            'alias': member!['alias'],
            if (member['rankPhoto'] != null) 'rankPhoto': member['rankPhoto'],
            'optOut': false,
            'totalPoints': score,
          });
        }
      }
      tx.set(ref, next);
    });
    return rewardState();
  }

  DocumentReference<Map<String, dynamic>> _day(int year, int day) => db
      .collection('studyUsers')
      .doc(uid)
      .collection('verifiedDays')
      .doc('${year}_$day');
  Map<String, dynamic> _emptyRank(int year) => {
    'rankScope': 'overall',
    // Kept as zero for backwards-compatible documents and old clients.  It is
    // not a professional-year filter and is never shown in the UI.
    'academicYear': 0,
    'weekKey': 0,
    'weekPoints': 0,
    'weekMinutes': 0,
    'monthKey': 0,
    'monthPoints': 0,
    'monthMinutes': 0,
    'totalPoints': 0,
    'totalMinutes': 0,
    'sourceVersion': 0,
  };
  Future<Map<String, dynamic>> _pulse(Map<String, dynamic> input) async {
    final session = input['session'] as String?, action = input['action'];
    if (session == null ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(session) ||
        !['start', 'heartbeat', 'pause', 'stop'].contains(action)) {
      throw StateError('Invalid study pulse.');
    }
    final recorded = input['recordedMs'] as int?;
    if (recorded != null && (recorded < 0 || recorded > 3600000)) {
      throw StateError('Invalid recorded duration.');
    }
    // The ending timestamp becomes authoritative only after it commits.
    if (action == 'stop') await _advance(session, 'pause', recorded);
    await _advance(
      session,
      action as String,
      action == 'stop' ? null : recorded,
    );
    if (action == 'pause') await _advance(session, 'settle');
    if (action == 'heartbeat' && recorded != null) {
      await _advance(session, 'heartbeat', 0);
    }
    return rewardState();
  }

  int _periodKey(String period, int day) => switch (period) {
    'day' => day,
    'week' => weekForDay(day),
    'month' => monthForDay(day),
    _ => 0,
  };

  bool _dailyLedgerAvailable = true;

  Future<void> _advance(String session, String action, [int? recorded]) async {
    if (_dailyLedgerAvailable) {
      try {
        await db.runTransaction<void>(
          (tx) =>
              _writePulse(tx, session, action, !_legacyRanks, true, recorded),
        );
        return;
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') rethrow;
      }
    }
    // Installations may still use the previous rules while a release rolls out.
    await _rankWrite(
      (tx, account) =>
          _writePulse(tx, session, action, account, false, recorded),
    );
    _dailyLedgerAvailable = false;
  }

  Future<void> _writePulse(
    Transaction tx,
    String session,
    String action,
    bool account,
    bool daily,
    int? recorded,
  ) async {
    final ref = _state.doc('activity');
    final old = (await tx.get(ref)).data();
    final member = (await tx.get(_member)).data();
    if (old == null) {
      if (action != 'start') return;
      tx.set(ref, {
        'version': 1,
        'session': session,
        'active': true,
        'closed': false,
        'at': FieldValue.serverTimestamp(),
        'previousAt': FieldValue.serverTimestamp(),
        'previousActive': false,
        'previousSession': session,
        'totalMs': 0,
        'sessionMs': 0,
        'deltaMs': 0,
        'creditDay': 0,
        'creditYear': 0,
        'completion': 0,
        'academicYear': 0,
        'rankScope': 'overall',
      });
      return;
    }
    if (action != 'start' && old['session'] != session) {
      throw StateError('Start this file session first.');
    }
    if (old['active'] == true &&
        old['session'] != session &&
        _now.difference((old['at'] as Timestamp).toDate()).inSeconds < 30) {
      throw StateError('Another device is already studying.');
    }
    if (old['closed'] == true && action != 'start') return;
    final at = old['at'] as Timestamp,
        previous = old['previousAt'] as Timestamp;
    final gap = at.millisecondsSinceEpoch - previous.millisecondsSinceEpoch;
    final day = epochDay(at.toDate()), creditYear = 0;
    final recordedLimit = old['recordedMs'] as int?;
    final delta =
        old['previousActive'] == true &&
            old['previousSession'] == old['session'] &&
            gap >= 0 &&
            gap <= (recordedLimit == null ? 30000 : 3660000) &&
            day == epochDay(previous.toDate())
        ? math.min(gap, recordedLimit ?? gap)
        : 0;
    final sessionMs = old['session'] == session
        ? number(old['sessionMs']) + delta
        : 0;
    final completion =
        action == 'stop' && old['closed'] != true && sessionMs >= 600000
        ? 1
        : 0;
    final version = number(old['version']) + 1;
    Map<String, dynamic>? dayRecord, yesterday, rank;
    final ledger = _state.doc('rank_overall');
    if (delta > 0 || completion > 0) {
      dayRecord = (await tx.get(_day(creditYear, day))).data();
      yesterday = (await tx.get(_day(creditYear, day - 1))).data();
      if (eligible(member)) {
        rank = (await tx.get(ledger)).data();
      }
    }
    final next = {
      if (recorded != null) 'recordedMs': recorded,
      'version': version,
      'session': session,
      'active': action == 'start' || action == 'heartbeat',
      'closed': action == 'stop',
      'at': FieldValue.serverTimestamp(),
      'previousAt': at,
      'previousActive': old['active'] == true,
      'previousSession': old['session'],
      'totalMs': number(old['totalMs']) + delta,
      'sessionMs': sessionMs,
      'deltaMs': delta,
      'creditDay': day,
      'creditYear': creditYear,
      'completion': completion,
      'academicYear': 0,
      'rankScope': 'overall',
    };
    final score = account && eligible(member) && (delta > 0 || completion > 0)
        ? await _accountPoints(tx, milliseconds: number(next['totalMs']))
        : null;
    tx.set(ref, next);
    if (delta == 0 && completion == 0) return;
    final beforeMs = number(dayRecord?['totalMs']), afterMs = beforeMs + delta;
    final beforeSessions = number(dayRecord?['completed']),
        afterSessions = beforeSessions + completion;
    final beforeBonus = number(dayRecord?['bonus']);
    final afterBonus =
        afterMs >= 900000 && number(yesterday?['totalMs']) >= 900000
        ? 5
        : beforeBonus;
    final oldMinutes = math.min(360, beforeMs ~/ 60000),
        newMinutes = math.min(360, afterMs ~/ 60000);
    final points =
        newMinutes -
        oldMinutes +
        2 * (math.min(5, afterSessions) - math.min(5, beforeSessions)) +
        afterBonus -
        beforeBonus;
    tx.set(_day(creditYear, day), {
      'day': day,
      'academicYear': creditYear,
      'totalMs': afterMs,
      'completed': afterSessions,
      'bonus': afterBonus,
      'lastVersion': version,
    });
    if (!eligible(member)) return;
    final prior = rank ?? _emptyRank(0),
        week = weekForDay(day),
        month = monthForDay(day);
    final stats = {
      'academicYear': 0,
      'rankScope': 'overall',
      if (daily) 'dayKey': day,
      if (daily)
        'dayPoints':
            (prior['dayKey'] == day ? number(prior['dayPoints']) : 0) + points,
      if (daily)
        'dayMinutes':
            (prior['dayKey'] == day ? number(prior['dayMinutes']) : 0) +
            newMinutes -
            oldMinutes,
      'weekKey': week,
      'weekPoints':
          (prior['weekKey'] == week ? number(prior['weekPoints']) : 0) + points,
      'weekMinutes':
          (prior['weekKey'] == week ? number(prior['weekMinutes']) : 0) +
          newMinutes -
          oldMinutes,
      'monthKey': month,
      'monthPoints':
          (prior['monthKey'] == month ? number(prior['monthPoints']) : 0) +
          points,
      'monthMinutes':
          (prior['monthKey'] == month ? number(prior['monthMinutes']) : 0) +
          newMinutes -
          oldMinutes,
      'totalPoints': number(prior['totalPoints']) + points,
      'totalMinutes': number(prior['totalMinutes']) + newMinutes - oldMinutes,
      'sourceVersion': version,
    };
    tx.set(ledger, stats);
    tx.set(_public, {
      ...stats,
      if (score != null) 'totalPoints': score,
      'uid': uid,
      'alias': member?['alias'] ?? 'Student',
      if (member?['rankPhoto'] != null) 'rankPhoto': member?['rankPhoto'],
      'optOut': false,
      'rankScope': 'overall',
    });
  }

  Future<Map<String, dynamic>> _studyStatus() async {
    final activity =
        (await _state
                .doc('activity')
                .get(const GetOptions(source: Source.server)))
            .data();
    return {
      'status': 'Study history synced',
      'seconds': number(activity?['sessionMs']) ~/ 1000,
    };
  }

  Future<Map<String, dynamic>> _calendar(Map<String, dynamic> input) async {
    final collection = db
        .collection('studyUsers')
        .doc(uid)
        .collection('calendar');
    if (input['action'] == 'save') {
      final event = Map<String, dynamic>.from(input['event'] as Map);
      final id = event.remove('id') as String;
      await collection.doc(id).set({
        ...event,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else if (input['action'] == 'delete') {
      await collection.doc(input['id'] as String).delete();
    }
    final docs = await collection.get(const GetOptions(source: Source.server));
    return {
      'events': [
        for (final d in docs.docs)
          {...d.data()..remove('updatedAt'), 'id': d.id},
      ],
    };
  }

  Future<Map<String, dynamic>> _privacy(Map<String, dynamic> input) async {
    final photo = rankPhoto(input['rankPhoto']);
    final alias = '${input['alias'] ?? ''}'.trim(), optOut = input['optOut'];
    if (alias.isEmpty || alias.length > 40 || optOut is! bool) {
      throw StateError('Choose a valid ranking alias.');
    }
    await _rankWrite((tx, account) async {
      final member = (await tx.get(_member)).data();
      // Firestore transactions require every read to happen before the first
      // write. Read the overall ledger up front so first-time public users can
      // save preferences and publish their zero-score profile atomically.
      final ledger = optOut
          ? null
          : (await tx.get(_state.doc('rank_overall'))).data() ?? _emptyRank(0);
      final score = account && !optOut ? await _accountPoints(tx) : null;
      final preferences = <String, dynamic>{
        'alias': alias,
        'optOut': optOut,
        if (!optOut && photo != null)
          'rankPhoto': photo
        else if (member?['rankPhoto'] != null)
          'rankPhoto': FieldValue.delete(),
        'privacyUpdatedAt': FieldValue.serverTimestamp(),
        'firebaseRankConsent': true,
      };
      if (member == null) {
        tx.set(_member, preferences);
      } else {
        tx.update(_member, preferences);
      }
      if (optOut) {
        tx.delete(_public);
      } else {
        tx.set(_public, {
          ...ledger!,
          if (score != null) 'totalPoints': score,
          'uid': uid,
          'alias': alias,
          if (photo != null) 'rankPhoto': photo,
          'optOut': false,
          'rankScope': 'overall',
        });
      }
    });
    return {'saved': true};
  }

  Future<Map<String, dynamic>> _board(Map<String, dynamic> input) async {
    final member = (await _member.get(
      const GetOptions(source: Source.server),
    )).data();
    final setupRequired =
        member?['firebaseRankConsent'] != true ||
        '${member?['alias'] ?? ''}'.trim().isEmpty;
    const verificationRequired = false;
    final privacy = <String, dynamic>{
      'setupRequired': setupRequired,
      'verificationRequired': verificationRequired,
      'optOut': member?['optOut'] != false,
      'alias': member?['alias'],
      'rankPhoto': member?['rankPhoto'],
      'academicYear': null,
    };
    if (!eligible(member)) {
      return {
        ...privacy,
        'statusCode': setupRequired ? 'setup' : 'private',
        'status': setupRequired
            ? 'Choose your ranking name and visibility.'
            : 'Your ranking profile is private.',
        'entries': <Map<String, dynamic>>[],
        'mine': null,
      };
    }
    await _ensureProjection();
    final period = input['period'];
    if (!['day', 'week', 'month', 'semester'].contains(period)) {
      throw StateError('Invalid ranking period.');
    }
    final day = epochDay(_now),
        prefix = period == 'semester' ? 'total' : period;
    final periodKey = _periodKey(period as String, day);
    final generation = 'overall:$period:$periodKey';
    if (input['generation'] != null && input['generation'] != generation) {
      return {'status': 'refresh', 'entries': [], 'mine': null};
    }
    Query<Map<String, dynamic>> query = db
        .collection('professionalRanks')
        .where('rankScope', isEqualTo: 'overall')
        .where('optOut', isEqualTo: false);
    if (period != 'semester') {
      query = query.where('${prefix}Key', isEqualTo: periodKey);
    }
    final ordered = query
        .where(
          '${prefix}Points',
          isGreaterThanOrEqualTo: period == 'semester' ? 0 : 1,
        )
        .orderBy('${prefix}Points', descending: true)
        .orderBy('${prefix}Minutes', descending: true)
        .orderBy('uid');
    final after = number(input['after']),
        cursors = _cursors.putIfAbsent(generation, () => {});
    if (after > 0 && !cursors.containsKey(after)) {
      return {'status': 'refresh', 'entries': [], 'mine': null};
    }
    final limit = after > 0 ? 30 : math.max(30, number(input['limit']));
    final page =
        await (after > 0
                ? ordered.startAfterDocument(cursors[after]!).limit(30)
                : ordered.limit(limit))
            .get(const GetOptions(source: Source.server));
    Map<String, dynamic> entry(Map<String, dynamic> data, int rank) => {
      'uid': data['uid'],
      'alias': data['alias'],
      if (data['rankPhoto'] != null) 'rankPhoto': data['rankPhoto'],
      'academicYear': 0,
      'rankScope': 'overall',
      'verifiedMinutes': data['${prefix}Minutes'],
      'score': data['${prefix}Points'],
      'rank': rank,
    };
    final entries = [
      for (var i = 0; i < page.docs.length; i++)
        entry(page.docs[i].data(), after + i + 1),
    ];
    if (page.docs.isNotEmpty) {
      cursors[after + page.docs.length] = page.docs.last;
    }
    // The ordered page already contains the correct tie-broken position.
    Map<String, dynamic>? mine = entries
        .where((e) => e['uid'] == uid)
        .firstOrNull;
    if (mine == null && (after > 0 || page.docs.length == limit)) {
      final own = (await _public.get(
        const GetOptions(source: Source.server),
      )).data();
      if (own != null &&
          own["optOut"] == false &&
          own['rankScope'] == 'overall' &&
          (period == 'semester' || own['${prefix}Key'] == periodKey) &&
          (period == 'semester' || number(own['${prefix}Points']) > 0)) {
        final points = number(own['${prefix}Points']),
            minutes = number(own['${prefix}Minutes']);
        final counts = await Future.wait([
          query.where('${prefix}Points', isGreaterThan: points).count().get(),
          query
              .where('${prefix}Points', isEqualTo: points)
              .where('${prefix}Minutes', isGreaterThan: minutes)
              .count()
              .get(),
          query
              .where('${prefix}Points', isEqualTo: points)
              .where('${prefix}Minutes', isEqualTo: minutes)
              .where('uid', isLessThan: uid)
              .count()
              .get(),
        ]);
        mine = entry(
          own,
          1 + counts.fold<int>(0, (n, c) => n + (c.count ?? 0)),
        );
      }
    }
    _cursors.removeWhere((key, _) => key != generation);
    return {
      ...privacy,
      'accountTotals': period == 'semester' && !_legacyRanks,
      'status': 'ready',
      'statusCode': 'ready',
      'academicYear': 0,
      'entries': entries,
      'mine': mine,
      'updatedAt': _now.millisecondsSinceEpoch,
      'generation': generation,
      'next': page.docs.length == limit ? after + limit : null,
    };
  }

  Future<void> _ensureProjection() => _rankWrite((tx, account) async {
    final member = (await tx.get(_member)).data();
    if (!eligible(member)) return;
    final public = (await tx.get(_public)).data();
    final ledger = (await tx.get(_state.doc('rank_overall'))).data();
    final score = account
        ? await _accountPoints(tx)
        : number(ledger?['totalPoints']);
    if (public?['totalPoints'] == score &&
        public?['rankScope'] == 'overall' &&
        public?['rankPhoto'] == member?['rankPhoto'] &&
        public?['alias'] == (member?['alias'] ?? 'Student')) {
      return;
    }
    tx.set(_public, {
      ...ledger ?? _emptyRank(0),
      'totalPoints': score,
      'uid': uid,
      'alias': member?['alias'] ?? 'Student',
      if (member?['rankPhoto'] != null) 'rankPhoto': member?['rankPhoto'],
      'optOut': false,
      'rankScope': 'overall',
    });
  });
}
