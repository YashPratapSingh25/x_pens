import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _reminderId = 1001;
  static const String _prefKey = 'statement_reminder_day'; // 1=Mon … 7=Sun (ISO)

  // ── Initialise once at app start ──────────────────────────────────────────

  static Future<void> initialize() async {
    tz.initializeTimeZones();

    // Attempt to set local timezone. Default to UTC on failure.
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);

    // Re-schedule reminder if one was previously saved
    final prefs = await SharedPreferences.getInstance();
    final savedDay = prefs.getInt(_prefKey);
    if (savedDay != null) {
      await scheduleWeeklyReminder(savedDay);
    }
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// [dayOfWeek]: 1 = Monday … 7 = Sunday (ISO weekday)
  static Future<void> scheduleWeeklyReminder(int dayOfWeek) async {
    await _plugin.cancel(_reminderId);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, dayOfWeek);

    final scheduledDate = _nextWeekday(dayOfWeek, const TimeOfDay(hour: 9, minute: 0));

    const androidDetails = AndroidNotificationDetails(
      'statement_reminder',
      'Statement Upload Reminder',
      channelDescription: 'Weekly reminder to upload your bank statement.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );

    await _plugin.zonedSchedule(
      _reminderId,
      '📄 Upload Your Bank Statement',
      "Don't forget to import this week's statement to keep your expenses up to date.",
      scheduledDate,
      const NotificationDetails(android: androidDetails),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  static Future<void> cancelReminder() async {
    await _plugin.cancel(_reminderId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
  }

  static Future<int?> getSavedReminderDay() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_prefKey);
  }

  // ── Helper ────────────────────────────────────────────────────────────────

  static tz.TZDateTime _nextWeekday(int isoWeekday, TimeOfDay time) {
    var now = tz.TZDateTime.now(tz.local);
    var candidate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );

    // Advance until we hit the right weekday (and the time is in the future)
    while (candidate.weekday != isoWeekday || candidate.isBefore(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }
}

// Helper class so the service doesn't depend on material
class TimeOfDay {
  final int hour;
  final int minute;
  const TimeOfDay({required this.hour, required this.minute});
}
