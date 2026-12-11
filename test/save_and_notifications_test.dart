import 'dart:async';
import 'dart:io';

import 'package:baubook/models.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SlowStore extends AppStore {
  int calls = 0;
  final gate = Completer<void>();
  @override
  Future<void> saveEntry(Dog dog, Entry entry) async {
    calls++;
    await gate.future;
    dog.entries.add(entry);
  }
}

Dog sample() => Dog(
  id: 'dog',
  name: 'Luna',
  breed: '',
  microchip: '',
  birthDate: DateTime(2020),
);

void main() {
  setUpAll(() => initializeDateFormatting('it'));

  test('Android registers scheduled notifications and reboot receiver', () {
    final xml = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      xml,
      contains('flutterlocalnotifications.ScheduledNotificationReceiver'),
    );
    expect(
      xml,
      contains('flutterlocalnotifications.ScheduledNotificationBootReceiver'),
    );
    expect(xml, contains('android.intent.action.MY_PACKAGE_REPLACED'));
    expect(xml, contains('android.permission.SCHEDULE_EXACT_ALARM'));
  });

  test(
    'Le terapie migrano le notifiche e rispettano orario e termine',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      final dog = sample();
      final entry = Entry(
        id: 'therapy-test',
        type: EntryType.therapy,
        date: tomorrow,
        title: 'Test',
        endDate: tomorrow.add(const Duration(days: 1)),
        reminders: const [TherapyReminder(hour: 14, minute: 30)],
      );
      dog.entries.add(entry);
      final pending = <int, Map<dynamic, dynamic>>{
        123: {
          'id': 123,
          'title': 'Luna',
          'body': 'Test',
          'payload': 'therapy:therapy-test:old',
        },
      };
      final scheduled = <Map<dynamic, dynamic>>[];
      final cancelled = <int>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = call.arguments;
        switch (call.method) {
          case 'initialize':
          case 'requestNotificationsPermission':
          case 'canScheduleExactNotifications':
            return true;
          case 'pendingNotificationRequests':
            return pending.values.toList();
          case 'cancelAll':
            cancelled.addAll(pending.keys);
            pending.clear();
            return null;
          case 'cancel':
            final id = args['id'] as int;
            cancelled.add(id);
            pending.remove(id);
            return null;
          case 'zonedSchedule':
            final map = Map<dynamic, dynamic>.from(args as Map);
            scheduled.add(map);
            pending[map['id'] as int] = map;
            return null;
          default:
            throw MissingPluginException(call.method);
        }
      });
      SharedPreferences.setMockInitialValues({'notification_ids_v2': true});
      try {
        await Notifications.init();
        await Notifications.refreshTherapies([dog]);
        expect(cancelled, contains(123));
        expect(scheduled, hasLength(2));
        for (final (i, request) in scheduled.indexed) {
          expect(
            request['platformSpecifics']['scheduleMode'],
            'exactAllowWhileIdle',
          );
          final expected = DateTime(
            tomorrow.year,
            tomorrow.month,
            tomorrow.day + i,
            14,
            30,
          );
          expect(
            request['payload'],
            contains(expected.toUtc().toIso8601String()),
          );
        }
        await Notifications.refreshTherapies([dog]);
        expect(
          scheduled,
          hasLength(2),
          reason: 'nessuna nuova pianificazione identica',
        );
        L10n.code = 'en';
        await Notifications.refreshTherapies([dog]);
        expect(scheduled, hasLength(4));
        expect(scheduled.last['title'], 'Luna: treatment');
        expect(scheduled.last['body'], contains('to be given today'));
        for (final (i, lang) in ['fr', 'es', 'de', 'it'].indexed) {
          L10n.code = lang;
          await Notifications.refreshTherapies([dog]);
          expect(scheduled, hasLength(6 + i * 2));
          expect(scheduled.last['title'], l10n.msgNTerapia('Luna'));
          expect(scheduled.last['body'], l10n.msgTDaSomministrareOggi('Test'));
        }
        L10n.code = 'it';
        entry.reminders = [];
        await Notifications.refreshTherapies([dog]);
        expect(pending, isEmpty);
      } finally {
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
        await Notifications.init();
      }
    },
  );

  testWidgets('Inserimento terapia: tap ripetuti salvano una sola volta', (
    tester,
  ) async {
    final dog = sample();
    final store = SlowStore()..dogs = [dog];
    await tester.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(false),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showEntrySheet(context, dog, EntryType.therapy),
                child: const Text('Apri terapia'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Apri terapia'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Farmaco');
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Terapia');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Salva');
    await tester.ensureVisible(save);
    final callback = tester.widget<FilledButton>(save).onPressed!;
    callback();
    callback(); // anche prima che Flutter ricostruisca il pulsante
    await tester.pump();
    expect(store.calls, 1);
    expect(find.text('Salvataggio in corso…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Salvataggio in corso…'),
          )
          .onPressed,
      isNull,
    );
    store.gate.complete();
    await tester.pumpAndSettle();
    expect(dog.entries, hasLength(1));
    expect(dog.entries.single.title, 'Terapia');
    expect(dog.entries.single.titleIsPreset, false);
    L10n.code = 'en';
    expect(dog.entries.single.displayTitle, 'Terapia');
    L10n.code = 'it';
    expect(find.text('Apri terapia'), findsOneWidget);
    expect(find.byType(EntrySheet), findsNothing);
  });
}
