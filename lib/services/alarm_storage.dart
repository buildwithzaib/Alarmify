import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_alarm_app/models/alarm.dart';

import 'dart:convert';

class AlarmStorage {
  Future<void> saveAlarms(List<Alarm> alarms) async {
    final prefs = await SharedPreferences.getInstance();
    final alarmList = alarms.map((alarm) => alarm.toJson()).toList();
    final String jsonString = jsonEncode(alarmList);
    await prefs.setString('alarms', jsonString);
  }

  Future<List<Alarm>> loadAlarms() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString('alarms');
    debugPrint('Saved Alarms Data: $jsonString');
    if (jsonString == null) {
      return [];
    }
    final List<dynamic> decodedList = jsonDecode(jsonString);
    return decodedList
        .map((item) => Alarm.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
