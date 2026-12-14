import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../widget_bridge.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import 'settings_layout.dart';
import 'plus_comparison_screen.dart';
import 'plus_expenses_screen.dart';
import 'plus_appearance_screen.dart';
import 'plus_health_screen.dart';
import 'plus_journal_screen.dart';
import 'plus_pet_sitter_screen.dart';
import 'plus_widget_settings_screen.dart';
import 'plus_home_layout_screen.dart';

/// Schermata d'acquisto di BauBook Plus: prezzo dallo store, acquisto,
/// ripristino e accesso alle funzioni sbloccate.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final purchases = PremiumPurchases.instance;

  @override
  void initState() {
    super.initState();
    // Su iOS il prodotto Plus non è ancora configurato; sul web non esiste
    // uno store: in entrambi i casi nessuna query.
    if (storeSupported && !plusAndroidOnly && !purchases.plusAccess) {
      purchases.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: purchases,
    builder: (context, _) => SettingsPageLayout(
      title: 'BauBook Plus',
      children: (width, scale) => [
        // Con Plus attivo non c'è pagina d'acquisto: si vedono le funzioni.
        if (!purchases.plusAccess) ...[
          BauPanel(
            color: const Color(0xffffefd3),
            stitch: const Color(0xffed971f),
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  plusPreview
                      ? l10n.plusWebPreview
                      : !storeSupported
                      ? l10n.premiumOnlyMobile
                      : premiumTestVisible
                      ? l10n.premiumTestNotice
                      : plusAndroidOnly
                      ? l10n.plusAvailableAndroidOnly
                      : l10n.plusInfoOneTime,
                  style: BauDesign.body,
                ),
                if (purchases.loading)
                  const Center(child: CircularProgressIndicator()),
                if (purchases.product case final product?) ...[
                  Text(product.title, style: BauDesign.title),
                  Text(product.description, style: BauDesign.body),
                  Text(product.price, style: BauDesign.title),
                ],
                if (purchases.owned) Text(l10n.premiumOwned),
                if (purchases.pending) Text(l10n.premiumPending),
                if (purchases.cancelled) Text(l10n.premiumCancelled),
                if (purchases.failed && purchases.product != null)
                  Text(l10n.premiumError),
                if (storeSupported &&
                    !plusPreview &&
                    !plusAndroidOnly &&
                    !purchases.loading &&
                    purchases.product == null)
                  Text(l10n.premiumUnavailable),
                const SizedBox(height: 10),
                const CompareVersionsButton(key: ValueKey('premium-compare')),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.plusExpenseTitle, style: BauDesign.title),
              const SizedBox(height: 6),
              Text(l10n.plusExpenseDescription, style: BauDesign.body),
              if (purchases.plusAccess) ...[
                const SizedBox(height: 12),
                BauPrimaryButton(
                  label: l10n.plusOpenExpenses,
                  leading: Icons.bar_chart,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlusExpensesScreen(),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text(l10n.plusAccessRequired, style: BauDesign.body),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.plusAppearanceTitle, style: BauDesign.title),
              const SizedBox(height: 6),
              Text(l10n.plusAppearanceDescription, style: BauDesign.body),
              if (purchases.plusAccess) ...[
                const SizedBox(height: 12),
                BauPrimaryButton(
                  label: l10n.plusAppearanceTitle,
                  leading: Icons.palette_outlined,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlusAppearanceScreen(),
                    ),
                  ),
                ),
              ] else
                Text(l10n.plusAccessRequired, style: BauDesign.body),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.healthReportTitle, style: BauDesign.title),
              const SizedBox(height: 6),
              Text(l10n.healthReportDescription, style: BauDesign.body),
              if (purchases.plusAccess) ...[
                const SizedBox(height: 12),
                BauPrimaryButton(
                  label: l10n.healthReportTitle,
                  leading: Icons.monitor_heart_outlined,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PlusHealthScreen()),
                  ),
                ),
              ] else
                Text(l10n.plusAccessRequired, style: BauDesign.body),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.journalTitle, style: BauDesign.title),
              const SizedBox(height: 6),
              Text(l10n.journalDescription, style: BauDesign.body),
              if (purchases.plusAccess) ...[
                const SizedBox(height: 12),
                BauPrimaryButton(
                  label: l10n.journalTitle,
                  leading: Icons.menu_book_outlined,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlusJournalScreen(),
                    ),
                  ),
                ),
              ] else
                Text(l10n.plusAccessRequired, style: BauDesign.body),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.sitterTitle, style: BauDesign.title),
              const SizedBox(height: 6),
              Text(l10n.sitterDescription, style: BauDesign.body),
              if (purchases.plusAccess) ...[
                const SizedBox(height: 12),
                BauPrimaryButton(
                  label: l10n.sitterTitle,
                  leading: Icons.assignment_ind_outlined,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlusPetSitterScreen(),
                    ),
                  ),
                ),
              ] else
                Text(l10n.plusAccessRequired, style: BauDesign.body),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (WidgetBridge.supported || kIsWeb) ...[
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.widgetSettingsTitle, style: BauDesign.title),
                const SizedBox(height: 6),
                Text(l10n.widgetSettingsDescription, style: BauDesign.body),
                if (purchases.plusAccess) ...[
                  const SizedBox(height: 12),
                  BauPrimaryButton(
                    label: l10n.widgetSettingsTitle,
                    leading: Icons.widgets_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PlusWidgetSettingsScreen(),
                      ),
                    ),
                  ),
                ] else
                  Text(l10n.plusAccessRequired, style: BauDesign.body),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.homeLayoutTitle, style: BauDesign.title),
              const SizedBox(height: 6),
              Text(l10n.homeLayoutHint, style: BauDesign.body),
              if (purchases.plusAccess) ...[
                const SizedBox(height: 12),
                BauPrimaryButton(
                  label: l10n.homeLayoutTitle,
                  leading: Icons.tune,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PlusHomeLayoutScreen(),
                    ),
                  ),
                ),
              ] else
                Text(l10n.plusAccessRequired, style: BauDesign.body),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (storeSupported &&
            !plusPreview &&
            !plusAndroidOnly &&
            !purchases.plusAccess) ...[
          if (!purchases.owned &&
              purchases.product != null &&
              !purchases.pending)
            BauPrimaryButton(
              label: l10n.premiumBuy,
              leading: Icons.shopping_cart_outlined,
              onTap: purchases.busy || purchases.loading ? null : purchases.buy,
            ),
          TextButton(
            onPressed: purchases.busy || purchases.loading
                ? null
                : purchases.restore,
            child: Text(l10n.premiumRestore),
          ),
          TextButton(
            onPressed: purchases.busy || purchases.loading
                ? null
                : purchases.refresh,
            child: Text(l10n.premiumRetry),
          ),
        ],
      ],
    ),
  );
}
