import 'package:flutter/material.dart';

import '../services/alarm_storage.dart';

class SettingsScreen extends StatefulWidget {
  final Future<void> Function() onAlarmSoundChanged;

  const SettingsScreen({super.key, required this.onAlarmSoundChanged});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int selectedSnoozeDuration = 5;
  String selectedAlarmSound = 'default_alarm';
  @override
  void initState() {
    super.initState();
    loadSavedDuration();
    loadSavedAlarmSound();
  }

  Future<void> loadSavedDuration() async {
    final duration = await AlarmStorage().loadSnoozeDuration();

    if (!mounted) return;

    setState(() {
      selectedSnoozeDuration = duration;
    });
  }

  Future<void> loadSavedAlarmSound() async {
    final soundName = await AlarmStorage().loadAlarmSound();

    if (!mounted) return;

    setState(() {
      selectedAlarmSound = soundName;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.blueGrey,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Alarm Settings',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            const Text(
              'Snooze Duration',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            DropdownButton<int>(
              value: selectedSnoozeDuration,
              isExpanded: true,
              items: [5, 10, 15].map((minutes) {
                return DropdownMenuItem<int>(
                  value: minutes,
                  child: Text('$minutes Minutes'),
                );
              }).toList(),
              onChanged: (value) async {
                if (value != null) {
                  setState(() {
                    selectedSnoozeDuration = value;
                  });

                  await AlarmStorage().saveSnoozeDuration(value);
                }
              },
            ),

            const SizedBox(height: 25),

            const Text(
              'Alarm Sound',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 12),

            DropdownButton<String>(
              value: selectedAlarmSound,
              isExpanded: true,
              items: const [
                DropdownMenuItem(
                  value: 'default_alarm',
                  child: Text('Default Alarm'),
                ),
                DropdownMenuItem(
                  value: 'classic_alarm',
                  child: Text('Classic Alarm'),
                ),
                DropdownMenuItem(
                  value: 'digital_alarm',
                  child: Text('Digital Alarm'),
                ),
              ],
              onChanged: (value) async {
                if (value != null) {
                  setState(() {
                    selectedAlarmSound = value;
                  });

                  await AlarmStorage().saveAlarmSound(value);
                  await widget.onAlarmSoundChanged();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
