import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../bau_design.dart';
import '../store.dart';
import '../theme.dart';
import 'auto_backup_screen.dart';
import '../l10n.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  /// Messaggio d'errore leggibile: gli errori di backup hanno già un testo chiaro.
  String _clean(Object e) => e is BackupException
      ? e.message
      : e.toString().replaceFirst('Exception: ', '');

  /// null = annullato, '' = senza password.
  Future<String?> _askPassword({bool required = false}) async {
    final c = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(required ? 'Password del backup' : 'Proteggi il backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              required
                  ? 'Questo backup è cifrato: inserisci la password scelta al momento del salvataggio.'
                  : 'Con una password il file viene cifrato (AES-GCM): senza di essa non si può ripristinare. Lascia vuoto per un backup normale.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Theme.of(ctx).hintColor,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(
                labelText: required ? 'Password' : 'Password (opzionale)',
              ),
              onSubmitted: (v) => Navigator.pop(ctx, v),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Annulla')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(required ? 'Sblocca' : 'Continua'),
          ),
        ],
      ),
    );
    if (res == null || !required) return res;
    return res.isEmpty ? null : res;
  }

  Future<void> _backup() async {
    // Nel browser non c'è un foglio di condivisione affidabile per i file:
    // il backup diventa un download.
    if (kIsWeb) return _backupLocal();
    final pw = await _askPassword();
    if (pw == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final store = context.read<AppStore>();
      final name = store.backupFileName;
      final bytes = await store.createBackupBytes(password: pw);
      final r = await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'application/json', name: name),
          ],
          fileNameOverrides: [name],
          subject: 'Backup BauBook',
        ),
      );
      if (r.status != ShareResultStatus.dismissed) await store.markBackup();
    } catch (e) {
      if (mounted) _msg(trp('Backup non riuscito: {e}', {'e': _clean(e)}));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _backupLocal() async {
    final pw = await _askPassword();
    if (pw == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final store = context.read<AppStore>();
      final name = store.backupFileName;
      final bytes = await store.createBackupBytes(password: pw);
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: 'application/json',
        dialogTitle: 'Salva backup',
      );
      if (uri != null) {
        await store.markBackup();
        if (mounted)
          _msg(kIsWeb ? 'Backup scaricato' : 'Backup salvato sul dispositivo');
      }
    } catch (e) {
      if (mounted) _msg(trp('Backup non riuscito: {e}', {'e': _clean(e)}));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _restore() async {
    final store = context.read<AppStore>();
    final picked = await FilePicker.pickFiles();
    if (picked.isEmpty || !mounted) return;
    final file = picked.first;

    // I byte si leggono allo stesso modo su mobile (dal percorso) e sul web
    // (dal blob), così il ripristino non dipende dal file system.
    Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (e) {
      if (mounted) {
        _msg(
          trp('Impossibile leggere il file selezionato: {e}', {'e': _clean(e)}),
        );
      }
      return;
    }
    if (!mounted) return;
    if (bytes.isEmpty) {
      _msg(tr('Il file selezionato è vuoto.'));
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Ripristinare il backup?')),
        content: Text(
          tr(
            'I dati attuali dell\'app saranno sostituiti con quelli del file.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Annulla')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Ripristina')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      RestoreResult r;
      try {
        r = await store.restoreBackupBytes(bytes);
      } on BackupPasswordRequired {
        if (!mounted) return;
        final pw = await _askPassword(required: true);
        if (pw == null) {
          if (mounted) setState(() => _busy = false);
          return;
        }
        r = await store.restoreBackupBytes(bytes, password: pw);
      }
      if (mounted) _msg(r.message);
    } catch (e) {
      if (mounted) _msg(trp('Ripristino non riuscito: {e}', {'e': _clean(e)}));
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _card(
    IconData icon,
    String title,
    String sub,
    VoidCallback onTap, {
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: _busy ? null : onTap,
      child: Row(
        children: [
          IconBadge(icon, color ?? Pal.blue, size: 42),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Pal.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: Pal.blue.withValues(alpha: .6)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const BackButton(),
      title: BauTitle(tr('Backup e ripristino')),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        MuffinPerch(
          message: tr('Metti al sicuro i dati dei tuoi animali con un backup!'),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: Pal.gradient,
              borderRadius: BorderRadius.circular(22),
              boxShadow: cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.cloud_sync_outlined,
                  color: Colors.white.withValues(alpha: .85),
                  size: 26,
                ),
                const SizedBox(height: 12),
                Text(
                  tr('Salva i dati sul tuo cloud'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  kIsWeb
                      ? 'Nel browser il backup scarica un file con animali, vaccini, terapie, pesi, analisi, chiavi API cifrate e modelli AI. Foto e allegati restano sul dispositivo dove sono stati aggiunti.'
                      : 'Il backup include animali, vaccini, terapie, pesi, analisi, foto e allegati, più chiavi API (cifrate) e modelli AI. Dal foglio di condivisione scegli Google Drive, OneDrive, iCloud o un altro servizio cloud installato.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .82),
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: LinearProgressIndicator(),
          ),
        const SizedBox(height: 18),
        if (!kIsWeb)
          _card(
            Icons.cloud_upload_outlined,
            'Backup sul cloud',
            'Condividi il file su Drive, OneDrive, iCloud…',
            _backup,
          ),
        _card(
          Icons.save_alt,
          kIsWeb ? 'Scarica il backup' : 'Backup locale',
          kIsWeb
              ? 'Salva il file .json sul computer'
              : 'Salva il file in una cartella del dispositivo',
          _backupLocal,
        ),
        _card(
          Icons.cloud_download_outlined,
          'Ripristina backup',
          'Scegli il file dal cloud o dalla memoria del dispositivo',
          _restore,
          color: Pal.cyan,
        ),
        if (!kIsWeb)
          _card(
            Icons.settings_backup_restore,
            tr('Copia automatica'),
            '${context.watch<AppStore>().autoBackupSummary} · '
            '${context.watch<AppStore>().autoBackupDirLabel}',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AutoBackupScreen()),
            ),
            color: Pal.green,
          ),
        const SizedBox(height: 6),
        SurfaceCard(
          color: Pal.tint,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 18, color: Pal.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  kIsWeb
                      ? 'Il ripristino nel browser recupera i dati; foto e allegati vanno ripristinati dall\'app installata. Il ripristino sostituisce i dati attuali.'
                      : 'Il ripristino sostituisce i dati attuali, incluse le chiavi API e i modelli AI. Le chiavi nel file sono cifrate: non si leggono aprendo il backup, ma chi ha l\'app può decifrarle. Conserva il file in un posto sicuro.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: Colors.grey.shade800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
