import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_study_store.dart';
import 'study_session.dart';

/// Study, rewards, calendar and ranking use the app's existing Firebase project.
/// PUSH_API_BASE serves notifications and Study layout metadata. Personal study history stays on Firestore.
const studyApiBase = 'firestore://pharmawhisper-debd2';

const studySyncInterval = Duration(hours: 1);

class StudyCloud {
  StudyCloud(this.user, {FirebaseFirestore? firestore}) : _database = firestore;
  final User user;
  final FirebaseFirestore? _database;
  late final FirebaseStudyStore _store = FirebaseStudyStore(
    _database ?? FirebaseFirestore.instance,
    user.uid,
  );
  bool get supportsRealtime => true;
  Stream<Map<String, dynamic>> watch(String topic) => _store.watch(topic);
  Future<Map<String, dynamic>> call(String method, Map<String, dynamic> data) =>
      _store.call(method, data).timeout(const Duration(seconds: 20));
  void dispose() {}
}

/// Durable events remain in the tracker until explicitly acknowledged. A lost
/// response safely retries the same IDs. Reminder text and PDFs are never sent.
class StudySyncWorker {
  StudySyncWorker({
    required this.cloud,
    required this.events,
    required this.acknowledge,
    required this.running,
    required this.session,
    required this.onStatus,
    this.onRewards,
    this.recordedMs,
    this.now = DateTime.now,
    this.onRank,
  }) {
    _uploadAfter(Duration.zero);
    _schedule(Duration.zero);
  }
  final void Function(Map<String, dynamic>)? onRewards;
  final void Function()? onRank;
  final StudyCloud cloud;
  final List<StudyEvent> Function() events;
  final Future<void> Function(Set<String>) acknowledge;
  final bool Function() running;
  final String? Function() session;
  final void Function(String) onStatus;
  final int Function(String)? recordedMs;
  final DateTime Function() now;
  Timer? _timer, _uploadTimer, _offlineFlush;
  bool _disposed = false, _busy = false, _dirty = false, _paused = false;
  int _failures = 0, _baseline = 0;
  String? _lease;

  void _schedule(Duration delay) {
    _timer?.cancel();
    if (!_disposed) _timer = Timer(delay, _run);
  }

  void changed() {
    _dirty = true;
    if (!running()) {
      _offlineFlush?.cancel();
      _offlineFlush = null;
      _flushHistory();
    }
    if (!_busy) _schedule(Duration.zero);
  }

  // Close the interval just before the Pakistan calendar day changes.
  // A further boundary at midnight keeps the uncredited crossing short.
  Duration _nextCheck() {
    final local = now().toUtc().add(const Duration(hours: 5));
    final until = DateTime.utc(
      local.year,
      local.month,
      local.day + 1,
    ).difference(local);
    const margin = Duration(seconds: 15);
    final boundary = until > margin
        ? until - margin
        : until + const Duration(seconds: 1);
    return boundary < studySyncInterval ? boundary : studySyncInterval;
  }

  Future<void> _run() async {
    if (_disposed || _busy) return;
    _busy = true;
    _dirty = false;
    var retry = false;
    try {
      final current = session();
      final active = running() && current != null;
      final id = _lease ?? current;
      if (id == null || (!active && _lease == null)) return;
      final action = current != id
          ? 'stop'
          : !active
          ? 'pause'
          : _lease == null || _paused
          ? 'start'
          : 'heartbeat';
      if (action == 'pause' && _paused) return;
      final total = recordedMs?.call(id) ?? 0;
      final result = await cloud.call('rewardPulse', {
        'session': id,
        'action': action,
        if (action != 'start' && recordedMs != null)
          'recordedMs': (total - _baseline).clamp(
            0,
            studySyncInterval.inMilliseconds,
          ),
      });
      if (_disposed) return;
      _offlineFlush?.cancel();
      _offlineFlush = null;
      _baseline = total;
      _lease = action == 'stop' ? null : id;
      _paused = action == 'pause';
      if (action == 'stop' && active) _dirty = true;
      onRewards?.call(result);
      if (action != 'start') onRank?.call();
    } catch (_) {
      // Keep history moving even if only the scoring endpoint is down.
      if (!_disposed && running()) {
        _offlineFlush ??= Timer.periodic(
          studySyncInterval,
          (_) => _flushHistory(),
        );
      }
      retry = true;
      if (!_disposed) onStatus('Offline · verified points pending');
    } finally {
      _busy = false;
      if (!_disposed) {
        if (_dirty) {
          _schedule(Duration.zero);
        } else if (retry) {
          _schedule(const Duration(minutes: 1));
        } else if (running()) {
          _timer?.cancel();
          _timer = Timer(_nextCheck(), () {
            _flushHistory();
            unawaited(_run());
          });
        }
      }
    }
  }

  // Drain a fixed snapshot. Upload retries must never trigger extra pulses.
  List<StudyEvent> _queue = [];
  bool _uploading = false, _again = false;
  void _flushHistory() {
    if (_queue.isNotEmpty || _uploading) {
      _again = true;
    } else {
      _uploadAfter(Duration.zero);
    }
  }

  void _uploadAfter(Duration delay) {
    if (_disposed) return;
    if (_uploading) {
      _again = true;
      return;
    }
    _uploadTimer?.cancel();
    _uploadTimer = Timer(delay, _upload);
  }

  Future<void> _upload() async {
    if (_disposed) return;
    _uploadTimer = null;
    _uploading = true;
    var failed = false;
    if (_queue.isEmpty) _queue = List.of(events());
    try {
      final batch = _queue.take(100).toList();
      if (batch.isNotEmpty) {
        final result = await cloud.call('syncStudy', {
          'events': batch.map((e) => e.toJson()).toList(),
        });
        final sent = batch.map((e) => e.id).toSet();
        final accepted = (result['accepted'] as List? ?? [])
            .whereType<String>()
            .where(sent.contains)
            .toSet();
        if (!_disposed) await acknowledge(accepted);
        _queue.removeWhere((e) => accepted.contains(e.id));
        if (accepted.isEmpty) throw StateError('No events acknowledged.');
      }
      if (!_disposed) {
        onStatus(
          _queue.isEmpty
              ? 'Study history syncs hourly'
              : 'Syncing saved study history',
        );
      }
      _failures = 0;
    } catch (_) {
      failed = true;
      _failures = (_failures + 1).clamp(1, 6);
      if (!_disposed) onStatus('Offline · study history safely queued');
    }
    _uploading = false;
    if (failed) {
      _uploadAfter(Duration(seconds: (5 * (1 << _failures)).clamp(10, 300)));
    } else if (_queue.isNotEmpty || _again) {
      if (_queue.isEmpty) _again = false;
      _uploadAfter(const Duration(seconds: 1));
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _uploadTimer?.cancel();
    _offlineFlush?.cancel();
    cloud.dispose();
  }
}
