import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'l10n.dart';
import 'models.dart';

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
    DateTime day, {
    bool exactTime = false,
    String? payload,
  }) async {
    if (!_ready) return;
    final at = exactTime ? day : DateTime(day.year, day.month, day.day, 9);
    if (at.isBefore(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: payload == null ? _id(id) : _stableId(id),
        payload: payload,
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

  static int _stableId(String value) {
    var hash = 0x811c9dc5;
    for (final c in value.codeUnits) {
      hash = ((hash ^ c) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static Future<void> _therapyQueue = Future.value();

  /// Pianifica in ordine cronologico tutte le terapie, rispettando la capacità
  /// del dispositivo invece di saturarla con la prima terapia.
  static Future<void> refreshTherapies(List<Dog> dogs) {
    final work = _therapyQueue.then((_) async {
      if (!_ready) return;
      try {
        final pending = await _plugin.pendingNotificationRequests();
        final old = {
          for (final n in pending)
            if (n.payload?.startsWith('therapy:') == true) n.payload!: n,
        };
        final other = pending.length - old.length;
        final cap = defaultTargetPlatform == TargetPlatform.iOS ? 64 : 480;
        final available = (cap - other).clamp(0, cap);
        final now = DateTime.now();
        final upcoming = <({Entry e, Dog dog, DateTime at})>[
          for (final dog in dogs)
            for (final e in dog.entries)
              if (e.type == EntryType.therapy)
                for (final at in therapyOccurrences(e, now, limit: available))
                  (e: e, dog: dog, at: at),
        ]..sort((a, b) => a.at.compareTo(b.at));
        final desired = <String, ({String title, String body, DateTime at})>{};
        for (final item in upcoming.take(available)) {
          final key =
              'therapy:${item.e.id}:${item.at.toUtc().toIso8601String()}';
          desired[key] = (
            title: trp('{n}: terapia', {'n': item.dog.name}),
            body: trp('{t} — da somministrare oggi', {
              't':
                  '${item.e.title}${item.e.dosage.isEmpty ? '' : ' · ${item.e.dosage}'}',
            }),
            at: item.at,
          );
        }
        for (final oldEntry in old.entries) {
          if (!desired.containsKey(oldEntry.key)) {
            await _plugin.cancel(id: oldEntry.value.id);
          }
        }
        for (final item in desired.entries) {
          final previous = old[item.key];
          final n = item.value;
          if (previous != null &&
              previous.title == n.title &&
              previous.body == n.body)
            continue;
          await _one(
            item.key,
            n.title,
            n.body,
            n.at,
            exactTime: true,
            payload: item.key,
          );
        }
      } catch (_) {}
    });
    _therapyQueue = work;
    return work;
  }

  static const _maxDaily = 30;

  static Future<void> cancel(String id) async {
    if (!_ready) return;
    try {
      for (final pending in await _plugin.pendingNotificationRequests()) {
        if (pending.payload?.startsWith('therapy:$id:') == true) {
          await _plugin.cancel(id: pending.id);
        }
      }
      await _plugin.cancel(id: _id(id));
      await _plugin.cancel(id: _id('${id}_pre'));
      await _plugin.cancel(id: _id('${id}_wk'));
      for (var i = 0; i < _maxDaily; i++) {
        await _plugin.cancel(id: _id('${id}_t$i'));
      }
    } catch (_) {}
  }
}
