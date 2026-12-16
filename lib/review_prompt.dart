import 'dart:convert';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_share_links.dart';
import 'bau_design.dart';
import 'changelog.dart';
import 'external_links.dart';
import 'l10n.dart';

/// Numero di avvii dell'app prima di proporre una recensione.
const reviewPromptAfterUses = 5;

/// Anteprima per i test: `--dart-define=BAUBOOK_REVIEW_PREVIEW=true` mostra
/// il dialogo subito, anche su web, senza salvare il flag di chiusura.
const reviewPreviewEnabled = bool.fromEnvironment('BAUBOOK_REVIEW_PREVIEW');

/// Servizio che inoltra il feedback anonimo a baubook@outlook.com.
const feedbackEmail = 'baubook@outlook.com';
const feedbackEndpoint = 'https://formsubmit.co/ajax/$feedbackEmail';

/// Apre la scheda Play Store dell'app, preferendo l'app Play Store nativa.
Future<void> openPlayStoreReview(BuildContext context) async {
  const marketUrl = 'market://details?id=it.baubook.app';
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      if (await launchUrl(
        Uri.parse(marketUrl),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // Se il Play Store non risponde, si usa il link web.
    }
  }
  if (!context.mounted) return;
  await openExternalLink(
    context,
    Uri.parse(appDownloadUrl),
    errorMessage: l10n.msgImpossibileAprireIlLink,
  );
}

/// Invia un feedback anonimo: nessun dato personale e nessun identificativo.
Future<bool> sendAnonymousFeedback({
  required String message,
  required int rating,
  http.Client? client,
}) async {
  final text = message.trim();
  if (text.isEmpty) return false;
  final ownClient = client == null;
  final c = client ?? http.Client();
  try {
    final response = await c
        .post(
          Uri.parse(feedbackEndpoint),
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            '_subject': 'BauBook feedback ($rating/5)',
            'Valutazione': '$rating/5',
            'Messaggio': text,
            'Lingua': L10n.code,
            'Versione app': appVersion,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) return false;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded.containsKey('success')) {
        final ok = decoded['success'];
        return ok == true || ok == 'true';
      }
    } catch (_) {
      // Risposta non JSON: basta lo stato HTTP valido.
    }
    return true;
  } catch (_) {
    return false;
  } finally {
    if (ownClient) c.close();
  }
}

/// Chiede se l'app piace: 5 stelle cliccabili portano alla scheda Play Store.
Future<void> showReviewDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _ReviewDialog(),
);

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog();

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _message = TextEditingController();
  int _rating = 0;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _message.addListener(_onMessageChanged);
  }

  @override
  void dispose() {
    _message.removeListener(_onMessageChanged);
    _message.dispose();
    super.dispose();
  }

  void _onMessageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _rate(int value) async {
    if (_sending) return;
    setState(() {
      _rating = value;
      _error = null;
    });
    if (value < 5) return;
    final navigator = Navigator.of(context);
    await openPlayStoreReview(context);
    if (mounted) navigator.pop();
  }

  Future<void> _sendFeedback() async {
    if (_sending || _message.text.trim().isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    final ok = await sendAnonymousFeedback(
      message: _message.text,
      rating: _rating,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      messenger.showSnackBar(
        muffinToast(
          kind: BauToastKind.success,
          content: Text(l10n.msgFeedbackInviato),
        ),
      );
      navigator.pop();
    } else {
      setState(() => _error = l10n.msgFeedbackErroreInvio);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(l10n.msgTiPiaceBauBook, style: BauDesign.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.msgRecensionePlayStore,
            textAlign: TextAlign.center,
            style: BauDesign.body,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: ValueKey('review-star-$i'),
                  tooltip: '$i',
                  onPressed: _sending ? null : () => _rate(i),
                  icon: Icon(
                    i <= _rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 34,
                    color: const Color(0xffffb300),
                  ),
                ),
            ],
          ),
          if (_rating > 0 && _rating < 5) ...[
            const SizedBox(height: 4),
            Text(
              l10n.msgGraziePerIlParere,
              textAlign: TextAlign.center,
              style: BauDesign.body,
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('review-feedback'),
              controller: _message,
              enabled: !_sending,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: l10n.msgCosaPotremmoMigliorare,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.msgFeedbackAnonimoAvviso,
              textAlign: TextAlign.center,
              style: BauDesign.body.copyWith(
                fontSize: 11.5,
                color: const Color(0xff5c5c5c),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: BauDesign.body.copyWith(
                  color: BauToastKind.error.foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _sending ? null : () => Navigator.pop(context),
        child: Text(l10n.msgChiudi),
      ),
      if (_rating > 0 && _rating < 5)
        FilledButton(
          key: const ValueKey('review-send-feedback'),
          onPressed: _sending || _message.text.trim().isEmpty
              ? null
              : _sendFeedback,
          child: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.msgInviaFeedbackAnonimo),
        ),
    ],
  );
}
