import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../home_layout.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import 'plus_journal_screen.dart';
import 'plus_pet_sitter_screen.dart';
import 'plus_expenses_screen.dart';
import 'plus_health_screen.dart';

class HomePlusShortcut extends StatelessWidget {
  const HomePlusShortcut({super.key, required this.section});
  final HomeSection section;
  @override
  Widget build(BuildContext context) {
    if (!PremiumPurchases.instance.plusAccess) return const SizedBox.shrink();
    final (label, hint, asset, page) = switch (section) {
      HomeSection.journal => (
        l10n.journalTitle,
        null,
        'assets/muffin_alimentazione.webp',
        const PlusJournalScreen(),
      ),
      HomeSection.sitter => (
        l10n.sitterTitle,
        null,
        'assets/muffin_pet_sitter.webp',
        const PlusPetSitterScreen(),
      ),
      HomeSection.advancedExpenses => (
        l10n.plusExpenseTitle,
        l10n.plusExpenseHomeHint,
        'assets/muffin_spese.webp',
        const PlusExpensesScreen(),
      ),
      HomeSection.healthReport => (
        l10n.healthReportTitle,
        l10n.plusHealthHomeHint,
        'assets/muffin_salute.webp',
        const PlusHealthScreen(),
      ),
      _ => throw ArgumentError.value(section),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: BauPanel(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => page),
            ),
            child: Row(
              children: [
                Image.asset(asset, width: 70, height: 58, fit: BoxFit.contain),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: BauDesign.title),
                      if (hint != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          hint,
                          style: BauDesign.body.copyWith(
                            fontSize: 13,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const BauChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
