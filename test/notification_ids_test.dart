import 'package:baubook/models.dart';
import 'package:baubook/l10n.dart';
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
    late Map<int, Map<dynamic, dynamic>> pending;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      scheduled = [];
      cancelled = [];
      pending = {};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'initialize':
              case 'requestNotificationsPermission':
              case 'canScheduleExactNotifications':
                return true;
              case 'pendingNotificationRequests':
                return pending.values.toList();
              case 'cancelAll':
                pending.clear();
                return null;
              case 'cancel':
                final id = (call.arguments as Map)['id'] as int;
                cancelled.add(id);
                pending.remove(id);
                return null;
              case 'zonedSchedule':
                final request = Map<dynamic, dynamic>.from(
                  call.arguments as Map,
                );
                scheduled.add(request);
                pending[request['id'] as int] = request;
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

    void fillOther(int count) {
      for (var i = 1; i <= count; i++) {
        pending[i] = {'id': i, 'title': 'Scadenza', 'body': 'Fido'};
      }
    }

    final reopenId = Notifications.stableId(Notifications.reopenKey);
    DateTime tomorrowAt8() {
      final d = DateTime.now();
      return DateTime(d.year, d.month, d.day + 1, 8);
    }

    test('capacità insufficiente: riserva uno slot e avvisa 3 giorni prima della fine', () async {
      final now = tomorrowAt8();
      fillOther(475);
      final dog = dogWith(
        Entry(
          id: 'long',
          type: EntryType.therapy,
          date: now,
          reminders: const [TherapyReminder(hour: 9)],
        ),
      );
      await Notifications.refreshTherapies([dog], now: now);
      expect(pending, hasLength(480));
      expect(
        pending.values.where(
          (v) => v['payload']?.toString().startsWith('therapy:') == true,
        ),
        hasLength(4),
      );
      expect(pending[reopenId]?['title'], 'Muffin · BauBook');
      expect(
        pending[reopenId]?['body'],
        l10n.msgRiapriBauBookPerAggiornareIPromemoriaCosi,
      );
      final last = DateTime(now.year, now.month, now.day + 3, 9);
      final expected = Notifications.reopenAt(last, now);
      expect(
        DateTime.parse(
          pending[reopenId]!['scheduledDateTimeISO8601'] as String,
        ),
        expected.toUtc(),
      );
      expect(Notifications.issue.value, isNull);
      expect(pending.keys, containsAll(List.generate(475, (i) => i + 1)));

      // Reopen the next day: cancel the previous reminder and extend coverage.
      final next = DateTime(now.year, now.month, now.day + 1, 8);
      final cancelsBefore = cancelled.where((id) => id == reopenId).length;
      await Notifications.refreshTherapies([dog], now: next);
      expect(cancelled.where((id) => id == reopenId).length, cancelsBefore + 1);
      expect(pending, hasLength(480));
      expect(
        DateTime.parse(
          pending[reopenId]!['scheduledDateTimeISO8601'] as String,
        ),
        Notifications.reopenAt(
          DateTime(next.year, next.month, next.day + 3, 9),
          next,
        ).toUtc(),
      );
      expect(Notifications.issue.value, isNull);

      // When the therapy finishes or is removed the warning is no longer needed.
      await Notifications.refreshTherapies([], now: next);
      expect(pending.containsKey(reopenId), isFalse);
      expect(pending, hasLength(475));
    });

    test(
      'terapia breve e scadenza già coperta: non serve alcun avviso',
      () async {
        final now = tomorrowAt8();
        final dog = dogWith(
          Entry(
            id: 'short',
            type: EntryType.therapy,
            date: now,
            endDate: now,
            reminders: const [TherapyReminder(hour: 9)],
          ),
        );
        pending[reopenId] = {'id': reopenId, 'title': 'BauBook'};
        await Notifications.refreshTherapies([dog], now: now);
        expect(scheduled, hasLength(1));
        expect(pending.containsKey(reopenId), isFalse);
        expect(cancelled, contains(reopenId));
        expect(Notifications.issue.value, isNull);
      },
    );

    test('se restano meno di tre giorni il promemoria arriva subito', () {
      final now = tomorrowAt8();
      expect(
        Notifications.reopenAt(now.add(const Duration(hours: 2)), now),
        now.add(const Duration(minutes: 1)),
      );
    });
  });
}
