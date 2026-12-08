import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';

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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null ? tr('Nuovo contatto') : tr('Modifica contatto'),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('Nome')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: role,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: tr('Ruolo (es. Toelettatore)'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('Telefono')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: tr('Email')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                maxLines: 2,
                decoration: InputDecoration(labelText: tr('Note')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Annulla')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Salva')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final store = context.read<AppStore>();
    if (existing == null) {
      await store.addContact(
        UsefulContact(
          id: store.newId(),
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
  }

  Future<void> _delete(UsefulContact c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Elimina contatto')),
        content: Text(tr('Eliminare questo contatto?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Annulla')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Elimina')),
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
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: BauTitle(tr('Contatti Utili')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: MuffinPerch(
              message: tr('Qui trovi i contatti utili per il tuo animale!'),
              child: const SizedBox(height: 4),
            ),
          ),
          Expanded(
            child: store.usefulContacts.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        tr('Nessun contatto salvato.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    itemCount: store.usefulContacts.length,
                    itemBuilder: (ctx, i) {
                      final c = store.usefulContacts[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SurfaceCard(
                          padding: const EdgeInsets.all(14),
                          onTap: () => _edit(existing: c),
                          child: Row(
                            children: [
                              const IconBadge(
                                Icons.contacts_outlined,
                                Pal.blue,
                                size: 38,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name.isEmpty
                                          ? tr('Senza nome')
                                          : c.name,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: Pal.navy,
                                      ),
                                    ),
                                    if (c.role.isNotEmpty)
                                      Text(
                                        c.role,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                    if (c.phone.isNotEmpty)
                                      Text(
                                        c.phone,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                    if (c.email.isNotEmpty)
                                      Text(
                                        c.email,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                    if (c.notes.isNotEmpty)
                                      Text(
                                        c.notes,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (c.phone.isNotEmpty)
                                IconButton(
                                  icon: const Icon(
                                    Icons.call_outlined,
                                    color: Pal.blue,
                                  ),
                                  onPressed: () => _call(c.phone),
                                ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Pal.red,
                                ),
                                onPressed: () => _delete(c),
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
