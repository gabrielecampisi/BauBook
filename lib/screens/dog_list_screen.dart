import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../changelog.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'assistant_screen.dart';
import 'backup_screen.dart';
import 'dog_detail_screen.dart';
import 'dog_form_screen.dart';
import '../l10n.dart';

class DogListScreen extends StatelessWidget {
  const DogListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final overdue = store.dogs.fold<int>(0, (s, d) => s + d.overdue.length);
    final soon = store.dogs.fold<int>(
        0, (s, d) => s + d.upcoming.where((e) => e.nextDate!.difference(d0).inDays <= 7).length);
    return Scaffold(
      floatingActionButton: const AssistantButton(size: 56),
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.zero,
          children: [
            _Header(store: store, overdue: overdue, soon: soon),
            const AccentLine(),
            if (store.backupDue)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: SurfaceCard(
                  color: const Color(0xFFFFF7E6),
                  padding: const EdgeInsets.all(14),
                  onTap: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen())),
                  child: Row(children: [
                    const IconBadge(Icons.cloud_upload_outlined, Pal.orange, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('Fai un backup'),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
                        const SizedBox(height: 2),
                        Text(tr('Non perdere foto e dati: tocca per salvarli ora.'),
                            style: const TextStyle(fontSize: 12, height: 1.35, color: Pal.warn)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: Pal.orange),
                  ]),
                ),
              ),
            SectionHeader(
              tr('I tuoi cani'),
              subtitle: store.dogs.isEmpty
                  ? tr('Aggiungi il primo cane per iniziare')
                  : '${store.dogs.length} ${store.dogs.length == 1 ? 'libretto' : 'libretti'} salvati sul dispositivo',
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
              trailing: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  minimumSize: const Size(0, 40),
                  textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const DogFormScreen())),
                icon: const Icon(Icons.add, size: 20),
                label: Text(tr('Aggiungi')),
              ),
            ),
            if (store.dogs.isEmpty)
              EmptyState(
                icon: Icons.pets,
                title: tr('Nessun cane ancora'),
                message: tr('Crea il libretto con anagrafica, vaccini, terapie e scadenze.'),
                action: FilledButton.icon(
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const DogFormScreen())),
                  icon: const Icon(Icons.add),
                  label: Text(tr('Aggiungi cane')),
                ),
              )
            else
              for (final d in store.dogs)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _DogCard(dog: d),
                ),
            if (store.dogs.isNotEmpty)
              NavyBand(
                title: tr('Azioni rapide'),
                subtitle: tr('Registra qualcosa per tutti i cani'),
                child: Row(children: [
                  Expanded(
                    child: _Tile(
                      icon: Icons.bug_report_outlined,
                      label: tr('Antiparassitario a tutti'),
                      onTap: () => showEntrySheet(context, null, EntryType.parasite, forAll: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Tile(
                      icon: Icons.person_outline,
                      label: 'Dati proprietario',
                      onTap: () => _contactDialog(context, owner: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Tile(
                      icon: Icons.local_hospital_outlined,
                      label: 'Dati veterinario',
                      onTap: () => _contactDialog(context, owner: false),
                    ),
                  ),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: SurfaceCard(
                padding: const EdgeInsets.all(14),
                onTap: () => _openDonation(context),
                child: Row(children: [
                  const IconBadge(Icons.favorite, Pal.pink, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Fai una donazione'),
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
                      const SizedBox(height: 2),
                      Text(
                          tr("Se vi piace l'app, considerate una piccola donazione per supportare gli sviluppi."),
                          style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade700)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: Pal.pink),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Center(
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: const Size(0, 30),
                  ),
                  onPressed: () => _showChangelog(context),
                  child: Text('v$appVersion · ${tr('Novità')}',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
                ),
              ),
            ),
            const SizedBox(height: 96),
          ],
        ),
        Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).padding.top,
            child: const ColoredBox(color: Pal.navy)),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final AppStore store;
  final int overdue;
  final int soon;
  const _Header({required this.store, required this.overdue, required this.soon});

  /// Saluto con il solo nome del proprietario, se impostato su almeno un cane.
  String get _greeting {
    final owner = store.dogs
        .map((d) => d.ownerName.trim())
        .where((n) => n.isNotEmpty)
        .firstOrNull;
    if (owner == null) return tr('Ciao! 🐾');
    return '${tr('Ciao')} ${owner.split(RegExp(r'\s+')).first}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(gradient: Pal.gradient),
      child: Stack(children: [
        Positioned(
          right: -44,
          top: -46,
          child: Icon(Icons.pets, size: 200, color: Colors.white.withValues(alpha: .07)),
        ),
        Positioned(
          left: -60,
          bottom: -80,
          child: Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: .05),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(18, MediaQuery.of(context).padding.top + 12, 10, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Image.asset('assets/app_icon.png', width: 36, height: 36),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Text('BauBook',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.3)),
              ),
              Material(
                color: Colors.white.withValues(alpha: .14),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: IconButton(
                  tooltip: tr('Backup e ripristino'),
                  color: Colors.white,
                  icon: const Icon(Icons.cloud_sync_outlined, size: 21),
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen())),
                ),
              ),
            ]),
            const SizedBox(height: 26),
            Text(_greeting,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.6,
                    height: 1.1)),
            const SizedBox(height: 6),
            Text(tr('Scegli il cane di cui vuoi consultare il libretto.'),
                style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 13.5, height: 1.35)),
            if (store.dogs.isNotEmpty) ...[
              const SizedBox(height: 18),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _Stat(Icons.pets, '${store.dogs.length}',
                    store.dogs.length == 1 ? tr('cane') : tr('cani')),
                if (soon > 0) _Stat(Icons.event_outlined, '$soon', tr('entro 7 giorni')),
                if (overdue > 0)
                  _Stat(Icons.warning_amber_rounded, '$overdue', tr('scadute'), warn: true),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Popup con la cronologia delle versioni.
Future<void> _showChangelog(BuildContext context) => showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(children: [
          const Icon(Icons.new_releases_outlined, size: 20, color: Pal.blue),
          const SizedBox(width: 8),
          Text(tr('Novità')),
        ]),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final r in changelog) ...[
                Row(children: [
                  Text('v${r.version}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
                  const Spacer(),
                  Text(r.date, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
                ]),
                const SizedBox(height: 6),
                for (final line in r.changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('•  ', style: TextStyle(fontSize: 12.5, color: Pal.blue)),
                      Expanded(
                        child: Text(line,
                            style: TextStyle(fontSize: 12.5, height: 1.35, color: Colors.grey.shade800)),
                      ),
                    ]),
                  ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Chiudi'))),
        ],
      ),
    );

