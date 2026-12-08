import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'l10n.dart';
import 'bau_design.dart';
import 'notifications.dart';
import 'screens/dog_list_screen.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  L10n.init();
  await initializeDateFormatting();
  await Notifications.init();
  final store = AppStore();
  await store.load();
  runApp(ChangeNotifierProvider.value(value: store, child: const DogApp()));
}

class DogApp extends StatelessWidget {
  const DogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BauBook',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(false),
      themeMode: ThemeMode.light,
      locale: Locale(L10n.code),
      supportedLocales: const [
        Locale('it'),
        Locale('en'),
        Locale('fr'),
        Locale('es'),
        Locale('de'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Lo sfondo acquerello vive dietro al Navigator: tutte le pagine e i
      // popup trasparenti lo mostrano senza doverlo ridisegnare.
      builder: (context, child) => Stack(
        children: [
          const Positioned.fill(child: BauBackdrop()),
          Positioned.fill(child: child ?? const SizedBox.shrink()),
        ],
      ),
      home: const DogListScreen(),
    );
  }
}
