import 'package:baubook/bau_design.dart';
import 'package:baubook/main.dart';
import 'package:baubook/screens/backup_screen.dart';
import 'package:baubook/screens/dog_list_screen.dart';
import 'package:baubook/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('DogApp reserves the Android status bar on every route', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    final ratio = t.view.devicePixelRatio;
    t.view.viewPadding = FakeViewPadding(top: 60 * ratio, bottom: 20 * ratio);
    // Even when another widget has consumed the top MediaQuery padding.
    t.view.padding = FakeViewPadding(bottom: 20 * ratio);
    addTearDown(() async {
      t.view.resetPadding();
      t.view.resetViewPadding();
      await t.binding.setSurfaceSize(null);
    });
    final store = AppStore()
      ..wizardCompleted = true
      ..lastBackup = DateTime.now();
    await t.pumpWidget(
      ChangeNotifierProvider.value(value: store, child: const DogApp()),
    );
    await t.pumpAndSettle();
    final viewport = find.byType(BauStatusBarSafeArea);
    expect(viewport, findsOneWidget);
    final navigator = find.byType(Navigator);
    expect(t.getTopLeft(navigator).dy, 60);
    final home = t.element(find.byType(DogListScreen));
    expect(MediaQuery.paddingOf(home).top, 0);
    expect(MediaQuery.viewPaddingOf(home).top, 0);
    expect(MediaQuery.paddingOf(home).bottom, 20);
    final nav = Navigator.of(home);
    nav.push(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('Backup e Ripristino')).dy, greaterThan(60));
    expect(t.getTopLeft(navigator).dy, 60);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(title: const Text('Testata')),
          body: const SafeArea(child: SizedBox(key: ValueKey('body'))),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byType(AppBar)).dy, 60);
    expect(
      t.getTopLeft(find.byKey(const ValueKey('body'))).dy,
      t.getBottomLeft(find.byType(AppBar)).dy,
    );
    // A changed status-bar inset (rotation, cutout, etc.) is applied live.
    t.view.viewPadding = FakeViewPadding(top: 24 * ratio, bottom: 20 * ratio);
    t.view.padding = FakeViewPadding(top: 24 * ratio, bottom: 20 * ratio);
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byType(AppBar)).dy, 24);
    expect(t.takeException(), isNull);
  });
}
