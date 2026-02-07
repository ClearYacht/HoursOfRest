// lib/core/notification_service.dart

import 'dart:convert';
import 'dart:math';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // You can route/tap-handle later if you want.
        // Keep empty for now to avoid breaking existing flows.
      },
    );

    // ✅ iOS: request permissions once at startup
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await ios?.requestPermissions(alert: true, badge: true, sound: true);

    _initialized = true;
  }

  // ------------------------------------------------------------
  // ID helper (stable, deterministic)
  // ------------------------------------------------------------
  int idFromKey(String key) {
    // Deterministic 31-bit positive int.
    // Avoids collisions reasonably well for small apps.
    final bytes = utf8.encode(key);
    int hash = 0;
    for (final b in bytes) {
      hash = ((hash * 31) + b) & 0x7fffffff;
    }
    // Never return 0 just in case.
    return max(1, hash);
  }

  // ------------------------------------------------------------
  // Cancel helpers
  // ------------------------------------------------------------
  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
  }

  /// Alias used throughout your modules.
  Future<void> cancelById(int id) => cancel(id);

  // ------------------------------------------------------------
  // Schedule helpers
  // ------------------------------------------------------------

  /// Matches WatchPlannerRepo usage:
  /// scheduleAt(id, whenLocal, channelId, channelName, channelDescription, title, body)
  Future<void> scheduleAt({
    required int id,
    required DateTime whenLocal,
    required String channelId,
    required String channelName,
    required String channelDescription,
    required String title,
    required String body,
  }) async {
    await init();

    final tzWhen = tz.TZDateTime.from(whenLocal, tz.local);

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tzWhen,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  /// Used by sign-in/out + watch planner “notify now-ish”.
  Future<void> scheduleInMinutes({
    required int id,
    required int minutes,
    required String title,
    required String body,
    String channelId = "general",
    String channelName = "General",
    String channelDescription = "General notifications",
  }) async {
    final when = DateTime.now().add(Duration(minutes: minutes));
    await scheduleAt(
      id: id,
      whenLocal: when,
      channelId: channelId,
      channelName: channelName,
      channelDescription: channelDescription,
      title: title,
      body: body,
    );
  }

  /// Used by your HOD alert tile on DashboardScreen.
  /// Schedules a DAILY notification at hour:minute local time.
  Future<void> scheduleDailyHodAlert({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    await init();

    final now = tz.TZDateTime.now(tz.local);
    var first = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (first.isBefore(now)) {
      first = first.add(const Duration(days: 1));
    }

    const channelId = "hod_alerts";
    const channelName = "HOD alerts";
    const channelDescription = "Daily alerts for Heads of Department";

    final details = const NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      idFromKey("daily_hod_alert"),
      title,
      body,
      first,
      details,

      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Fire a notification immediately (best-effort).
  Future<void> notifyNow({
    required int id,
    required String title,
    required String body,
    String channelId = "planner_reviews",
    String channelName = "Planner reviews",
    String channelDescription = "Planner approvals/rejections",
  }) async {
    // scheduleInMinutes(0) works reliably across platforms as “now-ish”
    await scheduleInMinutes(
      id: id,
      minutes: 0,
      title: title,
      body: body,
      channelId: channelId,
      channelName: channelName,
      channelDescription: channelDescription,
    );
  }
}
