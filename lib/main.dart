import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:smart_alarm_app/screens/setting_screen.dart';

import 'dart:math';

import 'services/alarm_storage.dart';
import 'models/alarm.dart';
import 'services/notification_service.dart';

import 'package:flutter/services.dart';

import 'alarm_ringing_screen.dart';

import 'dart:async';

List<int> generateNotificationIds(Set<int> usedIds) {
  final random = Random();
  final List<int> ids = [];

  while (ids.length < 8) {
    final id = random.nextInt(0x7FFFFFFE) + 1;

    if (!usedIds.contains(id)) {
      ids.add(id);
      usedIds.add(id);
    }
  }

  return ids;
}

int generateUniqueNotificationId(Set<int> usedIds) {
  final random = Random();

  while (true) {
    final id = random.nextInt(0x7FFFFFFE) + 1;

    if (usedIds.add(id)) {
      return id;
    }
  }
}

bool hasUniqueNotificationIds(List<Alarm> alarms) {
  final allIds = [
    for (final alarm in alarms) ...alarm.notificationIds,
    for (final alarm in alarms)
      if (alarm.snoozeNotificationId != null) alarm.snoozeNotificationId!,
  ];

  return allIds.toSet().length == allIds.length;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService().initialize();
  final alarmStorage = AlarmStorage();
  List<Alarm> alarms = await alarmStorage.loadAlarms();
  final notificationService = NotificationService();
  final launchDetails = await notificationService
      .flutterLocalNotificationsPlugin
      .getNotificationAppLaunchDetails();

  debugPrint(
    'App Launched By Notification: '
    '${launchDetails?.didNotificationLaunchApp}',
  );

  debugPrint(
    'Launch Notification ID: '
    '${launchDetails?.notificationResponse?.id}',
  );

  debugPrint(
    'Launch Notification Payload: '
    '${launchDetails?.notificationResponse?.payload}',
  );
  final Set<int> usedIds = {
    for (final alarm in alarms) ...alarm.notificationIds,
    for (final alarm in alarms)
      if (alarm.snoozeNotificationId != null) alarm.snoozeNotificationId!,
    for (final alarm in alarms) alarm.notificationId,
    for (final alarm in alarms)
      for (final day in alarm.repeatDays)
        notificationService.getRepeatNotificationId(alarm.notificationId, day),
  };

  bool idsUpdated = false;

  for (final alarm in alarms) {
    if (alarm.snoozeNotificationId == null) {
      alarm.snoozeNotificationId = generateUniqueNotificationId(usedIds);
      idsUpdated = true;
    }
    if (alarm.notificationIds.length != 8) {
      await notificationService.flutterLocalNotificationsPlugin.cancel(
        id: alarm.notificationId,
      );

      await notificationService.cancelRepeatingAlarm(
        id: alarm.notificationId,
        repeatDays: alarm.repeatDays,
      );

      alarm.notificationIds = generateNotificationIds(usedIds);
      idsUpdated = true;
    }
  }

  if (idsUpdated) {
    await alarmStorage.saveAlarms(alarms);
  }

  if (!hasUniqueNotificationIds(alarms)) {
    throw Exception('Duplicate notification IDs detected!');
  }

  for (var alarm in alarms) {
    if (alarm.isEnabled) {
      if (alarm.repeatDays.isEmpty) {
        await notificationService.scheduleAlarm(
          id: alarm.notificationIds[0],
          hour: alarm.hour,
          minute: alarm.minute,
        );
      } else {
        await notificationService.scheduleRepeatingAlarmWithIds(
          notificationIds: alarm.notificationIds,
          hour: alarm.hour,
          minute: alarm.minute,
          repeatDays: alarm.repeatDays,
        );
      }
    }
  }
  for (var alarm in alarms) {
    debugPrint(alarm.getAlarmTime());
  }
  debugPrint('Total Loaded Alarms: ${alarms.length}');
  runApp(
    MyApp(
      alarms: alarms,
      launchNotificationResponse: launchDetails?.notificationResponse,
    ),
  );
}

class MyApp extends StatefulWidget {
  final List<Alarm> alarms;

  final NotificationResponse? launchNotificationResponse;

