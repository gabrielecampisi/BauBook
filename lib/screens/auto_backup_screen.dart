import 'package:android_file_picker/android_file_picker.dart'
    show
        AndroidSAFAccessMode,
        AndroidSAFGrant,
        AndroidSAFOptions,
        FilePickerAndroidOptions;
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

  Widget _rowCard(
    IconData icon,
    String title,
    String sub,
    VoidCallback onTap, {
    Color? color,
  }) => SurfaceCard(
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
  );

  Widget _choice<T>({
    required T value,
    required List<T> values,
    required String Function(T) label,
    required Future<void> Function(T) onChanged,
  }) => SurfaceCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        isExpanded: true,
        borderRadius: BorderRadius.circular(14),
        items: values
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

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    // Su iOS il selettore di cartelle non esiste: le copie restano nella
    // cartella dell'app, visibile in File perché Info.plist abilita la
    // condivisione dei documenti.
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: BauTitle(tr('Copia automatica')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          MuffinPerch(
            message: tr(
              'Metti al sicuro i dati dei tuoi animali con un backup!',
            ),
            child: SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconBadge(
                        Icons.folder_outlined,
                        Pal.blue,
                        size: 42,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('Dove vengono salvate'),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: Pal.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              store.autoBackupDirLabel,
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: Pal.muted,
                              ),
                            ),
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
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!isIOS)
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _chooseFolder,
                            icon: const Icon(Icons.folder_open, size: 19),
                            label: Text(tr('Scegli cartella')),
                          ),
                        ),
                        if (store.autoBackupDir.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: _busy ? null : _useAppFolder,
                            child: Text(tr("Cartella dell'app")),
                          ),
                        ],
                      ],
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
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
            child: Row(
              children: [
                const Icon(Icons.autorenew, color: Pal.green, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('Attiva la copia automatica'),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Pal.ink,
                    ),
                  ),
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
          const SizedBox(height: 18),
          SectionHeader(
            tr('Ogni quanto'),
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          ),
          _choice<int>(
            value: store.autoBackupDays,
            values: const [1, 3, 7, 14, 30],
            label: _daysLabel,
            onChanged: (v) => context.read<AppStore>().setAutoBackup(days: v),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            tr('Quante copie conservare'),
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          ),
          _choice<int>(
            value: store.autoBackupKeep,
            values: const [3, 5, 7, 10, 20],
            label: (k) => trp('{n} copie', {'n': '$k'}),
            onChanged: (v) => context.read<AppStore>().setAutoBackup(keep: v),
          ),
          const SizedBox(height: 18),
          _rowCard(
            Icons.settings_backup_restore,
            tr('Fai una copia ora'),
            store.lastAutoBackup == null
                ? tr('Nessuna copia automatica finora')
                : trp('Ultima: {d}', {'d': fmtDate(store.lastAutoBackup!)}),
            _backupNow,
            color: Pal.green,
          ),
        ],
      ),
    );
  }
}
