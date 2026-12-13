import 'nearby_vets_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../external_links.dart';

import '../utils.dart';
import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'settings_layout.dart';

class UsefulContactsScreen extends StatefulWidget {
  const UsefulContactsScreen({super.key});
  @override
  State<UsefulContactsScreen> createState() => _UsefulContactsScreenState();
}

class _UsefulContactsScreenState extends State<UsefulContactsScreen> {
  Future<void> _edit({UsefulContact? existing}) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final role = TextEditingController(text: existing?.role ?? '');
    final phone = TextEditingController(text: existing?.phone ?? '');
    final email = TextEditingController(text: existing?.email ?? '');
    final notes = TextEditingController(text: existing?.notes ?? '');
    final store = context.read<AppStore>();
    final draftId = existing?.id ?? store.newId();
    var saving = false;
    await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => PopScope(
          canPop: !saving,
          child: AlertDialog(
            title: Text(
              existing == null
                  ? l10n.msgNuovoContatto
                  : l10n.msgModificaContatto,
            ),
            content: AbsorbPointer(
              absorbing: saving,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(labelText: l10n.msgNome),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: role,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: l10n.msgRuoloEsToelettatore,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(labelText: l10n.msgTelefono),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(labelText: l10n.msgEmail),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notes,
                      maxLines: 2,
                      decoration: InputDecoration(labelText: l10n.msgNote),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx, false),
                child: Text(l10n.msgAnnulla),
              ),
              TextButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (saving) return;
                        update(() => saving = true);
                        try {
                          if (existing == null) {
                            await store.addContact(
                              UsefulContact(
                                id: draftId,
                                name: name.text.trim(),
                                role: role.text.trim(),
                                phone: phone.text.trim(),
                                email: email.text.trim(),
                                notes: notes.text.trim(),
                              ),
                            );
                          } else {
                            existing
                              ..name = name.text.trim()
                              ..role = role.text.trim()
                              ..phone = phone.text.trim()
                              ..email = email.text.trim()
                              ..notes = notes.text.trim();
                            await store.updateContact(existing);
                          }
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (error) {
                          if (ctx.mounted) {
                            showSaveError(ctx, error);
                            update(() => saving = false);
                          }
                        }
                      },
                child: BauSavingLabel(saving: saving, label: l10n.msgSalva),
              ),
            ],
          ),
        ),
      ),
    );
    disposeLater([name, role, phone, email, notes]);
  }

  Future<void> _delete(UsefulContact c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.msgEliminaContatto),
        content: Text(l10n.msgEliminareQuestoContatto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.msgAnnulla),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.msgElimina),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<AppStore>().deleteContact(c.id);
    }
  }

  Future<void> _call(String phone) async {
    if (phone.isEmpty) return;
    await openExternalLink(
      context,
      Uri(scheme: 'tel', path: phone.trim()),
      errorMessage: l10n.msgImpossibileAvviareLaChiamata,
    );
  }

  Widget _line(IconData icon, String text, {double size = 13}) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: BauDesign.brown.withValues(alpha: .7)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: BauDesign.body.copyWith(fontSize: size, height: 1.25),
          ),
        ),
      ],
    ),
  );

  Widget _card(UsefulContact c) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: BauPanel(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => _edit(existing: c),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconBadge(Icons.contacts_outlined, Pal.blue, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.name.isEmpty ? l10n.msgSenzaNome : c.name,
                          style: BauDesign.title.copyWith(fontSize: 18),
                        ),
                        if (c.role.isNotEmpty)
                          Text(
                            c.role,
                            style: BauDesign.body.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: BauDesign.action,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.msgElimina,
                    icon: const Icon(Icons.delete_outline, color: Pal.red),
                    onPressed: () => _delete(c),
                  ),
                ],
              ),
              if (c.phone.isNotEmpty) _line(Icons.phone_outlined, c.phone),
              if (c.email.isNotEmpty) _line(Icons.mail_outline, c.email),
              if (c.notes.isNotEmpty) _line(Icons.notes_rounded, c.notes),
              if (c.phone.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10, right: 8),
                  child: BauSecondaryButton(
                    label: l10n.msgChiama,
                    icon: Icons.call_rounded,
                    onTap: () => _call(c.phone),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return SettingsPageLayout(
      title: l10n.msgContattiUtili,
      bottomPadding: 96,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.add),
      ),
      children: (width, scale) => [
        SettingsHero(
          asset: 'assets/muffin_contatti.webp',
          size: 138 * scale,
          visibleBottom: .9875,
          child: BauPanel(
            color: const Color(0xffdff2fd),
            stitch: const Color(0xff7fbbe0),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  l10n.msgQuiTroviIContattiUtiliPerIl,
                  textAlign: TextAlign.center,
                  style: BauDesign.title.copyWith(fontSize: 16 * scale),
                ),
                const SizedBox(height: 5),
                Text(
                  l10n.msgSalvaVeterinariToelettatoriPensioniEAltriNumeri,
                  textAlign: TextAlign.center,
                  style: BauDesign.body.copyWith(
                    fontSize: 14 * scale,
                    fontWeight: FontWeight.w700,
                    color: BauDesign.brown,
                  ),
                ),
              ],
            ),
          ),
        ),
        BauPanel(
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              leading: const Icon(Icons.location_on),
              title: Text(l10n.msgCercaVeterinariEClinicheInZona),
              trailing: const BauChevron(),
              onTap: () => openNearbyVets(context),
            ),
          ),
        ),
        if (store.usefulContacts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: BauPanel(
              padding: const EdgeInsets.all(24),
              child: Text(
                l10n.msgNessunContattoSalvato,
                textAlign: TextAlign.center,
                style: BauDesign.body.copyWith(color: Colors.grey.shade600),
              ),
            ),
          )
        else
          SettingsAdaptiveRows(
            children: [for (final c in store.usefulContacts) _card(c)],
          ),
      ],
    );
  }
}