  const MyApp({
    super.key,
    required this.alarms,
    this.launchNotificationResponse,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  int? activeAlarmNotificationId;
  bool get launchedFromAlarm => widget.launchNotificationResponse?.id != null;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static const MethodChannel alarmServiceChannel = MethodChannel(
    'alarmify/hardware_buttons',
  );

  @override
  void initState() {
    super.initState();

    NotificationService.onNotificationTap = handleNotificationTap;
    NotificationService.onSnoozeTap = handleSnoozeTap;
    NotificationService.onAlarmOpen = handleAlarmOpen;

    const hardwareButtonChannel = MethodChannel('alarmify/hardware_buttons');

    hardwareButtonChannel.setMethodCallHandler((call) async {
      if (call.method == 'volumeButtonPressed') {
        debugPrint('Hardware Volume Button Pressed!');
      }
    });

    // Handle notification that launched the app from a closed state.
    final response = widget.launchNotificationResponse;

    final notificationId =
        response?.id ?? int.tryParse(response?.payload ?? '');

    if (notificationId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;

        debugPrint('COLD START NOTIFICATION ID: $notificationId');

        if (response?.actionId == 'snooze') {
          await handleSnoozeTap(notificationId);
        } else if (response?.actionId == 'dismiss') {
          await handleNotificationTap(notificationId);
        } else {
          await handleAlarmOpen(notificationId);
        }
      });
    }
  }

  Future<void> startNativeAlarmService() async {
    final soundName = await AlarmStorage().loadAlarmSound();

    try {
      await alarmServiceChannel.invokeMethod('startAlarmService', {
        'soundName': soundName,
      });

      debugPrint('Native Alarm Service Started');
    } catch (e) {
      debugPrint('Error starting Alarm Service: $e');
    }
  }

  Future<void> stopNativeAlarmService() async {
    try {
      await alarmServiceChannel.invokeMethod('stopAlarmService');

      debugPrint('Native Alarm Service Stopped');
    } catch (e) {
      debugPrint('Error stopping Alarm Service: $e');
    }
  }

