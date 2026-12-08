import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import '../gemini_service.dart';
import '../store.dart';
import '../theme.dart';
import 'ai_models_screen.dart';
import '../l10n.dart';

/// Pulsante tondo dell'assistente, come il chatbot di TernaPlace.
class AssistantButton extends StatelessWidget {
  final double size;
  const AssistantButton({super.key, this.size = 48});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => openAssistant(context),
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: cardShadow,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: ClipOval(
        child: Image.asset('assets/assistant.png', fit: BoxFit.cover),
      ),
    ),
  );
}

void openAssistant(BuildContext context) {
  final store = context.read<AppStore>();
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: Scaffold(
          appBar: AppBar(
            leading: const BackButton(),
            title: Text(tr('Assistente')),
            actions: [
              IconButton(
                tooltip: tr('Modelli AI'),
                icon: const Icon(Icons.memory),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AiModelsScreen()),
                ),
              ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(3),
              child: AccentLine(),
            ),
          ),
          body: const AssistantScreen(),
        ),
      ),
    ),
  );
}

class _Msg {
  final bool user;
  final String text;
  final List<ProposedAction> actions;
  bool resolved = false;
  _Msg(this.user, this.text, [this.actions = const []]);
}

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _msgs = <_Msg>[
    _Msg(
      false,
      'Ciao! Dimmi cosa registrare, ad esempio: "Aggiungi una vaccinazione a Remì per oggi" oppure "Antiparassitario per tutti gli animali ieri".',
    ),
  ];
  bool _busy = false;
  final _speech = stt.SpeechToText();
  bool _listening = false;

  Future<void> _toggleMic() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }
    final msg = ScaffoldMessenger.of(context);
    final ok = await _speech.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted)
          setState(() => _listening = false);
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!ok) {
      msg.showSnackBar(
        SnackBar(
          content: Text(
            tr('Riconoscimento vocale non disponibile o permesso negato'),
          ),
        ),
      );
      return;
    }
    setState(() => _listening = true);
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: 'it_IT',
        partialResults: true,
      ),
      onResult: (r) {
        _ctrl.text = r.recognizedWords;
        _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
      },
    );
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _busy) return;
    final store = context.read<AppStore>();
    if (store.activeKey.isEmpty) {
      await _askKey();
      if (store.activeKey.isEmpty || !mounted) return;
    }
    if (store.dogs.isEmpty) {
      setState(
        () => _msgs.add(_Msg(false, 'Aggiungi prima almeno un animale.')),
      );
      return;
    }
    setState(() {
      _msgs.add(_Msg(true, text));
      _busy = true;
      _ctrl.clear();
    });
    try {
      final r = await GeminiService.ask(
        store.provider,
        store.activeKey,
        text,
        store.dogs,
        store.newId,
        customModels: store.modelsFor(store.provider),
        customBaseUrl: store.customBaseUrl,
        history: GeminiService.historyDigest(store.dogs),
      );
      _msgs.add(_Msg(false, r.text, r.actions));
    } catch (e) {
      _msgs.add(_Msg(false, e.toString().replaceFirst('Exception: ', '')));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await Future.delayed(const Duration(milliseconds: 100));
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  Future<void> _askKey() async {
    final store = context.read<AppStore>();
    var prov = store.provider;
    final c = TextEditingController(text: store.activeKey);
    final base = TextEditingController(text: store.customBaseUrl);
    final customModels = store.modelsFor(AiProvider.custom);
    final modelCtrl = TextEditingController(
      text: customModels.isEmpty ? '' : customModels.first,
    );
    var err = '';
    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(tr('Provider AI')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<AiProvider>(
                  initialValue: prov,
                  decoration: InputDecoration(labelText: tr('Provider')),
                  items: [
                    for (final p in AiProvider.values)
                      DropdownMenuItem(value: p, child: Text(p.label)),
                  ],
                  onChanged: (p) => setD(() {
                    if (p == null) return;
                    prov = p;
                    c.text = store.keyFor(p);
                    err = '';
                  }),
                ),
                if (prov == AiProvider.custom) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: base,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: tr('URL endpoint *'),
                      hintText: 'https://host/v1',
                      helperText:
                          'Base del servizio o endpoint …/chat/completions',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: modelCtrl,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: tr('Modello *'),
                      hintText: 'es. gpt-4o-mini',
                      helperText:
                          'Il primo della lista; altri da "Gestisci i modelli"',
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  prov == AiProvider.custom
                      ? 'Qualsiasi servizio compatibile con l\'API OpenAI: URL e chiave restano solo su questo dispositivo.'
                      : 'Crea la chiave gratis, resta salvata solo su questo dispositivo.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Theme.of(ctx).hintColor,
                  ),
                ),
                if (prov.keyUrl.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 32),
                      ),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: Text(trp('Registrati su {u}', {'u': prov.keyUrl})),
                      onPressed: () => launchUrl(
                        Uri.parse('https://${prov.keyUrl}'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: c,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: prov == AiProvider.custom
                        ? 'API key *'
                        : 'API key',
                  ),
                ),
                if (err.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      err,
                      style: const TextStyle(fontSize: 12.5, color: Pal.red),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                    ),
                    icon: const Icon(Icons.memory, size: 16),
                    label: Text(tr('Gestisci i modelli…')),
                    onPressed: () {
                      Navigator.pop(dialogCtx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AiModelsScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(tr('Annulla')),
            ),
            TextButton(
              onPressed: () async {
                final url = base.text.trim();
                final key = c.text.trim();
                final model = modelCtrl.text.trim();
                if (prov == AiProvider.custom) {
                  final u = Uri.tryParse(url);
                  final validUrl =
                      u != null &&
                      (u.isScheme('http') || u.isScheme('https')) &&
                      u.host.isNotEmpty;
                  if (url.isEmpty || !validUrl) {
                    return setD(
                      () => err = url.isEmpty
                          ? 'Inserisci l\'URL endpoint del provider.'
                          : 'URL non valido: serve http:// o https:// con un host.',
                    );
                  }
                  if (key.isEmpty)
                    return setD(
                      () => err = 'Inserisci la chiave API del provider.',
                    );
                  if (model.isEmpty) {
                    return setD(
                      () => err = 'Indica almeno un modello da usare (es. gpt-4o-mini).',
                    );
                  }
                  await store.setCustomBaseUrl(url);
                  final list = List<String>.from(
                    store.modelsFor(AiProvider.custom),
                  )..remove(model);
                  list.insert(0, model);
                  await store.setAiModels(AiProvider.custom, list);
                }
                await store.setApiKey(prov, c.text);
                await store.setProvider(prov);
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              },
              child: Text(tr('Salva')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirm(_Msg m) async {
    final store = context.read<AppStore>();
    for (final a in m.actions) {
      switch (a.kind) {
        case ActionKind.add:
          final dogs = a.dogs;
          if (dogs.length == 1) {
            await store.saveEntry(dogs.first, a.template);
          } else {
            await store.saveEntryForAll(a.template, dogsList: dogs);
          }
        case ActionKind.update:
          await store.updateEntry(a.dogs.first, a.target!, a.patch);
        case ActionKind.delete:
          await store.deleteEntry(a.dogs.first, a.target!);
      }
    }
    setState(() {
      m.resolved = true;
      final n = m.actions.length;
      _msgs.add(
        _Msg(
          false,
          'Fatto! Ho aggiornato il libretto ($n ${n == 1 ? 'modifica' : 'modifiche'}). ✅',
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            children: [for (final m in _msgs) _bubble(m)],
          ),
        ),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: cardShadow,
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.key_outlined, size: 21),
                  tooltip: tr('Chiave API'),
                  onPressed: _askKey,
                ),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onSubmitted: (_) => _send(),
                    textInputAction: TextInputAction.send,
                    decoration: InputDecoration(
                      hintText: tr('Scrivi un comando…'),
                      filled: false,
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    _listening ? Icons.stop_circle : Icons.mic_none,
                    size: 22,
                    color: _listening ? Pal.red : Pal.cyan,
                  ),
                  tooltip: tr('Input vocale'),
                  onPressed: _busy ? null : _toggleMic,
                ),
                const SizedBox(width: 2),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: Pal.blue,
                    minimumSize: const Size(44, 44),
                  ),
                  icon: const Icon(Icons.arrow_upward_rounded, size: 22),
                  onPressed: _busy ? null : _send,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bubble(_Msg m) {
    final user = m.user;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * .86,
        ),
        decoration: BoxDecoration(
          gradient: user ? Pal.gradient : null,
          color: user ? null : Theme.of(context).cardTheme.color,
          border: user
              ? null
              : Border.all(color: Theme.of(context).dividerColor),
          boxShadow: user ? null : cardShadow,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(user ? 18 : 6),
            topRight: Radius.circular(user ? 6 : 18),
            bottomLeft: const Radius.circular(18),
            bottomRight: const Radius.circular(18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (m.text.isNotEmpty)
              Text(
                m.text,
                style: TextStyle(
                  color: user ? Colors.white : Pal.ink,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            for (final a in m.actions)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Pal.green.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(12),
                  border: const Border(
                    left: BorderSide(color: Pal.green, width: 4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      a.kind == ActionKind.add
                          ? Icons.playlist_add_check
                          : a.kind == ActionKind.delete
                          ? Icons.delete_outline
                          : Icons.edit_outlined,
                      size: 18,
                      color: Pal.green,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        a.summary,
                        style: const TextStyle(
                          color: Pal.ink,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (m.actions.isNotEmpty && !m.resolved)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => _confirm(m),
                        child: Text(tr('Conferma')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => setState(() => m.resolved = true),
                        child: Text(tr('Annulla')),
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
