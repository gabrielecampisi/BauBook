import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../changelog.dart';
import '../l10n.dart';
import '../theme.dart';
import 'backup_screen.dart';
import 'useful_contacts_screen.dart';

/// Pagina di download: la Release lascia scegliere la variante adatta al telefono.
const appDownloadUrl = 'https://github.com/gabrielecampisi/BauBook/releases/latest';

/// Pannello "Altro": utilità che non meritano spazio fisso in home.
Future<void> showMoreSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _MoreSheet(),
    );

/// Donazione PayPal: apre il browser esterno.
Future<void> openDonation(BuildContext context) async {
  final uri = Uri.parse('https://www.paypal.me/gabrielecampisi74');
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('Impossibile aprire PayPal'))));
  }
}

/// Popup con la cronologia delle versioni.
Future<void> showChangelogDialog(BuildContext context) => showDialog(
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
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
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
                            style: TextStyle(
                                fontSize: 12.5, height: 1.35, color: Colors.grey.shade800)),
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

class _MoreSheet extends StatelessWidget {
  const _MoreSheet();

  Future<void> _shareLink(BuildContext context) async {
    await SharePlus.instance.share(ShareParams(
      text: '${tr('BauBook, il libretto sanitario per i tuoi animali')}: $appDownloadUrl',
      subject: 'BauBook',
    ));
  }

  Future<void> _openPage(BuildContext context) async {
    final ok = await launchUrl(Uri.parse(appDownloadUrl), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Impossibile aprire il link'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Pal.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Pal.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Text(tr('Altro'),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700, color: Pal.navy)),
              ),
              IconButton(
                tooltip: tr('Chiudi'),
                icon: const Icon(Icons.close, color: Pal.muted),
                onPressed: () => Navigator.pop(context),
              ),
            ]),
            const SizedBox(height: 4),
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Row(children: [
                  const IconBadge(Icons.qr_code_2, Pal.blue, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('Condividi app'),
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
                      const SizedBox(height: 2),
                      Text(tr('Inquadra il codice con un altro telefono per scaricare BauBook.'),
                          style: TextStyle(
                              fontSize: 12, height: 1.35, color: Colors.grey.shade700)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Pal.line),
                  ),
                  child: QrImageView(data: appDownloadUrl, size: 176, backgroundColor: Colors.white),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _shareLink(context),
                      icon: const Icon(Icons.ios_share, size: 19),
                      label: Text(tr('Condividi link')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openPage(context),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: Text(tr('Apri pagina')),
                    ),
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              padding: const EdgeInsets.all(14),
              onTap: () {
                final nav = Navigator.of(context);
                Navigator.pop(context);
                nav.push(MaterialPageRoute(builder: (_) => const BackupScreen()));
              },
              child: Row(children: [
                const IconBadge(Icons.cloud_sync_outlined, Pal.cyan, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Backup e ripristino'),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
                    const SizedBox(height: 2),
                    Text(tr('Salva o ripristina dati e foto.'),
                        style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade700)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: Pal.cyan),
              ]),
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              padding: const EdgeInsets.all(14),
              onTap: () {
                final nav = Navigator.of(context);
                Navigator.pop(context);
                nav.push(MaterialPageRoute(builder: (_) => const UsefulContactsScreen()));
              },
              child: Row(children: [
                const IconBadge(Icons.contacts_outlined, Pal.cyan, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Contatti Utili'),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
                    const SizedBox(height: 2),
                    Text(tr('Veterinari, toelettatori, pensioni e numeri di emergenza.'),
                        style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade700)),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: Pal.cyan),
              ]),
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              padding: const EdgeInsets.all(14),
              onTap: () {
                Navigator.pop(context);
                openDonation(context);
              },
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
            const SizedBox(height: 12),
            SurfaceCard(
              padding: const EdgeInsets.all(14),
              onTap: () {
                Navigator.pop(context);
                showChangelogDialog(context);
              },
              child: Row(children: [
                const IconBadge(Icons.new_releases_outlined, Pal.sky, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Novità'),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: Pal.navy)),
                    const SizedBox(height: 2),
                    Text(tr('Versioni e cambiamenti di BauBook'),
                        style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade700)),
                  ]),
                ),
                Text('v$appVersion',
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700, color: Pal.muted)),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, color: Pal.muted),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
