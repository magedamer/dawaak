import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/db/store.dart';
import 'schedule.dart';

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  /// Payload of a tapped reminder: "reminderId|scheduledIso".
  final tapped = ValueNotifier<String?>(null);
  Future<void>? _ready;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('medication', 'تذكير الأدوية',
        channelDescription: 'مواعيد أدويتك', importance: Importance.max, priority: Priority.high, icon: 'ic_stat_dawaak'),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init() => _ready ??= _init();

  Future<void> _init() async {
    tzdata.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    try {
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_dawaak')),
      onDidReceiveNotificationResponse: (r) => tapped.value = r.payload,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) tapped.value = launch!.notificationResponse?.payload;
  }

  /// Asked only when the user creates a reminder or taps the setting.
  Future<bool> requestPermissions() async {
    await init();
    final allowed = await _android?.requestNotificationsPermission() ?? false;
    if (allowed && !(await _android?.canScheduleExactNotifications() ?? false)) {
      await _android?.requestExactAlarmsPermission();
    }
    return allowed;
  }

  Future<bool> enabled() async {
    await init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  Future<void> _pending = Future.value();

  /// Rebuilds every pending alarm from the database. Calls are serialized.
  Future<void> sync(Store store) => _pending = _pending.catchError((_) {}).then((_) => _sync(store));

  Future<void> _sync(Store store) async {
    await init();
    await _plugin.cancelAllPendingNotifications();
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    final mode = exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = DateTime.now();
    var count = 0;
    var failed = 0;

    Future<void> schedule(int id, DateTime at, String title, String payload, [DateTimeComponents? repeat]) async {
      if (count >= 400) return; // Android allows 500 alarms per app.
      count++;
      try {
        await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute),
        notificationDetails: _details,
        androidScheduleMode: mode,
        title: title,
        body: 'افتح دواك لتسجيل الجرعة',
        payload: payload,
        matchDateTimeComponents: repeat,
      );
      } catch (e) {
        // One bad alarm must not leave all the others cancelled.
        failed++;
        debugPrint('could not schedule $id: $e');
      }
    }

    final rows = store.query('''SELECT r.*, m.name, m.start_date, m.end_date FROM medication_reminders r
        JOIN user_medications m ON m.id = r.medication_id WHERE r.enabled = 1 AND m.status = 'active' ''');
    for (final row in rows) {
      final reminder = Reminder.fromRecord(row);
      final title = 'موعد ${row['name']}';
      final base = reminder.id * 1000;
      if (reminder.repeatsForever(now)) {
        // One repeating alarm per time (daily) or per weekday and time (weekly).
        final slots = reminder.next(now, limit: reminder.times.length * (reminder.kind == 'weekly' ? reminder.weekdays.length : 1));
        for (var i = 0; i < slots.length; i++) {
          await schedule(base + i, slots[i], title, '${reminder.id}|',
              reminder.kind == 'weekly' ? DateTimeComponents.dayOfWeekAndTime : DateTimeComponents.time);
        }
      } else {
        final slots = reminder.next(now, limit: 30, horizonDays: 400);
        for (var i = 0; i < slots.length; i++) {
          await schedule(base + i, slots[i], title, '${reminder.id}|${slots[i].toIso8601String()}');
        }
        // Covers both limits: 30 alarms and the 400-day horizon.
        final more = slots.isNotEmpty && reminder.next(slots.last, limit: 1, horizonDays: 400).isNotEmpty;
        if (more) {
          await schedule(base + 999, slots.last.add(const Duration(minutes: 1)),
              'افتح دواك لتجديد تذكيرات ${row['name']}', '${reminder.id}|');
        }
      }
    }

    final snoozes = store.query('''SELECT h.reminder_id, h.at, m.name FROM medication_history h
        JOIN user_medications m ON m.id = h.medication_id WHERE h.action = 'snoozed' ''');
    for (final s in snoozes) {
      final at = DateTime.parse(s['at'] as String).add(const Duration(minutes: 10));
      final id = s['reminder_id'] as int?;
      if (id != null && at.isAfter(now.add(const Duration(minutes: 1)))) {
        await schedule(900000000 + id, at, 'تذكير مؤجل: ${s['name']}', '$id|');
      }
    }
    if (failed > 0) throw StateError('$failed');
  }
}
