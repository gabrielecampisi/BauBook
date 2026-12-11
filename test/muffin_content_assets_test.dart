import 'package:baubook/l10n.dart';
import 'package:baubook/muffin_content_assets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Uses Italian images only for the Italian app language', () async {
    final previousLanguage = L10n.code;
    addTearDown(() => L10n.code = previousLanguage);
    for (final language in [...L10n.supported, 'pt']) {
      L10n.code = language;
      final suffix = language == 'it' ? 'it' : 'en';
      expect(MuffinContentAssets.quiz, 'assets/muffin_quiz_$suffix.webp');
      expect(
        MuffinContentAssets.curiosita,
        'assets/muffin_curiosita_$suffix.webp',
      );
      for (final asset in [
        MuffinContentAssets.quiz,
        MuffinContentAssets.curiosita,
      ]) {
        expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(0));
      }
    }
  });
}
