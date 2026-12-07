
// Hug - Daily Check-in Reminder Service

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class CheckInReminderService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const int notificationId = 1002;
  static const String payloadPrefix = 'daily_checkin:';

  static const String _channelId = 'hug_daily_checkin';
  static const String _channelName = 'Daily Check-in Reminders';

  static const List<Map<String, String>> _messages = [
    {
      'title': "Let's check in! 💗",
      'body': "How's your day going so far?",
    },
    {
      'title': 'Hey, how are you?',
      'body': 'How have you been feeling lately?',
    },
    {
      'title': 'A little moment for yourself 🌷',
      'body': 'How are you feeling right now?',
    },
    {
      'title': 'Checking in on you 💗',
      'body': "What's on your mind today?",
    },
    {
      'title': 'Time for a little check-in!',
      'body': "How's everything going?",
    },
    {
      'title': 'A little HUG for you 🫂',
      'body': 'How are you doing today?',
    },
  ];

  static bool _initialized = false;

  // Initialize timezone data.
  static void init() {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    _initialized = true;
  }

  static Future<bool> requestPermission() async {
    final android = _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (android == null) return false;

    final enabled = await android.areNotificationsEnabled();

    if (enabled == true) return true;

    final granted =
        await android.requestNotificationsPermission();

    return granted == true;
  }  

  // Schedule a reminder after a successful Daily Check-in.
  static Future<void> scheduleReminder({
    required String studentId,
    required DateTime checkInTime,
    required Duration cooldown,
  }) async {
    init();

    final auth = Supabase.instance.client.auth;

    if (auth.currentUser?.id != studentId) return;
    final bool permissionGranted = await requestPermission();
    if (!permissionGranted) return;    
    if (auth.currentUser?.id != studentId) return;

    final DateTime reminderTime =
        checkInTime.toUtc().add(cooldown);

    if (!reminderTime.isAfter(DateTime.now().toUtc())) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    final String messageKey =
        'hug_daily_checkin_message_index_$studentId';

    final int index =
        (prefs.getInt(messageKey) ?? 0) % _messages.length;

    final message = _messages[index];

    if (auth.currentUser?.id != studentId) return;

    // Remove the previous reminder to prevent duplicates.
    await cancelReminder();

    if (auth.currentUser?.id != studentId) return;

    await _notifications.zonedSchedule(
      notificationId,
      message['title']!,
      message['body']!,
      tz.TZDateTime.from(reminderTime, tz.UTC),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription:
              'Gentle reminders when Daily Check-in becomes available.',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
      ),
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      payload: '$payloadPrefix$studentId',
    );

    if (auth.currentUser?.id != studentId) {
      await cancelReminder();
      return;
    }

    // Rotate the message for the next reminder.
    await prefs.setInt(
      messageKey,
      (index + 1) % _messages.length,
    );

    await prefs.setString(
      'hug_reminder_title_$studentId',
      message['title']!,
    );

    await prefs.setString(
      'hug_reminder_body_$studentId',
      message['body']!,
    );

    await prefs.setString(
      'hug_reminder_time_$studentId',
      reminderTime.toIso8601String(),
    );
  }

  // Cancel only the Daily Check-in reminder.
  static Future<void> cancelReminder() async {
    await _notifications.cancel(notificationId);
  }

  // Cancel the reminder and clear its saved record on logout.
  static Future<void> clearOnLogout(String? studentId) async {
    await cancelReminder();

    if (studentId == null) return;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('hug_reminder_title_$studentId');
    await prefs.remove('hug_reminder_body_$studentId');
    await prefs.remove('hug_reminder_time_$studentId');
  }

  // Identify a Daily Check-in notification.
  static bool isReminderPayload(String? payload) {
    return payload != null &&
        payload.startsWith(payloadPrefix);
  }

  // Verify that the notification belongs to the current user.
  static bool belongsToCurrentUser(String? payload) {
    if (!isReminderPayload(payload)) return false;

    final studentId =
        payload!.substring(payloadPrefix.length);

    return Supabase.instance.client.auth.currentUser?.id ==
        studentId;
  }
}
