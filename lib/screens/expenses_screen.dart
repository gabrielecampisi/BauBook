import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import 'dog_detail_screen.dart' show typeIcon;
import '../l10n.dart';

class ExpensesScreen extends StatelessWidget {
  final Dog dog;
  const ExpensesScreen({super.key, required this.dog});

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AppStore>().dogs.firstWhere(
      (x) => x.id == dog.id,
      orElse: () => dog,
    );
    final items = d.entries.where((e) => e.cost != null && e.cost! > 0).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final byYear = <int, double>{};
    for (final e in items) {
      byYear[e.date.year] = (byYear[e.date.year] ?? 0) + e.cost!;
    }
    final total = items.fold<double>(0, (s, e) => s + e.cost!);
    final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(title: BauTitle('Spese · ${d.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          MuffinPerch(
            message: tr('Tieni sotto controllo le spese del tuo animale!'),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              decoration: BoxDecoration(
                gradient: Pal.gradient,
                borderRadius: BorderRadius.circular(22),
                boxShadow: cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 18,
                        color: Colors.white.withValues(alpha: .8),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          tr('Totale speso'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .8),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: .2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    fmtEuro(total),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.6,
                    ),
                  ),
                  if (years.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Divider(
                      color: Colors.white.withValues(alpha: .18),
                      height: 1,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final y in years)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$y · ${fmtEuro(byYear[y]!)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: EmptyState(
                icon: Icons.payments_outlined,
                title: 'Nessuna spesa registrata',
                message: tr(
                  'Inserisci il costo nelle voci di vaccini, visite, terapie e interventi.',
                ),
              ),
            )
          else
            for (final y in years) ...[
              SectionHeader(
                '$y',
                subtitle:
                    '${items.where((e) => e.date.year == y).length} voci · ${fmtEuro(byYear[y]!)}',
                padding: const EdgeInsets.only(top: 22, bottom: 10),
              ),
              for (final e in items.where((e) => e.date.year == y))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SurfaceCard(
                    padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
                    child: Row(
                      children: [
                        IconBadge(
                          typeIcon(e.type),
                          Pal.of(e.type.name),
                          size: 38,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.title.isEmpty ? e.type.singular : e.title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Pal.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${e.type.singular} · ${fmtDate(e.date)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          fmtEuro(e.cost!),
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Pal.blue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }
}
