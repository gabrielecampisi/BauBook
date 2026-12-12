import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_error.dart';

import 'theme.dart';
import 'l10n.dart';
import 'bau_design.dart';

/// The Android 13+ recognizer's locale discovery can fail to complete its
/// native callback. Use the OS locale (when it matches the app) or a known
/// language tag instead of blocking the microphone on a locale enumeration.
String speechLocaleFor(String language, Locale system) {
  if (system.languageCode.toLowerCase() == language) {
    return system.toLanguageTag();
  }
  return switch (language) {
    'it' => 'it-IT',
    'de' => 'de-DE',
    'es' => 'es-ES',
    'fr' => 'fr-FR',
    _ => 'en-US',
  };
}

enum _MicPhase { idle, starting, listening, finishing }

/// All fields and the AI assistant use this same recognizer and the same
/// permanent status/error callbacks. Only the active button owns results.
class MicButton extends StatefulWidget {
  const MicButton({
    super.key,
    required this.controller,
    this.append = true,
    this.enabled = true,
    this.iconColor = Pal.cyan,
    this.iconSize,
    this.idleTooltip,
  });

  final TextEditingController controller;
  final bool append;
  final bool enabled;
  final Color iconColor;
  final double? iconSize;
  final String? idleTooltip;

  /// Sending a message must not allow a late recognition result to refill it.
  static Future<void> cancelFor(TextEditingController controller) async {
    final active = _MicButtonState._active;
    if (active?.widget.controller == controller) await active?._cancel();
  }

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton> {
  // SpeechToText() is itself a singleton: initialize does not replace the
  // listeners once successful. Never register screen-specific closures.
  static final _speech = stt.SpeechToText();
  static _MicButtonState? _active;
  static bool _transitioning = false;
  static Future<void>? _cancelWork;

  _MicPhase _phase = _MicPhase.idle;
  Timer? _watchdog;
  bool _finalReceived = false;

  static void _onStatus(String status) {
    final active = _active;
    if (active == null) return;
    if (status == stt.SpeechToText.listeningStatus) {
      if (active._phase == _MicPhase.starting) {
        active._watchdog?.cancel();
        active._setPhase(_MicPhase.listening);
      }
    } else if (status == stt.SpeechToText.notListeningStatus ||
        status == stt.SpeechToText.doneStatus) {
      // notListening may precede the final transcription. Keep its owner
      // alive until the final result or a bounded grace period.
      if (active._finalReceived) {
        active._finish();
      } else {
        active._waitForFinal();
      }
    }
  }

  static void _onError(SpeechRecognitionError error) {
    final active = _active;
    if (active == null) return;
    final code = error.errorMsg;
    debugPrint('Dictation recognition error: $code');
    // No speech / silence is a normal end of a recognition session.
    if (code != 'error_no_match' && code != 'error_speech_timeout') {
      active._warn();
    }
    active._finish();
  }

  void _setPhase(_MicPhase phase) {
    if (mounted && _phase != phase) setState(() => _phase = phase);
  }

  void _warn() {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      muffinToast(
        kind: BauToastKind.warning,
        content: Text(
          l10n.msgRiconoscimentoVocaleNonDisponibileOPermessoNegato,
        ),
      ),
    );
  }

  void _finish() {
    _watchdog?.cancel();
    if (_active == this) _active = null;
    _setPhase(_MicPhase.idle);
  }

  void _waitForFinal() {
    if (_active != this || _phase == _MicPhase.finishing) return;
    _watchdog?.cancel();
    _setPhase(_MicPhase.finishing);
    _watchdog = Timer(const Duration(seconds: 3), _finish);
  }

  Future<void> _cancel() async {
    if (_active != this) return;
    _finish();
    final work = _speech.cancel();
    _cancelWork = work;
    try {
      await work;
    } catch (error) {
      debugPrint('Dictation cancellation failed: ${error.runtimeType}');
    } finally {
      if (identical(_cancelWork, work)) _cancelWork = null;
    }
  }

  Future<void> _toggle() async {
    if (_transitioning) return;
    _transitioning = true;
    try {
      if (_active == this && _phase == _MicPhase.listening) {
        _waitForFinal();
        await _speech.stop();
        return;
      }
      if (_active == this) return;
      await _active?._cancel();
      await _cancelWork;
      if (!mounted || !widget.enabled) return;
      _active = this;
      _finalReceived = false;
      _setPhase(_MicPhase.starting);
      final ok = await _speech.initialize(
        onStatus: _onStatus,
        onError: _onError,
      );
      if (!mounted || _active != this) return;
      if (!ok) {
        _warn();
        _finish();
        return;
      }
      final locale = speechLocaleFor(
        L10n.code,
        WidgetsBinding.instance.platformDispatcher.locale,
      );
      final base = widget.append ? widget.controller.text.trim() : '';
      _watchdog = Timer(const Duration(seconds: 8), () {
        if (_active == this && _phase == _MicPhase.starting) {
          _warn();
          unawaited(_cancel());
        }
      });
      await _speech
          .listen(
            listenOptions: stt.SpeechListenOptions(
              localeId: locale,
              partialResults: true,
              listenMode: stt.ListenMode.dictation,
            ),
            onResult: (result) {
              if (!mounted || _active != this) return;
              final words = result.recognizedWords.trim();
              if (words.isNotEmpty) {
                final text = base.isEmpty ? words : '$base $words';
                widget.controller.value = TextEditingValue(
                  text: text,
                  selection: TextSelection.collapsed(offset: text.length),
                );
              }
              if (result.finalResult) {
                _finalReceived = true;
                if (_phase == _MicPhase.finishing) _finish();
              }
            },
          )
          .timeout(const Duration(seconds: 10));
      if (!mounted || _active != this) {
        // A route might be closed while the native recognizer starts.
        await _speech.cancel();
      }
    } catch (error) {
      debugPrint('Dictation failed: ${error.runtimeType}');
      if (_active == this) {
        _warn();
        await _cancel();
      }
    } finally {
      _transitioning = false;
    }
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    if (_active == this) {
      // Do not setState on the button being disposed.
      _active = null;
      final work = _speech.cancel().catchError((Object error) {
        debugPrint('Dictation cancellation failed: ${error.runtimeType}');
      });
      _cancelWork = work;
      unawaited(
        work.whenComplete(() {
          if (identical(_cancelWork, work)) _cancelWork = null;
        }),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listening = _phase == _MicPhase.listening;
    final waiting =
        _phase == _MicPhase.starting || _phase == _MicPhase.finishing;
    return IconButton(
      tooltip: listening
          ? l10n.msgFermaDettatura
          : widget.idleTooltip ?? l10n.msgDetta,
      icon: waiting
          ? SizedBox(
              width: widget.iconSize ?? 22,
              height: widget.iconSize ?? 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: widget.iconColor,
              ),
            )
          : Icon(
              listening ? Icons.stop_circle : Icons.mic_none,
              color: listening ? Colors.red : widget.iconColor,
              size: widget.iconSize,
            ),
      onPressed: widget.enabled && !waiting ? _toggle : null,
    );
  }
}
