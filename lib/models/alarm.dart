// we create the class with the name Alarm which store the variables of the name hour and minure because we need it in our alarm app
class Alarm {
  int hour;
  int minute;
  bool isEnabled;

  Alarm({required this.hour, required this.minute, this.isEnabled = true}); // this is the constructor mean it is a special type of function that automatically excute whenever the object created.

  void showAlarmTime() {
    print('$hour:$minute');
  }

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
}
