import 'package:flutter/services.dart';
import 'reminder_plan.dart';
import 'engagement_reminders.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Device-local Android/iOS alarms. They are not Firebase messages and do not
/// require the app to stay open or the phone to be online.
class StudyNotificationScheduler {
  StudyNotificationScheduler._();
  static final instance = StudyNotificationScheduler._();
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  void Function(String route)? onOpen;
  String? _pendingRoute;

  int idFor(String value) {
    var hash = 2166136261;
    for (final unit in value.codeUnits) {
      hash = (hash ^ unit) * 16777619 & 0x7fffffff;
    }
    return hash;
  }

  Future<void> initialize() => _ready ??= _initialize();

  Future<void> _initialize() async {
    if (kIsWeb) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      // Fall back to UTC for absolute instants if platform timezone is missing.
    }
    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_study_notification'),
          iOS: DarwinInitializationSettings(
            requestSoundPermission: false,
            requestAlertPermission: false,
            requestBadgePermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          _open(response.payload);
        },
      );
      final launched = await _plugin.getNotificationAppLaunchDetails();
      if (launched?.didNotificationLaunchApp == true) {
        _open(launched?.notificationResponse?.payload);
      }
    } catch (error) {
      if (kDebugMode) debugPrint('Notification setup unavailable: $error');
    }
  }

  static const _activity = MethodChannel('com.hyzen.pharmd/study');
  Future<bool> activitySettings() async {
    try {
      return await _activity.invokeMethod<bool>('settings') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  void bindOpenHandler(void Function(String) handler) {
    onOpen = handler;
    final pending = _pendingRoute;
    if (pending != null) {
      _pendingRoute = null;
      handler(pending);
    }
  }

  void _open(String? payload) {
    final route = payload?.startsWith('/study-') == true
        ? payload!
        : '/study-goals';
    if (onOpen == null) {
      _pendingRoute = route;
    } else {
      onOpen!(route);
    }
  }

  Future<bool> requestPermission({bool alarm = false}) async {
    if (kIsWeb) return false;
    await initialize();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        final allowed = await android.requestNotificationsPermission() ?? false;
        if (allowed &&
            alarm &&
            await android.canScheduleExactNotifications() == false) {
          await android.requestExactAlarmsPermission();
        }
        return allowed;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _operations = Future.value();
  String? lastError;
  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _operations.then((_) => operation());
    _operations = next.catchError((Object _) {});
    return next;
  }

  Future<void> cancel(String key) => _enqueue(() => _cancel(key));

  Future<void> engagement(
    String key,
    List<EngagementReminder> reminders,
  ) => _enqueue(() async {
    if (kIsWeb) return;
    await initialize();
    await _cancel(key);
    lastError = null;
    try {
      for (var i = 0; i < reminders.length; i++) {
        final reminder = reminders[i];
        await _plugin.zonedSchedule(
          idFor('$key:$i'),
          'NotePanda',
          reminder.message,
          tz.TZDateTime.from(reminder.time, tz.local),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'hyzen_study_v1',
              'Study and task reminders',
              icon: 'ic_study_notification',
              channelDescription: 'Your scheduled study goals and tasks',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          payload: reminder.route,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {
      lastError =
          'Study alerts could not be scheduled. Check Android notification settings and retry.';
    }
  });

  Future<void> _cancel(String key) async {
    if (kIsWeb) return;
    await initialize();
    try {
      for (var i = 0; i < 96; i++) {
        await _plugin.cancel(idFor('$key:$i'));
      }
    } catch (_) {}
  }

  Future<void> schedule({
    required String key,
    required String title,
    required DateTime due,
    String repeat = 'none',
    String route = '/study-goals',
    int leadMinutes = 0,
    List<int> weekdays = const [],
    int extraAlerts = 0,
    bool quiet = true,
    bool liveTimer = false,
    DateTime? until,
  }) => _enqueue(
    () => _schedule(
      key: key,
      title: title,
      due: due,
      repeat: repeat,
      route: route,
      leadMinutes: leadMinutes,
      weekdays: weekdays,
      extraAlerts: extraAlerts,
      quiet: quiet,
      liveTimer: liveTimer,
      until: until,
    ),
  );

  Future<void> _schedule({
    required String key,
    required String title,
    required DateTime due,
    String repeat = 'none',
    String route = '/study-goals',
    int leadMinutes = 0,
    List<int> weekdays = const [],
    int extraAlerts = 0,
    bool quiet = true,
    bool liveTimer = false,
    DateTime? until,
  }) async {
    if (kIsWeb) return;
    await initialize();
    await _cancel(key);
    lastError = null;
    try {
      final now = DateTime.now();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final exact =
          android != null &&
          await android.canScheduleExactNotifications() == true;
      if (android != null && !exact) {
        lastError = 'Exact alarms are off. Android may deliver the alert late.';
      }
      const notice = NotificationDetails(
        android: AndroidNotificationDetails(
          'notepanda_planner_alarms_v1',
          'Planner alarms',
          icon: 'ic_study_notification',
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          sound: UriAndroidNotificationSound(
            'content://settings/system/alarm_alert',
          ),
          visibility: NotificationVisibility.private,
        ),
        iOS: DarwinNotificationDetails(presentSound: true),
      );
      Future<void> put(
        int slot,
        DateTime time,
        DateTimeComponents? match,
      ) async {
        final when = tz.TZDateTime.from(time, tz.local);
        await _plugin.zonedSchedule(
          idFor('$key:$slot'),
          'NotePanda',
          title,
          when,
          notice,
          payload: route,
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: match,
        );
      }

      final plan = reminderPlan(
        now: now,
        due: due,
        repeat: repeat,
        weekdays: weekdays,
        leadMinutes: leadMinutes,
        extraAlerts: extraAlerts,
        quiet: quiet,
        until: until,
      );
      if (leadMinutes > 0 &&
          repeat == 'none' &&
          (!quiet || (due.hour >= 7 && due.hour < 22)) &&
          !plan.any((e) => e.time == due) &&
          due.isAfter(now)) {
        await put(94, due, null);
      }
      for (var i = 0; i < plan.length; i++) {
        await put(
          i,
          plan[i].time,
          plan[i].weekly ? DateTimeComponents.dayOfWeekAndTime : null,
        );
      }
      if (liveTimer && android != null && due.isAfter(now)) {
        try {
          if (await _activity.invokeMethod<bool>('countdown', {
                'id': idFor('$key:95'),
                'title': title,
                'due': due.millisecondsSinceEpoch,
                'route': route,
              }) ==
              true) {
            return;
          }
        } on PlatformException {
          /* Standard panel fallback. */
        } on MissingPluginException {
          /* Older native host. */
        }
        await _plugin.show(
          idFor('$key:95'),
          'NotePanda',
          title,
          NotificationDetails(
            android: AndroidNotificationDetails(
              'notepanda_countdowns_v1',
              'Live countdowns',
              icon: 'ic_study_notification',
              importance: Importance.low,
              priority: Priority.low,
              playSound: false,
              enableVibration: false,
              when: due.millisecondsSinceEpoch,
              showWhen: true,
              usesChronometer: true,
              chronometerCountDown: true,
              timeoutAfter: due.difference(now).inMilliseconds,
              onlyAlertOnce: true,
              visibility: NotificationVisibility.private,
            ),
          ),
          payload: route,
        );
      }
    } catch (error) {
      lastError =
          'System reminder could not be scheduled. Check notification permission and retry.';
      if (kDebugMode) debugPrint('Could not schedule reminder: $error');
    }
  }
}