/// Donazione PayPal: apre il browser esterno.
Future<void> _openDonation(BuildContext context) async {
  final uri = Uri.parse(
      'https://www.paypal.com/donate/?business=gabriele.campisi%40gmail.com&currency_code=EUR&item_name=BauBook');
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Impossibile aprire PayPal')));
  }
}

Future<void> _contactDialog(BuildContext context, {required bool owner}) async {
  final store = context.read<AppStore>();
  final last = store.dogs.isEmpty ? null : store.dogs.last;
  final name = TextEditingController(text: owner ? last?.ownerName : last?.vetName);
  final phone = TextEditingController(text: owner ? last?.ownerPhone : last?.vetPhone);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(owner ? 'Proprietario per tutti i cani' : 'Veterinario per tutti i cani'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: owner ? 'Proprietario' : 'Veterinario'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: tr('Telefono')),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Annulla'))),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Applica a tutti'))),
      ],
    ),
  );
  if (ok != true) return;
  if (owner) {
    await store.setOwnerForAll(name.text.trim(), phone.text.trim());
  } else {
    await store.setVetForAll(name.text.trim(), phone.text.trim());
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Dati aggiornati per tutti i cani'))));
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final bool warn;
  const _Stat(this.icon, this.value, this.label, {this.warn = false});

  @override
  Widget build(BuildContext context) {
    final fg = warn ? Pal.red : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: warn ? Pal.warnBg : Colors.white.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: warn ? Pal.red.withValues(alpha: .2) : Colors.white.withValues(alpha: .16)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 6),
        Text('$value $label',
            style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(children: [
              IconBadge(icon, Pal.blue, size: 40),
              const SizedBox(height: 10),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Pal.navy, fontWeight: FontWeight.w700, fontSize: 12, height: 1.3)),
            ]),
          ),
        ),
      );
}

