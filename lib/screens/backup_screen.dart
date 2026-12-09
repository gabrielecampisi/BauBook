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
    if (_busy) return;
    // Nel browser non c'è un foglio di condivisione affidabile per i file:
    // il backup diventa un download.
    if (kIsWeb) return _backupLocal();
    setState(() => _busy = true);
    try {
      final pw = await _askPassword();
      if (pw == null || !mounted) return;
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backupLocal() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pw = await _askPassword();
      if (pw == null || !mounted) return;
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
        if (mounted) {
          _msg(kIsWeb ? 'Backup scaricato' : 'Backup salvato sul dispositivo');
        }
      }
    } catch (e) {
      if (mounted) _msg(trp('Backup non riuscito: {e}', {'e': _clean(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
      if (mounted) {
        await store.completeWizard();
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          final message = r.message;
          // Dopo il ripristino si torna subito alla Home con i nuovi dati.
          Navigator.of(context).popUntil((route) => route.isFirst);
          messenger.showSnackBar(SnackBar(content: Text(message)));
        }
      }
    } catch (e) {
      if (mounted) _msg(trp('Ripristino non riuscito: {e}', {'e': _clean(e)}));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _toggleAutomatic(bool enabled) async {
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().setAutoBackup(enabled: enabled);
    } catch (e) {
      if (mounted) _msg(_clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openAutomatic() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AutoBackupScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Scaffold(
      backgroundColor: BauDesign.sky,
      body: Stack(
        children: [
          const Positioned.fill(child: BauBackdrop()),
          SafeArea(
            minimum: const EdgeInsets.only(top: 8),
            child: LayoutBuilder(
              builder: (context, viewport) {
                final width = viewport.maxWidth.clamp(0.0, 620.0).toDouble();
                final inset = width < 390 ? 8.0 : 11.0;
                final scale = (width / 390).clamp(.84, 1.35).toDouble();
                return Center(
                  child: SizedBox(
                    width: width,
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(inset, 4, inset, 24),
                      children: [
                        _BackupHeader(scale: scale),
                        if (_busy)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: LinearProgressIndicator(),
                          ),
                        SizedBox(height: 12 * scale),
                        _BackupTile(
                          scale: scale,
                          icon: Icons.cloud_upload_outlined,
                          color: const Color(0xff169b40),
                          tint: const Color(0xffd5f3d4),
                          title: tr('Backup sul cloud'),
                          subtitle: tr(
                            kIsWeb
                                ? 'Scarica il file e caricalo su Drive, OneDrive o iCloud.'
                                : 'Condividi il file su Drive, OneDrive, iCloud…',
                          ),
                          onTap: _busy ? null : _backup,
                        ),
                        _BackupTile(
                          scale: scale,
                          icon: Icons.storage_rounded,
                          color: const Color(0xff0789df),
                          tint: const Color(0xffd0f4ff),
                          title: tr(
                            kIsWeb ? 'Scarica il backup' : 'Backup locale',
                          ),
                          subtitle: tr(
                            kIsWeb ? 'Salva il file .json sul computer' : 'Salva il file in una cartella del dispositivo',
                          ),
                          onTap: _busy ? null : _backupLocal,
                        ),
                        _BackupTile(
                          scale: scale,
                          icon: Icons.cloud_download_outlined,
                          color: const Color(0xffe77b00),
                          tint: const Color(0xffffeabe),
                          title: tr('Ripristina backup'),
                          subtitle: tr(
                            'Scegli il file dal cloud o dalla memoria del dispositivo',
                          ),
                          onTap: _busy ? null : _restore,
                        ),
                        _BackupTile(
                          scale: scale,
                          icon: Icons.event_repeat_rounded,
                          color: const Color(0xff7851cd),
                          tint: const Color(0xffe9e0ff),
                          title: tr('Copia automatica'),
                          subtitle: store.autoBackupSummary,
                          detail: kIsWeb
                              ? tr(
                                  'Nel browser puoi scaricare una copia quando vuoi',
                                )
                              : store.autoBackupDirLabel,
                          onTap: _busy ? null : _openAutomatic,
                          configuration: Padding(
                            padding: EdgeInsets.only(top: 6 * scale),
                            child: OutlinedButton.icon(
                              key: const ValueKey('automatic-backup-settings'),
                              onPressed: _busy ? null : _openAutomatic,
                              icon: const Icon(
                                Icons.settings_outlined,
                                size: 18,
                              ),
                              label: Text(tr('Impostazioni')),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                foregroundColor: BauDesign.action,
                                backgroundColor: Colors.white,
                                side: const BorderSide(
                                  color: BauDesign.action,
                                  width: 1.4,
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'Baloo2',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(11),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          trailing: kIsWeb
                              ? null
                              : Switch(
                                  value: store.autoBackupEnabled,
                                  activeThumbColor: Colors.white,
                                  activeTrackColor: const Color(0xff0089ec),
                                  onChanged: _busy ? null : _toggleAutomatic,
                                ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Testata come nel riferimento: Muffin poggia sul bordo del pannello,
/// con il titolo della pagina nella pillola e solo l'azione Indietro.
class _BackupHeader extends StatelessWidget {
  const _BackupHeader({required this.scale});
  final double scale;

  @override
  Widget build(BuildContext context) {
    final mascot = 110 * scale;
    const backSize = 44.0;
    final mascotLeft = backSize + 6 * scale;
    // Il PNG ha un margine trasparente sotto le zampe (circa il 6%).
    final headerHeight = mascot * .93;
    final title = L10n.code == 'it'
        ? 'Backup e Ripristino'
        : tr('Backup e ripristino');
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          children: [
            SizedBox(height: headerHeight),
            BauPanel(
              key: const ValueKey('backup-hero-panel'),
              color: const Color(0xffdff2fd),
              stitch: const Color(0xff7fbbe0),
              radius: 25 * scale,
              padding: EdgeInsets.fromLTRB(
                13 * scale,
                12 * scale,
                12 * scale,
                12 * scale,
              ),
              child: Row(
                children: [
                  Tooltip(
                    message: tr('Informazioni sul backup'),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _showBackupInformation(context),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _BackupIcon(
                              icon: Icons.cloud_sync_outlined,
                              color: const Color(0xff0871d0),
                              tint: const Color(0xffe6f8ff),
                              size: 51 * scale,
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: BauDesign.action,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.info_outline,
                                  color: Colors.white,
                                  size: 12 * scale,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10 * scale),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Backup e ripristino'),
                          style: BauDesign.title.copyWith(
                            fontSize: 22 * scale,
                            height: 1.08,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2 * scale),
                        Text(
                          tr(
                            'Salva una copia dei tuoi dati e ripristinala quando vuoi.',
                          ),
                          style: TextStyle(
                            color: const Color(0xff493b3b),
                            fontSize: 13.5 * scale,
                            height: 1.18,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: 0,
          left: mascotLeft,
          width: mascot,
          height: mascot,
          child: IgnorePointer(
            child: Image.asset(
              'assets/muffin_backup.webp',
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Positioned(top: 16 * scale, left: 0, child: const BauBackButton()),
        Positioned(
          top: 16 * scale,
          left: mascotLeft + mascot + 4 * scale,
          right: 0,
          height: 44,
          child: BauTitle(title),
        ),
      ],
    );
  }
}

class _BackupIcon extends StatelessWidget {
  const _BackupIcon({
    required this.icon,
    required this.color,
    required this.tint,
    required this.size,
  });
  final IconData icon;
  final Color color;
  final Color tint;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, tint, Color.lerp(tint, color, .30)!],
      ),
      border: Border.all(
        color: Colors.white.withValues(alpha: .85),
        width: 1.5,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x27462916),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Icon(
      icon,
      size: size * .66,
      color: color,
      shadows: const [
        Shadow(color: Colors.white, offset: Offset(0, 1), blurRadius: 1),
      ],
    ),
  );
}

/// Scheda crema trapuntata con fascia laterale e icona circolare in tinta.
class _BackupTile extends StatelessWidget {
  const _BackupTile({
    required this.scale,
    required this.icon,
    required this.color,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.detail,
    this.configuration,
  });
  final double scale;
  final IconData icon;
  final Color color;
  final Color tint;
  final String title;
  final String subtitle;
  final String? detail;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? configuration;

  @override
  Widget build(BuildContext context) {
    final radius = 23 * scale;
    return Padding(
      padding: EdgeInsets.only(bottom: 7 * scale),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x3600609b),
              blurRadius: 7,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - 2),
          child: Stack(
            children: [
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xfffff8e9), Color(0xfff9ecd4)],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 3,
                bottom: 3,
                left: 3,
                width: 9 * scale,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(radius),
                      bottomLeft: Radius.circular(radius),
                      topRight: Radius.circular(9),
                      bottomRight: Radius.circular(9),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(color, Colors.white, .35)!, color],
                    ),
                  ),
                ),
              ),
              CustomPaint(
                foregroundPainter: BauStitchPainter(
                  radius: radius - 4,
                  color: const Color(0xffcd873c),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: 72 * scale),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16 * scale,
                          10 * scale,
                          10 * scale,
                          10 * scale,
                        ),
                        child: Row(
                          children: [
                            _BackupIcon(
                              icon: icon,
                              color: color,
                              tint: tint,
                              size: 49 * scale,
                            ),
                            SizedBox(width: 10 * scale),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: BauDesign.title.copyWith(
                                      fontSize: 19 * scale,
                                      fontWeight: FontWeight.w800,
                                      height: 1.06,
                                    ),
                                  ),
                                  SizedBox(height: 2 * scale),
                                  Text(
                                    subtitle,
                                    style: TextStyle(
                                      color: const Color(0xff453c43),
                                      fontSize: 13.5 * scale,
                                      height: 1.15,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  if (detail != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        detail!,
                                        style: TextStyle(
                                          color: Pal.muted,
                                          fontSize: 11 * scale,
                                          height: 1.15,
                                        ),
                                      ),
                                    ),
                                  ?configuration,
                                ],
                              ),
                            ),
                            SizedBox(width: 5 * scale),
                            trailing ?? BauChevron(size: 26 * scale),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mantiene accessibili le informazioni originali dall'icona introduttiva,
/// invece di aggiungere una quinta scheda o una barra al fondo.
Future<void> _showBackupInformation(BuildContext context) => showDialog<void>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(tr('Informazioni sul backup')),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          kIsWeb
              ? 'Nel browser il backup scarica un file con animali, vaccini, terapie, pesi, analisi, chiavi API cifrate e modelli AI. Foto e allegati restano sul dispositivo dove sono stati aggiunti.'
              : 'Il backup include animali, vaccini, terapie, pesi, analisi, foto e allegati, più chiavi API (cifrate) e modelli AI. Dal foglio di condivisione scegli Google Drive, OneDrive, iCloud o un altro servizio cloud installato.',
          style: TextStyle(color: Pal.ink, fontSize: 14, height: 1.35),
        ),
        const SizedBox(height: 8),
        Text(
          kIsWeb
              ? 'Il ripristino nel browser recupera i dati; foto e allegati vanno ripristinati dall\'app installata. Il ripristino sostituisce i dati attuali.'
              : 'Il ripristino sostituisce i dati attuali, incluse le chiavi API e i modelli AI. Le chiavi nel file sono cifrate: non si leggono aprendo il backup, ma chi ha l\'app può decifrarle. Conserva il file in un posto sicuro.',
          style: TextStyle(color: Pal.ink, fontSize: 14, height: 1.35),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: Text(tr('Chiudi')),
      ),
    ],
  ),
);
