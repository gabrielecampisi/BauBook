import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'l10n.dart';

class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static int _id(String id) => id.hashCode & 0x7fffffff;

  static Future<void> schedule(
    String id,
    String title,
    String body,
    DateTime day, {
    bool appointment = false,
  }) async {
    await _one(
      id,
      title,
      appointment
          ? trp('{b}: oggi', {'b': body})
          : trp('{b} in scadenza oggi', {'b': body}),
      day,
    );
    await _one(
      '${id}_pre',
      title,
      appointment
          ? trp('{b}: domani', {'b': body})
          : trp('{b} scade domani', {'b': body}),
      day.subtract(const Duration(days: 1)),
    );
    if (appointment) {
      await _one(
        '${id}_wk',
        title,
        trp('{b}: tra 7 giorni', {'b': body}),
        day.subtract(const Duration(days: 7)),
      );
    }
  }

  static Future<void> _one(
    String id,
    String title,
    String body,
    DateTime day,
  ) async {
    if (!_ready) return;
    final at = DateTime(day.year, day.month, day.day, 9);
    if (at.isBefore(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: _id(id),
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            tr('Promemoria'),
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {}
  }

  static Future<void> scheduleDaily(
    String id,
    String title,
    String body,
    DateTime from,
    DateTime? to,
  ) async {
    final now = DateTime.now();
    var day = DateTime(from.year, from.month, from.day);
    final today = DateTime(now.year, now.month, now.day);
    if (day.isBefore(today)) day = today;
    final last = to == null
        ? day.add(const Duration(days: 29))
        : DateTime(to.year, to.month, to.day);
    for (
      var i = 0;
      i < _maxDaily && !day.isAfter(last);
      i++, day = day.add(const Duration(days: 1))
    ) {
      await _one('${id}_t$i', title, body, day);
    }
  }

  static const _maxDaily = 30;

  static Future<void> cancel(String id) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _id(id));
      await _plugin.cancel(id: _id('${id}_pre'));
      await _plugin.cancel(id: _id('${id}_wk'));
      for (var i = 0; i < _maxDaily; i++) {
        await _plugin.cancel(id: _id('${id}_t$i'));
      }
    } catch (_) {}
  }
}
