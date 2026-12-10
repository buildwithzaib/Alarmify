import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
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

    await flutterLocalNotificationsPlugin.initialize(settings: settings);
  }

  NotificationDetails getNotificationDetails() {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails('alarm_channel', 'Alarm Notifications');
    return NotificationDetails(android: androidDetails);
  }

  Future<void> scheduleAlarm({
    required int id,
    required int hour,
    required int minute,
  }) async {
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

  Future<void> showNotification() async {
    await flutterLocalNotificationsPlugin.show(
      id: 0,
      title: 'Alarmify Test',
      body: 'Your notification is working!',
      notificationDetails: getNotificationDetails(),
    );
  }
}
