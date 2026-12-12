import 'dart:convert';

import 'package:baubook/dictation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'voice locale follows app language without recognizer locale enumeration',
    () {
      expect(speechLocaleFor('it', const Locale('en', 'US')), 'it-IT');
      expect(speechLocaleFor('en', const Locale('en', 'GB')), 'en-GB');
      expect(speechLocaleFor('de', const Locale('it', 'IT')), 'de-DE');
      expect(speechLocaleFor('es', const Locale('it', 'IT')), 'es-ES');
      expect(speechLocaleFor('fr', const Locale('it', 'IT')), 'fr-FR');
    },
  );

  testWidgets('two microphone buttons share callbacks and keep final words', (
    t,
  ) async {
    const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
    const codec = StandardMethodCodec();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    int initializations = 0;
    int listens = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, isNot('locales'));
      if (call.method == 'initialize') initializations++;
      if (call.method == 'listen') listens++;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final a = TextEditingController(text: 'Nota');
    final b = TextEditingController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              MicButton(controller: a),
              MicButton(controller: b, append: false),
            ],
          ),
        ),
      ),
    );
    Future<void> event(String name, String payload) async {
      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(MethodCall(name, payload)),
        (_) {},
      );
      await t.pump();
    }

    Future<void> dictate(int button, String words) async {
      await t.tap(find.byType(MicButton).at(button));
      await t.pump();
      await event('notifyStatus', 'listening');
      // Android/iOS may stop listening before delivering the final result.
      await event('notifyStatus', 'notListening');
      await event(
        'textRecognition',
        jsonEncode({
          'alternates': [
            {'recognizedWords': words, 'confidence': 0.9},
          ],
          'resultType': ResultType.finalResult.value,
        }),
      );
      await event('notifyStatus', 'done');
      await t.pumpAndSettle();
    }

    await dictate(0, 'prima frase');
    expect(a.text, 'Nota prima frase');
    expect(b.text, '');
    await dictate(1, 'seconda frase');
    expect(a.text, 'Nota prima frase');
    expect(b.text, 'seconda frase');
    expect(initializations, 1);
    expect(listens, 2);
    await t.pumpWidget(const SizedBox());
  });
}
