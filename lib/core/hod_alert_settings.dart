import 'package:shared_preferences/shared_preferences.dart';

class HodAlertSettings {
  static const _kHour = 'hod_alert_hour';
  static const _kMinute = 'hod_alert_minute';

  /// Default 08:00
  static Future<(int hour, int minute)> getAlertTime() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt(_kHour) ?? 8;
    final minute = prefs.getInt(_kMinute) ?? 0;
    return (hour, minute);
  }

  static Future<void> setAlertTime(int hour, int minute) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kHour, hour);
    await prefs.setInt(_kMinute, minute);
  }
}
