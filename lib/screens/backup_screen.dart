import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show Uint8List, kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../ios_local_backups.dart';
import '../android_local_backups.dart';

import '../utils.dart';
import '../bau_design.dart';
import '../appearance.dart';
import '../store.dart';
import '../theme.dart';
import 'auto_backup_screen.dart';
import 'settings_layout.dart';
import '../l10n.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;
  bool _dialogOpen = false;

  void _msg(String t, BauToastKind kind) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(muffinToast(content: Text(t), kind: kind));

  /// Messaggio d'errore leggibile: gli errori di backup hanno già un testo chiaro.
  String _clean(Object e) {
    if (e is BackupException) return e.message;
    debugPrint('Backup operation failed: ${e.runtimeType}');
    return l10n.msgImpossibileCompletareLaRichiestaRiprova;
  }

  /// null = annullato; password vuota = backup senza password e senza chiavi.
  Future<({String password, bool includeApiKeys})?> _askPassword({
    bool required = false,
  }) async {
    final c = TextEditingController();
    var includeApiKeys = true;
    final res = await showDialog<({String password, bool includeApiKeys})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          void submit() => Navigator.pop(ctx, (
            password: c.text,
            includeApiKeys: c.text.isNotEmpty && includeApiKeys,
          ));
          return AlertDialog(
            scrollable: true,
            title: Text(
              required ? l10n.msgPasswordDelBackup : l10n.msgProteggiIlBackup,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  required
                      ? l10n.msgQuestoBackupECifratoInserisciLaPassword
                      : l10n.msgConUnaPasswordIlFileVieneCifrato,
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
                    labelText: required
                        ? l10n.msgPassword
                        : l10n.msgPasswordOpzionale,
                  ),
                  onChanged: required ? null : (_) => update(() {}),
                  onSubmitted: (_) => submit(),
                ),
                if (!required) ...[
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.backupIncludeApiKeys),
                    value: c.text.isNotEmpty && includeApiKeys,
                    onChanged: c.text.isEmpty
                        ? null
                        : (v) => update(() => includeApiKeys = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  Text(l10n.backupKeysRequirePassword),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.msgAnnulla),
              ),
              TextButton(
                onPressed: submit,
                child: Text(required ? l10n.msgSblocca : l10n.msgContinua),
              ),
            ],
          );
        },
      ),
    );
    disposeLater([c]);
    if (required && res?.password.isEmpty == true) return null;
    return res;
  }

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // Senza API cloud: File apre il provider installato scelto dall'utente.
  Future<void> _backup() => _backupTo(cloud: true);

  Future<void> _backupLocal() => _backupTo(cloud: false);

  Future<void> _backupTo({required bool cloud}) async {
    if (_busy || _dialogOpen) return;
    _dialogOpen = true;
    try {
      final pw = await _askPassword();
      if (pw == null || !mounted) return;
      setState(() => _busy = true);
      final store = context.read<AppStore>();
      final name = store.backupFileName;
      final bytes = await store.createBackupBytes(
        password: pw.password,
        includeApiKeys: pw.includeApiKeys,
      );
      final local = _isIOS && !cloud;
      if (local) {
        final backups = IosLocalBackups(
          await getApplicationDocumentsDirectory(),
        );
        await backups.save(bytes, name);
      } else if (_isAndroid && !cloud) {
        if (!await AndroidLocalBackups.save(bytes, name)) return;
      } else {
        final uri = await FilePicker.saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: 'application/json',
          dialogTitle: l10n.msgSalvaBackup,
        );
        if (uri == null) return;
      }
      await store.markBackup();
      if (mounted) {
        _msg(
          local
              ? l10n.iosLocalBackupSaved
              : _isAndroid && !cloud
              ? l10n.msgBackupSalvatoSulDispositivo
              : kIsWeb
              ? l10n.msgBackupScaricato
              : l10n.backupSavedDestination,
          BauToastKind.success,
        );
      }
    } catch (e) {
      if (mounted) {
        _msg(l10n.msgBackupNonRiuscitoE(_clean(e)), BauToastKind.error);
      }
    } finally {
      _dialogOpen = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() => _restoreFrom(cloud: false);

  Future<void> _restoreCloud() => _restoreFrom(cloud: true);

  Future<void> _restoreFrom({required bool cloud}) async {
    if (_busy || _dialogOpen) return;
    _dialogOpen = true;
    try {
      await _restoreInternal(cloud: cloud);
    } catch (error) {
      if (mounted) {
        _msg(l10n.msgRipristinoNonRiuscitoE(_clean(error)), BauToastKind.error);
      }
    } finally {
      _dialogOpen = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<File?> _chooseLocalBackup() async {
    final backups = IosLocalBackups(await getApplicationDocumentsDirectory());
    // Create the import folder even if there are no previous manual backups.
    final copies = await backups.list();
    if (!mounted) return null;
    return showDialog<File>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.msgRipristinaBackup),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.iosLocalRestoreInstructions),
            const SizedBox(height: 12),
            if (copies.isEmpty) Text(l10n.iosLocalRestoreEmpty),
            for (final file in copies)
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(p.basename(file.path)),
                onTap: () => Navigator.pop(ctx, file),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.msgAnnulla),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreInternal({required bool cloud}) async {
    final store = context.read<AppStore>();
    // Both routes feed exactly the same validation/decryption/restore pipeline.
    Uint8List bytes;
    try {
      if (_isIOS && !cloud) {
        final file = await _chooseLocalBackup();
        if (file == null || !mounted) return;
        bytes = await file.readAsBytes();
      } else if (_isAndroid && !cloud) {
        final restored = await AndroidLocalBackups.restore();
        if (restored == null || !mounted) return;
        bytes = restored;
      } else {
        final picked = await FilePicker.pickFiles();
        if (picked.isEmpty || !mounted) return;
        bytes = await picked.first.readAsBytes();
      }
    } catch (e) {
      if (mounted) {
        _msg(
          l10n.msgImpossibileLeggereIlFileSelezionatoE(_clean(e)),
          BauToastKind.error,
        );
      }
      return;
    }
    if (!mounted) return;
    if (bytes.isEmpty) {
      _msg(l10n.msgIlFileSelezionatoEVuoto, BauToastKind.warning);
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l10n.msgRipristinareIlBackup),
        content: Text(l10n.msgIDatiAttualiDellAppSarannoSostituiti),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.msgAnnulla),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.msgRipristina),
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
        r = await store.restoreBackupBytes(bytes, password: pw.password);
      }
      if (mounted) {
        await store.completeWizard();
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          final message = r.message;
          // Dopo il ripristino si torna subito alla Home con i nuovi dati.
          Navigator.of(context).popUntil((route) => route.isFirst);
          messenger.showSnackBar(
            muffinToast(
              content: Text(message),
              kind:
                  r.skippedEntries > 0 ||
                      r.skippedFiles > 0 ||
                      r.preservedCustomProvider ||
                      r.settingsRestoreFailed
                  ? BauToastKind.warning
                  : BauToastKind.success,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _msg(l10n.msgRipristinoNonRiuscitoE(_clean(e)), BauToastKind.error);
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _toggleAutomatic(bool enabled) async {
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().setAutoBackup(enabled: enabled);
    } catch (e) {
      if (mounted) _msg(_clean(e), BauToastKind.error);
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
    return SettingsPageLayout(
      title: L10n.code == 'it'
          ? 'Backup e Ripristino'
          : l10n.msgBackupERipristino,
      children: (width, scale) => [
        _BackupHeader(scale: scale),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        SizedBox(height: 12 * scale),
        SettingsAdaptiveRows(
          children: [
            _BackupTile(
              scale: scale,
              icon: Icons.storage_rounded,
              color: const Color(0xff0789df),
              tint: const Color(0xffd0f4ff),
              title: l10n.msgBackupLocale,
              subtitle: (kIsWeb
                  ? l10n.msgSalvaIlFileJsonSulComputer
                  : _isIOS
                  ? l10n.iosLocalBackupHint
                  : l10n.msgSalvaIlFileInUnaCartellaDel),
              onTap: _busy ? null : _backupLocal,
            ),
            _BackupTile(
              scale: scale,
              icon: Icons.folder_open_outlined,
              color: const Color(0xffe77b00),
              tint: const Color(0xffffeabe),
              title: l10n.localRestoreTitle,
              subtitle: l10n.localRestoreHint,
              onTap: _busy ? null : _restore,
            ),
            _BackupTile(
              scale: scale,
              icon: Icons.cloud_upload_outlined,
              color: const Color(0xff169b40),
              tint: const Color(0xffd5f3d4),
              title: l10n.msgBackupSulCloud,
              subtitle: (kIsWeb
                  ? l10n.msgScaricaIlFileECaricaloSuDrive
                  : l10n.cloudSaveHint),
              onTap: _busy ? null : _backup,
            ),
            _BackupTile(
              scale: scale,
              icon: Icons.cloud_download_rounded,
              color: const Color(0xff0789df),
              tint: const Color(0xffd0f4ff),
              title: l10n.cloudRestore,
              subtitle: kIsWeb
                  ? l10n.cloudRestoreWebHint
                  : l10n.cloudRestoreHint,
              onTap: _busy ? null : _restoreCloud,
            ),
            _BackupTile(
              scale: scale,
              icon: Icons.event_repeat_rounded,
              color: const Color(0xff7851cd),
              tint: const Color(0xffe9e0ff),
              title: l10n.msgCopiaAutomatica,
              subtitle: store.autoBackupSummary,
              detail: kIsWeb
                  ? l10n.msgNelBrowserPuoiScaricareUnaCopiaQuando
                  : store.autoBackupDirLabel,
              onTap: _busy ? null : _openAutomatic,
              configuration: Padding(
                padding: EdgeInsets.only(top: 6 * scale),
                child: OutlinedButton.icon(
                  key: const ValueKey('automatic-backup-settings'),
                  onPressed: _busy ? null : _openAutomatic,
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: Text(l10n.msgImpostazioni),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    foregroundColor: BauDesign.action,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: BauDesign.action, width: 1.4),
                    textStyle: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(11)),
                    ),
                  ),
                ),
              ),
              trailing: Switch(
                value: store.autoBackupEnabled,
                activeThumbColor: Colors.white,
                activeTrackColor: const Color(0xff0089ec),
                onChanged: _busy ? null : _toggleAutomatic,
              ),
            ),
          ],
        ),
      ],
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
    return SettingsHero(
      asset: 'assets/muffin_backup.webp',
      size: 116 * scale,
      visibleBottom: .936,
      child: BauPanel(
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
              message: l10n.msgInformazioniSulBackup,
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
                    l10n.msgBackupERipristino,
                    style: BauDesign.title.copyWith(
                      fontSize: 22 * scale,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 2 * scale),
                  Text(
                    l10n.msgSalvaUnaCopiaDeiTuoiDatiE,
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
    final palette = BauPalette.of(context);
    final radius = palette.corner(23 * scale);
    final compact =
        MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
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
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: palette.surfaceGradient(
                      const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xfffff8e9), Color(0xfff9ecd4)],
                      ),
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
                  color: palette.outline(const Color(0xffcd873c)),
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
                                  if (!compact || trailing == null) ...[
                                    ?configuration,
                                  ] else ...[
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [?configuration, trailing!],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            SizedBox(width: 5 * scale),
                            if (trailing == null)
                              BauChevron(size: 26 * scale)
                            else if (!compact)
                              trailing!,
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
    title: Text(l10n.msgInformazioniSulBackup),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          (kIsWeb
              ? l10n.msgNelBrowserIlBackupScaricaUnFile
              : l10n.msgIlBackupIncludeAnimaliVacciniTerapiePesi),
          style: TextStyle(color: Pal.ink, fontSize: 14, height: 1.35),
        ),
        const SizedBox(height: 8),
        Text(
          (kIsWeb
              ? l10n.msgIlRipristinoNelBrowserRecuperaIDati
              : l10n.msgIlRipristinoSostituisceIDatiAttualiIncluse),
          style: TextStyle(color: Pal.ink, fontSize: 14, height: 1.35),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: Text(l10n.msgChiudi),
      ),
    ],
  ),
);
