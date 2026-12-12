import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/auto_backup_screen.dart';
import 'package:baubook/screens/backup_screen.dart';
import 'package:baubook/screens/qr_screen.dart';
import 'package:baubook/store.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _PreviewStore extends AppStore {
  @override
  Future<void> setAutoBackup({
    bool? enabled,
    String? dir,
    int? days,
    int? keep,
  }) async {
    autoBackupEnabled = enabled ?? autoBackupEnabled;
    autoBackupDir = dir ?? autoBackupDir;
    autoBackupDays = days ?? autoBackupDays;
    autoBackupKeep = keep ?? autoBackupKeep;
    notifyListeners();
  }
}

void main() {
  testWidgets('Backup controls remain visible on Android and Chrome', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final original = L10n.code;
    L10n.code = 'it';
    addTearDown(() => L10n.code = original);
    final store = _PreviewStore();
    await t.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: const MaterialApp(home: BackupScreen()),
      ),
    );
    await t.pumpAndSettle();
    final labels = [
      l10n.msgBackupLocale,
      l10n.localRestoreTitle,
      l10n.msgBackupSulCloud,
      l10n.cloudRestore,
      l10n.msgCopiaAutomatica,
    ];
    var previous = -1.0;
    for (final label in labels) {
      final tile = find.text(label);
      expect(tile, findsOneWidget);
      final top = t.getTopLeft(tile).dy;
      expect(top, greaterThan(previous));
      previous = top;
    }
    expect(find.byType(Switch), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('automatic-backup-settings')));
    await t.pumpAndSettle();
    expect(find.byType(AutoBackupScreen), findsOneWidget);
    expect(find.text(l10n.msgScegliCartella), findsOneWidget);
    expect(find.byType(DropdownButton<int>), findsNWidgets(2));
    expect(find.byType(Switch), findsOneWidget);
    if (kIsWeb) {
      expect(find.text(l10n.msgNelBrowserLeCopieNonPartonoDa), findsOneWidget);
      await t.tap(find.text(l10n.msgScegliCartella));
      await t.pump();
      expect(store.autoBackupDir, isEmpty);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('QR includes both Android export controls on Chrome too', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final dog = Dog(
      id: 'test',
      name: 'Milo',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
    );
    await t.pumpWidget(MaterialApp(home: QrScreen(dog: dog)));
    await t.pumpAndSettle();
    expect(find.text(l10n.msgSalvaPNG), findsOneWidget);
    expect(find.text(l10n.msgCondividi), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
