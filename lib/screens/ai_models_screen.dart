import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../gemini_service.dart';
import '../store.dart';
import '../theme.dart';
import '../l10n.dart';

/// Gestione dei modelli AI per provider: aggiunta, modifica, eliminazione.
/// Le liste personalizzate finiscono nel backup insieme al resto.
class AiModelsScreen extends StatefulWidget {
  const AiModelsScreen({super.key});

  @override
  State<AiModelsScreen> createState() => _AiModelsScreenState();
}

class _AiModelsScreenState extends State<AiModelsScreen> {
  late AiProvider _prov;
  bool _init = false;
  final _ctrl = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_init) {
      _prov = context.read<AppStore>().provider;
      _init = true;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _add(String name) async {
    final store = context.read<AppStore>();
    final list = List<String>.from(store.modelsFor(_prov));
    final v = name.trim();
    if (v.isEmpty) return;
    if (list.contains(v)) {
      _msg(trp('"{v}" è già nell\'elenco', {'v': v}));
      return;
    }
    list.add(v);
    await store.setAiModels(_prov, list);
    _ctrl.clear();
  }

  Future<void> _edit(String old) async {
    final c = TextEditingController(text: old);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Modifica modello')),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: tr('ID modello')),
          onSubmitted: (x) => Navigator.pop(ctx, x),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Annulla')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(tr('Salva')),
          ),
        ],
      ),
    );
    if (v == null || !mounted) return;
    final n = v.trim();
    if (n.isEmpty) return;
    final store = context.read<AppStore>();
    final list = List<String>.from(store.modelsFor(_prov));
    final i = list.indexOf(old);
    if (i < 0) return;
    list[i] = n;
    await store.setAiModels(_prov, list);
  }

  Future<void> _remove(String m) async {
    final store = context.read<AppStore>();
    final list = List<String>.from(store.modelsFor(_prov))..remove(m);
    await store.setAiModels(_prov, list);
    if (list.isEmpty && mounted) {
      _msg(tr('Elenco vuoto: torno ai modelli predefiniti'));
    }
  }

  Future<void> _reset() async {
    final store = context.read<AppStore>();
    await store.setAiModels(_prov, const []);
    if (mounted) _msg(tr('Modelli predefiniti ripristinati'));
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final list = store.modelsFor(_prov);
    final custom = (store.aiModels[_prov] ?? const []).isNotEmpty;
    return Scaffold(
      appBar: BauAppBar(title: tr('Modelli AI')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          MuffinPerch(
            asset: 'assets/muffin_impostazioni.webp',
            centered: true,
            child: BauPanel(
              color: const Color(0xFFDFF2FD),
              stitch: const Color(0xFF7FBBE0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('Scegli i modelli AI che preferisci'),
                    textAlign: TextAlign.center,
                    style: BauDesign.title.copyWith(
                      fontSize: 18,
                      color: BauDesign.brown,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      "I modelli sono i motori AI che l'assistente usa per capire ed eseguire i tuoi comandi. Per ogni provider puoi scegliere il modello preferito.",
                    ),
                    textAlign: TextAlign.center,
                    style: BauDesign.body.copyWith(
                      fontSize: 13,
                      height: 1.4,
                      color: BauDesign.brown,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: Color(0xFFB26A00),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr(
                            "Attenzione: modificarli è un'operazione critica che potrebbe compromettere il funzionamento dell'agent. Cambiali solo se sai cosa stai facendo: i valori predefiniti sono i più sicuri.",
                          ),
                          style: BauDesign.body.copyWith(
                            fontSize: 12.5,
                            height: 1.4,
                            fontWeight: FontWeight.w700,
                            color: BauDesign.brown,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<AiProvider>(
            isExpanded: true,
            initialValue: _prov,
            decoration: InputDecoration(labelText: tr('Provider')),
            items: [
              for (final p in AiProvider.values)
                DropdownMenuItem(value: p, child: Text(p.label)),
            ],
            onChanged: (p) {
              if (p == null) return;
              setState(() => _prov = p);
            },
          ),
          const SizedBox(height: 10),
          Text(
            'I modelli vengono provati in quest\'ordine: al primo che risponde ci si ferma. Se uno ha la quota esaurita (o non esiste più) si passa al successivo.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  decoration: InputDecoration(
                    labelText: tr('ID modello da aggiungere'),
                  ),
                  onSubmitted: _add,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _add(_ctrl.text),
                child: Text(tr('Aggiungi')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                custom ? 'Elenco personalizzato' : 'Elenco predefinito',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const Spacer(),
              if (custom)
                TextButton(
                  onPressed: _reset,
                  child: Text(tr('Ripristina predefiniti')),
                ),
            ],
          ),
          for (final m in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SurfaceCard(
                padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                onTap: () => _edit(m),
                child: Row(
                  children: [
                    const Icon(Icons.memory, size: 18, color: Pal.blue),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Pal.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('Elimina'),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Pal.red,
                        size: 20,
                      ),
                      onPressed: () => _remove(m),
                    ),
                  ],
                ),
              ),
            ),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                tr('Nessun modello: aggiungine uno per usare questo provider.'),
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
              ),
            ),
        ],
      ),
    );
  }
}
