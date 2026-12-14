// we create the class with the name Alarm which store the variables of the name hour and minute because we need it in our alarm app
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

class Alarm {
  String id;
  String label;
  int hour;
  int minute;
  bool isEnabled;
  List<int> repeatDays;

  Alarm({
    String? id,

    required this.hour,
    required this.minute,
    this.label = 'Alarm',
    this.isEnabled = true,
    this.repeatDays = const [],
    this.notificationIds = const [],
    this.snoozeNotificationId,
  }) : id = id ?? const Uuid().v4(); // this is the constructor mean it is a special type of function that automatically excute whenever the object created.

  void showAlarmTime() {
    debugPrint('$hour:$minute');
  }

  int get notificationId {
    final shortId = id.replaceAll('-', '').substring(0, 8);
    return int.parse(shortId, radix: 16) & 0x7FFFFFFF;
  }

  List<int> notificationIds;
  int? snoozeNotificationId;

  String getAlarmTime() {
    String period = hour >= 12 ? 'PM' : "AM"; // it will shoe if hour is greater or equal to 12 then show AM otherwise show PM
    int displayHour = hour % 12; // conversion of 24 hours to 12 hours
    if (displayHour == 0) {
      //it will show the midnight 12 and the noon 12
      displayHour = 12;
    }

    String formattedHour = displayHour.toString().padLeft(2, "0");
    String formattedMinute = minute.toString().padLeft(2, "0");

    return '$formattedHour:$formattedMinute $period';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'hour': hour,
      'minute': minute,
      'isEnabled': isEnabled,
      'repeatDays': repeatDays,
      'notificationIds': notificationIds,
      'snoozeNotificationId': snoozeNotificationId,
    };
  }

  factory Alarm.fromJson(Map<String, dynamic> json) {
    return Alarm(
      id: json['id'] as String,
      label: json['label'] as String? ?? 'Alarm',
      hour: json["hour"] as int,
      minute: json['minute'] as int,
      isEnabled: json['isEnabled'] as bool? ?? true,
      repeatDays:
          (json['repeatDays'] as List<dynamic>?)
              ?.map((day) => day as int)
              .toList() ??
          [],
      notificationIds:
          (json['notificationIds'] as List<dynamic>?)
              ?.map((id) => id as int)
              .toList() ??
          [],
      snoozeNotificationId: json['snoozeNotificationId'] as int?,
    );
  }
}
