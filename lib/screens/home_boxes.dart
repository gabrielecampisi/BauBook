import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../home_layout.dart';
import '../l10n.dart';
import '../models.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../regional_formats.dart';
import 'dog_detail_screen.dart';

const _kName = '\u0001';

void _openDog(BuildContext context, Dog dog) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => DogDetailScreen(dogId: dog.id)),
);

String _entryLabel(Entry e) => e.displayTitle;

int _daysFromToday(DateTime date) {
  final now = DateTime.now();
  return calendarDaysBetween(now, date);
}

String _when(DateTime date) {
  final days = _daysFromToday(date);
  if (days == 0) return l10n.msgOggi_7efe2090;
  if (days == 1) return l10n.msgDomani;
  if (days == -1) return l10n.msgIeri;
  return days < 0 ? l10n.overdueDays(-days) : l10n.dueInDays(days);
}

/// Box sotto le statistiche della home: promemoria di Muffin, prossime
/// attività e spese recenti (Plus). Ogni box sparisce se non ha dati reali.
class HomeBoxes extends StatelessWidget {
  final AppStore store;
  final bool wide;
  final VoidCallback onExpenses;
  final HomeSection? section;
  const HomeBoxes({
    super.key,
    required this.store,
    required this.wide,
    required this.onExpenses,
    this.section,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming = <(Dog, Entry)>[
      for (final d in store.dogs)
        for (final e in d.upcoming) (d, e),
    ]..sort((a, b) => a.$2.nextDate!.compareTo(b.$2.nextDate!));
    final reminder = upcoming.firstOrNull;

    final month = <String, double>{};
    final year = <String, double>{};
    var any = false;
    final yearAgo = DateTime(now.year - 1, now.month, now.day);
    for (final d
        in PremiumPurchases.instance.plusAccess ? store.dogs : const <Dog>[]) {
      for (final e in d.entries) {
        if (e.cost == null || e.cost! <= 0) continue;
        any = true;
        if (e.date.year == now.year && e.date.month == now.month) {
          month.update(
            RegionalFormats.current.currency,
            (v) => v + e.cost!,
            ifAbsent: () => e.cost!,
          );
        }
        if (e.date.isAfter(yearAgo) && !e.date.isAfter(now)) {
          year.update(
            RegionalFormats.current.currency,
            (v) => v + e.cost!,
            ifAbsent: () => e.cost!,
          );
        }
      }
    }

    final limit = DateTime(now.year, now.month, now.day + 31);
    final tasks = upcoming
        .where((x) => x.$2.nextDate!.isBefore(limit))
        .toList();
    if (section != null) {
      final Widget? box = switch (section!) {
        HomeSection.reminder =>
          reminder == null
              ? null
              : _ReminderBox(
                  dog: reminder.$1,
                  entry: reminder.$2,
                  onTap: () => _openDog(context, reminder.$1),
                ),
        HomeSection.activities =>
          tasks.isEmpty ? null : _ActivitiesBox(items: tasks),
        HomeSection.expenses =>
          !any
              ? null
              : _RecentExpensesBox(month: month, year: year, onTap: onExpenses),
        _ => null,
      };
      return box == null
          ? const SizedBox.shrink()
          : Padding(padding: const EdgeInsets.only(top: 14), child: box);
    }
    final lower = <Widget>[
      if (tasks.isNotEmpty) _ActivitiesBox(items: tasks),
      if (any) _RecentExpensesBox(month: month, year: year, onTap: onExpenses),
    ];
    if (reminder == null && lower.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (reminder != null)
            _ReminderBox(
              dog: reminder.$1,
              entry: reminder.$2,
              onTap: () => _openDog(context, reminder.$1),
            ),
          if (reminder != null && lower.isNotEmpty) const SizedBox(height: 12),
          if (wide && lower.length == 2)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: lower[0]),
                const SizedBox(width: 12),
                Expanded(child: lower[1]),
              ],
            )
          else
            for (var i = 0; i < lower.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              lower[i],
            ],
        ],
      ),
    );
  }
}

