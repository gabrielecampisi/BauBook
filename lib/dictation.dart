import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'theme.dart';
import 'l10n.dart';
import 'bau_design.dart';

/// Select a supported speech recognizer locale matching the app language.
/// Prefer the system variant (e.g. en_GB) when it has the same language.
Future<String?> speechLocale(stt.SpeechToText speech) async {
  final lang = L10n.code;
  String language(String id) => id.split(RegExp('[-_]')).first.toLowerCase();
  try {
    final system = await speech.systemLocale();
    if (system != null && language(system.localeId) == lang) {
      return system.localeId;
    }
    final locales = await speech.locales();
    return locales
        .where((l) => language(l.localeId) == lang)
        .firstOrNull
        ?.localeId;
  } catch (_) {
    return null;
  }
}

/// Pulsante microfono da usare come `suffixIcon`: detta il testo e lo accoda al campo.
class MicButton extends StatefulWidget {
  final TextEditingController controller;
  const MicButton({super.key, required this.controller});
  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton> {
  static final _speech = stt.SpeechToText();
  static _MicButtonState? _active;
  bool _listening = false;

  Future<void> _toggle() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final msg = ScaffoldMessenger.of(context);
    _active?._stopped();
    final ok = await _speech.initialize(
      onStatus: (s) {
        if (s == 'done' || s == 'notListening') _active?._stopped();
      },
      onError: (_) => _active?._stopped(),
    );
    if (!mounted) return;
    if (!ok) {
      msg.showSnackBar(
        muffinToast(
          kind: BauToastKind.warning,
          content: Text(l10n.msgDettaturaNonDisponibileControllaIlPermessoDel),
        ),
      );
      return;
    }
    final locale = await speechLocale(_speech);
    if (!mounted) return;
    final base = widget.controller.text.trim();
    _active = this;
    setState(() => _listening = true);
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: locale,
        partialResults: true,
      ),
      onResult: (r) {
        if (!mounted || _active != this) return;
        final words = r.recognizedWords;
        final text = base.isEmpty ? words : '$base $words';
        widget.controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      },
    );
  }

  void _stopped() {
    if (_active == this) _active = null;
    if (mounted) setState(() => _listening = false);
  }

  @override
  void dispose() {
    if (_listening) _speech.cancel();
    if (_active == this) _active = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _listening ? l10n.msgFermaDettatura : l10n.msgDetta,
    icon: Icon(
      _listening ? Icons.stop_circle : Icons.mic_none,
      color: _listening ? Colors.red : Pal.cyan,
    ),
    onPressed: _toggle,
  );
}
