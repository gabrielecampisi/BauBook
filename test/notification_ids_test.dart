import 'package:baubook/models.dart';
import 'package:baubook/notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('gli ID delle notifiche sono stabili e positivi', () {
    expect(Notifications.stableId('abc'), Notifications.stableId('abc'));
    expect(Notifications.stableId('abc'), isNot(Notifications.stableId('abd')));
    expect(
      Notifications.stableId('abc_pre'),
      isNot(Notifications.stableId('abc')),
    );
    expect(Notifications.stableId('abc'), 0x1A47E90B & 0x7fffffff);
    expect(Notifications.stableId('x' * 50), greaterThanOrEqualTo(0));
  });

  test('la migrazione degli ID annulla le notifiche una sola volta', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var cancels = 0;
    Future<void> cancel() async => cancels++;
    expect(await Notifications.migrateIds(prefs, cancel), isTrue);
    expect(await Notifications.migrateIds(prefs, cancel), isFalse);
    expect(cancels, 1);
  });

  group('notifica di sicurezza "riapri l\'app"', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    late List<Map<dynamic, dynamic>> scheduled;
    late List<int> cancelled;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      scheduled = [];
      cancelled = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'initialize':
              case 'requestNotificationsPermission':
              case 'canScheduleExactNotifications':
                return true;
              case 'pendingNotificationRequests':
                return [];
              case 'cancelAll':
                return null;
              case 'cancel':
                cancelled.add((call.arguments as Map)['id'] as int);
                return null;
              case 'zonedSchedule':
                scheduled.add(
                  Map<dynamic, dynamic>.from(call.arguments as Map),
                );
                return null;
              default:
                throw MissingPluginException(call.method);
            }
          });
      await Notifications.init();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    Dog dogWith(Entry e) => Dog(
      id: 'd',
      name: 'Luna',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
    )..entries.add(e);

    test('con promemoria attivi viene programmata dopo 21 giorni', () async {
      final now = DateTime.now();
      final dog = dogWith(
        Entry(
          id: 'v',
          type: EntryType.vaccine,
          date: DateTime(2026),
          nextDate: now.add(const Duration(days: 5)),
        ),
      );
      await Notifications.syncReopenReminder([dog], now: now);
      final id = Notifications.stableId(Notifications.reopenKey);
      expect(scheduled.where((m) => m['id'] == id), hasLength(1));
    });

    test('senza promemoria viene solo cancellata', () async {
      final now = DateTime.now();
      final dog = dogWith(
        Entry(id: 'v', type: EntryType.vaccine, date: DateTime(2026)),
      );
      await Notifications.syncReopenReminder([dog], now: now);
      await Notifications.syncReopenReminder(const [], now: now);
      expect(scheduled, isEmpty);
      expect(
        cancelled,
        contains(Notifications.stableId(Notifications.reopenKey)),
      );
    });
  });
}
