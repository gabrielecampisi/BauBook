import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../store.dart';
import '../regional_formats.dart';

String languageLabel(String pref) =>
    pref == L10n.system ? l10n.msgSistema : L10n.nativeNames[pref]!;

Future<void> chooseLanguage(BuildContext context) {
  final store = context.read<AppStore>();
  return showDialog<void>(
    context: context,
    builder: (_) => _LanguageFormatsDialog(store: store),
  );
}

class _LanguageFormatsDialog extends StatefulWidget {
  const _LanguageFormatsDialog({required this.store});
  final AppStore store;

  @override
  State<_LanguageFormatsDialog> createState() => _LanguageFormatsDialogState();
}

class _LanguageFormatsDialogState extends State<_LanguageFormatsDialog> {
  bool _saving = false;

  Future<void> _save(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showSaveError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final prefs = store.regionalFormats;
    Future<void> update({
      WeightUnit? weight,
      DistanceUnit? distance,
      VolumeUnit? volume,
      String? currency,
    }) => _save(() {
      final current = store.regionalFormats;
      return store.setRegionalFormats(
        RegionalFormats(
          weight: weight ?? current.weight,
          distance: distance ?? current.distance,
          volume: volume ?? current.volume,
          currency: currency ?? current.currency,
        ),
      );
    });

    Widget choice<T>(
      String label,
      T value,
      List<T> options,
      String Function(T) name,
      ValueChanged<T> changed,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<T>(
        key: ValueKey((label, value)),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final option in options)
            DropdownMenuItem(
              value: option,
              child: Text(name(option), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: _saving
            ? null
            : (v) {
                if (v != null) changed(v);
              },
      ),
    );
    return AlertDialog(
      backgroundColor: BauDesign.cream,
      title: Text(l10n.regionalTitle, style: BauDesign.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final pref in [L10n.system, ...L10n.supported])
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: pref == store.languagePreference,
                child: ListTile(
                  key: ValueKey('language-$pref'),
                  minVerticalPadding: 12,
                  title: Text(
                    languageLabel(pref),
                    style: BauDesign.body.copyWith(
                      fontWeight: pref == store.languagePreference
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                  trailing: pref == store.languagePreference
                      ? const Icon(Icons.check_circle, color: BauDesign.action)
                      : null,
                  onTap: _saving || pref == store.languagePreference
                      ? null
                      : () => _save(() => store.setLanguage(pref)),
                ),
              ),
            const Divider(),
            choice(
              l10n.regionalWeight,
              prefs.weight,
              WeightUnit.values,
              (v) => v == WeightUnit.kg ? 'kg' : l10n.regionalPounds,
              (v) => update(weight: v),
            ),
            choice(
              l10n.regionalDistance,
              prefs.distance,
              DistanceUnit.values,
              (v) => v == DistanceUnit.km ? 'km' : l10n.regionalMiles,
              (v) => update(distance: v),
            ),
            choice(
              l10n.regionalVolume,
              prefs.volume,
              VolumeUnit.values,
              (v) => v == VolumeUnit.ml ? 'mL' : l10n.regionalFlOz,
              (v) => update(volume: v),
            ),
            choice(
              l10n.regionalCurrency,
              prefs.currency,
              RegionalFormats.currencies,
              (v) => v,
              (v) => update(currency: v),
            ),
            Text(
              l10n.regionalHint,
              style: BauDesign.body.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(l10n.msgChiudi),
        ),
      ],
    );
  }
}