  //edit Alarm
  Future<void> editAlarm(BuildContext pageContext, int index) async {
    final alarm = widget.alarms[index];
    String editedLabel = alarm.label;
    String? newLabel = await showDialog<String>(
      context: pageContext,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Alarm Name'),
          content: TextFormField(
            initialValue: alarm.label,
            onChanged: (value) {
              editedLabel = value;
            },
            decoration: const InputDecoration(
              labelText: 'Alarm Name',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, editedLabel.trim());
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newLabel == null) return;
    if (!pageContext.mounted) return;
    TimeOfDay? pickedTime = await showTimePicker(
      context: pageContext,
      initialTime: TimeOfDay(hour: alarm.hour, minute: alarm.minute),
    );
    if (!mounted) return;
    if (pickedTime == null) {
      setState(() {
        alarm.label = newLabel.isEmpty ? 'Alarm' : newLabel;
      });

      await AlarmStorage().saveAlarms(widget.alarms);
      return;
    }
    final notificationService = NotificationService();

    if (alarm.snoozeNotificationId != null) {
      await notificationService.flutterLocalNotificationsPlugin.cancel(
        id: alarm.snoozeNotificationId!,
      );
    }

    if (alarm.repeatDays.isEmpty) {
      await notificationService.flutterLocalNotificationsPlugin.cancel(
        id: alarm.notificationIds[0],
      );
    } else {
      await notificationService.cancelRepeatingAlarmWithIds(
        notificationIds: alarm.notificationIds,
        repeatDays: alarm.repeatDays,
      );
    }
    setState(() {
      alarm.hour = pickedTime.hour;
      alarm.minute = pickedTime.minute;
      alarm.label = newLabel.isEmpty ? 'Alarm' : newLabel;
    });
    await AlarmStorage().saveAlarms(widget.alarms);
    debugPrint('EDITED ALARM: ${alarm.toJson()}');
    if (alarm.isEnabled) {
      if (alarm.repeatDays.isEmpty) {
        await notificationService.scheduleAlarm(
          id: alarm.notificationIds[0],
          hour: alarm.hour,
          minute: alarm.minute,
        );
      } else {
        await notificationService.scheduleRepeatingAlarmWithIds(
          notificationIds: alarm.notificationIds,
          hour: alarm.hour,
          minute: alarm.minute,
          repeatDays: alarm.repeatDays,
        );
      }
    }
  }

  Future<void> handleSnoozeTap(int notificationId) async {
    final index = widget.alarms.indexWhere(
      (alarm) =>
          alarm.notificationIds.contains(notificationId) ||
          alarm.snoozeNotificationId == notificationId,
    );

    if (index == -1) return;

    final alarm = widget.alarms[index];

    final snoozeId = alarm.snoozeNotificationId;
    debugPrint('SNOOZE HANDLER CALLED');
    debugPrint('SNOOZE ID: $snoozeId');

    if (snoozeId == null) return;
    final snoozeDuration = await AlarmStorage().loadSnoozeDuration();

    debugPrint('SELECTED SNOOZE DURATION: $snoozeDuration');

    final notificationService = NotificationService();

    await notificationService.scheduleSnooze(
      id: snoozeId,
      minutes: snoozeDuration,
    );
    debugPrint('SNOOZE SCHEDULED SUCCESSFULLY');
    await stopNativeAlarmService();

    debugPrint('Native alarm service stopped after snooze');
  }

  Future<void> handleAlarmOpen(int notificationId) async {
    debugPrint('handleAlarmOpen CALLED: $notificationId');
    final index = widget.alarms.indexWhere(
      (alarm) =>
          alarm.notificationIds.contains(notificationId) ||
          alarm.snoozeNotificationId == notificationId,
    );

    debugPrint('Alarm Index: $index');
    debugPrint('Active Alarm ID: $activeAlarmNotificationId');
    debugPrint('Received Notification ID: $notificationId');

    if (index == -1) {
      debugPrint('ERROR: Alarm not found!');
      return;
    }

    if (activeAlarmNotificationId == notificationId) {
      debugPrint('ERROR: Alarm screen already active!');
      return;
    }

    final alarm = widget.alarms[index];

    // Mark alarm active before starting asynchronous service.
    setState(() {
      activeAlarmNotificationId = notificationId;
    });

    // Start native foreground service for continuous alarm sound.
    await startNativeAlarmService();

    if (!mounted) return;

    // NavigatorState ko async operations se pehle save karna
    final navigator = navigatorKey.currentState;
    debugPrint('Opening AlarmRingingScreen...');
    if (navigator == null) {
      debugPrint('ERROR: Navigator is not ready!');
      return;
    }
    navigator
        .push(
          MaterialPageRoute(
            builder: (context) => AlarmRingingScreen(
              alarmLabel: alarm.label,

              onSnooze: () async {
                await handleSnoozeTap(notificationId);

                if (mounted) {
                  await alarmServiceChannel.invokeMethod('closeAlarmActivity');
                }
              },

              onDismiss: () async {
                await handleNotificationTap(notificationId);

                if (mounted) {
                  await alarmServiceChannel.invokeMethod('closeAlarmActivity');
                }
              },
            ),
          ),
        )
        .then((_) {
          if (mounted) {
            setState(() {
              activeAlarmNotificationId = null;
            });
          }
        });
  }

  Future<void> handleNotificationTap(int notificationId) async {
    final index = widget.alarms.indexWhere(
      (alarm) =>
          alarm.notificationIds.contains(notificationId) ||
          alarm.snoozeNotificationId == notificationId,
    );

    if (index == -1) return;

    final alarm = widget.alarms[index];

    setState(() {
      alarm.isEnabled = false;
    });

    await AlarmStorage().saveAlarms(widget.alarms);

    final notificationService = NotificationService();

    if (alarm.repeatDays.isNotEmpty) {
      await notificationService.cancelRepeatingAlarmWithIds(
        notificationIds: alarm.notificationIds,
        repeatDays: alarm.repeatDays,
      );
    } else {
      await notificationService.flutterLocalNotificationsPlugin.cancel(
        id: alarm.notificationIds[0],
      );
    }
    if (alarm.snoozeNotificationId != null) {
      await notificationService.flutterLocalNotificationsPlugin.cancel(
        id: alarm.snoozeNotificationId!,
      );
    }
    await stopNativeAlarmService();

    debugPrint('Native alarm service stopped after dismiss');
  }

  Future<void> rescheduleEnabledAlarms() async {
    final notificationService = NotificationService();

    for (final alarm in widget.alarms) {
      if (!alarm.isEnabled) continue;

      if (alarm.repeatDays.isEmpty) {
        await notificationService.scheduleAlarm(
          id: alarm.notificationIds[0],
          hour: alarm.hour,
          minute: alarm.minute,
        );
      } else {
        await notificationService.scheduleRepeatingAlarmWithIds(
          notificationIds: alarm.notificationIds,
          hour: alarm.hour,
          minute: alarm.minute,
          repeatDays: alarm.repeatDays,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,

      debugShowCheckedModeBanner: false,
      title: 'Smart Alarm',
      home: launchedFromAlarm
          ? const Scaffold(body: SizedBox.expand())
          : Builder(
              builder: (context) {
                return Scaffold(
                  appBar: AppBar(
                    backgroundColor: Colors.blueGrey.shade900,
                    foregroundColor: Colors.white,
                    title: const Text("Smart Alarm"),
                    centerTitle: false,
                    actions: [
                      IconButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => SettingsScreen(
                                onAlarmSoundChanged: rescheduleEnabledAlarms,
                              ),
                            ),
                          );
                        },
                        icon: Icon(Icons.settings),
                      ),
                    ],
                  ),
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Good Morning",
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            "Manage your Alarms",
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                          const SizedBox(height: 20),

                          const DigitalClock(),

                          const SizedBox(height: 25),
                          const Text(
                            'Your Alarms',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () async {
                              Alarm? newAlarm = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => AddAlarmScreen(),
                                ),
                              );

                              if (newAlarm != null) {
                                final notificationService =
                                    NotificationService();

                                final Set<int> usedIds = {
                                  for (final alarm in widget.alarms)
                                    ...alarm.notificationIds,
                                  for (final alarm in widget.alarms)
                                    alarm.notificationId,
                                  for (final alarm in widget.alarms)
                                    for (final day in alarm.repeatDays)
                                      notificationService
                                          .getRepeatNotificationId(
                                            alarm.notificationId,
                                            day,
                                          ),
                                  for (final alarm in widget.alarms)
                                    if (alarm.snoozeNotificationId != null)
                                      alarm.snoozeNotificationId!,
                                };

                                newAlarm.notificationIds =
                                    generateNotificationIds(usedIds);
                                newAlarm.snoozeNotificationId =
                                    generateUniqueNotificationId(usedIds);

                                setState(() {
                                  debugPrint(
                                    'Alarm Time: ${newAlarm.hour}:${newAlarm.minute}',
                                  );
                                  debugPrint(
                                    'Repeat Days: ${newAlarm.repeatDays}',
                                  );
                                  widget.alarms.add(newAlarm);
                                });
                                await AlarmStorage().saveAlarms(widget.alarms);
                                if (newAlarm.isEnabled) {
                                  if (newAlarm.repeatDays.isEmpty) {
                                    await NotificationService().scheduleAlarm(
                                      id: newAlarm.notificationIds[0],
                                      hour: newAlarm.hour,
                                      minute: newAlarm.minute,
                                    );
                                  } else {
                                    await NotificationService()
                                        .scheduleRepeatingAlarmWithIds(
                                          notificationIds:
                                              newAlarm.notificationIds,
                                          hour: newAlarm.hour,
                                          minute: newAlarm.minute,
                                          repeatDays: newAlarm.repeatDays,
                                        );
                                  }
                                }
                              }
                            },
                            icon: const Icon(Icons.add_alarm),
                            label: const Text('Add New Alarm'),
                          ),

                          const SizedBox(height: 15),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: widget.alarms.length,
                            itemBuilder: (context, index) {
                              return Container(
                                margin: EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.blueGrey.shade900,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.alarms[index].label,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          widget.alarms[index].getAlarmTime(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Switch(
                                      value: widget.alarms[index].isEnabled,
                                      onChanged: (value) async {
                                        setState(() {
                                          widget.alarms[index].isEnabled =
                                              value;
                                        });
                                        await AlarmStorage().saveAlarms(
                                          widget.alarms,
                                        );

                                        final alarm = widget.alarms[index];

                                        final notificationService =
                                            NotificationService();

                                        if (value) {
                                          if (alarm.repeatDays.isEmpty) {
                                            await notificationService
                                                .scheduleAlarm(
                                                  id: alarm.notificationIds[0],
                                                  hour: alarm.hour,
                                                  minute: alarm.minute,
                                                );
                                          } else {
                                            await notificationService
                                                .scheduleRepeatingAlarmWithIds(
                                                  notificationIds:
                                                      alarm.notificationIds,
                                                  hour: alarm.hour,
                                                  minute: alarm.minute,
                                                  repeatDays: alarm.repeatDays,
                                                );
                                          }
                                        } else {
                                          if (alarm.repeatDays.isEmpty) {
                                            await notificationService
                                                .flutterLocalNotificationsPlugin
                                                .cancel(
                                                  id: alarm.notificationIds[0],
                                                );
                                          } else {
                                            await notificationService
                                                .cancelRepeatingAlarmWithIds(
                                                  notificationIds:
                                                      alarm.notificationIds,
                                                  repeatDays: alarm.repeatDays,
                                                );
                                          }
                                          if (alarm.snoozeNotificationId !=
                                              null) {
                                            await notificationService
                                                .flutterLocalNotificationsPlugin
                                                .cancel(
                                                  id: alarm
                                                      .snoozeNotificationId!,
                                                );
                                          }
                                        }
                                      },
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (value) async {
                                        if (value == 'edit') {
                                          debugPrint('Edit button clicked!');
                                          await editAlarm(context, index);
                                        } else if (value == 'delete') {
                                          final alarm = widget.alarms[index];

                                          for (final id
                                              in alarm.notificationIds) {
                                            await NotificationService()
                                                .flutterLocalNotificationsPlugin
                                                .cancel(id: id);
                                          }
                                          if (alarm.snoozeNotificationId !=
                                              null) {
                                            await NotificationService()
                                                .flutterLocalNotificationsPlugin
                                                .cancel(
                                                  id: alarm
                                                      .snoozeNotificationId!,
                                                );
                                          }

                                          setState(() {
                                            widget.alarms.removeAt(index);
                                          });
                                          await AlarmStorage().saveAlarms(
                                            widget.alarms,
                                          );
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [Text('Edit Alarm')],
                                          ),
                                        ),
                                        const PopupMenuItem(
                                          value: "delete",
                                          child: Row(
                                            children: [Text('Delete Alarm')],
                                          ),
                                        ),
                                      ],
                                      icon: const Icon(
                                        Icons.more_vert,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              //
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class AddAlarmScreen extends StatefulWidget {
  const AddAlarmScreen({super.key});

  @override
  State<AddAlarmScreen> createState() => _AddAlarmScreenState();
}

class _AddAlarmScreenState extends State<AddAlarmScreen> {
  TimeOfDay? selectedTime;
  final TextEditingController labelController = TextEditingController();
  List<int> selectedDays = [];
  final List<String> dayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  void toggleDay(int day) {
    setState(() {
      if (selectedDays.contains(day)) {
        selectedDays.remove(day);
      } else {
        selectedDays.add(day);
      }
    });
  }

  @override
  void dispose() {
    labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add New Alarm')),
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TextField(
                    controller: labelController,
                    decoration: const InputDecoration(
                      labelText: 'Alarm Name',
                      hintText: 'e.g. Wake Up, Office, Gym',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.label),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  selectedTime == null
                      ? "No time selected"
                      : selectedTime!.format(context),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Repeat',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                Wrap(
                  spacing: 8,
                  children: List.generate(dayNames.length, (index) {
                    final day = index + 1;

                    return ChoiceChip(
                      label: Text(dayNames[index]),
                      selected: selectedDays.contains(day),
                      onSelected: (selected) {
                        toggleDay(day);
                      },
                    );
                  }),
                ),

                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    TimeOfDay? pickedTime = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.now(),
                    );

                    if (pickedTime != null) {
                      setState(() {
                        selectedTime = pickedTime;
                      });
                    }
                  },
                  child: const Text("Select Alarm Time"),
                ),
                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () {
                    if (selectedTime != null) {
                      Alarm newAlarm = Alarm(
                        hour: selectedTime!.hour,
                        minute: selectedTime!.minute,
                        label: labelController.text.trim().isEmpty
                            ? "Alarm"
                            : labelController.text.trim(),
                        repeatDays: selectedDays,
                      );

                      Navigator.pop(context, newAlarm);
                    }
                  },
                  child: const Text("Save Alarm"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Digital clock code.
class DigitalClock extends StatefulWidget {
  const DigitalClock({super.key});

  @override
  State<DigitalClock> createState() => _DigitalClockState();
}

class _DigitalClockState extends State<DigitalClock> {
  String currentTime = "";
  String currentDate = "";
  String currentDay = "";
  late Timer timer;

  List<String> days = [
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday",
    "Saturday",
    "Sunday",
  ];

  void updateTime() {
    DateTime now = DateTime.now();

    int hour = now.hour;
    String period = 'AM';
    if (hour >= 12) {
      period = 'PM';
    }
    if (hour > 12) {
      hour = hour - 12;
    }
    if (hour == 0) {
      hour = 12;
    }
    setState(() {
      currentDate = '${now.day}/${now.month}/${now.year}';
      currentTime =
          "${hour.toString().padLeft(2, "0")}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, "0")} $period";
      currentDay = days[now.weekday - 1];
    });
  }

  @override
  void initState() {
    // TODO: implement initState

    super.initState();
    updateTime();
    timer = Timer.periodic(Duration(seconds: 1), (timer) {
      updateTime();
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 170,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade900,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            currentTime,
            style: const TextStyle(
              fontSize: 40,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),

          Text(
            currentDay,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            currentDate,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
