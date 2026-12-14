import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static Function(int)? onNotificationTap;
  static Function(int)? onSnoozeTap;
  FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    // Initialize timezone database
    tz.initializeTimeZones();

    // Get phone's current timezone
    final currentTimeZone = await FlutterTimezone.getLocalTimezone();

    // Set device timezone as local timezone
    tz.setLocalLocation(tz.getLocation(currentTimeZone.identifier));

    // Initialize notifications
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
    );

    await flutterLocalNotificationsPlugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint("Notification Action: ${response.actionId}");
        debugPrint("Notification ID: ${response.id}");

        if (response.id == null) return;

        if (response.actionId == 'snooze') {
          onSnoozeTap?.call(response.id!);
        } else {
          onNotificationTap?.call(response.id!);
        }
      },
    );
  }

  int getRepeatNotificationId(int alarmId, int day) {
    return alarmId + day;
  }

  NotificationDetails getNotificationDetails() {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'alarm_channel',
          'Alarm Notifications',
          actions: [
            AndroidNotificationAction(
              'snooze',
              'Snooze',
              showsUserInterface: true,
            ),
          ],
        );

    return NotificationDetails(android: androidDetails);
  }

  Future<void> scheduleAlarm({
    required int id,
    required int hour,
    required int minute,
  }) async {
    if (id <= 0) {
      throw ArgumentError('Notification ID must be positive.');
    }
    final now = tz.TZDateTime.now(tz.local);

    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: id,
      title: 'Alarmify',
      body: 'Your alarm is ringing!',
      scheduledDate: scheduledDate,
      notificationDetails: getNotificationDetails(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  Future<void> scheduleRepeatingAlarm({
    required int id,
    required int hour,
    required int minute,
    required List<int> repeatDays,
  }) async {
    final now = tz.TZDateTime.now(tz.local);

    for (final day in repeatDays) {
      int daysUntilAlarm = (day - now.weekday + 7) % 7;

      var scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + daysUntilAlarm,
        hour,
        minute,
      );

      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 7));
      }

      await flutterLocalNotificationsPlugin.zonedSchedule(
        id: getRepeatNotificationId(id, day),
        title: 'Alarmify',
        body: 'Your repeating alarm is ringing!',
        scheduledDate: scheduledDate,
        notificationDetails: getNotificationDetails(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  Future<void> scheduleRepeatingAlarmWithIds({
    required List<int> notificationIds,
    required int hour,
    required int minute,
    required List<int> repeatDays,
  }) async {
    if (notificationIds.length != 8) {
      throw ArgumentError('Exactly 8 notification IDs are required.');
    }

    if (repeatDays.any((day) => day < 1 || day > 7)) {
      throw ArgumentError('Repeat days must be between 1 and 7.');
    }
    if (repeatDays.toSet().length != repeatDays.length) {
      throw ArgumentError('Duplicate repeat days are not allowed.');
    }
    if (notificationIds.any((id) => id <= 0)) {
      throw ArgumentError('All notification IDs must be positive.');
    }
    if (notificationIds.toSet().length != notificationIds.length) {
      throw ArgumentError('Duplicate notification IDs are not allowed.');
    }

    final now = tz.TZDateTime.now(tz.local);

    for (final day in repeatDays) {
      int daysUntilAlarm = (day - now.weekday + 7) % 7;

      var scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + daysUntilAlarm,
        hour,
        minute,
      );

      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 7));
      }

      await flutterLocalNotificationsPlugin.zonedSchedule(
        id: notificationIds[day],
        title: 'Alarmify',
        body: 'Your repeating alarm is ringing!',
        scheduledDate: scheduledDate,
        notificationDetails: getNotificationDetails(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  Future<void> cancelRepeatingAlarm({
    required int id,
    required List<int> repeatDays,
  }) async {
    for (final day in repeatDays) {
      await flutterLocalNotificationsPlugin.cancel(
        id: getRepeatNotificationId(id, day),
      );
    }
  }

  Future<void> cancelRepeatingAlarmWithIds({
    required List<int> notificationIds,
    required List<int> repeatDays,
  }) async {
    for (final day in repeatDays) {
      await flutterLocalNotificationsPlugin.cancel(id: notificationIds[day]);
    }
  }

  Future<void> scheduleSnooze({required int id}) async {
    final snoozeTime = tz.TZDateTime.now(tz.local)
        .add(const Duration(minutes: 5));

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: id,
      title: 'Alarmify',
      body: 'Your snoozed alarm is ringing!',
      scheduledDate: snoozeTime,
      notificationDetails: getNotificationDetails(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
    debugPrint('SNOOZE TIME: $snoozeTime');
    final pending = await flutterLocalNotificationsPlugin
        .pendingNotificationRequests();

    debugPrint('PENDING NOTIFICATIONS: $pending');
  }

  Future<void> showNotification() async {
    await flutterLocalNotificationsPlugin.show(
      id: 0,
      title: 'Alarmify Test',
      body: 'Your notification is working!',
      notificationDetails: getNotificationDetails(),
    );
  }
}
