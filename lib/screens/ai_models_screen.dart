import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../utils.dart';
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
  bool _adding = false;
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
    if (_adding) return;
    final store = context.read<AppStore>();
    final list = List<String>.from(store.modelsFor(_prov));
    final v = name.trim();
    if (v.isEmpty) return;
    if (list.contains(v)) {
      _msg(l10n.msgVEGiaNellElenco(v), BauToastKind.warning);
      return;
    }
    list.add(v);
    setState(() => _adding = true);
    try {
      await store.setAiModels(_prov, list);
      if (mounted) _ctrl.clear();
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _edit(String old) async {
    final c = TextEditingController(text: old);
    final store = context.read<AppStore>();
    final provider = _prov;
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> save() async {
            if (saving) return;
            final n = c.text.trim();
            if (n.isEmpty) return;
            final list = List<String>.from(store.modelsFor(provider));
            final i = list.indexOf(old);
            if (i < 0) return;
            list[i] = n;
            update(() => saving = true);
            try {
              await store.setAiModels(provider, list);
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (error) {
              if (ctx.mounted) {
                showSaveError(ctx, error);
                update(() => saving = false);
              }
            }
          }

          return PopScope(
            canPop: !saving,
            child: AlertDialog(
              title: Text(l10n.msgModificaModello),
              content: TextField(
                controller: c,
                enabled: !saving,
                autofocus: true,
                decoration: InputDecoration(labelText: l10n.msgIDModello),
                onSubmitted: (_) => save(),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx),
                  child: Text(l10n.msgAnnulla),
                ),
                TextButton(
                  onPressed: saving ? null : save,
                  child: BauSavingLabel(saving: saving, label: l10n.msgSalva),
                ),
              ],
            ),
          );
        },
      ),
    );
    disposeLater([c]);
  }

  Future<void> _remove(String m) async {
    final store = context.read<AppStore>();
    final list = List<String>.from(store.modelsFor(_prov))..remove(m);
    await store.setAiModels(_prov, list);
    if (list.isEmpty && mounted) {
      _msg(l10n.msgElencoVuotoTornoAiModelliPredefiniti, BauToastKind.warning);
    }
  }

  Future<void> _reset() async {
    final store = context.read<AppStore>();
    await store.setAiModels(_prov, const []);
    if (mounted) {
      _msg(l10n.msgModelliPredefinitiRipristinati, BauToastKind.success);
    }
  }

  void _msg(String t, BauToastKind kind) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(muffinToast(content: Text(t), kind: kind));

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final list = store.modelsFor(_prov);
    final custom = (store.aiModels[_prov] ?? const []).isNotEmpty;
    return Scaffold(
      appBar: BauAppBar(title: l10n.msgModelliAI),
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
                    l10n.msgScegliIModelliAIChePreferisci,
                    textAlign: TextAlign.center,
                    style: BauDesign.title.copyWith(
                      fontSize: 18,
                      color: BauDesign.brown,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.msgIModelliSonoIMotoriAIChe,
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
                          l10n.msgAttenzioneModificarliEUnOperazioneCriticaChe,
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
            decoration: InputDecoration(labelText: l10n.msgProvider),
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
            l10n.msgIModelliVengonoProvatiInQuestOrdine,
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
                    labelText: l10n.msgIDModelloDaAggiungere,
                  ),
                  onSubmitted: _add,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _adding ? null : () => _add(_ctrl.text),
                child: BauSavingLabel(saving: _adding, label: l10n.msgAggiungi),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                (custom
                    ? l10n.msgElencoPersonalizzato
                    : l10n.msgElencoPredefinito),
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const Spacer(),
              if (custom)
                TextButton(
                  onPressed: _reset,
                  child: Text(l10n.msgRipristinaPredefiniti),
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
                      tooltip: l10n.msgElimina,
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
                l10n.msgNessunModelloAggiungineUnoPerUsareQuesto,
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
              ),
            ),
        ],
      ),
    );
  }
}
