import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n.dart';
import 'appearance.dart';
import 'bau_design.dart';
import 'notifications.dart';
import 'premium_purchases.dart';
import 'screens/dog_list_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'widget_bridge.dart';
import 'models.dart';
import 'pet_journal.dart';
import 'screens/dog_detail_screen.dart';
import 'screens/dog_form_screen.dart';
import 'screens/assistant_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/plus_journal_screen.dart';
import 'screens/plus_health_screen.dart';
import 'screens/plus_widget_settings_screen.dart';
import 'screens/widget_overview_screen.dart';
import 'screens/premium_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  L10n.init();
  await initializeDateFormatting();
  final store = AppStore();
  await store.load();
  await PremiumPurchases.instance.load();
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
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  void _notificationIssue() {
    final issue = Notifications.issue.value;
    if (issue == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || Notifications.issue.value != issue) return;
      _messenger.currentState?.showSnackBar(
        muffinToast(kind: BauToastKind.error, content: Text(tr(issue))),
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Notifications.issue.addListener(_notificationIssue);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      WidgetBridge.instance.onAction = _openWidget;
      WidgetBridge.instance.initialize(context.read<AppStore>());
    });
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
    WidgetBridge.instance.onAction = null;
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
    if (mounted) {
      context.read<AppStore>().familyForeground(
        state == AppLifecycleState.resumed,
      );
    }
    if (state == AppLifecycleState.resumed && mounted) {
      final store = context.read<AppStore>();
      store.refreshNotifications();
      store.autoBackupIfDue();
      WidgetBridge.instance.schedule();
    }
  }

  Future<void> _openWidget(
    String action,
    String? animalId,
    String? entryId,
  ) async {
    final nav = _navigator.currentState;
    if (!mounted || nav == null) return;
    if (!PremiumPurchases.instance.plusAccess) {
      // Un widget rimasto attivo dopo un rimborso porta alla pagina d'acquisto.
      nav.push(MaterialPageRoute(builder: (_) => const PremiumScreen()));
      return;
    }
    final dogs = context.read<AppStore>().dogs;
    Dog? dog = dogs.where((d) => d.id == animalId).firstOrNull;
    if (action == 'settings') {
      nav.push(
        MaterialPageRoute(builder: (_) => const PlusWidgetSettingsScreen()),
      );
      return;
    }
    if (action == 'newAnimal' || (dogs.isEmpty && action != 'assistant')) {
      nav.push(MaterialPageRoute(builder: (_) => const DogFormScreen()));
      return;
    }
    if (action == 'assistant') {
      final page = nav.overlay?.context;
      if (page != null && page.mounted) openAssistant(page);
      return;
    }
    if (action == 'events') {
      nav.push(MaterialPageRoute(builder: (_) => const PlusHealthScreen()));
      return;
    }
    if (action == 'expense') {
      nav.push(MaterialPageRoute(builder: (_) => ExpensesScreen(dog: dog)));
      return;
    }
    if (action == 'deadlines' || action == 'therapy') {
      nav.push(
        MaterialPageRoute(
          builder: (_) => WidgetOverviewScreen(
            therapy: action == 'therapy',
            animalId: dog?.id,
          ),
        ),
      );
      return;
    }
    if (action == 'animals' && dog == null) {
      nav.popUntil((route) => route.isFirst);
      return;
    }
    if (dog == null && dogs.length == 1) dog = dogs.single;
    if (dog == null && dogs.isNotEmpty) {
      final id = await showDialog<String>(
        context: nav.overlay!.context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.widgetSelectAnimal),
          children: [
            for (final d in dogs)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, d.id),
                child: Text(d.displayName),
              ),
          ],
        ),
      );
      if (!mounted || !PremiumPurchases.instance.plusAccess || id == null) {
        return;
      }
      dog = context.read<AppStore>().dogs.where((d) => d.id == id).firstOrNull;
    }
    if (dog == null) return;
    final selected = dog;
    final pageContext = nav.overlay?.context;
    if (pageContext == null || !pageContext.mounted) return;
    switch (action) {
      case 'event':
        final type = await showDialog<EntryType>(
          context: pageContext,
          builder: (context) => SimpleDialog(
            title: Text(l10n.widgetEvent),
            children: [
              for (final t in EntryType.values.where(
                (t) => t != EntryType.weight && t != EntryType.therapy,
              ))
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, t),
                  child: Text(t.label),
                ),
            ],
          ),
        );
        if (type != null && pageContext.mounted) {
          await showEntrySheet(pageContext, selected, type);
        }
      case 'newTherapy':
        await showEntrySheet(pageContext, selected, EntryType.therapy);
      case 'deadlineDetail':
      case 'therapyDetail':
        final entry = selected.entries
            .where((e) => e.id == entryId)
            .firstOrNull;
        if (entry != null) {
          await showEntrySheet(pageContext, selected, entry.type, entry: entry);
        } else if (action == 'therapyDetail') {
          await openWidgetTherapies(pageContext, selected.id);
        } else {
          nav.push(
            MaterialPageRoute(
              builder: (_) => DogDetailScreen(dogId: selected.id),
            ),
          );
        }
      case 'weight':
        await showEntrySheet(pageContext, selected, EntryType.weight);
      case 'meal':
      case 'note':
        nav.push(
          MaterialPageRoute(
            builder: (_) => PlusJournalScreen(
              animalId: selected.id,
              initialKind: action == 'meal'
                  ? JournalKind.meal
                  : JournalKind.note,
            ),
          ),
        );
      case 'therapy':
        await openWidgetTherapies(pageContext, selected.id);
      case 'animals':
      case 'deadlines':
        nav.push(
          MaterialPageRoute(
            builder: (_) => DogDetailScreen(dogId: selected.id),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return ListenableBuilder(
      listenable: PremiumPurchases.instance,
      builder: (context, _) {
        final palette = PremiumPurchases.instance.plusAccess
            ? store.appearance.palette
            : BauPalette.baseline;
        return MaterialApp(
          title: 'BauBook',
          navigatorKey: _navigator,
          scaffoldMessengerKey: _messenger,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false, palette: palette),
          themeAnimationDuration: Duration.zero,
          themeMode: ThemeMode.light,
          locale: Locale(L10n.code),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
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
      },
    );
  }
}
