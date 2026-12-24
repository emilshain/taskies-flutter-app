import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/models.dart';
import '../core/time_parse.dart';

/// Local notifications: reminders, alarms (with full-screen alarm alerts) and
/// gentle proactive nudges (hydration, eye rest, daily greeting).
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<String> _taps = StreamController<String>.broadcast();

  /// Payloads from tapped notifications: 'home', 'reminders', 'chat:josh', 'chat:hope'.
  Stream<String> get taps => _taps.stream;

  bool _ready = false;
  bool _tzReady = false;

  static const int _hydrationId = 9001;
  static const int _eyeRestId = 9002;
  static const int _greetingId = 9003;

  static const AndroidNotificationDetails _reminderDetails = AndroidNotificationDetails(
    'taskies_reminders',
    'Reminders',
    channelDescription: 'One-off reminders you asked Josh or Hope to set',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
  );

  static const AndroidNotificationDetails _alarmDetails = AndroidNotificationDetails(
    'taskies_alarms',
    'Alarms',
    channelDescription: 'Alarms set in Taskies',
    importance: Importance.max,
    priority: Priority.max,
    category: AndroidNotificationCategory.alarm,
    fullScreenIntent: true,
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );

  static const AndroidNotificationDetails _hydrationDetails = AndroidNotificationDetails(
    'taskies_hydration',
    'Hydration nudges',
    channelDescription: 'Gentle reminders to drink water',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static const AndroidNotificationDetails _eyeRestDetails = AndroidNotificationDetails(
    'taskies_eye_rest',
    'Eye rest nudges',
    channelDescription: '20-20-20 breaks for your eyes',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static const AndroidNotificationDetails _greetingDetails = AndroidNotificationDetails(
    'taskies_greetings',
    'Daily greeting',
    channelDescription: 'A short daily hello from Josh & Hope',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    await _initTimezone();
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) _taps.add(payload);
        },
      );
    } catch (_) {
      // Notification setup must never block the app from starting.
    }
  }

  Future<void> _initTimezone() async {
    if (_tzReady) return;
    _tzReady = true;
    try {
      tzdata.initializeTimeZones();
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      try {
        tz.setLocalLocation(tz.getLocation('UTC'));
      } catch (_) {}
    }
  }

  /// Asks for the Android 13+ notification permission.
  Future<void> requestNotificationsPermission() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (_) {}
  }

  /// Opens the Android "Alarms & reminders" screen (needed for exact reminders).
  Future<void> requestExactAlarmsPermission() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Stable notification ids (must fit in 32 bits for Android)
  // ---------------------------------------------------------------------------
  int _stableHash(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }

  int _reminderId(String id) => 0x20000000 | (_stableHash(id) & 0x0FFFFFFF);

  int _alarmId(String id, int weekdayIndex) =>
      0x30000000 | ((_stableHash(id) & 0x0FFFFF80) | weekdayIndex);

  // ---------------------------------------------------------------------------
  // Reminders
  // ---------------------------------------------------------------------------
  Future<void> scheduleReminder(Reminder reminder, {required AppSettings settings}) async {
    if (!_ready || reminder.dueAt.isBefore(DateTime.now())) return;
    await _initTimezone();
    final when = tz.TZDateTime.from(reminder.dueAt, tz.local);
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _zoned(
      id: _reminderId(reminder.id),
      title: 'Reminder',
      body: reminder.text,
      when: when,
      details: _reminderDetails,
      payload: 'reminders',
    );
  }

  Future<void> cancelReminder(String id) async {
    try {
      await _plugin.cancel(id: _reminderId(id));
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Alarms
  // ---------------------------------------------------------------------------
  Future<void> scheduleAlarm(Alarm alarm, {required AppSettings settings}) async {
    if (!_ready) return;
    await _initTimezone();
    await cancelAlarm(alarm.id);
    if (!alarm.enabled) return;

    final title = alarm.label.trim().isEmpty ? 'Alarm' : 'Alarm: ${alarm.label.trim()}';
    final body = '${alarm.timeLabel} · ${alarm.daysLabel}';

    if (alarm.daysMask == 0) {
      // One-off alarm at the next matching occurrence.
      final when = nextAlarmTime(alarm.hour, alarm.minute, 0);
      await _zoned(
        id: _alarmId(alarm.id, 0),
        title: title,
        body: body,
        when: tz.TZDateTime.from(when, tz.local),
        details: _alarmDetails,
        payload: 'reminders',
      );
      return;
    }

    // Recurring alarm: one scheduled notification per selected weekday.
    for (var d = 0; d < 7; d++) {
      if (alarm.daysMask & (1 << d) == 0) continue;
      final when = nextAlarmTime(alarm.hour, alarm.minute, 1 << d);
      await _zoned(
        id: _alarmId(alarm.id, d),
        title: title,
        body: body,
        when: tz.TZDateTime.from(when, tz.local),
        details: _alarmDetails,
        payload: 'reminders',
        repeat: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  Future<void> cancelAlarm(String alarmId) async {
    for (var d = 0; d < 7; d++) {
      try {
        await _plugin.cancel(id: _alarmId(alarmId, d));
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // Proactive nudges
  // ---------------------------------------------------------------------------
  /// Re-applies hydration, eye-rest and daily-greeting schedules from settings.
  /// Silenced when Do Not Disturb is on.
  Future<void> applyProactive(AppSettings s) async {
    if (!_ready) return;
    await _initTimezone();
    for (final id in const [_hydrationId, _eyeRestId, _greetingId]) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {}
    }
    if (!s.onboardingDone || s.dnd) return;

    if (s.hydrationEnabled) {
      await _periodic(
        id: _hydrationId,
        title: 'Time for water',
        body: 'A few sips now keep you sharp. Tap to open Taskies.',
        minutes: s.hydrationMinutes.clamp(10, 480),
        details: _hydrationDetails,
      );
    }
    if (s.eyeRestEnabled) {
      await _periodic(
        id: _eyeRestId,
        title: 'Rest your eyes',
        body: '20-20-20: look 20 feet away for 20 seconds, then blink a few times.',
        minutes: s.eyeRestMinutes.clamp(5, 240),
        details: _eyeRestDetails,
      );
    }
    if (s.dailyGreetingEnabled) {
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, 9, 0);
      if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
      await _zoned(
        id: _greetingId,
        title: 'Good morning from Josh & Hope',
        body: 'Tap to say hi and plan your day.',
        when: when,
        details: _greetingDetails,
        payload: 'home',
        repeat: DateTimeComponents.time,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Low-level helpers with graceful fallbacks (inexact when exact is refused)
  // ---------------------------------------------------------------------------
  Future<void> _zoned({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required AndroidNotificationDetails details,
    required String payload,
    DateTimeComponents? repeat,
  }) async {
    final nd = NotificationDetails(android: details);
    for (final mode in const [
      AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ]) {
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: when,
          notificationDetails: nd,
          androidScheduleMode: mode,
          payload: payload,
          matchDateTimeComponents: repeat,
        );
        return;
      } on PlatformException {
        // Exact alarms not permitted: try the inexact mode next.
      } catch (_) {
        return;
      }
    }
  }

  Future<void> _periodic({
    required int id,
    required String title,
    required String body,
    required int minutes,
    required AndroidNotificationDetails details,
  }) async {
    final nd = NotificationDetails(android: details);
    for (final mode in const [
      AndroidScheduleMode.inexactAllowWhileIdle,
      AndroidScheduleMode.exactAllowWhileIdle,
    ]) {
      try {
        await _plugin.periodicallyShowWithDuration(
          id: id,
          title: title,
          body: body,
          repeatDurationInterval: Duration(minutes: minutes),
          notificationDetails: nd,
          androidScheduleMode: mode,
          payload: 'home',
        );
        return;
      } catch (_) {
        // Try the next schedule mode.
      }
    }
  }
}
