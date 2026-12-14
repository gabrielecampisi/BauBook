import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../appearance.dart';
import '../premium_purchases.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../regional_formats.dart';
import 'dog_detail_screen.dart' show typeIcon;
import '../l10n.dart';

class ExpensesScreen extends StatelessWidget {
  /// Se null mostra il totale di tutti gli animali, riservato a Plus.
  final Dog? dog;
  const ExpensesScreen({super.key, this.dog});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) =>
        _buildExpenses(context, PremiumPurchases.instance.plusAccess),
  );

  Widget _buildExpenses(BuildContext context, bool plus) {
    final store = context.watch<AppStore>();
    final palette = BauPalette.of(context);
    if (!plus && dog == null) {
      return Scaffold(
        appBar: BauAppBar(title: l10n.msgLeMieSpese),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: BauPanel(child: Text(l10n.plusAccessRequired)),
        ),
      );
    }
    final d = dog == null
        ? null
        : store.dogs.firstWhere((x) => x.id == dog!.id, orElse: () => dog!);
    final owners = <Entry, Dog>{
      for (final o in d == null ? store.dogs : [d])
        for (final e in o.entries)
          if (e.cost != null && e.cost!.isFinite && e.cost! > 0) e: o,
    };
    final items = owners.keys.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final years = items.map((e) => e.date.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final byYear = {
      for (final y in years)
        y: expenseTotals(items.where((e) => e.date.year == y)),
    };
    final total = expenseTotals(items);
    final types = items.map((e) => e.type).toSet().toList();
    final byType = {
      for (final t in types) t: expenseTotals(items.where((e) => e.type == t)),
    };
    if (total.length <= 1) {
      types.sort(
        (a, b) => byType[b]!.values.first.compareTo(byType[a]!.values.first),
      );
    }
    final wide =
        MediaQuery.sizeOf(context).width >= 330 &&
        MediaQuery.textScalerOf(context).scale(10) <= 13;
    return Scaffold(
      appBar: BauAppBar(
        title: d == null
            ? l10n.msgLeMieSpese
            : '${l10n.msgSpese} · ${d.displayName}',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          MuffinPerch(
            asset: 'assets/muffin_spese.webp',
            message: l10n.msgTieniSottoControlloLeSpeseDelTuo,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              decoration: BoxDecoration(
                gradient: palette.actionGradient(Pal.gradient),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0xffbfe3fb), width: 2.5),
                boxShadow: const [BauDesign.shadow],
              ),
              child: IntrinsicHeight(
                child: Flex(
                  direction: wide ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Side(
                      wide: wide,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 22,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  l10n.msgTotaleSpeso,
                                  style: BauDesign.title.copyWith(
                                    color: Colors.white,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              total.length > 1
                                  ? total.entries
                                        .map((e) => formatMoney(e.value, e.key))
                                        .join('\n')
                                  : formatTotals(total),
                              style: BauDesign.title.copyWith(
                                color: Colors.white,
                                fontSize: 34,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (years.isNotEmpty) ...[
                      Container(
                        width: wide ? 1.5 : null,
                        height: wide ? null : 1.5,
                        margin: EdgeInsets.symmetric(
                          horizontal: wide ? 12 : 0,
                          vertical: wide ? 0 : 10,
                        ),
                        color: Colors.white.withValues(alpha: .35),
                      ),
                      _Side(
                        wide: wide,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final y in years)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.surfaceTint(
                                      const Color(0xffdff2fd),
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '$y · ${formatTotals(byYear[y]!)}',
                                      style: BauDesign.title.copyWith(
                                        color: palette.accent,
                                        fontSize: 15,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (plus && d == null && types.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: BauPanel(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.pie_chart_outline, color: palette.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.msgSpesePerTipologia,
                            style: BauDesign.title.copyWith(fontSize: 18),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final t in types)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Icon(typeIcon(t), size: 21, color: Pal.of(t.name)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                t.label,
                                style: BauDesign.body.copyWith(fontSize: 14.5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 140),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  formatTotals(byType[t]!),
                                  style: BauDesign.title.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: EmptyState(
                icon: Icons.payments_outlined,
                title: l10n.msgNessunaSpesaRegistrata,
                message: l10n.msgInserisciIlCostoNelleVociDiVaccini,
              ),
            )
          else if (plus)
            for (final y in years) ...[
              Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 10),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    BauPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 2,
                      ),
                      radius: 20,
                      child: Text(
                        '$y',
                        style: BauDesign.title.copyWith(fontSize: 22),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceTint(const Color(0xffdff2fd)),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '${l10n.expenseEntryCount(items.where((e) => e.date.year == y).length)} · ${formatTotals(byYear[y]!)}',
                        style: BauDesign.title.copyWith(
                          color: palette.accent,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (final e in items.where((e) => e.date.year == y))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BauPanel(
                    padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Pal.of(e.type.name).withValues(alpha: .18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              typeIcon(e.type),
                              color: Pal.of(e.type.name),
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.displayTitle,
                                  style: BauDesign.title.copyWith(fontSize: 17),
                                ),
                                Text(
                                  '${e.type.singular} · ${fmtDate(e.date)}${d == null ? ' · ${owners[e]!.name}' : ''}',
                                  style: BauDesign.body.copyWith(fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 1.5,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: BauDesign.stitch.withValues(alpha: .6),
                          ),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                fmtCost(e),
                                style: BauDesign.title.copyWith(
                                  color: palette.accent,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.wide, required this.child});
  final bool wide;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      wide ? Expanded(flex: 5, child: child) : child;
}
