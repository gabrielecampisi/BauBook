import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import 'settings_layout.dart';

/// Disponibile esclusivamente nelle build di collaudo del pagamento.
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
    purchases.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: purchases,
    builder: (context, _) => SettingsPageLayout(
      title: 'BauBook Premium',
      children: (width, scale) => [
        BauPanel(
          color: const Color(0xffffefd3),
          stitch: const Color(0xffed971f),
          radius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.premiumTestNotice, style: BauDesign.body),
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
              if (purchases.failed) Text(l10n.premiumError),
              if (!purchases.loading && purchases.product == null)
                Text(l10n.premiumUnavailable),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (!purchases.owned && purchases.product != null && !purchases.pending)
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
    ),
  );
}
