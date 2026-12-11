import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  final store = AppStore();
  await store.load();
  runApp(ChangeNotifierProvider.value(value: store, child: const DogApp()));
  // Rimuove la vecchia cache FNOVI non più usata.
  SharedPreferences.getInstance().then((p) => p.remove('fnovi_directory_v1'));
  // Permessi e plugin notifiche fuori dal percorso critico di avvio.
  Notifications.init().then((_) => store.refreshNotifications());
}

class DogApp extends StatefulWidget {
  const DogApp({super.key});

  @override
  State<DogApp> createState() => _DogAppState();
}

class _DogAppState extends State<DogApp> with WidgetsBindingObserver {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  void _notificationIssue() {
    final issue = Notifications.issue.value;
    if (issue == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || Notifications.issue.value != issue) return;
      _messenger.currentState?.showSnackBar(
        SnackBar(
          content: Text(tr(issue)),
          duration: const Duration(seconds: 8),
        ),
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Notifications.issue.addListener(_notificationIssue);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Decodifica in anticipo i Muffin delle schermate successive.
      for (final a in const [
        'assets/muffin_wizard_2.webp',
        'assets/muffin_salute.webp',
        'assets/muffin_peso.webp',
        'assets/muffin_analisi.webp',
      ]) {
        if (!mounted) return;
        await precacheImage(AssetImage(a), context);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Notifications.issue.removeListener(_notificationIssue);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (L10n.preference != L10n.system) return;
    context.read<AppStore>().updateSystemLanguage();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final store = context.read<AppStore>();
      store.refreshNotifications();
      store.autoBackupIfDue();
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppStore>().languagePreference;
    return MaterialApp(
      title: 'BauBook',
      scaffoldMessengerKey: _messenger,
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
          Positioned.fill(
            child: BauStatusBarSafeArea(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ],
      ),
      home: const DogListScreen(),
    );
  }
}
