import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import 'dog_detail_screen.dart';

const _kName = '\u0001';

void _openDog(BuildContext context, Dog dog) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => DogDetailScreen(dogId: dog.id)),
);

String _entryLabel(Entry e) => e.title.isEmpty ? e.type.singular : e.title;

int _daysFromToday(DateTime date) {
  final now = DateTime.now();
  return DateTime(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
}

String _when(DateTime date) {
  final days = _daysFromToday(date);
  if (days == 0) return tr('oggi');
  if (days == 1) return tr('domani');
  if (days == -1) return tr('ieri');
  return trp(days < 0 ? 'scaduto da {n} giorni' : 'tra {n} giorni', {
    'n': days.abs().toString(),
  });
}

/// Box sotto le statistiche della home: promemoria di Muffin, prossime
/// attività e spese recenti. Ogni box sparisce se non ha dati reali.
class HomeBoxes extends StatelessWidget {
  final AppStore store;
  final bool wide;
  final VoidCallback onExpenses;
  const HomeBoxes({
    super.key,
    required this.store,
    required this.wide,
    required this.onExpenses,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming = <(Dog, Entry)>[
      for (final d in store.dogs)
        for (final e in d.upcoming) (d, e),
    ]..sort((a, b) => a.$2.nextDate!.compareTo(b.$2.nextDate!));
    final reminder = upcoming.firstOrNull;

    var month = 0.0;
    var year = 0.0;
    var any = false;
    final yearAgo = DateTime(now.year - 1, now.month, now.day);
    for (final d in store.dogs) {
      for (final e in d.entries) {
        if (e.cost == null || e.cost! <= 0) continue;
        any = true;
        if (e.date.year == now.year && e.date.month == now.month) {
          month += e.cost!;
        }
        if (e.date.isAfter(yearAgo) && !e.date.isAfter(now)) year += e.cost!;
      }
    }

    final limit = DateTime(now.year, now.month, now.day + 31);
    final tasks = upcoming
        .where((x) => x.$2.nextDate!.isBefore(limit))
        .toList();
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
    final template = switch (days) {
      0 => 'Oggi è previsto: {what} per {name}',
      1 => 'Domani è previsto: {what} per {name}',
      _ => 'Tra {n} giorni è previsto: {what} per {name}',
    };
    final text = trp(template, {
      'what': _entryLabel(entry),
      'name': _kName,
      'n': days.abs().toString(),
    });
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
                            tr('Muffin ti ricorda!'),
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
                              text: dog.name,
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
        _BoxTitle(icon: Icons.calendar_month, title: tr('Prossime attività')),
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
                                text: dog.name,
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
  final double month;
  final double year;
  final VoidCallback onTap;
  const _RecentExpensesBox({
    required this.month,
    required this.year,
    required this.onTap,
  });

  Widget _value(String label, double v) => Column(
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
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          fmtEuro(v),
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
          title: tr('Spese recenti'),
          link: tr('Dettaglio'),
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
                    Expanded(child: _value(tr('Questo mese'), month)),
                    Container(
                      width: 1.5,
                      height: 38,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: BauDesign.stitch,
                    ),
                    Expanded(child: _value(tr('Ultimi 12 mesi'), year)),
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
