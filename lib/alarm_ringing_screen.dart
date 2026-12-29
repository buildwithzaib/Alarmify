import 'package:flutter/material.dart';

class AlarmRingingScreen extends StatefulWidget {
  final String alarmLabel;
  final VoidCallback onSnooze;
  final VoidCallback onDismiss;

  const AlarmRingingScreen({
    super.key,
    required this.alarmLabel,
    required this.onSnooze,
    required this.onDismiss,
  });

  @override
  State<AlarmRingingScreen> createState() => _AlarmRingingScreenState();
}

class _AlarmRingingScreenState extends State<AlarmRingingScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.alarm, size: 90, color: Colors.white),

              const SizedBox(height: 30),

              const Text(
                'ALARM',
                style: TextStyle(
                  fontSize: 32,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              Text(
                widget.alarmLabel,
                style: const TextStyle(fontSize: 22, color: Colors.white70),
              ),

              const SizedBox(height: 60),

              ElevatedButton(
                onPressed: widget.onSnooze,
                child: const Text('SNOOZE'),
              ),

              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: widget.onDismiss,
                child: const Text('DISMISS'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
