import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import '../utils.dart';
import '../bau_design.dart';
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
  final needsKey = store.activeKey.isEmpty;
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: Scaffold(
          appBar: BauAppBar(
            title: tr('Assistente'),
            actions: [
              BauRoundButton(
                tooltip: tr('Modelli AI'),
                icon: Icons.settings_outlined,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AiModelsScreen()),
                ),
              ),
            ],
          ),
          body: AssistantScreen(openKeySettings: needsKey),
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
  bool saving = false;
  int applied = 0;
  _Msg(this.user, this.text, [this.actions = const []]);
}

class AssistantScreen extends StatefulWidget {
  /// Apre subito le impostazioni delle API key quando manca la chiave.
  final bool openKeySettings;
  const AssistantScreen({super.key, this.openKeySettings = false});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _msgs = <_Msg>[];
  bool _busy = false;
  String _pendingClarification = '';
  final _speech = stt.SpeechToText();
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (!(prefs.getBool('ai_disclaimer_seen_v1') ?? false)) {
        await _showDisclaimer(first: true);
      }
      if (mounted && widget.openKeySettings) await _askKey();
    });
  }

  Future<void> _showDisclaimer({bool first = false}) async {
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: !first,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Disclaimer — Assistente AI')),
        scrollable: true,
        content: Text(
          [
            'BauBook utilizza servizi AI esterni, anche con piani gratuiti. Le richieste sono elaborate dal provider scelto: il trattamento, la conservazione dei dati e le eventuali modifiche alle condizioni del servizio sono al di fuori del controllo di BauBook.',
            'BauBook non trasmette i dati personali anagrafici, i nomi e i recapiti di proprietari e veterinari, né foto o allegati. Le informazioni sanitarie necessarie vengono inviate con identificativi temporanei; il testo libero viene mascherato localmente. Evita comunque di scrivere dati personali, indirizzi, recapiti o informazioni riservate nei comandi.',
            'Le risposte AI possono contenere errori e non sostituiscono il parere del veterinario. Controlla sempre le modifiche proposte prima di confermarle. Il fornitore può imporre limiti, modificare il piano gratuito o applicare costi se hai attivato servizi a pagamento.',
          ].map(tr).join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Ho capito')),
          ),
        ],
      ),
    );
    if (accepted == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('ai_disclaimer_seen_v1', true);
    }
  }

  Future<void> _showProviderHelp(BuildContext context) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Guida ai provider AI e alle chiavi API')),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr('1. Cosa sono i provider AI?'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            tr(
              'Sono servizi esterni che elaborano i comandi e restituiscono una risposta. BauBook non gestisce i loro server. Alcuni offrono modelli con un piano gratuito o crediti limitati: controlla disponibilità, limiti, privacy e condizioni nel tuo account. “Gratuito” non significa illimitato.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('2. Cos’è una chiave API?'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            tr(
              'È un codice segreto che identifica il tuo account presso il provider e permette a BauBook di effettuare le richieste. Non è la password del tuo account. Non condividerla; puoi revocarla e crearne una nuova sul sito del provider. Viene salvata sul dispositivo e inviata al provider per autenticare le richieste.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('3. Come ottenerla e configurarla'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            tr(
              'Scegli un provider qui sotto, accedi o registrati sul suo sito, apri la sezione API Keys e crea una nuova chiave (Create API Key o Generate Key). Copiala subito: alcuni servizi la mostrano una sola volta. Torna in BauBook, seleziona lo stesso provider, incolla la chiave e salva. Se richiesto, seleziona un modello gratuito compatibile con le chiamate funzione.',
            ),
          ),
          for (final p in AiProvider.values)
            if (p.keyUrl.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.label),
                subtitle: Text(p.keyUrl, style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => launchUrl(
                  Uri.parse('https://${p.keyUrl}'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
          Text(
            tr('4. Altro provider (compatibile OpenAI)'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            tr(
              'Se il tuo servizio non è in elenco, scegli Altro provider OpenAI. Inserisci l’URL HTTPS dell’API, il nome esatto del modello e la chiave del tuo account. Verifica che il modello supporti le chiamate funzione (tool calling). Non usare URL o chiavi di servizi sconosciuti.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('5. Se non funziona'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            tr(
              'Controlla che la chiave sia completa e non revocata, che il modello esista e che il piano abbia richieste disponibili. Un errore 401 indica in genere un problema di autenticazione; 429 indica limiti o crediti esauriti. Non attivare pagamenti se desideri usare solo servizi gratuiti.',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr('Chiudi')),
        ),
      ],
    ),
  );

  Future<void> _toggleMic() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final msg = ScaffoldMessenger.of(context);
    final ok = await _speech.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) {
          setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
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
        if (!mounted) return;
        _ctrl.text = r.recognizedWords;
        _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
      },
    );
  }

  @override
  void dispose() {
    _speech.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _showCapabilities(String text) {
    setState(() {
      _msgs.add(_Msg(true, text));
      _msgs.add(_Msg(false, GeminiService.supportedCapabilities));
      _ctrl.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _busy) return;
    final store = context.read<AppStore>();
    final clarification = GeminiService.canClarify(text, store.dogs)
        ? _pendingClarification
        : '';
    if (GeminiService.asksCapabilities(text) ||
        (!GeminiService.recognisesPrompt(text, store.dogs) &&
            clarification.isEmpty)) {
      _pendingClarification = '';
      _showCapabilities(text);
      return;
    }
    if (store.activeKey.isEmpty) {
      setState(() => _busy = true);
      try {
        await _askKey();
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      if (store.activeKey.isEmpty || !mounted) return;
    }
    if (store.dogs.isEmpty) {
      setState(
        () => _msgs.add(_Msg(false, tr('Aggiungi prima almeno un animale.'))),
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
        previousRequest: clarification,
        privateValues: [
          store.defaultOwnerName,
          store.defaultOwnerPhone,
          store.defaultVetName,
          store.defaultVetPhone,
          store.defaultVetMobile,
          store.defaultVetAddress,
          for (final c in store.usefulContacts) ...[
            c.name,
            c.phone,
            c.email,
            c.notes,
          ],
        ],
      );
      _pendingClarification =
          r.actions.isEmpty &&
              r.text.trim().endsWith('?') &&
              r.text != GeminiService.supportedCapabilities
          ? (clarification.isEmpty ? text : '$clarification $text')
          : '';
      _msgs.add(_Msg(false, r.text, r.actions));
    } on AssistantException catch (error) {
      _msgs.add(_Msg(false, error.message));
    } catch (error) {
      debugPrint('Assistant request failed: ${error.runtimeType}');
      _msgs.add(
        _Msg(false, tr('Impossibile completare la richiesta. Riprova.')),
      );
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
    var saving = false;
    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => PopScope(
          canPop: !saving,
          child: AlertDialog(
            title: Row(
              children: [
                Expanded(child: Text(tr('Provider AI'))),
                IconButton(
                  tooltip: tr('Aiuto provider e chiavi API'),
                  icon: const Icon(Icons.help_outline),
                  onPressed: saving ? null : () => _showProviderHelp(ctx),
                ),
              ],
            ),
            content: AbsorbPointer(
              absorbing: saving,
              child: SingleChildScrollView(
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
                          helperText: tr(
                            'Base del servizio o endpoint …/chat/completions',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: modelCtrl,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: tr('Modello *'),
                          hintText: tr('es. gpt-4o-mini'),
                          helperText: tr(
                            'Il primo della lista; altri da "Gestisci i modelli"',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      tr(
                        prov == AiProvider.custom
                            ? 'Qualsiasi servizio compatibile con l\'API OpenAI: URL e chiave restano solo su questo dispositivo.'
                            : 'Crea la chiave gratis, resta salvata solo su questo dispositivo.',
                      ),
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
                          label: Text(
                            trp('Registrati su {u}', {'u': prov.keyUrl}),
                          ),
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
                          tr(err),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Pal.red,
                          ),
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
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogCtx),
                child: Text(tr('Annulla')),
              ),
              TextButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (saving) return;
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
                          if (key.isEmpty) {
                            return setD(
                              () =>
                                  err = 'Inserisci la chiave API del provider.',
                            );
                          }
                          if (model.isEmpty) {
                            return setD(
                              () => err = 'Indica almeno un modello da usare (es. gpt-4o-mini).',
                            );
                          }
                        }
                        setD(() {
                          saving = true;
                          err = '';
                        });
                        try {
                          if (prov == AiProvider.custom) {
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
                        } catch (error) {
                          if (ctx.mounted) {
                            setD(() {
                              saving = false;
                              err = tr(
                                'Impossibile completare il salvataggio. Riprova.',
                              );
                            });
                          }
                        }
                      },
                child: BauSavingLabel(saving: saving, label: tr('Salva')),
              ),
            ],
          ),
        ),
      ),
    );
    disposeLater([c, base, modelCtrl]);
  }

  Future<void> _confirm(_Msg m) async {
    if (m.saving || m.resolved) return;
    setState(() => m.saving = true);
    try {
      final store = context.read<AppStore>();
      for (final a in m.actions.skip(m.applied)) {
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
        m.applied++;
      }
      if (!mounted) return;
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
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => m.saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFFDFF2FD);
    const blueStitch = Color(0xFF7FBBE0);
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            children: [
              MuffinPerch(
                asset: 'assets/muffin_wizard_5.webp',
                centered: true,
                child: BauPanel(
                  color: blue,
                  stitch: blueStitch,
                  child: Column(
                    children: [
                      Text(
                        tr(
                          'Ciao! Dimmi cosa registrare, ad esempio: "Aggiungi una vaccinazione a Remì per oggi" oppure "Antiparassitario per tutti gli animali ieri".',
                        ),
                        textAlign: TextAlign.center,
                        style: BauDesign.body.copyWith(
                          fontSize: 14.5,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                          color: BauDesign.brown,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr(
                          'Posso registrare vaccinazioni, antiparassitari, sverminazioni, pesi, analisi, terapie, visite e interventi; consultare storico e scadenze; correggere o eliminare voci. Scrivi «Cosa posso fare?» per l\'elenco completo.',
                        ),
                        textAlign: TextAlign.center,
                        style: BauDesign.body.copyWith(
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: BauDesign.brown,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              for (final m in _msgs) _bubble(m),
            ],
          ),
        ),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        TextButton(
          onPressed: () => _showDisclaimer(),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          ),
          child: Text(
            tr('Disclaimer'),
            style: BauDesign.body.copyWith(
              fontSize: 12,
              color: BauDesign.action,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: BauPanel(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
            radius: 30,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.key_outlined,
                    size: 21,
                    color: BauDesign.brown,
                  ),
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
                      contentPadding: const EdgeInsets.symmetric(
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
                    color: _listening ? Pal.red : BauDesign.action,
                  ),
                  tooltip: tr('Input vocale'),
                  onPressed: _busy ? null : _toggleMic,
                ),
                const SizedBox(width: 2),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: BauDesign.action,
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
          color: user ? null : BauDesign.cream,
          border: user ? null : Border.all(color: BauDesign.stitch),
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
                  color: user ? Colors.white : BauDesign.brown,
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
                      child: BauPrimaryButton(
                        label: tr('Conferma'),
                        busy: m.saving,
                        onTap: () => _confirm(m),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BauSecondaryButton(
                        label: tr('Annulla'),
                        onTap: m.saving
                            ? null
                            : () => setState(() => m.resolved = true),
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
