import 'package:android_file_picker/android_file_picker.dart'
    show
        AndroidSAFAccessMode,
        AndroidSAFGrant,
        AndroidSAFOptions,
        FilePickerAndroidOptions;

import 'dart:typed_data' show Uint8List;

import 'package:file_picker/file_picker.dart' show FilePicker;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import 'settings_layout.dart';

/// Impostazioni della copia automatica: dove salvare le copie, ogni quanto
/// farle e quante conservarne.
class AutoBackupScreen extends StatefulWidget {
  const AutoBackupScreen({super.key});

  @override
  State<AutoBackupScreen> createState() => _AutoBackupScreenState();
}

class _AutoBackupScreenState extends State<AutoBackupScreen> {
  bool _busy = false;

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _chooseFolder() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final uri = await FilePicker.pickDirectory(
        dialogTitle: tr('Scegli cartella'),
        androidOptions: const FilePickerAndroidOptions(
          safOptions: AndroidSAFOptions(
            grant: AndroidSAFGrant.lifetime,
            accessMode: AndroidSAFAccessMode.readWrite,
          ),
        ),
      );
      if (uri == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
      final store = context.read<AppStore>();
      await store.setAutoBackup(dir: uri.toString());
      final ok = await store.autoBackupIfDue(force: true);
      if (mounted) {
        _msg(
          ok
              ? tr('Copia automatica creata')
              : tr('Non riesco a scrivere nella cartella scelta.'),
        );
      }
    } catch (_) {
      if (mounted) _msg(tr('Non riesco a scrivere nella cartella scelta.'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _useAppFolder() async {
    await context.read<AppStore>().setAutoBackup(dir: '');
    if (mounted) _msg(tr("Cartella privata dell'app"));
  }

  Future<void> _backupNow() async {
    if (_busy) return;
    if (kIsWeb) return _downloadNow();
    setState(() => _busy = true);
    final ok = await context.read<AppStore>().autoBackupIfDue(force: true);
    if (mounted) {
      _msg(
        ok
            ? tr('Copia automatica creata')
            : tr('Non riesco a scrivere nella cartella scelta.'),
      );
      setState(() => _busy = false);
    }
  }

  // Nel browser non esistono cartelle né attività in background: la copia
  // diventa un download, come il backup manuale.
  Future<void> _downloadNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final store = context.read<AppStore>();
      final Uint8List bytes = await store.createBackupBytes();
      final uri = await FilePicker.saveFile(
        fileName: store.backupFileName,
        bytes: bytes,
        mimeType: 'application/json',
        dialogTitle: tr('Salva backup'),
      );
      if (uri != null) {
        await store.markBackup();
        if (mounted) _msg(tr('Backup scaricato'));
      }
    } catch (_) {
      if (mounted) _msg(tr('Non riesco a scrivere nella cartella scelta.'));
    }
    if (mounted) setState(() => _busy = false);
  }

  static const _blue = Color(0xFFDFF2FD);
  static const _blueStitch = Color(0xFF7FBBE0);

  TextStyle get _label =>
      BauDesign.title.copyWith(fontSize: 16, color: BauDesign.brown);

  TextStyle get _small => BauDesign.body.copyWith(
    fontSize: 12.5,
    height: 1.4,
    color: BauDesign.brown,
  );

  Widget _choice<T>({
    required T value,
    required List<T> values,
    required String Function(T) label,
    required Future<void> Function(T) onChanged,
  }) => BauPanel(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        isExpanded: true,
        borderRadius: BorderRadius.circular(14),
        itemHeight: null,
        // Un valore salvato fuori elenco (versioni precedenti) deve restare
        // selezionabile: altrimenti il Dropdown solleva un'asserzione.
        items: [if (!values.contains(value)) value, ...values]
            .map((v) => DropdownMenuItem<T>(value: v, child: Text(label(v))))
            .toList(),
        onChanged: _busy
            ? null
            : (v) {
                if (v != null) onChanged(v);
              },
      ),
    ),
  );

  String _daysLabel(int d) => switch (d) {
    1 => tr('Ogni giorno'),
    7 => tr('Ogni settimana'),
    14 => tr('Ogni 2 settimane'),
    30 => tr('Ogni mese'),
    _ => trp('Ogni {n} giorni', {'n': '$d'}),
  };

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
    child: Text(t, style: _label),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    // Su iOS il selettore di cartelle non esiste: le copie restano nella
    // cartella dell'app, visibile in File perché Info.plist abilita la
    // condivisione dei documenti.
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final last = store.lastAutoBackup == null
        ? tr('Nessuna copia automatica finora')
        : trp('Ultima: {d}', {'d': fmtDate(store.lastAutoBackup!)});
    return SettingsPageLayout(
      title: tr('Copia automatica'),
      children: (width, scale) => [
        SettingsHero(
          asset: 'assets/muffin_backup.webp',
          size: 116 * scale,
          visibleBottom: .936,
          child: BauPanel(
            color: _blue,
            stitch: _blueStitch,
            child: Text(
              tr('Metti al sicuro i dati dei tuoi animali con un backup!'),
              textAlign: TextAlign.center,
              style: BauDesign.body.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: BauDesign.brown,
              ),
            ),
          ),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
        const SizedBox(height: 16),
        if (kIsWeb) ...[
          BauPanel(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconBadge(Icons.language, Pal.blue, size: 42),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    tr(
                      'Nel browser le copie non partono da sole e non si salvano in una cartella: scarica una copia quando vuoi e conservala sul computer o nel cloud.',
                    ),
                    style: _small,
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          BauPanel(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconBadge(Icons.folder_outlined, Pal.blue, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Dove vengono salvate'), style: _label),
                          const SizedBox(height: 3),
                          Text(store.autoBackupDirLabel, style: _small),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  isIOS
                      ? tr(
                          "Su iPhone le copie finiscono nella cartella dell'app, che trovi in "
                          "File > Sul mio iPhone > BauBook > baubook_auto. Restano finché non "
                          "disinstalli l'app.",
                        )
                      : store.autoBackupDir.isEmpty
                      ? tr(
                          "Le copie nella cartella privata non si vedono dal file manager e si "
                          "cancellano disinstallando: scegli una cartella per tenerle fuori dall'app.",
                        )
                      : tr(
                          "Nella cartella scelta le copie restano anche se disinstalli l'app.",
                        ),
                  style: _small,
                ),
                if (!isIOS) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      BauSecondaryButton(
                        label: tr('Scegli cartella'),
                        icon: Icons.folder_open,
                        onTap: _busy ? null : _chooseFolder,
                      ),
                      if (store.autoBackupDir.isNotEmpty)
                        BauSecondaryButton(
                          label: tr("Cartella dell'app"),
                          onTap: _busy ? null : _useAppFolder,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          BauPanel(
            padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
            child: Row(
              children: [
                const Icon(Icons.autorenew, color: Pal.green, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(tr('Attiva la copia automatica'), style: _label),
                ),
                Switch(
                  value: store.autoBackupEnabled,
                  onChanged: _busy
                      ? null
                      : (v) => store.setAutoBackup(enabled: v),
                ),
              ],
            ),
          ),
          SettingsAdaptiveRows(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _title(tr('Ogni quanto')),
                  _choice<int>(
                    value: store.autoBackupDays,
                    values: const [1, 3, 7, 14, 30],
                    label: _daysLabel,
                    onChanged: (v) =>
                        context.read<AppStore>().setAutoBackup(days: v),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _title(tr('Quante copie conservare')),
                  _choice<int>(
                    value: store.autoBackupKeep,
                    values: const [3, 5, 7, 10, 20],
                    label: (k) => trp('{n} copie', {'n': '$k'}),
                    onChanged: (v) =>
                        context.read<AppStore>().setAutoBackup(keep: v),
                  ),
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const IconBadge(
                    Icons.settings_backup_restore,
                    Pal.green,
                    size: 42,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          kIsWeb
                              ? tr('Scarica una copia ora')
                              : tr('Fai una copia ora'),
                          style: _label,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          kIsWeb
                              ? tr('Salva il file .json sul computer')
                              : last,
                          style: _small,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              BauPrimaryButton(
                label: kIsWeb
                    ? tr('Scarica una copia ora')
                    : tr('Fai una copia ora'),
                leading: kIsWeb
                    ? Icons.download_rounded
                    : Icons.settings_backup_restore,
                onTap: _busy ? null : _backupNow,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
