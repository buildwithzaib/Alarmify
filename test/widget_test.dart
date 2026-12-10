import 'package:flutter_test/flutter_test.dart';
import 'package:smart_alarm_app/main.dart';
import 'package:smart_alarm_app/models/alarm.dart';

void main() {
  testWidgets('Alarmify home screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(MyApp(alarms: [Alarm(hour: 7, minute: 30)]));

    expect(find.text('Good Morning'), findsOneWidget);
  });
}
