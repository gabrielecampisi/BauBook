import 'l10n.dart';

/// Illustrazioni delle sezioni editoriali, con il testo incorporato in IT/EN.
abstract final class MuffinContentAssets {
  static String get _language => L10n.code == 'it' ? 'it' : 'en';

  static String get quiz => 'assets/muffin_quiz_$_language.webp';

  static String get curiosita => 'assets/muffin_curiosita_$_language.webp';
}