/// Quanto manca (o da quanto è scaduto): "oggi", "domani", "tra 9 g", "scaduto da 32 g".
String _distance(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final days = day.difference(today).inDays;
  if (days == 0) return 'oggi';
  if (days == 1) return 'domani';
  if (days == -1) return 'ieri';
  return days < 0 ? 'scaduto da ${-days} g' : 'tra $days g';
}

class DogAvatar extends StatelessWidget {
  final Dog dog;
  final double radius;
  const DogAvatar(this.dog, {super.key, this.radius = 30});

  @override
  Widget build(BuildContext context) {
    final side = radius * 2;
    final file = dog.photoPath != null && File(dog.photoPath!).existsSync() ? File(dog.photoPath!) : null;
    return Container(
      width: side,
      height: side,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(side * .32),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(side * .27),
        child: Container(
          color: Pal.tint,
          child: file == null
              ? Icon(Icons.pets, color: Pal.blue, size: side * .45)
              : Image.file(file, fit: BoxFit.cover, width: side, height: side),
        ),
      ),
    );
  }
}

class _DogCard extends StatelessWidget {
  final Dog dog;
  const _DogCard({required this.dog});

  @override
  Widget build(BuildContext context) {
    // Prossima attività solo se entro 10 giorni (le scadute restano sempre).
    final now = DateTime.now();
    final limit = DateTime(now.year, now.month, now.day).add(const Duration(days: 10));
    final next = dog.upcoming.where((e) => !e.nextDate!.isAfter(limit)).firstOrNull;
    final expired = dog.overdue.firstOrNull;
    String label(Entry e) => e.title.isEmpty ? e.type.singular : e.title;
    final status = expired != null
        ? (
            icon: Icons.warning_amber_rounded,
            color: Pal.red,
            text: '${label(expired)} · ${_distance(expired.nextDate!)}'
          )
        : next == null
            ? null
            : (
                icon: Icons.schedule,
                color: Pal.orange,
                text: '${label(next)} · ${_distance(next.nextDate!)}'
              );
    // Banda a sinistra: rosso se c'è una scadenza, altrimenti colore per sesso.
    final accent = expired != null
        ? Pal.red
        : dog.sex == 'Femmina'
            ? Pal.pink
            : dog.sex == 'Maschio'
                ? Pal.sky
                : null;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      accent: accent,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DogDetailScreen(dogId: dog.id))),
      child: Row(children: [
        DogAvatar(dog, radius: 36),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dog.name,
                style: const TextStyle(
                    color: Pal.ink, fontSize: 17.5, fontWeight: FontWeight.w700, letterSpacing: -.2)),
            const SizedBox(height: 3),
            Text('${dog.breed.isEmpty ? 'Meticcio' : dog.breed} · ${dog.age}',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5)),
            if (status != null)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: status.color.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(status.icon, size: 13, color: status.color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(status.text,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5,
                              height: 1.15,
                              color: status.color,
                              fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(width: 6),
        Icon(Icons.chevron_right, color: Pal.blue.withValues(alpha: .55), size: 22),
      ]),
    );
  }
}
