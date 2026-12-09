import 'package:baubook/l10n.dart';
import 'package:baubook/screens/auto_backup_screen.dart';
import 'package:baubook/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Copia automatica (non web): percorso, giorni, copie', (t) async {
    final lang = L10n.code;
    L10n.code = 'it';
    addTearDown(() {
      L10n.code = lang;
      return t.binding.setSurfaceSize(null);
    });
    for (final size in [const Size(300, 1800), const Size(800, 1800)]) {
      await t.binding.setSurfaceSize(size);
      // Valori salvati fuori dagli elenchi proposti non devono rompere la pagina.
      final store = AppStore()
        ..autoBackupDays = 2
        ..autoBackupKeep = 4;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: const MaterialApp(home: AutoBackupScreen()),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Dove vengono salvate'), findsOneWidget);
      expect(find.text('Scegli cartella'), findsOneWidget);
      expect(find.text('Attiva la copia automatica'), findsOneWidget);
      expect(find.text('Ogni quanto'), findsOneWidget);
      expect(find.text('Ogni 2 giorni'), findsOneWidget);
      expect(find.text('Quante copie conservare'), findsOneWidget);
      expect(find.text('4 copie'), findsOneWidget);
      expect(find.byType(DropdownButton<int>), findsNWidgets(2));
      expect(find.byType(Switch), findsOneWidget);
    }
  });
}
