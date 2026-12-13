import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'l10n.dart';
import 'models.dart';

class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static bool? _permissionGranted;
  static bool _scheduleFailed = false;
  static final issue = ValueNotifier<String?>(null);

  static Future<void> checkPermissions() async {
    if (!_ready) return;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        _permissionGranted =
            await android.areNotificationsEnabled() ?? _permissionGranted;
      }
      if (ios != null) {
        _permissionGranted =
            (await ios.checkPermissions())?.isEnabled ?? _permissionGranted;
      }
    } catch (_) {
      /* older platforms and mocked channels */
    }
  }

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
      final android = await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      final ios = await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      _permissionGranted = android ?? ios;
      _scheduleFailed = false;
      _ready = true;
      await migrateIds(
        await SharedPreferences.getInstance(),
        () => _plugin.cancelAll(),
      );
    } catch (_) {
      _ready = false;
    }
  }

  static int _id(String id) => _stableId(id);

  @visibleForTesting
  static int stableId(String value) => _stableId(value);

  static const _idVersionKey = 'notification_ids_v2';

  /// Dopo il passaggio da String.hashCode a ID stabili, le notifiche già
  /// programmate non sarebbero più annullabili: si azzerano una sola volta e
  /// il chiamante le riprogramma. Restituisce true se la migrazione è partita.
  @visibleForTesting
  static Future<bool> migrateIds(
    SharedPreferences prefs,
    Future<void> Function() cancelAll,
  ) async {
    if (prefs.getBool(_idVersionKey) == true) return false;
    await cancelAll();
    await prefs.setBool(_idVersionKey, true);
    return true;
  }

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
      appointment ? l10n.msgBOggi(body) : l10n.msgBInScadenzaOggi(body),
      day,
    );
    await _one(
      '${id}_pre',
      title,
      appointment ? l10n.msgBDomani(body) : l10n.msgBScadeDomani(body),
      day.subtract(const Duration(days: 1)),
    );
    if (appointment) {
      await _one(
        '${id}_wk',
        title,
        l10n.msgBTra7Giorni(body),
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
    bool exactAlarm = false,
  }) async {
    if (!_ready) return;
    final at = exactTime ? day : DateTime(day.year, day.month, day.day, 9);
    if (at.isBefore(DateTime.now())) return;
    Future<void> scheduleWith(AndroidScheduleMode mode) =>
        _plugin.zonedSchedule(
          id: _stableId(id),
          payload: payload,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'reminders',
              l10n.msgPromemoria,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          androidScheduleMode: mode,
        );
    try {
      await scheduleWith(
        exactAlarm
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (error) {
      debugPrint('Notification scheduling failed: ${error.runtimeType}');
      if (exactAlarm) {
        try {
          await scheduleWith(AndroidScheduleMode.inexactAllowWhileIdle);
        } catch (fallbackError) {
          _scheduleFailed = true;
          debugPrint(
            'Notification fallback failed: ${fallbackError.runtimeType}',
          );
        }
      } else {
        _scheduleFailed = true;
      }
    }
  }

  static int _stableId(String value) {
    var hash = 0x811c9dc5;
    for (final c in value.codeUnits) {
      hash = ((hash ^ c) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static bool _askingExact = false;

  static Future<void> _requestExactOnce(List<Dog> dogs) async {
    if (_askingExact) return;
    _askingExact = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('therapy_exact_alarm_requested') == true) return;
      await prefs.setBool('therapy_exact_alarm_requested', true);
      final granted = await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestExactAlarmsPermission();
      if (granted == true) await refreshTherapies(dogs);
    } catch (error) {
      debugPrint('Exact alarm permission: ${error.runtimeType}');
    } finally {
      _askingExact = false;
    }
  }

  static Future<void> _therapyQueue = Future.value();

  /// Pianifica in ordine cronologico tutte le terapie, rispettando la capacità
  /// del dispositivo invece di saturarla con la prima terapia.
  static Future<void> refreshTherapies(List<Dog> dogs, {DateTime? now}) {
    final work = _therapyQueue.then((_) async {
      if (!_ready) return;
      try {
        // Remove the previous reminder on every refresh, including app resume.
        // Its slot is reserved again only if future therapy doses cannot all fit.
        await _plugin.cancel(id: _id(reopenKey));
        final pending = (await _plugin.pendingNotificationRequests())
            .where((n) => n.id != _id(reopenKey))
            .toList();
        final old = {
          for (final n in pending)
            if (n.payload?.startsWith('therapy:') == true) n.payload!: n,
        };
        final other = pending.length - old.length;
        final cap = defaultTargetPlatform == TargetPlatform.iOS ? 64 : 480;
        final available = (cap - other).clamp(0, cap);
        final current = now ?? DateTime.now();
        final upcoming = <({Entry e, Dog dog, DateTime at})>[
          for (final dog in dogs)
            for (final e in dog.entries)
              if (e.type == EntryType.therapy)
                for (final at in therapyOccurrences(
                  e,
                  current,
                  limit: available + 1,
                ))
                  (e: e, dog: dog, at: at),
        ]..sort((a, b) => a.at.compareTo(b.at));
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final exact =
            android != null &&
            (await android.canScheduleExactNotifications() ?? false);
        final overflow = upcoming.length > available;
        final therapySlots = overflow && available > 0
            ? available - 1
            : available;
        final covered = upcoming.take(therapySlots).toList();
        final desired = <String, ({String title, String body, DateTime at})>{};
        for (final item in covered) {
          final key =
              'therapy:${item.e.id}:${item.at.toUtc().toIso8601String()}:v2:${exact ? 'exact' : 'inexact'}';
          desired[key] = (
            title: l10n.msgNTerapia(item.dog.displayName),
            body: l10n.msgTDaSomministrareOggi(
              '${item.e.displayTitle}${item.e.dosage.isEmpty ? '' : ' · ${item.e.dosage}'}',
            ),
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
              previous.body == n.body) {
            continue;
          }
          await _one(
            item.key,
            n.title,
            n.body,
            n.at,
            exactTime: true,
            exactAlarm: exact,
            payload: item.key,
          );
        }
        if (overflow && available > 0) {
          // Do not displace existing non-therapy reminders. If only one slot
          // remains, the first omitted dose determines the warning deadline.
          final coverageEnds = covered.isEmpty
              ? upcoming.first.at
              : covered.last.at;
          await _one(
            reopenKey,
            'Muffin · BauBook',
            l10n.msgRiapriBauBookPerAggiornareIPromemoriaCosi,
            reopenAt(coverageEnds, current),
            exactTime: true,
            payload: reopenKey,
          );
        } else if (overflow && available == 0) {
          // No slot even for the safety notification: a real scheduling failure.
          _scheduleFailed = true;
        }
        if (android != null && !exact && upcoming.isNotEmpty) {
          unawaited(_requestExactOnce(dogs));
        }
        await checkPermissions();
        final hasReminder =
            upcoming.isNotEmpty ||
            dogs.any(
              (dog) => dog.entries.any(
                (e) =>
                    e.type != EntryType.therapy &&
                    e.nextDate != null &&
                    !e.nextDate!.isBefore(
                      DateTime(current.year, current.month, current.day),
                    ),
              ),
            );
        issue.value = !hasReminder
            ? null
            : _permissionGranted == false
            ? 'Notifiche disattivate: abilita le notifiche di BauBook nelle impostazioni del dispositivo.'
            : _scheduleFailed
            ? 'Non è stato possibile programmare tutti i promemoria. Riapri BauBook per riprovare.'
            : android != null && !exact && upcoming.isNotEmpty
            ? 'Per ricevere le terapie all\'ora esatta consenti "Sveglie e promemoria" a BauBook nelle impostazioni del dispositivo.'
            : null;
        _scheduleFailed = false;
      } catch (error) {
        issue.value = 'Non è stato possibile programmare tutti i promemoria. Riapri BauBook per riprovare.';
        debugPrint('Therapy notification refresh failed: ${error.runtimeType}');
      }
    });
    _therapyQueue = work;
    return work;
  }

  static const _maxDaily = 30;

  static const reopenKey = 'reopen_reminder';
  static const reopenLeadDays = 3;

  /// Three calendar days before the end of the scheduled coverage, at 09:00.
  /// If capacity is exhausted sooner, notify as soon as possible instead.
  @visibleForTesting
  static DateTime reopenAt(DateTime coverageEnds, DateTime now) {
    final at = DateTime(
      coverageEnds.year,
      coverageEnds.month,
      coverageEnds.day - reopenLeadDays,
      9,
    );
    return at.isAfter(now) ? at : now.add(const Duration(minutes: 1));
  }

  static Future<void> cancel(String id) async {
    if (!_ready) return;
    try {
      final ids = {
        _id(id),
        _id('${id}_pre'),
        _id('${id}_wk'),
        for (var i = 0; i < _maxDaily; i++) _id('${id}_t$i'),
      };
      for (final pending in await _plugin.pendingNotificationRequests()) {
        if (ids.contains(pending.id) ||
            pending.payload?.startsWith('therapy:$id:') == true) {
          await _plugin.cancel(id: pending.id);
        }
      }
    } catch (_) {}
  }
}