class _ReminderBox extends StatelessWidget {
  final Dog dog;
  final Entry entry;
  final VoidCallback onTap;
  const _ReminderBox({
    required this.dog,
    required this.entry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final days = _daysFromToday(entry.nextDate!);
    final what = _entryLabel(entry);
    final text = switch (days) {
      0 => l10n.msgOggiEPrevistoWhatPerName(what, _kName),
      1 => l10n.msgDomaniEPrevistoWhatPerName(what, _kName),
      _ => l10n.msgTraNGiorniEPrevistoWhatPer('${days.abs()}', what, _kName),
    };
    final parts = text.split(_kName);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: BauPanel(
          color: const Color(0xffd8f3ee),
          stitch: const Color(0xff7fcfc2),
          radius: 26,
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Image.asset(
                  'assets/muffin_promemoria.webp',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_outlined,
                          size: 20,
                          color: Color(0xff0e9184),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            l10n.msgMuffinTiRicorda,
                            style: const TextStyle(
                              fontFamily: 'Baloo2',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: BauDesign.brown,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontFamily: 'Baloo2',
                          fontSize: 14,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          color: BauDesign.brown,
                        ),
                        children: [
                          TextSpan(text: parts.first),
                          if (parts.length > 1) ...[
                            TextSpan(
                              text: dog.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            TextSpan(text: parts.sublist(1).join(_kName)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const BauChevron(),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoxTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? link;
  final VoidCallback? onLink;
  const _BoxTitle({
    required this.icon,
    required this.title,
    this.link,
    this.onLink,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 22, color: BauDesign.action),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Baloo2',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: BauDesign.brown,
          ),
        ),
      ),
      if (link != null)
        GestureDetector(
          onTap: onLink,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              link!,
              style: const TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: BauDesign.action,
              ),
            ),
          ),
        ),
    ],
  );
}

class _ActivitiesBox extends StatelessWidget {
  final List<(Dog, Entry)> items;
  const _ActivitiesBox({required this.items});

  @override
  Widget build(BuildContext context) => BauPanel(
    color: BauDesign.cream,
    radius: 26,
    padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BoxTitle(icon: Icons.calendar_month, title: l10n.msgProssimeAttivita),
        const SizedBox(height: 6),
        for (final (dog, e) in items)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openDog(context, dog),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Container(
                    width: 5,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Pal.of(e.type.name),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(typeIcon(e.type), size: 22, color: Pal.of(e.type.name)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '${_entryLabel(e)} · '),
                              TextSpan(
                                text: dog.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            fontFamily: 'Baloo2',
                            fontSize: 14,
                            height: 1.15,
                            fontWeight: FontWeight.w600,
                            color: BauDesign.brown,
                          ),
                        ),
                        Text(
                          '${fmtDate(e.nextDate!)} · ${_when(e.nextDate!)}',
                          style: TextStyle(
                            fontFamily: 'Baloo2',
                            fontSize: 12.5,
                            height: 1.15,
                            color: BauDesign.body.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const BauChevron(size: 24),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _RecentExpensesBox extends StatelessWidget {
  final Map<String, double> month;
  final Map<String, double> year;
  final VoidCallback onTap;
  const _RecentExpensesBox({
    required this.month,
    required this.year,
    required this.onTap,
  });

  Widget _value(String label, Map<String, double> v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          fontFamily: 'Baloo2',
          fontSize: 12.5,
          height: 1.1,
          color: BauDesign.body.color,
        ),
      ),
      for (final amount
          in v.isEmpty
              ? [formatTotals(v)]
              : v.entries.map((e) => formatMoney(e.value, e.key)))
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: 'Baloo2',
              fontSize: 19,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: BauDesign.action,
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => BauPanel(
    color: BauDesign.cream,
    radius: 26,
    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BoxTitle(
          icon: Icons.account_balance_wallet_outlined,
          title: l10n.msgSpeseRecenti,
          link: l10n.msgDettaglio,
          onLink: onTap,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: Row(
                  children: [
                    Expanded(child: _value(l10n.msgQuestoMese, month)),
                    Container(
                      width: 1.5,
                      height: 38,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: BauDesign.stitch,
                    ),
                    Expanded(child: _value(l10n.msgUltimi12Mesi, year)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Image.asset(
              'assets/muffin_spese.webp',
              width: 60,
              height: 60,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ],
    ),
  );
}
