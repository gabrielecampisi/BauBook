import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../store.dart';

String languageLabel(String pref) =>
    pref == L10n.system ? tr('Sistema') : L10n.nativeNames[pref]!;

Future<void> chooseLanguage(BuildContext context) async {
  final store = context.read<AppStore>();
  final picked = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: BauDesign.cream,
      title: Text(tr('Lingua'), style: BauDesign.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                  onTap: () => Navigator.pop(ctx, pref),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (picked != null && picked != store.languagePreference) {
    await store.setLanguage(picked);
  }
}
